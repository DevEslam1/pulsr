// android/app/src/main/cpp/aaudio_jni_bridge.cpp
//
// JNI surface for Pulsr's native AAudio output sink. Bound to
// com.ryanheise.just_audio.AaudioNativeBridge (vendored just_audio fork).
// Lives inside libpulsr_dsp.so alongside the DSP chain so a single library
// serves both paths; the AAudio path intentionally bypasses the DSP chain
// (bit-perfect "Direct" output).
#include <android/log.h>
#include <jni.h>

#include <cmath>
#include <mutex>
#include <new>
#include <shared_mutex>
#include <string>
#include <unordered_set>

#include "AAudioSink.h"

#define LOG_TAG "PulsrAAudioJni"
#define LOGW(...) __android_log_print(ANDROID_LOG_WARN, LOG_TAG, __VA_ARGS__)

namespace {

using pulsr::AAudioSink;

inline bool ClearPendingJniException(JNIEnv* env) noexcept {
    if (env != nullptr && env->ExceptionCheck()) {
        env->ExceptionClear();
        return true;
    }
    return false;
}

// Serialises handle registration/removal and nativeClose()'s teardown against
// every other call that uses the raw jlong handle (write/play/pause/flush/
// volume/queries). Shared for the hot write/query paths, unique for open
// registration and close extraction, so a sink can never be freed mid-call
// and stale or double-closed jlong handles never cause use-after-free.
std::shared_mutex gSinkLifecycleMutex;
std::unordered_set<AAudioSink*> gLiveSinks;

// Caller must hold gSinkLifecycleMutex (shared or unique).
inline AAudioSink* AsSink(jlong handle) {
    if (handle == 0) return nullptr;
    auto* candidate = reinterpret_cast<AAudioSink*>(static_cast<intptr_t>(handle));
    return gLiveSinks.find(candidate) != gLiveSinks.end() ? candidate : nullptr;
}

// RAII shared guard for the common entry points.
struct SinkReadLock {
    std::shared_lock<std::shared_mutex> lock{gSinkLifecycleMutex};
};

static jlong OpenSinkInternal(jint deviceId, jint sampleRate, jint channelCount,
                              jint encoding, jboolean preferExclusive, jint targetBufferMs) {
    if (sampleRate <= 0 || channelCount <= 0) return 0;
    AAudioSink* sink = nullptr;
    try {
        AAudioSink::Config cfg;
        cfg.deviceId = deviceId;
        cfg.sampleRate = sampleRate;
        cfg.channelCount = channelCount;
        cfg.encoding = static_cast<AAudioSink::Encoding>(encoding);
        cfg.preferExclusive = preferExclusive == JNI_TRUE;
        cfg.targetBufferMs = targetBufferMs;
        sink = new (std::nothrow) AAudioSink();
        if (sink == nullptr) return 0;
        std::string error;
        if (!sink->Open(cfg, &error)) {
            LOGW("OpenSinkInternal failed: %s", error.c_str());
            delete sink;
            sink = nullptr;
            return 0;
        }
        {
            std::unique_lock<std::shared_mutex> lifeLock(gSinkLifecycleMutex);
            gLiveSinks.insert(sink);
        }
        return reinterpret_cast<jlong>(sink);
    } catch (...) {
        if (sink != nullptr) {
            try {
                sink->Close();
            } catch (...) {}
            delete sink;
        }
        return 0;
    }
}

}  // namespace

