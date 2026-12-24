// android/app/src/main/cpp/eq_jni_bridge.cpp
#include <jni.h>
#include <android/log.h>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>
#include "AudioDspEngine.h"
#include "DspParamRanges.h"
#include "IrBounds.h"
#include "Uac2Descriptors.h"
#include "UsbAudioSink.h"

// Item 4: short alias for the shared parameter contract (DspParamRanges.h).
namespace dsp = pulsr::dsp;

#define LOG_TAG "PulsrDSP"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

namespace {
// Engine lifetime is owned by DspEngineRegistry's fixed slot table. Render,
// reset, resync and destroy all go through acquireForRender()/beginTeardown()
// so teardown only waits for the slot actually being destroyed, and a stale
// or double destroy is a safe no-op. No process-wide mutex is taken on the
// render path.

/** RAII admission lease; releases the slot even when a JNI call throws. */
struct EngineLease {
    DspEngineRegistry::RenderLease lease;
    explicit EngineLease(int64_t handle)
        : lease(DspEngineRegistry::instance().acquireForRender(handle)) {}
    ~EngineLease() {
        if (lease.slot >= 0) {
            DspEngineRegistry::instance().releaseForRender(lease.slot);
        }
    }
    AudioDspEngine* get() const { return lease.engine; }
};

inline bool ClearPendingJniException(JNIEnv* env) noexcept {
    if (env != nullptr && env->ExceptionCheck()) {
        env->ExceptionClear();
        return true;
    }
    return false;
}

struct JniUtfChars {
    JNIEnv* env;
    jstring jstr;
    const char* chars = nullptr;
    JniUtfChars(JNIEnv* e, jstring s)
        : env(e), jstr(s),
          chars((e && s) ? e->GetStringUTFChars(s, nullptr) : nullptr) {
        if (ClearPendingJniException(env)) {
            chars = nullptr;
        }
    }
    ~JniUtfChars() {
        if (env && chars && jstr) {
            env->ReleaseStringUTFChars(jstr, chars);
            ClearPendingJniException(env);
        }
    }
    JniUtfChars(const JniUtfChars&) = delete;
    JniUtfChars& operator=(const JniUtfChars&) = delete;
    const char* get() const { return chars; }
};

template <typename JArray, typename Elem,
          Elem* (JNIEnv::*Acquire)(JArray, jboolean*),
          void (JNIEnv::*Release)(JArray, Elem*, jint)>
struct JniArrayGuard {
    JNIEnv* env;
    JArray arr;
    Elem* ptr = nullptr;
    jint mode = JNI_ABORT;
    JniArrayGuard(JNIEnv* e, JArray a, jint releaseMode = JNI_ABORT)
        : env(e), arr(a),
          ptr((e && a) ? (e->*Acquire)(a, nullptr) : nullptr),
          mode(releaseMode) {
        if (ClearPendingJniException(env)) {
            ptr = nullptr;
        }
    }
    ~JniArrayGuard() {
        if (env && ptr && arr) {
            (env->*Release)(arr, ptr, mode);
            ClearPendingJniException(env);
        }
    }
    JniArrayGuard(const JniArrayGuard&) = delete;
    JniArrayGuard& operator=(const JniArrayGuard&) = delete;
    Elem* get() const { return ptr; }
    void release() {
        if (env && ptr && arr) {
            (env->*Release)(arr, ptr, mode);
            ClearPendingJniException(env);
            ptr = nullptr;
        }
    }
    void commit() {
        if (env && ptr && arr) {
            (env->*Release)(arr, ptr, 0);
            ClearPendingJniException(env);
            ptr = nullptr;
        }
    }
};

using JniFloatArrayGuard = JniArrayGuard<jfloatArray, jfloat,
    &JNIEnv::GetFloatArrayElements, &JNIEnv::ReleaseFloatArrayElements>;
using JniDoubleArrayGuard = JniArrayGuard<jdoubleArray, jdouble,
    &JNIEnv::GetDoubleArrayElements, &JNIEnv::ReleaseDoubleArrayElements>;
using JniIntArrayGuard = JniArrayGuard<jintArray, jint,
    &JNIEnv::GetIntArrayElements, &JNIEnv::ReleaseIntArrayElements>;
using JniByteArrayGuard = JniArrayGuard<jbyteArray, jbyte,
    &JNIEnv::GetByteArrayElements, &JNIEnv::ReleaseByteArrayElements>;

static inline double getEffectiveSampleRate() {
    double sr = DspEngineRegistry::instance().getAppliedSampleRate();
    if (sr <= 0.0) {
        sr = AudioDspEngine::instance().getSampleRate();
    }
    return (sr > 0.0) ? sr : 48000.0;
}

// FIX M-4: Validate an arbitrary jint against the FilterType enum range
// (0..7 == Peaking..AllPass, see DspParams.h) before casting. An out-of-range
// value otherwise casts to an undefined enumerator that ParametricEQ coeff
// computation treats as silent passthrough; clamp invalid input to Peaking(0)
// at the bridge boundary instead.
inline FilterType toFilterType(jint type) {
    if (type < 0 || type > static_cast<jint>(FilterType::AllPass)) {
        return FilterType::Peaking;
    }
    return static_cast<FilterType>(type);
}

// Key DSD decoders by caller streamId in a bounded LRU map rather than thread_local
// so decoder thread migrations (e.g. ExoPlayer worker pools) retain CIC/FIR state.
std::atomic<uint64_t> gDsdResetGeneration{1};

struct CachedDsdDecoder {
    std::mutex mutex;
    DsdDecoder decoder;
    jlong streamId = 0;
    jint dsdRate = -1;
    jint targetRate = -1;
    jint bitOrder = -1;
    uint64_t lastResetGen = 0;
    uint64_t lastUsedTick = 0;
};

constexpr size_t kMaxCachedDsdStreams = 8;
std::mutex gDsdCacheMutex;
std::vector<std::shared_ptr<CachedDsdDecoder>> gDsdDecoders;
uint64_t gDsdCacheTick = 0;

std::shared_ptr<CachedDsdDecoder> acquireDsdDecoder(jlong streamId) {
    std::lock_guard<std::mutex> lock(gDsdCacheMutex);
    const uint64_t tick = ++gDsdCacheTick;
    for (const auto& entry : gDsdDecoders) {
        if (entry && entry->streamId == streamId) {
            entry->lastUsedTick = tick;
            return entry;
        }
    }
    if (gDsdDecoders.size() < kMaxCachedDsdStreams) {
        auto entry = std::make_shared<CachedDsdDecoder>();
        entry->streamId = streamId;
        entry->lastUsedTick = tick;
        gDsdDecoders.push_back(entry);
        return entry;
    }
    size_t lruIdx = 0;
    for (size_t i = 1; i < gDsdDecoders.size(); ++i) {
        if (gDsdDecoders[i]->lastUsedTick < gDsdDecoders[lruIdx]->lastUsedTick) {
            lruIdx = i;
        }
    }
    auto entry = std::make_shared<CachedDsdDecoder>();
    entry->streamId = streamId;
    entry->lastUsedTick = tick;
    gDsdDecoders[lruIdx] = entry;
    return entry;
}
}  // namespace

extern "C" {

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSampleRate(
        JNIEnv* /* env */, jobject /* thiz */, jdouble sampleRate) {
    try {
        AudioDspEngine::instance().setSampleRate(sampleRate);
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeResyncForTrack(
        JNIEnv* /* env */, jobject /* thiz */, jdouble sampleRate, jint channels) {
    try {
        AudioDspEngine::instance().resyncForTrack(sampleRate, channels);
        DspEngineRegistry::instance().drainRetireQueues();
    } catch (...) {
    }
}

JNIEXPORT jlong JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetLastAppliedGeneration(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jlong>(DspEngineRegistry::instance().getLastAppliedGeneration());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jlong JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetPublishedGeneration(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jlong>(AudioDspEngine::instance().getPublishedGeneration());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetPipelineLatencyFrames(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        // Read from the registry: the singleton control engine never renders audio,
        // so its stage latency is always 0. The per-player engines are the ones
        // whose limiter/resampler/reverb latency is real.
        return static_cast<jint>(DspEngineRegistry::instance().getMaxPipelineLatencyFrames());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetEqEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([enabled](DspParamSnapshot& snap) {
            snap.eq.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetEqBandCount(
        JNIEnv* /* env */, jobject /* thiz */, jint count) {
    try {
        AudioDspEngine::instance().updateParams([count](DspParamSnapshot& snap) {
            snap.eq.bandCount = std::clamp(static_cast<int>(count), 1, EqParamSet::MAX_BANDS);
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetEqBand(
        JNIEnv* /* env */, jobject /* thiz */,
        jint index, jdouble freq, jdouble gainDb, jdouble q, jint type, jboolean enabled) {
    try {
        if (index < 0 || index >= EqParamSet::MAX_BANDS) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            if (index >= snap.eq.bandCount) snap.eq.bandCount = index + 1;
            snap.eq.bands[index].frequency = freq;
            snap.eq.bands[index].gainDb = gainDb;
            snap.eq.bands[index].q = q;
            snap.eq.bands[index].type = toFilterType(type);
            snap.eq.bands[index].enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetEqBandsBulk(
        JNIEnv* env, jobject /* thiz */,
        jdoubleArray jFreqs, jdoubleArray jGains, jdoubleArray jQs, jintArray jTypes) {
    try {
        if (!env || !jFreqs || !jGains) return;
        try {
            const jsize freqLen = env->GetArrayLength(jFreqs);
            if (ClearPendingJniException(env)) return;
            const jsize gainLen = env->GetArrayLength(jGains);
            if (ClearPendingJniException(env)) return;
            jsize count = freqLen < gainLen ? freqLen : gainLen;
            if (count <= 0 || count > EqParamSet::MAX_BANDS) return;

            JniDoubleArrayGuard freqsGuard(env, jFreqs);
            JniDoubleArrayGuard gainsGuard(env, jGains);
            const jsize qLen = jQs ? env->GetArrayLength(jQs) : 0;
            if (ClearPendingJniException(env)) return;
            JniDoubleArrayGuard qsGuard(env, (jQs && qLen > 0) ? jQs : nullptr);
            const jsize typeLen = jTypes ? env->GetArrayLength(jTypes) : 0;
            if (ClearPendingJniException(env)) return;
            JniIntArrayGuard typesGuard(env, (jTypes && typeLen > 0) ? jTypes : nullptr);
            const jdouble* freqs = freqsGuard.get();
            const jdouble* gains = gainsGuard.get();
            const jdouble* qs = qsGuard.get();
            const jint* types = typesGuard.get();
            if (!freqs || !gains) return;

            std::vector<double> vFreqs(freqs, freqs + count);
            std::vector<double> vGains(gains, gains + count);
            const double defaultPeakQ = (count <= 12) ? 1.0 : 2.0;
            std::vector<double> vQs(count, defaultPeakQ);
            if (!qs && count >= 5) {
                vQs[0] = 0.7071;
                vQs[count - 1] = 0.7071;
            }
            if (qs) {
                const jsize limit = std::min(count, qLen);
                for (jsize i = 0; i < limit; ++i) vQs[i] = qs[i];
            }
            std::vector<int> vTypes(count, static_cast<int>(FilterType::Peaking));
            if (!types && count >= 5) {
                vTypes[0] = static_cast<int>(FilterType::LowShelf);
                vTypes[count - 1] = static_cast<int>(FilterType::HighShelf);
            }
            if (types) {
                const jsize limit = std::min(count, typeLen);
                for (jsize i = 0; i < limit; ++i) vTypes[i] = types[i];
            }

            AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                const int prevBandCount = snap.eq.bandCount;
                snap.eq.bandCount = static_cast<int>(count);
                for (int i = 0; i < count; ++i) {
                    snap.eq.bands[i].frequency = vFreqs[i];
                    snap.eq.bands[i].gainDb = vGains[i];
                    snap.eq.bands[i].q = vQs[i];
                    snap.eq.bands[i].type = toFilterType(vTypes[i]);
                    snap.eq.bands[i].enabled = true;
                    // Preserve existing solo/mute states across bulk gain pushes so
                    // moving multiple sliders or applying debounced edits does not drop solo/mute.
                    const bool prevSolo = (i < prevBandCount) ? snap.eq.bands[i].solo : false;
                    const bool prevMute = (i < prevBandCount) ? snap.eq.bands[i].mute : false;
                    snap.eq.bands[i].solo = prevSolo;
                    snap.eq.bands[i].mute = prevMute;
                }
            });
        } catch (...) {
            ClearPendingJniException(env);
            LOGE("nativeSetEqBandsBulk failed (allocation/JNI)");
        }
    } catch (...) {
        ClearPendingJniException(env);
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetBandSolo(
        JNIEnv* /* env */, jobject /* thiz */, jint index, jboolean solo) {
    try {
        if (index < 0 || index >= EqParamSet::MAX_BANDS) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.eq.bands[index].solo = solo;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetBandMute(
        JNIEnv* /* env */, jobject /* thiz */, jint index, jboolean mute) {
    try {
        if (index < 0 || index >= EqParamSet::MAX_BANDS) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.eq.bands[index].mute = mute;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetEqPreamp(
        JNIEnv* /* env */, jobject /* thiz */, jdouble preampDb) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.eq.preampDb = preampDb;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetCrossfeedEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.crossfeed.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetCrossfeedParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble delayUs, jdouble feedDb) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.crossfeed.delayUs = delayUs;
            snap.crossfeed.feedDb = feedDb;
            snap.crossfeed.mode = CrossfeedMode::Custom;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetCrossfeedFcut(
        JNIEnv* /* env */, jobject /* thiz */, jdouble fcut) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.crossfeed.fcut = fcut;
            snap.crossfeed.mode = CrossfeedMode::Custom;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLimiterEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.limiter.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLimiterParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble lookaheadMs, jdouble thresholdDb, jdouble releaseMs) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.limiter.lookaheadMs = lookaheadMs;
            snap.limiter.thresholdDb = thresholdDb;
            snap.limiter.releaseMs = releaseMs;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLimiterTruePeak(
        JNIEnv* /* env */, jobject /* thiz */, jboolean truePeak) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.limiter.truePeakMode = truePeak;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        auto current = AudioDspEngine::instance().getParams();
        std::shared_ptr<const PreparedIr> ir = nullptr;
        const double effectiveSr = getEffectiveSampleRate();
        if (enabled && !current->reverb.preparedIr && current->reverb.preset != static_cast<int>(ReverbPreset::Custom)) {
            ir = PreparedIr::createSynthetic(
                effectiveSr, current->reverb.preset, static_cast<float>(current->reverb.damping));
        }
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.reverb.enabled = enabled;
            if (ir && !snap.reverb.preparedIr) {
                snap.reverb.preparedIr = ir;
            }
        });
    } catch (...) {
    }
}

// FIX C-3: Retain last loaded custom IR so it can be restored when
// the user switches back to the Custom preset from a synthetic one.
//
// Control-thread only: guarded by gLastCustomIrMutex so concurrent JNI calls
// (e.g. from AudioEffectsPlugin's reverbExecutor and platform thread) never
// race on this shared_ptr. Never touched on the audio render thread, which
// only reads immutable PreparedIr instances published through the snapshot.
static std::mutex gLastCustomIrMutex;
static std::shared_ptr<const PreparedIr> gLastCustomIr;

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbPreset(
        JNIEnv* /* env */, jobject /* thiz */, jint preset) {
    try {
        if (preset < 0 || preset > static_cast<jint>(ReverbPreset::Custom)) return;
        // IR synthesis allocates several MB; a bad_alloc must return to Java as a
        // failed call, never unwind through the JNI boundary.
        try {
            auto current = AudioDspEngine::instance().getParams();
            std::shared_ptr<const PreparedIr> ir = nullptr;
            const double effectiveSr = getEffectiveSampleRate();
            if (preset != static_cast<int>(ReverbPreset::Custom)) {
                // Switching to a synthetic preset — create it from current damping
                ir = PreparedIr::createSynthetic(
                    effectiveSr, preset, static_cast<float>(current->reverb.damping));
            } else {
                // FIX C-3: Switching back to Custom — restore the last loaded custom IR
                std::lock_guard<std::mutex> lock(gLastCustomIrMutex);
                ir = gLastCustomIr;
                // If no custom IR was ever loaded, ir stays nullptr;
                // the engine will be silent on Custom until the user loads an IR file.
            }
            AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                snap.reverb.preset = preset;
                snap.reverb.preparedIr = ir;
            });
        } catch (...) {
            LOGE("nativeSetReverbPreset failed (allocation/JNI)");
        }
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbWetDry(
        JNIEnv* /* env */, jobject /* thiz */, jfloat wetRatio) {
    try {
        const double wet = static_cast<double>(wetRatio);
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.reverb.wetDry = wet;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbPredelay(
        JNIEnv* /* env */, jobject /* thiz */, jdouble predelayMs) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.reverb.predelayMs = predelayMs;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbDamping(
        JNIEnv* /* env */, jobject /* thiz */, jdouble damping) {
    try {
        auto current = AudioDspEngine::instance().getParams();
        std::shared_ptr<const PreparedIr> ir = nullptr;
        const double effectiveSr = getEffectiveSampleRate();
        if (current->reverb.preset != static_cast<int>(ReverbPreset::Custom)) {
            ir = PreparedIr::createSynthetic(
                effectiveSr, current->reverb.preset, static_cast<float>(damping));
        }
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.reverb.damping = damping;
            if (ir) {
                snap.reverb.preparedIr = ir;
            }
        });
    } catch (...) {
        LOGE("nativeSetReverbDamping failed (allocation/JNI)");
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbCrossChannel(
        JNIEnv* /* env */, jobject /* thiz */, jdouble crossChannel) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.reverb.crossChannel = std::clamp(crossChannel, 0.0, 1.0);
        });
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadImpulseResponse(
        JNIEnv* env, jobject /* thiz */, jfloatArray irSamples, jint channels) {
    try {
        if (!env || !irSamples) return JNI_FALSE;
        jsize len = env->GetArrayLength(irSamples);
        if (ClearPendingJniException(env) || !pulsr::ValidateIrShape(len, channels)) return JNI_FALSE;
        JniFloatArrayGuard dataGuard(env, irSamples);
        const jfloat* data = dataGuard.get();
        if (!data) return JNI_FALSE;

        // FIX M-3: Copy the samples out BEFORE any mutation on a private vector.
        // JniFloatArrayGuard always releases with JNI_ABORT so the JVM array is
        // never mutated even on exception or truncation.
        std::vector<float> ir;
        try {
            ir.assign(data, data + len);
        } catch (...) {
            return JNI_FALSE;
        }

        int frames = (channels > 0) ? (len / channels) : len;

        try {
            const double effectiveSr = getEffectiveSampleRate();
            // Cap pathological IRs (a 24-bit/192 kHz impulse file can be minutes
            // long). 10 s at the effective rate is far beyond any room tail.
            const int maxFrames = std::max(
                1, static_cast<int>(std::floor(effectiveSr * pulsr::kMaxIrSeconds)));
            if (frames > maxFrames) {
                const int fadeFrames =
                    std::max(1, static_cast<int>(effectiveSr * 0.01));  // 10 ms
                frames = pulsr::TruncateIrWithFade(ir, channels, maxFrames, fadeFrames);
            }

            // Normalize the loaded IR to unit peak. Use ir.size() (NOT stale `len`),
            // since TruncateIrWithFade shrinks `ir` when trimming oversized files.
            const size_t irLen = ir.size();
            float irPeak = 0.0f;
            for (size_t i = 0; i < irLen; ++i) {
                const float a = std::abs(ir[i]);
                if (a > irPeak) irPeak = a;
            }
            if (irPeak > 1e-6f && std::isfinite(irPeak)) {
                const float invPeak = 1.0f / irPeak;
                for (size_t i = 0; i < irLen; ++i) {
                    ir[i] *= invPeak;
                }
            }

            const double targetCoreRate = std::min(effectiveSr, 48000.0);
            auto customIr = PreparedIr::createCustom(effectiveSr, ir.data(), frames, channels, targetCoreRate);

            if (customIr) {
                std::shared_ptr<const PreparedIr> prevIr;
                {
                    std::lock_guard<std::mutex> lock(gLastCustomIrMutex);
                    prevIr = std::move(gLastCustomIr);
                    gLastCustomIr = customIr; // FIX C-3: persist for Custom preset restore
                }
                AudioDspEngine::instance().updateParams([customIr](DspParamSnapshot& snap) {
                    snap.reverb.preset = static_cast<int>(ReverbPreset::Custom);
                    snap.reverb.preparedIr = customIr;
                });
                return JNI_TRUE;
            }
        } catch (...) {
            // Never unwind C++ exceptions (bad_alloc on a huge IR) into Java.
            LOGE("nativeLoadImpulseResponse failed (allocation)");
        }
        return JNI_FALSE;
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetStereoBalance(
        JNIEnv* /* env */, jobject /* thiz */, jdouble balance) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.panner.balance = balance;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetMonoMix(
        JNIEnv* /* env */, jobject /* thiz */, jboolean mono) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.panner.monoMix = mono;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSincResamplerEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.resampler.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT jfloatArray JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeDecodeDsd(
        JNIEnv* env, jobject /* thiz */,
        jbyteArray dsdL, jbyteArray dsdR, jint byteCount, jint dsdRate,
        jint targetPcmSampleRate, jint bitOrder, jboolean resetState, jlong streamId) {
    try {
        if (!env || !dsdL || !dsdR || byteCount <= 0) return nullptr;
        constexpr int kMaxDsdByteCount = 16 * 1024 * 1024; // 16 MB max per chunk
        if (byteCount > kMaxDsdByteCount) return nullptr;
        const jsize lenL = env->GetArrayLength(dsdL);
        if (ClearPendingJniException(env) || lenL < byteCount) return nullptr;
        const jsize lenR = env->GetArrayLength(dsdR);
        if (ClearPendingJniException(env) || lenR < byteCount) return nullptr;
        if (dsdRate != static_cast<jint>(DsdDecoder::DsdRate::DSD64) &&
            dsdRate != static_cast<jint>(DsdDecoder::DsdRate::DSD128) &&
            dsdRate != static_cast<jint>(DsdDecoder::DsdRate::DSD256) &&
            dsdRate != static_cast<jint>(DsdDecoder::DsdRate::DSD512)) {
            return nullptr;
        }
        if (bitOrder < 0 || bitOrder > 1) return nullptr;

        try {
            JniByteArrayGuard lGuard(env, dsdL, JNI_ABORT);
            JniByteArrayGuard rGuard(env, dsdR, JNI_ABORT);
            const jbyte* lData = lGuard.get();
            const jbyte* rData = rGuard.get();
            if (!lData || !rData) {
                return nullptr;
            }

            // bitOrder contract: 0 = LSB first (DSF), 1 = MSB first (DFF)
            auto dsdBitOrder = (bitOrder == 0) ? DsdDecoder::DsdBitOrder::LSB_FIRST : DsdDecoder::DsdBitOrder::MSB_FIRST;
            auto entry = acquireDsdDecoder(streamId);
            std::lock_guard<std::mutex> entryLock(entry->mutex);

            const uint64_t resetGen = gDsdResetGeneration.load(std::memory_order_acquire);
            if (entry->dsdRate != dsdRate ||
                entry->targetRate != targetPcmSampleRate ||
                entry->bitOrder != bitOrder) {
                entry->decoder.configure(
                    static_cast<DsdDecoder::DsdRate>(dsdRate), targetPcmSampleRate, dsdBitOrder);
                entry->dsdRate = dsdRate;
                entry->targetRate = targetPcmSampleRate;
                entry->bitOrder = bitOrder;
                entry->lastResetGen = resetGen;
            } else if (resetState || entry->lastResetGen != resetGen) {
                entry->decoder.reset();
                entry->lastResetGen = resetGen;
            }

            int maxOutFrames = entry->decoder.getExpectedPcmFrames(byteCount);
            constexpr int kMaxPcmFrames = 4 * 1024 * 1024;
            if (maxOutFrames <= 0 || maxOutFrames > kMaxPcmFrames) {
                return nullptr;
            }

            std::vector<float> pcmOut(static_cast<size_t>(maxOutFrames) * 2);

            int actualFrames = entry->decoder.decodeDsdBytes(
                    reinterpret_cast<const uint8_t*>(lData),
                    reinterpret_cast<const uint8_t*>(rData),
                    byteCount,
                    pcmOut.data(),
                    maxOutFrames);

            lGuard.release();
            rGuard.release();

            if (actualFrames <= 0 || actualFrames > maxOutFrames) return nullptr;

            const jsize outLen = static_cast<jsize>(actualFrames * 2);
            jfloatArray result = env->NewFloatArray(outLen);
            if (ClearPendingJniException(env) || !result) {
                return nullptr;
            }
            env->SetFloatArrayRegion(result, 0, outLen, pcmOut.data());
            if (ClearPendingJniException(env)) {
                return nullptr;
            }
            return result;
        } catch (...) {
            ClearPendingJniException(env);
            return nullptr;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return nullptr;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeResetDsdDecoder(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        // Bump the generation so all cached stream decoders reset on their next chunk.
        gDsdResetGeneration.fetch_add(1, std::memory_order_release);
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetActiveStages(
        JNIEnv* /* env */, jobject /* thiz */, jint bitmask) {
    try {
        AudioDspEngine::instance().setActiveStages(static_cast<uint32_t>(bitmask));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetChannelManagerEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled, jint channelCount) {
    try {
        const bool on = (enabled == JNI_TRUE);
        const int count = static_cast<int>(channelCount);
        AudioDspEngine::instance().updateParams([on, count](DspParamSnapshot& snap) {
            snap.channelManager.enabled = on;
            snap.channelManager.channelCount = count;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetChannelManagerChannel(
        JNIEnv* /* env */, jobject /* thiz */, jint channel, jdouble trimDb, jdouble delayMs) {
    try {
        const int ch = static_cast<int>(channel);
        if (ch < 0 || ch >= ChannelManager::MAX_CHANNELS) return;
        const float trim = static_cast<float>(trimDb);
        const float delay = static_cast<float>(delayMs);
        AudioDspEngine::instance().updateParams([ch, trim, delay](DspParamSnapshot& snap) {
            snap.channelManager.trimDb[ch] = trim;
            snap.channelManager.delayMs[ch] = delay;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetCacheBudgetBytes(
        JNIEnv* /* env */, jobject /* thiz */, jlong budgetBytes) {
    try {
        PreparedIr::setCacheBudgetBytes(static_cast<size_t>(budgetBytes));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeReset(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        AudioDspEngine::instance().reset();
    } catch (...) {
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetAutoDegradedStages(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(DspEngineRegistry::instance().getAutoDegradedStages());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeTriggerStageAutoDegrade(
        JNIEnv* /* env */, jobject /* thiz */, jint stageBitmask) {
    try {
        DspEngineRegistry::instance().triggerStageAutoDegrade(static_cast<uint32_t>(stageBitmask));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeRecoverStageAutoDegrade(
        JNIEnv* /* env */, jobject /* thiz */, jint stageBitmask) {
    try {
        DspEngineRegistry::instance().recoverStageAutoDegrade(static_cast<uint32_t>(stageBitmask));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetBypassCompare(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled, jdouble gainCompensationDb) {
    try {
        DspEngineRegistry::instance().setBypassCompare(enabled == JNI_TRUE, static_cast<double>(gainCompensationDb));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLowPowerEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        DspEngineRegistry::instance().setLowPowerEnabled(enabled == JNI_TRUE);
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeIsLowPowerBypassed(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().isLowPowerBypassed() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}


JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetLimiterGrDb(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jdouble>(DspEngineRegistry::instance().getLimiterGrDb());
    } catch (...) {
        return 0.0;
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetDynEqGrDb(
        JNIEnv* /* env */, jobject /* thiz */, jint band) {
    try {
        return static_cast<jdouble>(DspEngineRegistry::instance().getDynEqGrDb(static_cast<int>(band)));
    } catch (...) {
        return 0.0;
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetMultibandGrDb(
        JNIEnv* /* env */, jobject /* thiz */, jint band) {
    try {
        return static_cast<jdouble>(DspEngineRegistry::instance().getMultibandGrDb(static_cast<int>(band)));
    } catch (...) {
        return 0.0;
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetRollingRtf(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().getRollingRtf();
    } catch (...) {
        return 0.0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetPerformanceProfile(
        JNIEnv* /* env */, jobject /* thiz */, jint profile) {
    try {
        const auto prof = (profile == 0) ? DspPerformanceProfile::Audiophile
                        : (profile == 2) ? DspPerformanceProfile::PowerSaver
                        : DspPerformanceProfile::Performance;
        DspEngineRegistry::instance().setPerformanceProfile(prof);
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetThermalLevel(
        JNIEnv* /* env */, jobject /* thiz */, jint level) {
    try {
        DspEngineRegistry::instance().setThermalLevel(static_cast<int>(level));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReverbThreadingMode(
        JNIEnv* /* env */, jobject /* thiz */, jint mode) {
    try {
        const auto m = (mode == 0) ? ReverbThreadingMode::SingleThread
                     : (mode == 1) ? ReverbThreadingMode::MultiThread
                     : ReverbThreadingMode::Auto;
        DspEngineRegistry::instance().setReverbThreadingMode(m);
    } catch (...) {
    }
}

JNIEXPORT jdoubleArray JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetTelemetry(
        JNIEnv* env, jobject /* thiz */) {
    try {
        if (!env) return nullptr;
        try {
            DspEngineRegistry::instance().drainRetireQueues();
            double telemetry[19] = {};
            DspEngineRegistry::instance().getTelemetry(telemetry, 19);
            jdoubleArray result = env->NewDoubleArray(19);
            if (ClearPendingJniException(env) || !result) {
                return nullptr;
            }
            env->SetDoubleArrayRegion(result, 0, 19, telemetry);
            if (ClearPendingJniException(env)) {
                return nullptr;
            }
            return result;
        } catch (...) {
            ClearPendingJniException(env);
            return nullptr;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return nullptr;
    }
}

// ---- Feature 4: Headphone Safety & Sound Dose Tracking (EN 62368-1 / WHO-ITU H.870) ----

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeIsLimiterActive(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().isLimiterActive() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetWeeklyDose(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().getWeeklyDose();
    } catch (...) {
        return 0.0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeResetWeeklyDose(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        DspEngineRegistry::instance().resetWeeklyDose();
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetWeeklyDose(
        JNIEnv* /* env */, jobject /* thiz */, jdouble dose) {
    try {
        DspEngineRegistry::instance().setWeeklyDose(static_cast<double>(dose));
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeIsSafetyAttenuationActive(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().isSafetyAttenuationActive() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetHeadphoneSafetyParams(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled, jdouble threshold, jdouble ceilingDb) {
    try {
        const double safeThreshold = (std::isfinite(threshold) && threshold > 0.0)
            // Item 4: one contract for the dose threshold (DspParamRanges.h). This
            // bridge used to cap at 10 while Kotlin allowed 100 and the sanitizer
            // 0.1..100, silently halving a value the UI could legitimately produce.
            ? std::clamp(static_cast<double>(threshold),
                         dsp::ranges::kSafetyDoseThreshold.min,
                         dsp::ranges::kSafetyDoseThreshold.max)
            : dsp::ranges::kSafetyDoseThreshold.fallback;
        const double safeCeilingDb = std::isfinite(ceilingDb)
            ? std::clamp(static_cast<double>(ceilingDb),
                         dsp::ranges::kSafetyCeilingDb.min,
                         dsp::ranges::kSafetyCeilingDb.max)
            : dsp::ranges::kSafetyCeilingDb.fallback;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.headphoneSafety.enabled = enabled;
            snap.headphoneSafety.doseThreshold = safeThreshold;
            snap.headphoneSafety.safetyCeilingDb = safeCeilingDb;
            if (enabled) {
                snap.activeStages |= STAGE_HEADPHONE_SAFETY;
            } else {
                snap.activeStages &= ~STAGE_HEADPHONE_SAFETY;
            }
        });
    } catch (...) {
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetAppliedSampleRate(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().getAppliedSampleRate();
    } catch (...) {
        return 0.0;
    }
}

// ---- Phase 1 DSP expansion: Harmonic Saturation / Exciter ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSaturationEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.saturation.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSaturationParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble drive, jdouble mix, jdouble tilt, jint mode, jboolean multiband) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.saturation.drive = drive;
            snap.saturation.mix = mix;
            snap.saturation.tilt = tilt;
            snap.saturation.mode = mode;
            snap.saturation.multiband = multiband;
        });
    } catch (...) {
    }
}

// ---- DAC voicing (opt-in oversampled reconstruction character + 2nd-harmonic warmth) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDacVoicingEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dacVoicing.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDacVoicingParams(
        JNIEnv* /* env */, jobject /* thiz */, jint character, jdouble voicingAmount) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dacVoicing.character = character;
            snap.dacVoicing.voicingAmount = voicingAmount;
        });
    } catch (...) {
    }
}

// ---- Phase 1 DSP expansion: Stereo Width (3-Band Multiband Stereo Imager) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetStereoWidthEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.stereoWidth.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetStereoWidthParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble width, jboolean multiband,
        jdouble lowWidth, jdouble midWidth, jdouble highWidth, jdouble lowCrossoverHz, jdouble highCrossoverHz) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.stereoWidth.width = width;
            snap.stereoWidth.multiband = multiband;
            snap.stereoWidth.lowWidth = lowWidth;
            snap.stereoWidth.midWidth = midWidth;
            snap.stereoWidth.highWidth = highWidth;
            snap.stereoWidth.lowCrossoverHz = lowCrossoverHz;
            snap.stereoWidth.highCrossoverHz = highCrossoverHz;
        });
    } catch (...) {
    }
}

// ---- Phase 1 DSP expansion: Loudness Contour (Fletcher-Munson) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLoudnessContourEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.loudness.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLoudnessContourParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble intensity, jdouble volumeLinear) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.loudness.intensity = intensity;
            snap.loudness.volumeLinear = volumeLinear;
        });
    } catch (...) {
    }
}

// ---- Phase 1 DSP expansion: Subwoofer Crossover & Bass Management (Bass Mono + Anti-Pop) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSubCrossoverEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.subCrossover.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSubCrossoverParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble cornerHz, jdouble slopeDbPerOct, jdouble subGain,
        jboolean bassMono, jboolean antiPop) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.subCrossover.cornerHz = cornerHz;
            snap.subCrossover.slopeDbPerOct = slopeDbPerOct;
            snap.subCrossover.subGain = subGain;
            snap.subCrossover.bassMono = bassMono;
            snap.subCrossover.antiPop = antiPop;
        });
    } catch (...) {
    }
}

// ---- Multichannel LFE Bass Management Crossover (3..8 channels) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLfeCrossoverEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        const bool on = (enabled == JNI_TRUE);
        AudioDspEngine::instance().updateParams([on](DspParamSnapshot& snap) {
            snap.lfeCrossover.enabled = on;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLfeCrossoverParams(
        JNIEnv* /* env */, jobject /* thiz */, jdouble crossoverHz, jdouble lfeLowPassHz,
        jdouble slopeDbPerOct, jdouble lfeGainDb, jint lfeChannelIndex, jboolean redirectBass) {
    try {
        const bool redirect = (redirectBass == JNI_TRUE);
        const int lfeCh = static_cast<int>(lfeChannelIndex);
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.lfeCrossover.crossoverHz = crossoverHz;
            snap.lfeCrossover.lfeLowPassHz = lfeLowPassHz;
            snap.lfeCrossover.slopeDbPerOct = slopeDbPerOct;
            snap.lfeCrossover.lfeGainDb = lfeGainDb;
            snap.lfeCrossover.lfeChannelIndex = lfeCh;
            snap.lfeCrossover.redirectBass = redirect;
        });
    } catch (...) {
    }
}

// ---- Phase 1 DSP expansion: Dynamic EQ (Cut & Boost modes, Peaking/Shelves) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDynamicEqEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dynamicEq.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDynamicEqBandCount(
        JNIEnv* /* env */, jobject /* thiz */, jint count) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dynamicEq.bandCount = std::clamp(static_cast<int>(count), 0, DynamicEqParamSet::MAX_BANDS);
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDynamicEqBand(
        JNIEnv* /* env */, jobject /* thiz */,
        jint index, jdouble freq, jdouble q, jdouble thresholdDb, jdouble ratio,
        jdouble attackMs, jdouble releaseMs, jdouble maxCutDb, jdouble maxBoostDb,
        jint mode, jint filterType, jboolean enabled) {
    try {
        if (index < 0 || index >= DynamicEqParamSet::MAX_BANDS) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            if (index >= snap.dynamicEq.bandCount) snap.dynamicEq.bandCount = index + 1;
            auto& band = snap.dynamicEq.bands[index];
            band.frequency = freq;
            band.q = q;
            band.thresholdDb = thresholdDb;
            band.ratio = ratio;
            band.attackMs = attackMs;
            band.releaseMs = releaseMs;
            band.maxCutDb = maxCutDb;
            band.maxBoostDb = maxBoostDb;
            band.mode = mode;
            band.filterType = filterType;
            band.enabled = enabled;
        });
    } catch (...) {
    }
}

// ---- Native Multiband Compressor ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetMultibandCompressorEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.multibandCompressor.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetMultibandCompressorBand(
        JNIEnv* /* env */, jobject /* thiz */,
        jint bandIndex, jdouble thresholdDb, jdouble ratio, jdouble attackMs,
        jdouble releaseMs, jdouble kneeDb, jdouble makeupGainDb, jboolean enabled) {
    try {
        if (bandIndex < 0 || bandIndex >= MultibandCompressorParamSet::NUM_BANDS) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            auto& b = snap.multibandCompressor.bands[bandIndex];
            b.thresholdDb = thresholdDb;
            b.ratio = ratio;
            b.attackMs = attackMs;
            b.releaseMs = releaseMs;
            b.kneeDb = kneeDb;
            b.makeupGainDb = makeupGainDb;
            b.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetMultibandCompressorCrossovers(
        JNIEnv* /* env */, jobject /* thiz */,
        jdouble f0, jdouble f1, jdouble f2) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.multibandCompressor.crossoverFreqs[0] = f0;
            snap.multibandCompressor.crossoverFreqs[1] = f1;
            snap.multibandCompressor.crossoverFreqs[2] = f2;
        });
    } catch (...) {
    }
}

// ---- ViPER-modeled Dynamic System / Dynamic Bass ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDynamicBassParams(
        JNIEnv* /* env */, jobject /* thiz */,
        jboolean enabled, jdouble strength,
        jint xLow, jint xHigh, jint yLow, jint yHigh,
        jdouble sideGainLow, jdouble sideGainHigh,
        jint devicePreset) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dynamicBass.enabled = enabled;
            snap.dynamicBass.strength = strength;
            snap.dynamicBass.xLow = xLow;
            snap.dynamicBass.xHigh = xHigh;
            snap.dynamicBass.yLow = yLow;
            snap.dynamicBass.yHigh = yHigh;
            snap.dynamicBass.sideGainLow = sideGainLow;
            snap.dynamicBass.sideGainHigh = sideGainHigh;
            snap.dynamicBass.devicePreset = devicePreset;
        });
    } catch (...) {
    }
}


// ---- ReplayGain 2.0 / EBU R128 pre-gain (bit-transparent, in-DSP) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReplayGainEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.replayGain.enabled = enabled;
            if (!enabled) snap.replayGain.mode = ReplayGainMode::Off;
            else if (snap.replayGain.mode == ReplayGainMode::Off) snap.replayGain.mode = ReplayGainMode::Track;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetReplayGainParams(
        JNIEnv* /* env */, jobject /* thiz */,
        jint mode, jdouble trackGainDb, jdouble albumGainDb,
        jdouble trackPeak, jdouble albumPeak,
        jdouble preAmpDb, jboolean preventClipping, jboolean enabled) {
    try {
        if (mode < 0 || mode > 2) return;
        auto m = static_cast<ReplayGainMode>(mode);
        // Sanitize at the boundary: a corrupt tag (NaN / +/-inf) reaching the
        // engine poisons its smoothed pre-gain for the whole session, so every
        // following track plays as noise. Peak already had a `> 0.0` guard, which
        // happens to reject NaN; gain and preamp had none.
        const auto finiteOr = [](double v, double fallback) {
            return std::isfinite(v) ? v : fallback;
        };
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.replayGain.mode = enabled ? m : ReplayGainMode::Off;
            snap.replayGain.hasTrackGain = std::isfinite(trackGainDb);
            snap.replayGain.hasAlbumGain = std::isfinite(albumGainDb);
            snap.replayGain.trackGainDb = finiteOr(trackGainDb, 0.0);
            snap.replayGain.albumGainDb = finiteOr(albumGainDb, 0.0);
            snap.replayGain.trackPeak =
                (std::isfinite(trackPeak) && trackPeak > 0.0) ? trackPeak : 1.0;
            snap.replayGain.albumPeak =
                (std::isfinite(albumPeak) && albumPeak > 0.0) ? albumPeak : 1.0;
            snap.replayGain.preAmpDb = finiteOr(preAmpDb, 0.0);
            snap.replayGain.preventClipping = preventClipping;
            snap.replayGain.enabled = enabled;
        });
    } catch (...) {
    }
}

// ---- Direct Volume Control (DVC) float output gain ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDirectVolumeParams(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled, jdouble gainLinear) {
    try {
        double g = gainLinear;
        // Reject NaN/inf and clamp to a sane linear range. Negative gain is muted.
        if (!(g >= 0.0)) g = 0.0;
        if (g > 8.0) g = 8.0;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.directVolume.enabled = enabled;
            snap.directVolume.gainLinear = g;
        });
    } catch (...) {
    }
}

// ---- Dither (TPDF at 16/24/32-bit target) + Bluetooth route flag ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDitherParams(
        JNIEnv* /* env */, jobject /* thiz */,
        jboolean enabled, jint targetBitDepth, jboolean isBluetooth) {
    try {
        int depth = static_cast<int>(targetBitDepth);
        if (depth != 16 && depth != 24 && depth != 32) return;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dither.enabled = enabled;
            snap.dither.targetBitDepth = depth;
            snap.dither.isBluetooth = isBluetooth;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDitherBluetooth(
        JNIEnv* /* env */, jobject /* thiz */, jboolean isBluetooth) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dither.isBluetooth = isBluetooth;
        });
    } catch (...) {
    }
}

// Bluetooth Hi-Res opt-in: permit the dither stage to run on a BT route. Kept
// separate from nativeSetDitherBluetooth (which only reports the route) so the
// historical "skip dither on BT" default is preserved unless the user opts in.
JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDitherBluetoothAllowed(
        JNIEnv* /* env */, jobject /* thiz */, jboolean allowed) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.dither.bluetoothEnabled = allowed;
        });
    } catch (...) {
    }
}

// ---- Bit-Perfect / DoP bypass (source of truth alongside activeStages=0) ----

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetBitPerfectParams(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled, jboolean isDop) {
    try {
        // Normalise at the native boundary instead of trusting every caller: the
        // engine gates the bypass on `enabled` alone, so a stale isDop must never
        // outlive it. Disabling bit-perfect also drops any Direct USB attenuation,
        // because no bit-perfect request means no USB software gain.
        const bool bpEnabled = enabled == JNI_TRUE;
        const bool dopActive = bpEnabled && isDop == JNI_TRUE;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.bitPerfect.enabled = bpEnabled;
            snap.bitPerfect.isDop = dopActive;
            if (!bpEnabled) snap.bitPerfect.directUsbGain = 1.0;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetDirectUsbVolume(
        JNIEnv* /* env */, jobject /* thiz */, jdouble gainLinear) {
    try {
        double g = gainLinear;
        if (!(g >= 0.0)) g = 0.0;
        if (!std::isfinite(g) || g > 1.0) g = 1.0;
        if (std::abs(g - 1.0) < 1e-6) g = 1.0;
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.bitPerfect.directUsbGain = g;
        });
    } catch (...) {
    }
}

// Observed (not requested) state for the effects-plugin debug surface.
// AudioEffectsPlugin talks to the singleton control engine, which never renders
// a block, so these aggregate over the engines that do (see
// DspEngineRegistry::wasLastBlockBitPerfect / wasSafetySuppressed). The
// nativeWasLastBlockBitPerfect binding itself lives lower in this file.
JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeWasSafetySuppressed(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().wasSafetySuppressed() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

// ---- ExoPlayer Media3 NativeDspAudioProcessor In-Stream Direct Buffer Bridge ----

JNIEXPORT jlong JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeCreateEngine(
        JNIEnv* /* env */, jclass /* clazz */) {
    try {
        AudioDspEngine* engine = nullptr;
        try {
            engine = new AudioDspEngine();
            if (!DspEngineRegistry::instance().registerEngine(engine)) {
                // Slot table full: refuse rather than hand out an unregistered
                // pointer that destroy() could never validate.
                delete engine;
                return 0;
            }
            return reinterpret_cast<jlong>(engine);
        } catch (...) {
            // Do not leak the engine if registration throws.
            delete engine;
            return 0;
        }
    } catch (...) {
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetCrossfeedMode(
        JNIEnv* /* env */, jobject /* thiz */, jint mode) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.crossfeed.mode = static_cast<CrossfeedMode>(mode);
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetSaturationMultiband(
        JNIEnv* /* env */, jobject /* thiz */, jboolean multiband) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.saturation.multiband = multiband;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetViperDdcEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.viperDdc.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadViperDdc(
        JNIEnv* env, jobject /* thiz */, jstring jDdcContent, jstring jProfileName) {
    try {
        if (!env || !jDdcContent) return JNI_FALSE;
        std::string content;
        std::string name;
        {
            JniUtfChars ddcStr(env, jDdcContent);
            JniUtfChars nameStr(env, jProfileName);
            if (ddcStr.get()) content.assign(ddcStr.get());
            if (nameStr.get()) name.assign(nameStr.get());
        }

        // Parse off-thread and publish the prepared coefficient sets via the
        // snapshot so the audio-thread applyParams never parses/allocates.
        try {
            if (content.empty()) {
                AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                    snap.viperDdc.ddcContent.clear();
                    snap.viperDdc.profileName.clear();
                    snap.viperDdc.sections441.reset();
                    snap.viperDdc.sections480.reset();
                });
                return JNI_TRUE;
            }
            std::vector<ViperDdcSection> s441;
            std::vector<ViperDdcSection> s480;
            const bool ok = ViperDdc::parseVdcContent(content, s441, s480);
            if (ok) {
                auto p441 = std::make_shared<const std::vector<ViperDdcSection>>(s441);
                auto p480 = std::make_shared<const std::vector<ViperDdcSection>>(s480);
                AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                    snap.viperDdc.ddcContent = content;
                    snap.viperDdc.profileName = name;
                    snap.viperDdc.sections441 = p441;
                    snap.viperDdc.sections480 = p480;
                });
            }
            return ok ? JNI_TRUE : JNI_FALSE;
        } catch (...) {
            return JNI_FALSE;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetArbitraryEqEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.arbitraryEq.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadArbitraryEq(
        JNIEnv* env, jobject /* thiz */, jstring jEqString, jboolean linearPhase) {
    try {
        if (!env || !jEqString) return JNI_FALSE;
        std::string content;
        {
            JniUtfChars eqStr(env, jEqString);
            if (eqStr.get()) content.assign(eqStr.get());
        }

        if (content.empty()) {
            AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                snap.arbitraryEq.graphicEqString.clear();
                snap.arbitraryEq.linearPhase = linearPhase;
                snap.arbitraryEq.parsedNodes = nullptr;
                snap.arbitraryEq.preparedFilter = nullptr;
            });
            return JNI_TRUE;
        }

        // Parse off-thread and publish the parsed node list via the snapshot so the
        // audio-thread applyParams never parses/allocates (see DspParams.h).
        try {
            std::vector<std::pair<double, double>> nodes;
            const bool ok = ArbitraryResponseEq::parseGraphicEq(content, nodes);
            if (ok) {
                auto parsed = std::make_shared<const std::vector<std::pair<double, double>>>(nodes);
                const double targetSr = getEffectiveSampleRate();
                auto fir = ArbitraryResponseEq::synthesizeFirKernel(nodes, linearPhase == JNI_TRUE, targetSr);
                auto tailSpec = ArbitraryResponseEq::buildTailSpectrum(fir);
                auto prep = std::make_shared<const PreparedArbitraryEqFilter>(PreparedArbitraryEqFilter{
                    parsed,
                    std::move(fir),
                    linearPhase == JNI_TRUE,
                    targetSr,
                    std::move(tailSpec)
                });
                AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                    snap.arbitraryEq.graphicEqString = content;
                    snap.arbitraryEq.linearPhase = linearPhase;
                    snap.arbitraryEq.parsedNodes = parsed;
                    snap.arbitraryEq.preparedFilter = prep;
                });
            }
            return ok ? JNI_TRUE : JNI_FALSE;
        } catch (...) {
            return JNI_FALSE;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLiveProgEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.liveProg.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT jstring JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadLiveProgCode(
        JNIEnv* env, jobject /* thiz */, jstring jCode) {
    try {
        if (!env) return nullptr;
        auto makeJniString = [env](const char* s) -> jstring {
            jstring out = env->NewStringUTF(s ? s : "");
            if (ClearPendingJniException(env)) return nullptr;
            return out;
        };
        if (!jCode) return makeJniString("Empty code");
        std::string script;
        {
            JniUtfChars codeStr(env, jCode);
            if (codeStr.get()) script.assign(codeStr.get());
        }

        if (script.empty()) {
            AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                snap.liveProg.code.clear();
                snap.liveProg.program = nullptr;
            });
            return makeJniString("OK");
        }

        // Compile on a throwaway instance so the live bytecode is only rebuilt on
        // the audio thread from the prepared program; then package it off-thread.
        try {
            LiveProg validator;
            const bool ok = validator.loadCode(script);
            if (ok) {
                auto program = validator.buildProgram();
                AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
                    snap.liveProg.code = script;
                    snap.liveProg.program = program;
                });
                return makeJniString("OK");
            } else {
                return makeJniString(validator.getLastError().c_str());
            }
        } catch (...) {
            return makeJniString("LiveProg compilation failed");
        }
    } catch (...) {
        ClearPendingJniException(env);
        return nullptr;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetHrtfBinauralEnabled(
        JNIEnv* /* env */, jobject /* thiz */, jboolean enabled) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.hrtf.enabled = enabled;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetHrtfAzimuth(
        JNIEnv* /* env */, jobject /* thiz */, jdouble azimuth) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.hrtf.azimuthDeg = azimuth;
        });
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetHrtfElevation(
        JNIEnv* /* env */, jobject /* thiz */, jdouble elevation) {
    try {
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            snap.hrtf.elevationDeg = elevation;
        });
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadHrtfSofa(
        JNIEnv* env, jobject /* thiz */, jstring jPath) {
    try {
        if (!env || !jPath) return JNI_FALSE;
        std::string path;
        {
            JniUtfChars pathStr(env, jPath);
            if (!pathStr.get()) return JNI_FALSE;
            path.assign(pathStr.get());
        }

        // §8.9: parse on this (platform) thread, then publish the immutable dataset
        // through the parameter snapshot so every render engine adopts it and builds
        // its own resampled quad on a control thread. Loading therefore never
        // mutates a quad the render thread is convolving.
        pulsr::HrtfBinaural& hrtf = AudioDspEngine::instance().hrtf();
        if (!hrtf.loadSofaFile(path)) return JNI_FALSE;
        auto dataset = hrtf.getDataset();
        AudioDspEngine::instance().updateParams([dataset](DspParamSnapshot& snap) {
            snap.hrtf.dataset = dataset;
            snap.hrtf.customIr.reset();
        });
        return JNI_TRUE;
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeClearHrtfSofa(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        // Clear returns to the synthesized default on the control engine, then
        // broadcasts "no dataset/custom IR" so render engines do the same.
        pulsr::HrtfBinaural& hrtf = AudioDspEngine::instance().hrtf();
        if (!hrtf.clearDataset()) return JNI_FALSE;
        AudioDspEngine::instance().updateParams([](DspParamSnapshot& snap) {
            snap.hrtf.dataset.reset();
            snap.hrtf.customIr.reset();
        });
        return JNI_TRUE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeLoadHrtfIr(
        JNIEnv* env, jobject /* thiz */,
        jfloatArray jLL, jfloatArray jLR, jfloatArray jRL, jfloatArray jRR,
        jint taps, jdouble sampleRate) {
    try {
        if (!env || !jLL || !jLR || !jRL || !jRR || taps <= 0 || taps > pulsr::HrtfBinaural::MAX_HRIR_TAPS) {
            return JNI_FALSE;
        }
        const jsize lenLL = env->GetArrayLength(jLL);
        if (ClearPendingJniException(env) || lenLL < taps) return JNI_FALSE;
        const jsize lenLR = env->GetArrayLength(jLR);
        if (ClearPendingJniException(env) || lenLR < taps) return JNI_FALSE;
        const jsize lenRL = env->GetArrayLength(jRL);
        if (ClearPendingJniException(env) || lenRL < taps) return JNI_FALSE;
        const jsize lenRR = env->GetArrayLength(jRR);
        if (ClearPendingJniException(env) || lenRR < taps) return JNI_FALSE;
        JniFloatArrayGuard gLL(env, jLL);
        JniFloatArrayGuard gLR(env, jLR);
        JniFloatArrayGuard gRL(env, jRL);
        JniFloatArrayGuard gRR(env, jRR);
        const jfloat* pLL = gLL.get();
        const jfloat* pLR = gLR.get();
        const jfloat* pRL = gRL.get();
        const jfloat* pRR = gRR.get();
        if (!pLL || !pLR || !pRL || !pRR) {
            return JNI_FALSE;
        }

        pulsr::HrtfBinaural& hrtf = AudioDspEngine::instance().hrtf();
        const bool ok = hrtf.loadCustomIr(pLL, pLR, pRL, pRR, taps, sampleRate);
        if (ok) {
            auto customIr = hrtf.getCustomIr();
            AudioDspEngine::instance().updateParams([customIr](DspParamSnapshot& snap) {
                snap.hrtf.customIr = customIr;
                snap.hrtf.dataset.reset();
            });
        }
        return ok ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeGetHrtfLatencyFrames(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(DspEngineRegistry::instance().getMaxHrtfLatencyFrames());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeSetLiveProgSlider(
        JNIEnv* /* env */, jobject /* thiz */, jint index, jdouble value) {
    try {
        // Publish only; LiveProg::applyParams writes the sliders on the audio
        // thread. Calling setSlider() here would mutate program memory mid-execution.
        AudioDspEngine::instance().updateParams([=](DspParamSnapshot& snap) {
            if (index == 1) snap.liveProg.slider1 = value;
            else if (index == 2) snap.liveProg.slider2 = value;
            else if (index == 3) snap.liveProg.slider3 = value;
            else if (index == 4) snap.liveProg.slider4 = value;
            else if (index == 5) snap.liveProg.slider5 = value;
            else if (index == 6) snap.liveProg.slider6 = value;
            else if (index == 7) snap.liveProg.slider7 = value;
            else if (index == 8) snap.liveProg.slider8 = value;
        });
    } catch (...) {
    }
}

namespace {
// Invalidates any staged Direct USB ENOSPC retry block on flush, seek, track
// resync, reset, teardown, or USB stream lifecycle change (BUG-P1-1).
std::atomic<uint64_t> g_usbRetryEpoch{0};
}  // namespace

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeDestroyEngine(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle) {
    try {
        if (engineHandle == 0) return;
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        auto& registry = DspEngineRegistry::instance();
        const int slot = registry.beginTeardown(static_cast<int64_t>(engineHandle));
        if (slot < 0) {
            // Unknown, stale or already-destroyed handle: never reinterpret it.
            return;
        }
        auto* engine = reinterpret_cast<AudioDspEngine*>(engineHandle);
        try {
            registry.waitForRenderers(slot);
            registry.unregisterEngine(engine);
            delete engine;
        } catch (...) {
            // finishTeardown() still clears the slot below, so a failed delete
            // cannot wedge the table.
        }
        registry.finishTeardown(slot);
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeResetEngine(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        if (engineHandle == 0) {
            try {
                AudioDspEngine::instance().reset();
            } catch (...) {}
            return;
        }
        EngineLease lease(static_cast<int64_t>(engineHandle));
        if (!lease.get()) return;
        try {
            lease.get()->reset();
        } catch (...) {}
    } catch (...) {
    }
}

// Channel count of the most recent render tap / track resync. The decoded
// track's layout only exists here at runtime (no DB column), so the USB plugin
// reads this to open the sink at the real producer channel count. 0 = unknown.
namespace {
std::atomic<int> g_producerChannels{0};
}  // namespace

JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeProcessDirectFloatBuffer(
        JNIEnv* env, jclass /* clazz */, jlong engineHandle, jobject byteBuffer,
        jint offsetBytes, jint frameCount, jint channels, jobject gainBuffer,
        jobject sourcePcm, jint sourceOffset, jint sourceBitDepth, jint sourceSampleRate) {
    try {
        if (!env || !byteBuffer || frameCount <= 0 || channels <= 0 || channels > 8) return 0;
        g_producerChannels.store(static_cast<int>(channels), std::memory_order_relaxed);
        // FIX M-2: Reject the engineHandle==0 render fallback. The process-wide
        // singleton is the control/broadcast engine, not a render target: it never
        // runs processInterleaved, so it never sets a render-thread hazard and its
        // retired snapshots are reclaimed eagerly. Rendering through it here would
        // violate that invariant, so a null handle is a caller error: no-op.
        // A negative or unaligned offset would let `requiredBytes` under-count and
        // address memory before the mapped region; reject it like the AAudio path.
        if (offsetBytes < 0 || (offsetBytes % static_cast<jint>(sizeof(float))) != 0) return 0;
        void* addr = env->GetDirectBufferAddress(byteBuffer);
        if (ClearPendingJniException(env) || !addr) return 0;
        // Validate buffer bounds to prevent overruns from untrusted offset/frameCount.
        jlong capacity = env->GetDirectBufferCapacity(byteBuffer);
        if (ClearPendingJniException(env)) return 0;
        jlong requiredBytes = static_cast<jlong>(offsetBytes) +
            static_cast<jlong>(frameCount) * channels * static_cast<jlong>(sizeof(float));
        if (capacity < 0 || requiredBytes > capacity ||
            static_cast<uint64_t>(requiredBytes) > SIZE_MAX) return 0;
        float* floatBuffer = reinterpret_cast<float*>(static_cast<char*>(addr) + offsetBytes);
        if (reinterpret_cast<uintptr_t>(floatBuffer) % alignof(float) != 0) return 0;
        auto& usb = pulsr::UsbAudioSink::instance();
        // A worker that has already stopped (device unplugged, drain fault) can
        // leave the exclusive flag latched until teardown. Gate the tee on the live
        // stream too: otherwise the tap keeps zeroing the float buffer (muting the
        // HAL path) and returns silence after Direct USB is disabled.
        const bool exclusive = usb.IsExclusive() && usb.IsActive();
        const size_t blockBytes = static_cast<size_t>(frameCount) * channels * sizeof(float);
        const auto reject = [&](int error) -> jint {
            if (exclusive) {
                usb.ReportWriteError(error);
                return INT32_MIN; // Java emits independent silence; retained PCM may alias.
            }
            return 0;
        };
        if (engineHandle == 0) return reject(EINVAL);
        const uint8_t* sourceBytes = nullptr;
        if (sourcePcm) {
            if ((sourceBitDepth != 16 && sourceBitDepth != 24 && sourceBitDepth != 32) ||
                sourceOffset < 0 || sourceSampleRate <= 0 ||
                sourceOffset % (channels * (sourceBitDepth / 8)) != 0) return reject(EINVAL);
            const auto* sourceAddr = static_cast<const uint8_t*>(env->GetDirectBufferAddress(sourcePcm));
            if (ClearPendingJniException(env) || !sourceAddr) return reject(EINVAL);
            const jlong sourceCapacity = env->GetDirectBufferCapacity(sourcePcm);
            if (ClearPendingJniException(env)) return reject(EINVAL);
            const jlong sourceLength = static_cast<jlong>(frameCount) * channels * (sourceBitDepth / 8);
            if (!sourceAddr || sourceCapacity < 0 || sourceOffset > sourceCapacity ||
                sourceLength > sourceCapacity - sourceOffset ||
                static_cast<uint64_t>(sourceOffset) + static_cast<uint64_t>(sourceLength) > SIZE_MAX) {
                return reject(EINVAL);
            }
            sourceBytes = sourceAddr + sourceOffset;
            // Processing/muting the float view must not overwrite retained raw PCM.
            const uintptr_t src = reinterpret_cast<uintptr_t>(sourceBytes);
            const uintptr_t dst = reinterpret_cast<uintptr_t>(floatBuffer);
            if ((src <= dst && dst - src < static_cast<uint64_t>(sourceLength)) ||
                (dst < src && src - dst < blockBytes)) {
                return reject(EINVAL);
            }
        } else if (sourceBitDepth != 0 || sourceOffset != 0) {
            return reject(EINVAL);
        }
        // Optional per-frame transport gain (one float per frame). Null means
        // transparent unity; an invalid non-null buffer declines the whole block so
        // the Java tap can fall back to applying the gain itself.
        const float* transportGains = nullptr;
        if (gainBuffer) {
            void* gainAddr = env->GetDirectBufferAddress(gainBuffer);
            if (ClearPendingJniException(env) || !gainAddr) return reject(EINVAL);
            jlong gainCapacity = env->GetDirectBufferCapacity(gainBuffer);
            if (ClearPendingJniException(env)) return reject(EINVAL);
            if (!gainAddr || reinterpret_cast<uintptr_t>(gainAddr) % alignof(float) != 0 ||
                gainCapacity < static_cast<jlong>(frameCount) * static_cast<jlong>(sizeof(float))) {
                return reject(EINVAL);
            }
            transportGains = reinterpret_cast<const float*>(gainAddr);
        }
        // Lock-free admission: one atomic increment in the engine's slot, then a
        // revalidation against teardown. No locks, no shared_ptr traffic.
        EngineLease lease(static_cast<int64_t>(engineHandle));
        constexpr jint kDirectUsbRetry = INT32_MIN + 1;
        auto* engine = lease.get();
        if (!engine) return reject(ENODEV);
        // Apply bounded backpressure before advancing DSP filter/gain/dose state so a
        // full USB ring retries the exact block instead of silently dropping frames.
        if (exclusive && usb.IsActive() && usb.WaitForWriteSpace(frameCount, 12) == 1) {
            return kDirectUsbRetry;
        }
        try {
            constexpr size_t kMaxRetrySamples = 262144;
            struct PendingUsbRetry {
                uint64_t retryEpoch = 0;
                int64_t handle = 0;
                int frames = 0;
                int channels = 0;
                int sampleRate = 0;
                int sourceBitDepth = 0;
                int sourceSampleRate = 0;
                size_t stagedFloatCount = 0;
                size_t stagedPcmBytes = 0;
                bool raw = false;
                bool dop = false;
                bool active = false;
                std::vector<float> stagedFloats;
                std::vector<uint8_t> stagedPcm;

                PendingUsbRetry()
                    : stagedFloats(kMaxRetrySamples, 0.0f),
                      stagedPcm(kMaxRetrySamples * 4, 0) {}
            };
            thread_local PendingUsbRetry sPendingRetry;

            const uint64_t currentRetryEpoch =
                g_usbRetryEpoch.load(std::memory_order_acquire);
            jint processed = frameCount;
            bool reusedPendingDsp = false;
            if (exclusive && sPendingRetry.active) {
                if (sPendingRetry.retryEpoch == currentRetryEpoch &&
                    sPendingRetry.handle == static_cast<int64_t>(engineHandle) &&
                    sPendingRetry.frames == frameCount &&
                    sPendingRetry.channels == channels &&
                    sPendingRetry.stagedFloatCount == static_cast<size_t>(frameCount) * static_cast<size_t>(channels)) {
                    reusedPendingDsp = true;
                } else {
                    sPendingRetry.active = false;
                }
            } else {
                sPendingRetry.active = false;
            }

            if (!reusedPendingDsp) {
                processed = static_cast<jint>(engine->processInterleaved(
                    floatBuffer, frameCount, channels, transportGains));
            }
            if (exclusive) {
                if (processed != frameCount) {
                    sPendingRetry.active = false;
                    return reject(EIO);
                }
                const bool raw = reusedPendingDsp ? sPendingRetry.raw : engine->wasLastBlockBitPerfect();
                const bool dop = reusedPendingDsp ? sPendingRetry.dop : engine->wasLastBlockDop();
                const int targetRate = reusedPendingDsp
                    ? sPendingRetry.sampleRate
                    : static_cast<int>(engine->getSampleRate());
                const uint8_t* pcmToWrite = reusedPendingDsp
                    ? (sPendingRetry.stagedPcmBytes == 0 ? nullptr : sPendingRetry.stagedPcm.data())
                    : sourceBytes;
                const int pcmBitDepth = reusedPendingDsp ? sPendingRetry.sourceBitDepth : sourceBitDepth;
                const int pcmSampleRate = reusedPendingDsp ? sPendingRetry.sourceSampleRate : sourceSampleRate;
                const float* floatsToWrite = reusedPendingDsp
                    ? sPendingRetry.stagedFloats.data()
                    : floatBuffer;
                bool written = false;
                if (raw && pcmToWrite) {
                    // Item 3: the tap knows whether these raw words are DoP-framed, so
                    // the sink can synthesize marker-carrying silence on an underrun
                    // instead of zero-filling and destroying the marker stream.
                    usb.SetProducerDop(dop);
                    written = usb.WritePcm(pcmToWrite, frameCount, channels, pcmBitDepth,
                                          pcmSampleRate, static_cast<int64_t>(engineHandle));
                } else {
                    if (raw && !pcmToWrite) {
                        // The engine declared the block bit-perfect but the tap has no
                        // retained source bytes (e.g. Media3 handed a Buffer without
                        // the original direct view). The float buffer still carries
                        // the same 24 significant bits, so writing it keeps the
                        // samples exact; track lock-free without RT logging.
                        static std::atomic<uint64_t> sUsbFloatFallbackCount{0};
                        sUsbFloatFallbackCount.fetch_add(1, std::memory_order_relaxed);
                    }
                    usb.SetProducerDop(false);
                    written = usb.WriteInterleaved(floatsToWrite, frameCount, channels,
                        targetRate, static_cast<int64_t>(engineHandle));
                }
                if (!written) {
                    if (usb.GetLastError() == ENOSPC) {
                        // Never zero floatBuffer before retry (BUG-P1-1)! Stage the
                        // already-processed block into preallocated scratch so Java's
                        // retry replays exact processed audio without RT allocations.
                        if (!reusedPendingDsp) {
                            const size_t sampleCount =
                                static_cast<size_t>(frameCount) * static_cast<size_t>(channels);
                            const size_t pcmBytes = (raw && sourceBytes && sourceBitDepth > 0)
                                ? sampleCount * static_cast<size_t>(sourceBitDepth / 8)
                                : 0;
                            if (sampleCount <= sPendingRetry.stagedFloats.size() &&
                                pcmBytes <= sPendingRetry.stagedPcm.size()) {
                                std::memcpy(sPendingRetry.stagedFloats.data(), floatBuffer,
                                            sampleCount * sizeof(float));
                                sPendingRetry.stagedFloatCount = sampleCount;
                                if (pcmBytes > 0) {
                                    std::memcpy(sPendingRetry.stagedPcm.data(), sourceBytes, pcmBytes);
                                }
                                sPendingRetry.stagedPcmBytes = pcmBytes;
                                sPendingRetry.retryEpoch = currentRetryEpoch;
                                sPendingRetry.handle = static_cast<int64_t>(engineHandle);
                                sPendingRetry.frames = frameCount;
                                sPendingRetry.channels = channels;
                                sPendingRetry.sampleRate = targetRate;
                                sPendingRetry.sourceBitDepth = sourceBitDepth;
                                sPendingRetry.sourceSampleRate = sourceSampleRate;
                                sPendingRetry.raw = raw;
                                sPendingRetry.dop = dop;
                                sPendingRetry.active = true;
                            } else {
                                sPendingRetry.active = false;
                            }
                        }
                        return kDirectUsbRetry;
                    }
                    sPendingRetry.active = false;
                    std::memset(floatBuffer, 0, blockBytes);
                    return INT32_MIN;
                }
                sPendingRetry.active = false;
                std::memset(floatBuffer, 0, blockBytes);
                return processed;
            }
            return engine->wasLastBlockBitPerfect() ? -processed : processed;
        } catch (...) {
            return reject(EIO);
        }
    } catch (...) {
        ClearPendingJniException(env);
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeResyncForTrack(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle, jdouble sampleRate, jint channels) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        if (channels > 0 && channels <= 8) {
            g_producerChannels.store(static_cast<int>(channels), std::memory_order_relaxed);
        }
        if (engineHandle == 0) {
            try {
                AudioDspEngine::instance().resyncForTrack(sampleRate, channels);
            } catch (...) {}
            return;
        }
        EngineLease lease(static_cast<int64_t>(engineHandle));
        if (!lease.get()) return;
        try {
            lease.get()->resyncForTrack(sampleRate, channels);
        } catch (...) {}
    } catch (...) {
    }
}

// Configuration-thread only: Java calls from onFlush, never queueInput.
JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativePrepareTapSrc(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle,
        jint sourceRate, jint destinationRate, jint channels) {
    try {
        if (engineHandle == 0 || sourceRate <= 0 || destinationRate <= 0 ||
            channels <= 0 || channels > 8) return;
        EngineLease lease(static_cast<int64_t>(engineHandle));
        if (!lease.get()) return;
        try {
            lease.get()->prepareTapResampler(sourceRate, destinationRate, channels);
        } catch (...) {}
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeReleaseUsbProducer(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        pulsr::UsbAudioSink::instance().ReleaseProducer(static_cast<int64_t>(engineHandle));
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeSetUsbPaused(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle, jboolean paused) {
    try {
        pulsr::UsbAudioSink::instance().SetPaused(
                static_cast<int64_t>(engineHandle), paused == JNI_TRUE);
    } catch (...) {
    }
}

JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeFlushUsbSink(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        pulsr::UsbAudioSink::instance().FlushStream(static_cast<int64_t>(engineHandle));
    } catch (...) {
    }
}

JNIEXPORT jdouble JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeGetUsbBufferedMs(
        JNIEnv* /* env */, jclass /* clazz */, jlong /* engineHandle */) {
    try {
        return static_cast<jdouble>(pulsr::UsbAudioSink::instance().GetBufferedMsFast());
    } catch (...) {
        return 0.0;
    }
}

// Negative results distinguish rejection from zero-frame SRC priming.
JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeResampleTap(
        JNIEnv* env, jclass /* clazz */, jlong engineHandle,
        jobject inBuffer, jint inFrames, jint channels,
        jobject outBuffer, jint maxOutFrames, jdouble srcRate, jdouble dstRate) {
    try {
        if (!env || !inBuffer || !outBuffer || engineHandle == 0) return -1;
        if (inFrames <= 0 || channels <= 0 || channels > 8 || maxOutFrames <= 0) return -1;
        if (!std::isfinite(srcRate) || !std::isfinite(dstRate) || srcRate <= 0.0 || dstRate <= 0.0) return -1;
        void* inAddr = env->GetDirectBufferAddress(inBuffer);
        if (ClearPendingJniException(env) || !inAddr) return -1;
        void* outAddr = env->GetDirectBufferAddress(outBuffer);
        if (ClearPendingJniException(env) || !outAddr) return -1;
        if ((reinterpret_cast<uintptr_t>(inAddr) % alignof(float)) != 0 ||
            (reinterpret_cast<uintptr_t>(outAddr) % alignof(float)) != 0) return -1;
        const jlong inCapacity = env->GetDirectBufferCapacity(inBuffer);
        if (ClearPendingJniException(env) || inCapacity < 0) return -1;
        const jlong outCapacity = env->GetDirectBufferCapacity(outBuffer);
        if (ClearPendingJniException(env) || outCapacity < 0) return -1;
        if (inCapacity < static_cast<jlong>(inFrames) * channels * static_cast<jlong>(sizeof(float))) return -1;
        if (outCapacity < static_cast<jlong>(maxOutFrames) * channels * static_cast<jlong>(sizeof(float))) return -1;
        EngineLease lease(static_cast<int64_t>(engineHandle));
        auto* engine = lease.get();
        if (!engine) return -1;
        try {
            return static_cast<jint>(engine->resampleForTap(
                reinterpret_cast<const float*>(inAddr), inFrames,
                reinterpret_cast<float*>(outAddr), maxOutFrames,
                channels, srcRate, dstRate));
        } catch (...) {
            return -1;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return -1;
    }
}

// Configure-time query: REQUESTED, not observed. Reports the bit-perfect
// preference on the live snapshot (callers use it to keep the tap SRC out of the
// path); it says nothing about what the last block actually rendered — use
// nativeWasLastBlockBitPerfect() for that.
JNIEXPORT jboolean JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeIsBitPerfect(
        JNIEnv* /* env */, jclass /* clazz */, jlong engineHandle) {
    try {
        if (engineHandle == 0) return JNI_FALSE;
        EngineLease lease(static_cast<int64_t>(engineHandle));
        auto* engine = lease.get();
        if (!engine) return JNI_FALSE;
        try {
            auto params = engine->getParams();
            return (params && params->bitPerfect.enabled) ? JNI_TRUE : JNI_FALSE;
        } catch (...) {
            return JNI_FALSE;
        }
    } catch (...) {
        return JNI_FALSE;
    }
}

// OBSERVED bit-perfect state for the effects plugin (no engine handle: the
// plugin talks to the registry, which reads the engine that actually renders).
// Fail-closed: a missing/teardown engine answers false, never true.
JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeWasLastBlockBitPerfect(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return DspEngineRegistry::instance().wasLastBlockBitPerfect()
                ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

// ---- USB UAC2 isochronous exclusive streaming (UsbExclusivePlugin) ----

JNIEXPORT jboolean JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeIsUsbExclusive(
        JNIEnv* /* env */, jclass /* clazz */, jlong /* engineHandle */) {
    try {
        auto& usb = pulsr::UsbAudioSink::instance();
        return (usb.IsExclusive() && usb.IsActive()) ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jboolean JNICALL
Java_com_ryanheise_just_1audio_NativeDspAudioProcessor_nativeNeedsUsbPrefillCushion(
        JNIEnv* /* env */, jclass /* clazz */, jlong /* engineHandle */) {
    try {
        return pulsr::UsbAudioSink::instance().NeedsPrefillCushion() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamStartWithFormat(
        JNIEnv* /* env */, jobject /* thiz */, jint fd, jint endpoint,
        jint interfaceNumber, jint altSetting, jint sampleRate, jint channels,
        jint bytesPerSample, jint validBitDepth, jint renderMode) {
    try {
        // Kotlin (UsbExclusivePlugin) already claimed the streaming interface,
        // selected altSetting, and programmed+verified the DAC sample clock.
        // Skipping duplicate SET_INTERFACE prevents resetting the DAC clock back
        // to 48 kHz on UAC1/UAC2 hardware.
        try {
            g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
            auto res = pulsr::UsbAudioSink::instance().Open(
                        fd, endpoint, interfaceNumber, altSetting, sampleRate, channels,
                        bytesPerSample, validBitDepth, /*alreadyConfigured=*/true,
                        renderMode);
            return static_cast<jint>(res);
        } catch (...) {
            // Never let an allocation failure inside Open reach the VM as a crash.
            return static_cast<jint>(pulsr::UsbStreamResult::InvalidArgs);
        }
    } catch (...) {
        return static_cast<jint>(pulsr::UsbStreamResult::InvalidArgs);
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbRebindInterface(
        JNIEnv* /* env */, jobject /* thiz */, jint fd, jint interfaceNumber) {
    try {
        return pulsr::UsbAudioSink::RebindKernelDriver(fd, interfaceNumber)
            ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

// Returns false when the bounded teardown could not reap every submitted URB.
// The sink then keeps its URB storage and HAL exclusivity, and the next Open
// refuses to start, so Kotlin must surface the failure instead of assuming the
// exclusive path was released.
JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamStop(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        return pulsr::UsbAudioSink::instance().Close() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

// After a failed stop the plugin still has to release the interface and close
// the connection (dispose / detach / device gone). Those usbfs fds are dead, so
// nothing the kernel may still reference can be reaped or freed ever again:
// Abandon() leaks that memory on purpose, withdraws the sink-depth/direct-USB
// publication and resets the sink to its pre-Open state. Without this call the
// next Open would drain a dead fd and fail with ClaimFailed permanently.
JNIEXPORT void JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamAbandon(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        g_usbRetryEpoch.fetch_add(1, std::memory_order_acq_rel);
        pulsr::UsbAudioSink::instance().Abandon();
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamIsActive(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().IsActive() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetLastError(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().GetLastError();
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetRawPcmBitDepth(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().GetRawPcmBitDepth();
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jlong JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetUnderrunCount(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jlong>(pulsr::UsbAudioSink::instance().GetUnderrunCount());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jlong JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetOverrunCount(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jlong>(pulsr::UsbAudioSink::instance().GetOverrunCount());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jdouble JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetBufferedMs(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().GetBufferedMs();
    } catch (...) {
        return 0.0;
    }
}

// ---- Stream shape and clock-domain telemetry --------------------------------
// The five entry points below are polled by the UI. Each answers the safe
// default (Unknown / 0 / false) when the sink cannot be reached or the stream
// is not running, and none may let an exception cross the JNI boundary: a
// torn-down singleton is a status question, not a VM abort.

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetClockDomain(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(pulsr::UsbAudioSink::instance().GetClockStatus().domain);
    } catch (...) {
        return static_cast<jint>(pulsr::UsbClockDomain::Unknown);
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetClockDriftPpm(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(pulsr::UsbAudioSink::instance().GetClockStatus().clockDriftPpm);
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetRingFillMs(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(pulsr::UsbAudioSink::instance().GetClockStatus().ringFillMs);
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamStartPcmFile(
        JNIEnv* env, jobject /* thiz */, jstring path) {
    try {
        if (env == nullptr || path == nullptr) return JNI_FALSE;
        try {
            JniUtfChars pathGuard(env, path);
            const char* raw = pathGuard.get();
            if (raw == nullptr) return JNI_FALSE;
            const bool ok = pulsr::UsbAudioSink::instance().StartPcmFile(std::string(raw));
            return ok ? JNI_TRUE : JNI_FALSE;
        } catch (...) {
            ClearPendingJniException(env);
            return JNI_FALSE;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamStopPcmFile(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        pulsr::UsbAudioSink::instance().StopPcmFile();
    } catch (...) {
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamHasPcmFile(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().HasPcmFileSource()
            ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetFeedbackPresent(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return pulsr::UsbAudioSink::instance().GetClockStatus().feedbackPresent
            ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

// Advisory: stored for the next Open(), never mutates a live stream, so a failed
// or torn-down call is harmless and gets no return channel.
JNIEXPORT void JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbSetStreamTuning(
        JNIEnv* /* env */, jobject /* thiz */, jint transferSizeBytes, jint bufferMs,
        jboolean disableFeedback) {
    try {
        pulsr::UsbAudioSink::instance().SetStreamTuning(
            static_cast<int>(transferSizeBytes), static_cast<int>(bufferMs),
            disableFeedback == JNI_TRUE);
    } catch (...) {
        // Tuning is best-effort by contract: swallow and keep the defaults.
    }
}

// Decoded track's channel count as last seen by the render tap. 0 = unknown
// (no block processed yet), so the caller falls back to its own default.
JNIEXPORT jint JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbGetProducerChannels(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jint>(g_producerChannels.load(std::memory_order_relaxed));
    } catch (...) {
        return 0;
    }
}

JNIEXPORT jlong JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamGetChannelMismatchFrames(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        return static_cast<jlong>(pulsr::UsbAudioSink::instance().GetChannelMismatchFrames());
    } catch (...) {
        return 0;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamResetChannelMismatchFrames(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        pulsr::UsbAudioSink::instance().ResetChannelMismatchFrames();
    } catch (...) {
    }
}

// ---- Native DSD (DSD_U32) producer and capability probe --------------------

namespace {
// Reused per-thread staging so a DSD producer block does not allocate on every
// call: the vectors grow to the largest block ever seen and are then reused for
// the life of the thread. 1 MiB per channel is the hard ceiling (kMaxDsdBytesPerCall).
thread_local std::vector<uint8_t> gDsdLeft;
thread_local std::vector<uint8_t> gDsdRight;
}  // namespace

// Writes one stereo native-DSD block. `bytesPerChannel` counts 1-bit payload
// bytes per channel (8 DSD samples each, LSB-first), NOT PCM samples. Returns
// false for a null/short array pair, a length outside (0, 1 MiB], a producer
// that is not admitted, or any non-DSD stream. Never throws into the VM.
JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeUsbStreamWriteDsd(
        JNIEnv* env, jobject /* thiz */, jbyteArray left, jbyteArray right,
        jint bytesPerChannel, jlong producerId) {
    try {
        if (env == nullptr || left == nullptr || right == nullptr) return JNI_FALSE;
        if (bytesPerChannel <= 0 ||
            bytesPerChannel > pulsr::UsbAudioSink::kMaxDsdBytesPerCall) {
            return JNI_FALSE;
        }
        const jsize payload = static_cast<jsize>(bytesPerChannel);
        // Bounded size check before reading anything: a short array would make the
        // tail of the block uninitialised memory that still reaches the DAC.
        const jsize leftLen = env->GetArrayLength(left);
        if (ClearPendingJniException(env) || leftLen < payload) {
            return JNI_FALSE;
        }
        const jsize rightLen = env->GetArrayLength(right);
        if (ClearPendingJniException(env) || rightLen < payload) {
            return JNI_FALSE;
        }
        try {
            const size_t bytes = static_cast<size_t>(bytesPerChannel);
            if (gDsdLeft.size() < bytes) gDsdLeft.resize(bytes);
            if (gDsdRight.size() < bytes) gDsdRight.resize(bytes);
            env->GetByteArrayRegion(left, 0, payload,
                                    reinterpret_cast<jbyte*>(gDsdLeft.data()));
            env->GetByteArrayRegion(right, 0, payload,
                                    reinterpret_cast<jbyte*>(gDsdRight.data()));
            // A pending exception here means the arrays were not copied; clear it
            // and answer false instead of letting it surface inside native code.
            if (ClearPendingJniException(env)) {
                return JNI_FALSE;
            }
            const bool ok = pulsr::UsbAudioSink::instance().WriteDsd(
                gDsdLeft.data(), gDsdRight.data(), static_cast<int>(bytesPerChannel),
                static_cast<int64_t>(producerId));
            return ok ? JNI_TRUE : JNI_FALSE;
        } catch (...) {
            ClearPendingJniException(env);
            return JNI_FALSE;  // allocation failure must not cross the boundary
        }
    } catch (...) {
        ClearPendingJniException(env);
        return JNI_FALSE;
    }
}

// Probes a raw configuration descriptor blob for native-DSD alternate settings.
// Returns a jintArray of flattened 7-tuples
//   [interface, alt, endpoint, channels, bytesPerSample, framesPerSecond, dsdRate]
// for every setting pulsr::ParseDsdAltSettings() accepts, an empty array when the
// blob is well-formed but proves no DSD support, or null when the input is
// unusable (null/empty array, JNI copy failure, allocation failure) - i.e. "the
// probe could not answer", never "the DAC supports nothing".
// The VID/PID quirk path is not reachable here (the tunable entry point takes
// the ids as arguments); Kotlin must pass the descriptor blob alone and keep DoP
// as the fallback until a native-DSD buffer is confirmed on the device.
JNIEXPORT jintArray JNICALL
Java_com_pulsr_music_UsbExclusivePlugin_nativeProbeDsdAltSettings(
        JNIEnv* env, jobject /* thiz */, jbyteArray rawConfig) {
    try {
        if (env == nullptr || rawConfig == nullptr) return nullptr;
        const jsize len = env->GetArrayLength(rawConfig);
        if (ClearPendingJniException(env) || len <= 0) return nullptr;
        try {
            std::vector<uint8_t> blob(static_cast<size_t>(len));
            env->GetByteArrayRegion(rawConfig, 0, len,
                                    reinterpret_cast<jbyte*>(blob.data()));
            if (ClearPendingJniException(env)) {
                return nullptr;
            }
            const auto settings = pulsr::ParseDsdAltSettings(
                blob.data(), blob.size(), /*vendorId=*/0, /*productId=*/0);
            if (settings.size() > static_cast<size_t>(INT32_MAX / 7)) {
                return nullptr;
            }
            const jsize outLen = static_cast<jsize>(settings.size() * 7);
            jintArray out = env->NewIntArray(outLen);
            if (ClearPendingJniException(env) || out == nullptr) return nullptr;
            if (outLen == 0) return out;         // parsed, nothing DSD-provable
            std::vector<jint> flat(static_cast<size_t>(outLen));
            for (size_t i = 0; i < settings.size(); ++i) {
                const pulsr::DsdAltSetting& s = settings[i];
                const size_t at = i * 7;
                flat[at + 0] = static_cast<jint>(s.interfaceNumber);
                flat[at + 1] = static_cast<jint>(s.altSetting);
                flat[at + 2] = static_cast<jint>(s.endpointAddress);
                flat[at + 3] = static_cast<jint>(s.channels);
                flat[at + 4] = static_cast<jint>(s.bytesPerSample);
                flat[at + 5] = static_cast<jint>(s.framesPerSecond);
                flat[at + 6] = static_cast<jint>(s.dsdRate);
            }
            env->SetIntArrayRegion(out, 0, outLen, flat.data());
            if (ClearPendingJniException(env)) {
                return nullptr;
            }
            return out;
        } catch (...) {
            ClearPendingJniException(env);
            return nullptr;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return nullptr;
    }
}

// ---------------------------------------------------------------------------
// Measured chain-of-custody. Control-thread only; the render thread's part lives
// entirely inside AudioDspEngine::processInterleaved's capture guard.
// ---------------------------------------------------------------------------

namespace {
constexpr jsize kCustodyHeaderBytes = 40;

void writeLe32(jbyte* at, uint32_t value) {
    for (int i = 0; i < 4; ++i) at[i] = static_cast<jbyte>((value >> (8 * i)) & 0xFF);
}
void writeLe64(jbyte* at, uint64_t value) {
    for (int i = 0; i < 8; ++i) at[i] = static_cast<jbyte>((value >> (8 * i)) & 0xFF);
}
}  // namespace

JNIEXPORT jboolean JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeCustodyArm(
        JNIEnv* /* env */, jobject /* thiz */, jint frames, jdouble sampleRate,
        jboolean bitPerfect, jboolean bypassCompare) {
    try {
        const bool armed = DspEngineRegistry::instance().custodyArm(
            static_cast<int>(frames), sampleRate, bitPerfect == JNI_TRUE,
            bypassCompare == JNI_TRUE);
        return armed ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
        return JNI_FALSE;
    }
}

JNIEXPORT void JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeCustodyDisarm(
        JNIEnv* /* env */, jobject /* thiz */) {
    try {
        DspEngineRegistry::instance().custodyDisarm();
    } catch (...) {
    }
}

/**
 * Serialises one completed capture window, or returns null when none is ready.
 *
 * Layout (little-endian, so Kotlin can wrap it in a direct ByteBuffer without
 * per-field conversion):
 *   0  int32 frames            4  int32 channels        8  int64 snapshotGeneration
 *  16 int32 activeStages      24  float64 sampleRate   32/33/34 bitPerfect/bypass/truncated
 *  40  input PCM (frames*channels float32)
 *  40+payload  output PCM, same shape
 * The caller hashes both halves; equal digests are the measured proof of
 * bit-exactness, and unequal digests under an active stage are the chain
 * fingerprint the certificate reports instead.
 */
JNIEXPORT jbyteArray JNICALL
Java_com_pulsr_music_AudioEffectsPlugin_nativeCustodyTake(
        JNIEnv* env, jobject /* thiz */) {
    try {
        if (env == nullptr) return nullptr;
        try {
            std::vector<float> input(CustodyVerifier::kCapacity);
            std::vector<float> output(CustodyVerifier::kCapacity);
            double sampleRate = 0.0;
            uint32_t activeStages = 0;
            uint64_t generation = 0;
            bool bitPerfect = false;
            bool bypassCompare = false;
            bool truncated = false;

            const int frames = DspEngineRegistry::instance().custodyTake(
                    input.data(), output.data(), static_cast<int>(input.size()), &sampleRate,
                    &activeStages, &generation, &bitPerfect, &bypassCompare, &truncated);
            if (frames <= 0) return nullptr;

            const size_t payload = static_cast<size_t>(frames) * CustodyVerifier::kChannels *
                                   sizeof(float);
            const size_t totalBytes = static_cast<size_t>(kCustodyHeaderBytes) + payload * 2;
            if (totalBytes > static_cast<size_t>(INT32_MAX)) return nullptr;
            const jsize total = static_cast<jsize>(totalBytes);
            jbyteArray result = env->NewByteArray(total);
            if (ClearPendingJniException(env) || result == nullptr) return nullptr;
            JniByteArrayGuard resultGuard(env, result, JNI_ABORT);
            jbyte* bytes = resultGuard.get();
            if (bytes == nullptr) return nullptr;
            writeLe32(bytes + 0, static_cast<uint32_t>(frames));
            writeLe32(bytes + 4, static_cast<uint32_t>(CustodyVerifier::kChannels));
            writeLe64(bytes + 8, generation);
            writeLe32(bytes + 16, activeStages);
            std::memcpy(bytes + 24, &sampleRate, sizeof(double));
            bytes[32] = bitPerfect ? 1 : 0;
            bytes[33] = bypassCompare ? 1 : 0;
            bytes[34] = truncated ? 1 : 0;
            std::memcpy(bytes + kCustodyHeaderBytes, input.data(), payload);
            std::memcpy(bytes + kCustodyHeaderBytes + payload, output.data(), payload);
            resultGuard.commit();
            return result;
        } catch (...) {
            ClearPendingJniException(env);
            return nullptr;
        }
    } catch (...) {
        ClearPendingJniException(env);
        return nullptr;
    }
}

} // extern "C"