extern "C" JNIEXPORT jlong JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeOpen(
    JNIEnv* /*env*/, jclass /*clazz*/, jint sampleRate, jint channelCount,
    jint encoding, jboolean preferExclusive, jint targetBufferMs) {
    try {
        return OpenSinkInternal(0, sampleRate, channelCount, encoding, preferExclusive, targetBufferMs);
    } catch (...) {
        return 0;
    }
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeOpenForDevice(
    JNIEnv* /*env*/, jclass /*clazz*/, jint sampleRate, jint channelCount,
    jint encoding, jboolean preferExclusive, jint targetBufferMs, jint deviceId) {
    try {
        return OpenSinkInternal(deviceId, sampleRate, channelCount, encoding, preferExclusive, targetBufferMs);
    } catch (...) {
        return 0;
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeClose(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return;
    try {
        AAudioSink* sink = nullptr;
        {
            // Waiting on unique_lock drains any in-flight shared callers; the worst
            // case is bounded by AAudioSink::Write()'s 150 ms (3 x 50 ms) write
            // timeout. Erasing `sink` from gLiveSinks before releasing the lock
            // guarantees no stale, concurrent, or double-close call can resolve
            // this handle again (and avoids ABA before `delete sink`), while the
            // longer tail drain inside sink->Close() runs outside the lock.
            std::unique_lock<std::shared_mutex> lifeLock(gSinkLifecycleMutex);
            sink = AsSink(handle);
            if (sink == nullptr) return;
            gLiveSinks.erase(sink);
        }
        sink->Close();
        delete sink;
    } catch (...) {
    }
}

extern "C" JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeWrite(
    JNIEnv* env, jclass /*clazz*/, jlong handle, jobject directBuffer,
    jint offset, jint length) {
    if (env == nullptr || handle == 0 || directBuffer == nullptr) return -1;
    if (offset < 0 || length < 0) return -1;
    try {
        SinkReadLock lifeLock;
        auto* sink = AsSink(handle);
        if (sink == nullptr) return -1;
        auto* addr = static_cast<uint8_t*>(
            env->GetDirectBufferAddress(directBuffer));
        if (ClearPendingJniException(env) || addr == nullptr) return -1;
        // Validate buffer bounds to prevent overruns from untrusted offset/length.
        jlong capacity = env->GetDirectBufferCapacity(directBuffer);
        if (ClearPendingJniException(env) || capacity < 0 ||
            static_cast<jlong>(offset) > capacity ||
            static_cast<jlong>(length) > capacity - static_cast<jlong>(offset)) {
            return -1;
        }
        return sink->Write(addr + offset, length);
    } catch (...) {
        ClearPendingJniException(env);
        return -1;
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativePlay(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) sink->Play();
    } catch (...) {
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativePause(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) sink->Pause();
    } catch (...) {
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeFlush(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) sink->Flush();
    } catch (...) {
    }
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetFramesRead(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->FramesRead();
    } catch (...) {
    }
    return 0;
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetFramesWritten(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->FramesWritten();
    } catch (...) {
    }
    return 0;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetXRunCount(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->XRunCount();
    } catch (...) {
    }
    return 0;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetXRunDelta(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->XRunDelta();
    } catch (...) {
    }
    return 0;
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeIsExclusive(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return JNI_FALSE;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->IsExclusive() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
    }
    return JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeSetVolume(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle, jfloat volume) {
    if (handle == 0 || !std::isfinite(volume)) return;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) sink->SetVolume(volume);
    } catch (...) {
    }
}

extern "C" JNIEXPORT jdouble JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetOutputLatencyMs(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0.0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->GetOutputLatencyMs();
    } catch (...) {
    }
    return 0.0;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetFramesPerBurst(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->FramesPerBurst();
    } catch (...) {
    }
    return 0;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeGetDeviceId(
    JNIEnv*, jclass, jlong handle) {
    if (handle == 0) return 0;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->DeviceId();
    } catch (...) {
    }
    return 0;
}

// Bit-perfect / DoP verdict for the live stream. AsSink + the shared lifecycle
// read lock, exactly like nativeSetVolume/nativeIsExclusive, so a concurrent
// nativeClose() cannot free the sink mid-call. SetBitPerfect() returns false
// (leaving the sink's bit-perfect flag off) when the request cannot be honoured
// on a non-exclusive stream.
extern "C" JNIEXPORT void JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeSetBitPerfect(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle, jboolean bitPerfect, jboolean dop) {
    if (handle == 0) return;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) {
            sink->SetBitPerfect(bitPerfect == JNI_TRUE, dop == JNI_TRUE);
        }
    } catch (...) {
    }
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_ryanheise_just_1audio_AaudioNativeBridge_nativeIsBitPerfectSink(
    JNIEnv* /*env*/, jclass /*clazz*/, jlong handle) {
    if (handle == 0) return JNI_FALSE;
    try {
        SinkReadLock lifeLock;
        if (auto* sink = AsSink(handle)) return sink->IsBitPerfectSink() ? JNI_TRUE : JNI_FALSE;
    } catch (...) {
    }
    return JNI_FALSE;
}

