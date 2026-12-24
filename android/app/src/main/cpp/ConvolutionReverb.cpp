#include "ConvolutionReverb.h"
#include <random>
#include <algorithm>
#include <cstring>
#include <cmath>
#include <mutex>
#include <map>
#include <list>
#include <tuple>
#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#define PULSR_HAS_NEON 1
#elif defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(_M_IX86)
#include <emmintrin.h>
#include <xmmintrin.h>
#define PULSR_HAS_SSE 1
#endif
#if defined(__ANDROID__)
#include <android/log.h>
#endif

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

namespace {
// FIX M-24: scoped flush-to-zero (FTZ/DAZ) guard for the reverb process block.
// A long convolution tail decaying into silence leaves tiny denormal values in
// the frequency-domain overlap-add accumulators (accumFreq*, inputHistoryFreq*)
// that the per-sample output flush (FIX M-21) does not reach; multiplying and
// adding denormals triggers microcode-assisted slow paths on some ARM cores,
// causing audible CPU spikes / dropouts as the tail fades. Setting the hardware
// flush-to-zero bit for the duration of the block makes the FPU treat denormal
// inputs and results as zero at zero per-sample cost, covering every denormal
// (FFT, biquad, resampler) without touching the audible tail (denormals are
// < ~1.2e-38, far below the noise floor). The caller's FP mode is saved on
// entry and restored on scope exit, so float behaviour outside this block is
// unchanged. Allocation-free, lock-free, log-free, RT-safe.
struct DenormalFlushGuard {
#if defined(__aarch64__)
    // GCC/Clang (Android NDK) aarch64. Not gated on _M_ARM64: MSVC lacks
    // GCC-style inline asm, so an ARM64 MSVC build safely falls to the no-op.
    uint64_t saved_;
    DenormalFlushGuard() {
        __asm__ __volatile__("mrs %0, fpcr" : "=r"(saved_));
        const uint64_t fz = saved_ | (1ULL << 24); // FPCR.FZ
        __asm__ __volatile__("msr fpcr, %0" : : "r"(fz));
    }
    ~DenormalFlushGuard() {
        __asm__ __volatile__("msr fpcr, %0" : : "r"(saved_));
    }
#elif defined(__arm__)
    uint32_t saved_;
    DenormalFlushGuard() {
        __asm__ __volatile__("vmrs %0, fpscr" : "=r"(saved_));
        const uint32_t fz = saved_ | (1u << 24); // FPSCR.FZ
        __asm__ __volatile__("vmsr fpscr, %0" : : "r"(fz));
    }
    ~DenormalFlushGuard() {
        __asm__ __volatile__("vmsr fpscr, %0" : : "r"(saved_));
    }
#elif defined(PULSR_HAS_SSE)
    unsigned int saved_;
    DenormalFlushGuard() {
        saved_ = _mm_getcsr();
        _mm_setcsr(saved_ | 0x8040u); // MXCSR FTZ (bit 15) | DAZ (bit 6)
    }
    ~DenormalFlushGuard() { _mm_setcsr(saved_); }
#else
    DenormalFlushGuard() {}
#endif
};
} // namespace

struct SyntheticCacheKey {
    int preset;
    int sampleRate;
    int dampingKey; // damping * 50

    bool operator<(const SyntheticCacheKey& other) const {
        return std::tie(preset, sampleRate, dampingKey) < std::tie(other.preset, other.sampleRate, other.dampingKey);
    }
};

struct SyntheticCacheEntry {
    std::shared_ptr<const PreparedIr> ir;
    size_t byteSize = 0;
    std::list<SyntheticCacheKey>::iterator lruIt;
};

static std::atomic<size_t> sSyntheticCacheBudgetBytes{64 * 1024 * 1024}; // 64 MB default (R1)
static std::mutex sIrCacheMutex;
static std::map<SyntheticCacheKey, SyntheticCacheEntry> sIrCacheMap;
static std::list<SyntheticCacheKey> sIrCacheLruList;
static std::vector<std::pair<std::weak_ptr<const PreparedIr>, size_t>> sCustomIrRegistry;
static size_t sCurrentCacheBytes = 0;
static std::atomic<uint64_t> sCacheMutexLockCount{0};

static void pruneExpiredCustomIrsLocked() {
    for (auto it = sCustomIrRegistry.begin(); it != sCustomIrRegistry.end(); ) {
        if (it->first.expired()) {
            if (sCurrentCacheBytes >= it->second) {
                sCurrentCacheBytes -= it->second;
            } else {
                sCurrentCacheBytes = 0;
            }
            it = sCustomIrRegistry.erase(it);
        } else {
            ++it;
        }
    }
}

struct CacheLockGuard {
    std::lock_guard<std::mutex> lock;
    CacheLockGuard(std::mutex& m) : lock(m) {
        sCacheMutexLockCount.fetch_add(1, std::memory_order_relaxed);
    }
};

uint64_t PreparedIr::getCacheMutexLockCount() {
    return sCacheMutexLockCount.load(std::memory_order_relaxed);
}

void PreparedIr::resetCacheMutexLockCount() {
    sCacheMutexLockCount.store(0, std::memory_order_relaxed);
}

void PreparedIr::setCacheBudgetBytes(size_t budgetBytes) {
    sSyntheticCacheBudgetBytes.store(budgetBytes);
    CacheLockGuard lock(sIrCacheMutex);
    pruneExpiredCustomIrsLocked();
    const size_t budget = sSyntheticCacheBudgetBytes.load();
    while (sCurrentCacheBytes > budget && !sIrCacheLruList.empty()) {
        const auto oldestKey = sIrCacheLruList.back();
        auto mapIt = sIrCacheMap.find(oldestKey);
        if (mapIt != sIrCacheMap.end()) {
            sCurrentCacheBytes -= mapIt->second.byteSize;
            sIrCacheMap.erase(mapIt);
        }
        sIrCacheLruList.pop_back();
    }
}

size_t PreparedIr::getCacheBudgetBytes() {
    return sSyntheticCacheBudgetBytes.load();
}

size_t PreparedIr::getSyntheticCacheBytes() {
    CacheLockGuard lock(sIrCacheMutex);
    pruneExpiredCustomIrsLocked();
    return sCurrentCacheBytes;
}

size_t PreparedIr::getSyntheticCacheEntryCount() {
    CacheLockGuard lock(sIrCacheMutex);
    return sIrCacheMap.size();
}

void PreparedIr::clearSyntheticCache() {
    CacheLockGuard lock(sIrCacheMutex);
    sIrCacheMap.clear();
    sIrCacheLruList.clear();
    sCustomIrRegistry.clear();
    sCurrentCacheBytes = 0;
}

std::shared_ptr<const PreparedIr> PreparedIr::create(
        const float* irLData, const float* irRData, int totalTaps) {
    if (!irLData || !irRData || totalTaps <= 0) return nullptr;

    auto ir = std::make_shared<PreparedIr>();
    ir->totalTaps = totalTaps;
    ir->irL.assign(irLData, irLData + totalTaps);
    ir->irR.assign(irRData, irRData + totalTaps);

    if (totalTaps <= 1024) {
        ir->numPartitions = 0;
        return ir;
    }

    ir->numPartitions = (totalTaps + PARTITION_SIZE - 1) / PARTITION_SIZE;
    if (ir->numPartitions > ConvolutionReverb::MAX_PREALLOC_PARTITIONS) {
#if defined(__ANDROID__)
        __android_log_print(ANDROID_LOG_WARN, "PulsrDSP",
            "ConvolutionReverb: IR partitions truncated from %d to %d",
            ir->numPartitions, ConvolutionReverb::MAX_PREALLOC_PARTITIONS);
#else
        fprintf(stderr, "ConvolutionReverb: IR partitions truncated from %d to %d\n",
            ir->numPartitions, ConvolutionReverb::MAX_PREALLOC_PARTITIONS);
#endif
        ir->numPartitions = ConvolutionReverb::MAX_PREALLOC_PARTITIONS;
        totalTaps = ConvolutionReverb::MAX_PREALLOC_PARTITIONS * PARTITION_SIZE;
        ir->totalTaps = totalTaps;
        ir->irL.resize(totalTaps);
        ir->irR.resize(totalTaps);

        // Smooth cosine taper across the truncation boundary to prevent audible clicks
        constexpr int TAPER_SAMPLES = 64;
        const int taperStart = std::max(0, totalTaps - TAPER_SAMPLES);
        const int actualTaper = totalTaps - taperStart;
        for (int i = 0; i < actualTaper; ++i) {
            const float ramp = 0.5f * (1.0f + std::cos(static_cast<float>(M_PI) * (i + 1) / static_cast<float>(actualTaper)));
            ir->irL[taperStart + i] *= ramp;
            ir->irR[taperStart + i] *= ramp;
        }
    }
    ir->irFreqL.assign(ir->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));
    ir->irFreqR.assign(ir->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));

    std::vector<FftUtil::Complex> timeBlockL(FFT_SIZE);
    std::vector<FftUtil::Complex> timeBlockR(FFT_SIZE);

    for (int p = 0; p < ir->numPartitions; ++p) {
        std::fill(timeBlockL.begin(), timeBlockL.end(), FftUtil::Complex(0.0f, 0.0f));
        std::fill(timeBlockR.begin(), timeBlockR.end(), FftUtil::Complex(0.0f, 0.0f));

        const int start = p * PARTITION_SIZE;
        const int count = std::min(PARTITION_SIZE, totalTaps - start);

        for (int i = 0; i < count; ++i) {
            timeBlockL[i] = FftUtil::Complex(ir->irL[start + i], 0.0f);
            timeBlockR[i] = FftUtil::Complex(ir->irR[start + i], 0.0f);
        }

        FftUtil::fft(timeBlockL);
        FftUtil::fft(timeBlockR);

        ir->irFreqL[p] = timeBlockL;
        ir->irFreqR[p] = timeBlockR;
    }

    return ir;
}

std::shared_ptr<const PreparedIr> PreparedIr::createSynthetic(
        double sampleRate, int presetInt, float dampingFactor) {
    auto preset = static_cast<ReverbPreset>(presetInt);
    if (preset == ReverbPreset::Custom) return nullptr;

    const double effectiveRate = std::min(sampleRate, 48000.0);
    const int srKey = static_cast<int>(std::round(effectiveRate));
    const int dampKey = static_cast<int>(std::round(dampingFactor * 50.0f)); // Quantize * 50 (R1)
    const SyntheticCacheKey key{presetInt, srKey, dampKey};

    {
        CacheLockGuard lock(sIrCacheMutex);
        pruneExpiredCustomIrsLocked();
        auto it = sIrCacheMap.find(key);
        if (it != sIrCacheMap.end()) {
            // Touch LRU: move existing node to front with ZERO allocations via std::list::splice
            sIrCacheLruList.splice(sIrCacheLruList.begin(), sIrCacheLruList, it->second.lruIt);
            return it->second.ir;
        }
    }

    float rt60 = 1.2f;
    float presetDamp = 0.5f;

    switch (preset) {
        case ReverbPreset::Studio:      rt60 = 0.35f; presetDamp = 0.7f; break;
        case ReverbPreset::Room:        rt60 = 0.85f; presetDamp = 0.5f; break;
        case ReverbPreset::Chamber:     rt60 = 1.40f; presetDamp = 0.4f; break;
        case ReverbPreset::Hall:        rt60 = 2.20f; presetDamp = 0.35f; break;
        case ReverbPreset::ConcertHall: rt60 = 3.20f; presetDamp = 0.3f; break;
        case ReverbPreset::Cathedral:   rt60 = 5.00f; presetDamp = 0.2f; break;
        case ReverbPreset::Plate:       rt60 = 1.80f; presetDamp = 0.1f; break;
        case ReverbPreset::Spring:      rt60 = 1.10f; presetDamp = 0.6f; break;
        case ReverbPreset::Custom:      return nullptr;
    }

    // Respect user damping as multiplier on preset damping (BUG-004)
    const float damp = std::clamp(presetDamp * dampingFactor * 2.0f, 0.05f, 0.95f);

    int totalSamples = static_cast<int>(rt60 * effectiveRate);
    if (totalSamples <= 0) return nullptr;

    constexpr int kMaxSyntheticTaps = ConvolutionReverb::MAX_PREALLOC_PARTITIONS * ConvolutionReverb::PARTITION_SIZE;
    if (totalSamples > kMaxSyntheticTaps) {
        totalSamples = kMaxSyntheticTaps;
    }

    std::vector<float> irL(totalSamples);
    std::vector<float> irR(totalSamples);

    std::mt19937 genL(12345);
    std::mt19937 genR(12345 + 98765);
    std::normal_distribution<float> dist(0.0f, 1.0f);

    const float decayRate = -6.907755f / static_cast<float>(totalSamples); // ln(0.001) = -6.907755 (-60dB)

    // Air absorption one-pole lowpass filter state
    float lpStateL = 0.0f;
    float lpStateR = 0.0f;
    const float baseLpAlpha = 1.0f - std::clamp(damp * 0.65f, 0.05f, 0.92f);
    // 90 Hz 1-pole high-pass state to prevent low-end rumble/mud in reverb tails
    float hpLpStateL = 0.0f;
    float hpLpStateR = 0.0f;
    const float hpCoeff = 1.0f - static_cast<float>(std::exp(-2.0 * M_PI * 90.0 / effectiveRate));
    // Smooth diffuse-field buildup time (prevents transient smearing on vocals/drums)
    const float attackSamples = std::max(1.0f, static_cast<float>(effectiveRate) * std::min(0.022f, rt60 * 0.012f));

    double energySum = 0.0;

    for (int i = 0; i < totalSamples; ++i) {
        const float env = std::exp(decayRate * static_cast<float>(i));
        const float noiseL = dist(genL);
        const float noiseR = dist(genR);

        // Progressive air absorption: HF decays faster than mids over time
        const float progress = static_cast<float>(i) / static_cast<float>(totalSamples);
        const float lpAlpha = std::max(0.04f, baseLpAlpha * (1.0f - 0.55f * progress));
        lpStateL += lpAlpha * (noiseL - lpStateL);
        lpStateR += lpAlpha * (noiseR - lpStateR);

        hpLpStateL += hpCoeff * (lpStateL - hpLpStateL);
        hpLpStateR += hpCoeff * (lpStateR - hpLpStateR);
        const float buildUp = (preset == ReverbPreset::Plate)
            ? 1.0f
            : (1.0f - std::exp(-static_cast<float>(i + 1) / attackSamples));
        const float sL = env * buildUp * (lpStateL - hpLpStateL);
        const float sR = env * buildUp * (lpStateR - hpLpStateR);

        irL[i] = sL;
        irR[i] = sR;

        energySum += sL * sL + sR * sR;
    }

    // Inject discrete stereo-decorrelated early reflections (Haas zone) for 3D spatial depth
    const float erScale = std::clamp(rt60 * 0.55f, 0.25f, 1.8f);
    static constexpr float kErMsL[6]  = { 7.3f, 13.7f, 21.1f, 31.4f, 43.8f, 57.2f };
    static constexpr float kErMsR[6]  = { 8.9f, 12.1f, 23.6f, 29.1f, 46.5f, 54.8f };
    static constexpr float kErGain[6] = { 0.42f, -0.34f, 0.28f, -0.23f, 0.19f, -0.15f };
    const float erDamp = 1.0f - 0.35f * damp;
    for (int r = 0; r < 6; ++r) {
        const int idxL = static_cast<int>(kErMsL[r] * erScale * 0.001f * static_cast<float>(effectiveRate));
        const int idxR = static_cast<int>(kErMsR[r] * erScale * 0.001f * static_cast<float>(effectiveRate));
        const float g = kErGain[r] * erDamp;
        if (idxL > 0 && idxL < totalSamples) {
            energySum -= static_cast<double>(irL[idxL]) * irL[idxL];
            irL[idxL] += g;
            energySum += static_cast<double>(irL[idxL]) * irL[idxL];
        }
        if (idxR > 0 && idxR < totalSamples) {
            energySum -= static_cast<double>(irR[idxR]) * irR[idxR];
            irR[idxR] += g * ((r & 1) ? -0.95f : 0.95f);
            energySum += static_cast<double>(irR[idxR]) * irR[idxR];
        }
    }

    // Normalize to maintain unity acoustic gain
    if (energySum > 1e-9) {
        const float norm = static_cast<float>(std::sqrt(2.0 / energySum) * 0.45);
        for (int i = 0; i < totalSamples; ++i) {
            irL[i] *= norm;
            irR[i] *= norm;
        }
    }

    auto created = create(irL.data(), irR.data(), totalSamples);
    if (created) {
        const_cast<PreparedIr*>(created.get())->createdSampleRate = static_cast<int>(std::round(effectiveRate));
        const size_t entrySize = static_cast<size_t>(created->totalTaps) * 12 +
                                 static_cast<size_t>(created->numPartitions) * ConvolutionReverb::FFT_SIZE * 16;
        CacheLockGuard lock(sIrCacheMutex);
        pruneExpiredCustomIrsLocked();
        auto it = sIrCacheMap.find(key);
        if (it != sIrCacheMap.end()) {
            sIrCacheLruList.splice(sIrCacheLruList.begin(), sIrCacheLruList, it->second.lruIt);
            return it->second.ir;
        }

        // Evict oldest entries to satisfy dynamic budget (R1)
        // Guard: single oversized entry must never breach budget (B-01)
        const size_t budget = sSyntheticCacheBudgetBytes.load();
        if (entrySize > budget) {
            return created; // usable but uncached — prevents oversized IRs from over-budgeting
        }
        while (sCurrentCacheBytes + entrySize > budget && !sIrCacheLruList.empty()) {
            const auto oldestKey = sIrCacheLruList.back();
            auto mapIt = sIrCacheMap.find(oldestKey);
            if (mapIt != sIrCacheMap.end()) {
                sCurrentCacheBytes -= mapIt->second.byteSize;
                sIrCacheMap.erase(mapIt);
            }
            sIrCacheLruList.pop_back();
        }
        if (sCurrentCacheBytes + entrySize > budget) {
            return created; // still over after evicting everything → return uncached
        }

        sIrCacheLruList.push_front(key);
        sIrCacheMap[key] = SyntheticCacheEntry{created, entrySize, sIrCacheLruList.begin()};
        sCurrentCacheBytes += entrySize;
    }
    return created;
}

std::shared_ptr<const PreparedIr> PreparedIr::createCustom(
        double sampleRate, const float* irInterleaved, int frames, int channels, double targetRate) {
    if (!irInterleaved || frames <= 0 || channels < 1) return nullptr;

    // Cap numPartitions at 512 (BUG-005)
    constexpr int MAX_CUSTOM_PARTITIONS = 512;
    constexpr int MAX_CUSTOM_TAPS = MAX_CUSTOM_PARTITIONS * PARTITION_SIZE; // 262,144 samples

    const double effectiveTargetRate = (targetRate > 0.0) ? std::min(targetRate, 48000.0) : 48000.0;
    const double effectiveSrcRate = (sampleRate > 0.0) ? sampleRate : effectiveTargetRate;
    const double targetFramesDouble = static_cast<double>(frames) * (effectiveTargetRate / effectiveSrcRate);
    const int actualFrames = std::clamp(static_cast<int>(std::round(targetFramesDouble)), 1, MAX_CUSTOM_TAPS);

    std::vector<float> irL(actualFrames);
    std::vector<float> irR(actualFrames);

    if (actualFrames != frames || frames > MAX_CUSTOM_TAPS) {
        // High-order windowed-sinc anti-aliasing interpolation (>80dB stopband attenuation)
        const double step = static_cast<double>(frames) / static_cast<double>(actualFrames);
        const float fc = static_cast<float>(std::min(0.45, 0.45 / step)); // Normalized cutoff

        constexpr int FIR_TAPS = 63;
        constexpr int HALF_FIR = FIR_TAPS / 2;
        float firCoeffs[FIR_TAPS] = {};
        double coeffSum = 0.0;

        for (int k = 0; k < FIR_TAPS; ++k) {
            const int n = k - HALF_FIR;
            float sincVal = 1.0f;
            if (n != 0) {
                const float x = 2.0f * static_cast<float>(M_PI) * fc * static_cast<float>(n);
                sincVal = std::sin(x) / x;
            }
            const double w = 2.0 * M_PI * k / (FIR_TAPS - 1);
            const double win = 0.35875 - 0.48829 * std::cos(w) + 0.14128 * std::cos(2.0 * w) - 0.01168 * std::cos(3.0 * w);
            firCoeffs[k] = static_cast<float>(2.0f * fc * sincVal * win);
            coeffSum += firCoeffs[k];
        }

        if (std::abs(coeffSum) > 1e-6) {
            const float invSum = static_cast<float>(1.0 / coeffSum);
            for (int k = 0; k < FIR_TAPS; ++k) {
                firCoeffs[k] *= invSum;
            }
        }

        for (int i = 0; i < actualFrames; ++i) {
            const double srcCenter = i * step;
            const int centerIdx = static_cast<int>(std::round(srcCenter));

            float sumL = 0.0f;
            float sumR = 0.0f;

            for (int k = 0; k < FIR_TAPS; ++k) {
                const int sampleIdx = std::clamp(centerIdx + k - HALF_FIR, 0, frames - 1);
                const float l = irInterleaved[sampleIdx * channels];
                const float r = (channels > 1) ? irInterleaved[sampleIdx * channels + 1] : l;
                sumL += l * firCoeffs[k];
                sumR += r * firCoeffs[k];
            }

            irL[i] = sumL;
            irR[i] = sumR;
        }
    } else {
        for (int i = 0; i < actualFrames; ++i) {
            const float l = irInterleaved[i * channels];
            const float r = (channels > 1) ? irInterleaved[i * channels + 1] : l;
            irL[i] = l;
            irR[i] = r;
        }
    }

    auto created = create(irL.data(), irR.data(), actualFrames);
    if (!created) return nullptr;
    const_cast<PreparedIr*>(created.get())->createdSampleRate = static_cast<int>(std::round(effectiveTargetRate));

    // Apply dynamic budget & LRU eviction with Custom IR registry tracking (NEW-2)
    const size_t entrySize = static_cast<size_t>(created->totalTaps) * 12 +
                             static_cast<size_t>(created->numPartitions) * ConvolutionReverb::FFT_SIZE * 16;
    const size_t budget = sSyntheticCacheBudgetBytes.load();
    if (entrySize > budget) {
        return nullptr; // Exceeds entire budget
    }

    {
        CacheLockGuard lock(sIrCacheMutex);
        pruneExpiredCustomIrsLocked();

        // Evict synthetic LRU entries if needed
        while (sCurrentCacheBytes + entrySize > budget && !sIrCacheLruList.empty()) {
            const auto oldestKey = sIrCacheLruList.back();
            auto mapIt = sIrCacheMap.find(oldestKey);
            if (mapIt != sIrCacheMap.end()) {
                sCurrentCacheBytes -= mapIt->second.byteSize;
                sIrCacheMap.erase(mapIt);
            }
            sIrCacheLruList.pop_back();
        }

        if (sCurrentCacheBytes + entrySize > budget) {
            return created; // Usable but uncached instead of nullptr (consistent UX)
        }

        sCurrentCacheBytes += entrySize;
        sCustomIrRegistry.emplace_back(created, entrySize);
    }

    return created;
}

std::shared_ptr<const ConvolutionReverb::TrueStereoIr> ConvolutionReverb::createTrueStereoIr(
        double sourceRate, const float* irInterleaved, int frames, double targetRate) {
    if (!irInterleaved || frames <= 0) return nullptr;

    constexpr int MAX_CUSTOM_PARTITIONS = MAX_PREALLOC_PARTITIONS;
    constexpr int MAX_CUSTOM_TAPS = MAX_CUSTOM_PARTITIONS * PARTITION_SIZE;

    const double effectiveTargetRate = (targetRate > 0.0) ? std::min(targetRate, 48000.0) : 48000.0;
    const double effectiveSrcRate = (sourceRate > 0.0) ? sourceRate : effectiveTargetRate;
    const double targetFramesDouble = static_cast<double>(frames) * (effectiveTargetRate / effectiveSrcRate);
    int actualFrames = std::clamp(static_cast<int>(std::round(targetFramesDouble)), 1, MAX_CUSTOM_TAPS);

    auto ts = std::make_shared<TrueStereoIr>();
    ts->createdSampleRate = static_cast<int>(std::round(effectiveTargetRate));
    ts->irLL.resize(actualFrames);
    ts->irLR.resize(actualFrames);
    ts->irRL.resize(actualFrames);
    ts->irRR.resize(actualFrames);

    if (actualFrames != frames || frames > MAX_CUSTOM_TAPS) {
        const double step = static_cast<double>(frames) / static_cast<double>(actualFrames);
        const float fc = static_cast<float>(std::min(0.45, 0.45 / step));

        constexpr int FIR_TAPS = 63;
        constexpr int HALF_FIR = FIR_TAPS / 2;
        float firCoeffs[FIR_TAPS] = {};
        double coeffSum = 0.0;

        for (int k = 0; k < FIR_TAPS; ++k) {
            const int n = k - HALF_FIR;
            float sincVal = 1.0f;
            if (n != 0) {
                const float x = 2.0f * static_cast<float>(M_PI) * fc * static_cast<float>(n);
                sincVal = std::sin(x) / x;
            }
            const double w = 2.0 * M_PI * k / (FIR_TAPS - 1);
            const double win = 0.35875 - 0.48829 * std::cos(w) + 0.14128 * std::cos(2.0 * w) - 0.01168 * std::cos(3.0 * w);
            firCoeffs[k] = static_cast<float>(2.0f * fc * sincVal * win);
            coeffSum += firCoeffs[k];
        }
        if (std::abs(coeffSum) > 1e-6) {
            const float invSum = static_cast<float>(1.0 / coeffSum);
            for (int k = 0; k < FIR_TAPS; ++k) {
                firCoeffs[k] *= invSum;
            }
        }

        for (int i = 0; i < actualFrames; ++i) {
            const double srcCenter = i * step;
            const int centerIdx = static_cast<int>(std::round(srcCenter));
            float sumLL = 0.0f, sumLR = 0.0f, sumRL = 0.0f, sumRR = 0.0f;
            for (int k = 0; k < FIR_TAPS; ++k) {
                const int sampleIdx = std::clamp(centerIdx + k - HALF_FIR, 0, frames - 1);
                const int base = sampleIdx * 4;
                const float c = firCoeffs[k];
                sumLL += irInterleaved[base + 0] * c;
                sumLR += irInterleaved[base + 1] * c;
                sumRL += irInterleaved[base + 2] * c;
                sumRR += irInterleaved[base + 3] * c;
            }
            ts->irLL[i] = sumLL;
            ts->irLR[i] = sumLR;
            ts->irRL[i] = sumRL;
            ts->irRR[i] = sumRR;
        }
    } else {
        for (int i = 0; i < actualFrames; ++i) {
            const int base = i * 4;
            ts->irLL[i] = irInterleaved[base + 0];
            ts->irLR[i] = irInterleaved[base + 1];
            ts->irRL[i] = irInterleaved[base + 2];
            ts->irRR[i] = irInterleaved[base + 3];
        }
    }

    ts->totalTaps = actualFrames;
    if (actualFrames <= 1024) {
        ts->numPartitions = 0;
        return ts;
    }

    ts->numPartitions = (actualFrames + PARTITION_SIZE - 1) / PARTITION_SIZE;
    if (ts->numPartitions > MAX_PREALLOC_PARTITIONS) {
        ts->numPartitions = MAX_PREALLOC_PARTITIONS;
        actualFrames = MAX_PREALLOC_PARTITIONS * PARTITION_SIZE;
        ts->totalTaps = actualFrames;
        ts->irLL.resize(actualFrames);
        ts->irLR.resize(actualFrames);
        ts->irRL.resize(actualFrames);
        ts->irRR.resize(actualFrames);
        constexpr int TAPER_SAMPLES = 64;
        const int taperStart = std::max(0, actualFrames - TAPER_SAMPLES);
        const int actualTaper = actualFrames - taperStart;
        for (int i = 0; i < actualTaper; ++i) {
            const float ramp = 0.5f * (1.0f + std::cos(static_cast<float>(M_PI) * (i + 1) / static_cast<float>(actualTaper)));
            ts->irLL[taperStart + i] *= ramp;
            ts->irLR[taperStart + i] *= ramp;
            ts->irRL[taperStart + i] *= ramp;
            ts->irRR[taperStart + i] *= ramp;
        }
    }

    ts->irFreqLL.assign(ts->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));
    ts->irFreqLR.assign(ts->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));
    ts->irFreqRL.assign(ts->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));
    ts->irFreqRR.assign(ts->numPartitions, std::vector<FftUtil::Complex>(FFT_SIZE));

    std::vector<FftUtil::Complex> tbLL(FFT_SIZE), tbLR(FFT_SIZE), tbRL(FFT_SIZE), tbRR(FFT_SIZE);
    for (int p = 0; p < ts->numPartitions; ++p) {
        std::fill(tbLL.begin(), tbLL.end(), FftUtil::Complex(0.0f, 0.0f));
        std::fill(tbLR.begin(), tbLR.end(), FftUtil::Complex(0.0f, 0.0f));
        std::fill(tbRL.begin(), tbRL.end(), FftUtil::Complex(0.0f, 0.0f));
        std::fill(tbRR.begin(), tbRR.end(), FftUtil::Complex(0.0f, 0.0f));
        const int start = p * PARTITION_SIZE;
        const int count = std::min(PARTITION_SIZE, actualFrames - start);
        for (int i = 0; i < count; ++i) {
            tbLL[i] = FftUtil::Complex(ts->irLL[start + i], 0.0f);
            tbLR[i] = FftUtil::Complex(ts->irLR[start + i], 0.0f);
            tbRL[i] = FftUtil::Complex(ts->irRL[start + i], 0.0f);
            tbRR[i] = FftUtil::Complex(ts->irRR[start + i], 0.0f);
        }
        FftUtil::fft(tbLL);
        FftUtil::fft(tbLR);
        FftUtil::fft(tbRL);
        FftUtil::fft(tbRR);
        ts->irFreqLL[p] = tbLL;
        ts->irFreqLR[p] = tbLR;
        ts->irFreqRL[p] = tbRL;
        ts->irFreqRR[p] = tbRR;
    }

    return ts;
}

ConvolutionReverb::ConvolutionReverb() {
    retiredOverflow_.reserve(64);
    // Pre-allocate minimal working buffers (predelay, single partition, fftWork)
    predelayRingL_.assign(MAX_PREDELAY_SAMPLES, 0.0f);
    predelayRingR_.assign(MAX_PREDELAY_SAMPLES, 0.0f);
    predelayWritePos_ = 0;

    prevBlockL_.assign(PARTITION_SIZE, 0.0f);
    prevBlockR_.assign(PARTITION_SIZE, 0.0f);
    inputBlockL_.assign(PARTITION_SIZE, 0.0f);
    inputBlockR_.assign(PARTITION_SIZE, 0.0f);
    fftWorkL_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    fftWorkR_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    accumFreqL_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    accumFreqR_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    accumFreqL2_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    accumFreqR2_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    wetFifoWrite_ = 0;
    wetFifoRead_ = 0;
    wetFifoCount_ = 0;
    surroundDelayIdx_ = 0;
    for (auto& channel : surroundDelay_) {
        std::fill(std::begin(channel), std::end(channel), 0.0f);
    }

    // Lazy history partition allocation: inner buffers are grown on-demand up
    // to the active IR's numPartitions (capped at MAX_PREALLOC_PARTITIONS) on
    // the control thread. Existing slots never move, so the render thread can
    // keep reading [0, historyPartitionCount_) while capacity grows.
    historyPartitionCount_.store(0, std::memory_order_relaxed);
    directRingL_.assign(4096, 0.0f);
    directRingR_.assign(4096, 0.0f);
    dryDelayL_.assign(PARTITION_SIZE, 0.0f);
    dryDelayR_.assign(PARTITION_SIZE, 0.0f);
    dryDelayPos_ = 0;

    // FIX M-14: pre-allocate the native-rate dry delay used by the >48kHz path.
    hqDryL_.assign(MAX_HQ_DRY_DELAY, 0.0f);
    hqDryR_.assign(MAX_HQ_DRY_DELAY, 0.0f);
    hqDryPos_ = 0;

    targetEnabledMix_.store(0.0f, std::memory_order_relaxed);
    smoothedEnabledMix_ = 0.0f;
    irCrossfadeSamples_ = 0;
    irCrossfadeTotal_ = 0;
    retiredOverflow_.reserve(kMaxRetired * 4);

    ensureScratchCapacity(32768);
    reset();
}

// FIX M-15: the per-instance worker thread was dead code — processCore always
// convolves both channels inline (RT-safe), and workerJobReady_ was only ever
// set by the destructor to wake the thread so it could exit. Removed entirely.
ConvolutionReverb::~ConvolutionReverb() = default;

void ConvolutionReverb::pushWetFifo(float l, float r) {
    if (wetFifoCount_ >= WET_FIFO_SAMPLES) return;  // overrun: drop the newest
    wetFifoL_[wetFifoWrite_] = l;
    wetFifoR_[wetFifoWrite_] = r;
    wetFifoWrite_ = (wetFifoWrite_ + 1) % WET_FIFO_SAMPLES;
    ++wetFifoCount_;
}

bool ConvolutionReverb::popWetFifo(float& l, float& r) {
    if (wetFifoCount_ <= 0) return false;
    l = wetFifoL_[wetFifoRead_];
    r = wetFifoR_[wetFifoRead_];
    wetFifoRead_ = (wetFifoRead_ + 1) % WET_FIFO_SAMPLES;
    --wetFifoCount_;
    return true;
}

void ConvolutionReverb::accumulatePartitionLeft(
        const PreparedIr* ir, std::vector<FftUtil::Complex>& accum,
        int numPartitions) {
    if (!ir) return;
    const int allocated = historyPartitionCount_.load(std::memory_order_acquire);
    const int effectivePartitions = std::min(numPartitions, allocated);
    if (effectivePartitions <= 0 || allocated <= 0) return;
    // Item 8: the ring geometry is the FIXED MAX_PREALLOC_PARTITIONS stride, not
    // the current effective partition count. Growing `allocated` therefore keeps
    // every existing slot at the same logical history offset.
    constexpr int kRing = MAX_PREALLOC_PARTITIONS;
    if (historyHead_ < 0 || historyHead_ >= kRing) historyHead_ = 0;

    const auto& irFreqL = ir->irFreqL;
    std::fill(accum.begin(), accum.end(), FftUtil::Complex(0.0f, 0.0f));

    for (int p = 0; p < effectivePartitions; ++p) {
        int histIdx = historyHead_ - p;
        if (histIdx < 0) histIdx += kRing;

        const auto& inFreqL = inputHistoryFreqL_[histIdx];
        const auto& irBlockL = irFreqL[p];

#if defined(PULSR_HAS_NEON)
        const float* pInL = reinterpret_cast<const float*>(inFreqL.data());
        const float* pIrL = reinterpret_cast<const float*>(irBlockL.data());
        float* pAccL = reinterpret_cast<float*>(accum.data());

        for (int k = 0; k < FFT_SIZE; k += 4) {
            float32x4x2_t vInL = vld2q_f32(pInL + k * 2);
            float32x4x2_t vIrL = vld2q_f32(pIrL + k * 2);
            float32x4x2_t vAccL = vld2q_f32(pAccL + k * 2);

            vAccL.val[0] = vfmaq_f32(vAccL.val[0], vInL.val[0], vIrL.val[0]);
            vAccL.val[0] = vfmsq_f32(vAccL.val[0], vInL.val[1], vIrL.val[1]);
            vAccL.val[1] = vfmaq_f32(vAccL.val[1], vInL.val[0], vIrL.val[1]);
            vAccL.val[1] = vfmaq_f32(vAccL.val[1], vInL.val[1], vIrL.val[0]);
            vst2q_f32(pAccL + k * 2, vAccL);
        }
#elif defined(PULSR_HAS_SSE)
        const float* pInL = reinterpret_cast<const float*>(inFreqL.data());
        const float* pIrL = reinterpret_cast<const float*>(irBlockL.data());
        float* pAccL = reinterpret_cast<float*>(accum.data());
        const __m128 kSignMask = _mm_set_ps(0.0f, -0.0f, 0.0f, -0.0f);

        for (int k = 0; k < FFT_SIZE; k += 2) {
            __m128 vInL = _mm_loadu_ps(pInL + k * 2);
            __m128 vIrL = _mm_loadu_ps(pIrL + k * 2);
            __m128 vAccL = _mm_loadu_ps(pAccL + k * 2);

            __m128 vInL_rr = _mm_shuffle_ps(vInL, vInL, _MM_SHUFFLE(2, 2, 0, 0));
            __m128 vInL_ii = _mm_shuffle_ps(vInL, vInL, _MM_SHUFFLE(3, 3, 1, 1));
            __m128 vIrL_swap = _mm_shuffle_ps(vIrL, vIrL, _MM_SHUFFLE(2, 3, 0, 1));

            __m128 t1L = _mm_mul_ps(vInL_rr, vIrL);
            __m128 t2L = _mm_xor_ps(_mm_mul_ps(vInL_ii, vIrL_swap), kSignMask);
            vAccL = _mm_add_ps(vAccL, _mm_add_ps(t1L, t2L));
            _mm_storeu_ps(pAccL + k * 2, vAccL);
        }
#else
        for (int k = 0; k < FFT_SIZE; ++k) {
            accum[k] += inFreqL[k] * irBlockL[k];
        }
#endif
    }
}

void ConvolutionReverb::accumulatePartitionRight(
        const PreparedIr* ir, std::vector<FftUtil::Complex>& accum,
        int numPartitions) {
    if (!ir) return;
    const int allocated = historyPartitionCount_.load(std::memory_order_acquire);
    const int effectivePartitions = std::min(numPartitions, allocated);
    if (effectivePartitions <= 0 || allocated <= 0) return;
    // Item 8: fixed ring geometry (see accumulatePartitionLeft).
    constexpr int kRing = MAX_PREALLOC_PARTITIONS;
    if (historyHead_ < 0 || historyHead_ >= kRing) historyHead_ = 0;

    const auto& irFreqR = ir->irFreqR;
    std::fill(accum.begin(), accum.end(), FftUtil::Complex(0.0f, 0.0f));

    for (int p = 0; p < effectivePartitions; ++p) {
        int histIdx = historyHead_ - p;
        if (histIdx < 0) histIdx += kRing;

        const auto& inFreqR = inputHistoryFreqR_[histIdx];
        const auto& irBlockR = irFreqR[p];

#if defined(PULSR_HAS_NEON)
        const float* pInR = reinterpret_cast<const float*>(inFreqR.data());
        const float* pIrR = reinterpret_cast<const float*>(irBlockR.data());
        float* pAccR = reinterpret_cast<float*>(accum.data());

        for (int k = 0; k < FFT_SIZE; k += 4) {
            float32x4x2_t vInR = vld2q_f32(pInR + k * 2);
            float32x4x2_t vIrR = vld2q_f32(pIrR + k * 2);
            float32x4x2_t vAccR = vld2q_f32(pAccR + k * 2);

            vAccR.val[0] = vfmaq_f32(vAccR.val[0], vInR.val[0], vIrR.val[0]);
            vAccR.val[0] = vfmsq_f32(vAccR.val[0], vInR.val[1], vIrR.val[1]);
            vAccR.val[1] = vfmaq_f32(vAccR.val[1], vInR.val[0], vIrR.val[1]);
            vAccR.val[1] = vfmaq_f32(vAccR.val[1], vInR.val[1], vIrR.val[0]);
            vst2q_f32(pAccR + k * 2, vAccR);
        }
#elif defined(PULSR_HAS_SSE)
        const float* pInR = reinterpret_cast<const float*>(inFreqR.data());
        const float* pIrR = reinterpret_cast<const float*>(irBlockR.data());
        float* pAccR = reinterpret_cast<float*>(accum.data());
        const __m128 kSignMask = _mm_set_ps(0.0f, -0.0f, 0.0f, -0.0f);

        for (int k = 0; k < FFT_SIZE; k += 2) {
            __m128 vInR = _mm_loadu_ps(pInR + k * 2);
            __m128 vIrR = _mm_loadu_ps(pIrR + k * 2);
            __m128 vAccR = _mm_loadu_ps(pAccR + k * 2);

            __m128 vInR_rr = _mm_shuffle_ps(vInR, vInR, _MM_SHUFFLE(2, 2, 0, 0));
            __m128 vInR_ii = _mm_shuffle_ps(vInR, vInR, _MM_SHUFFLE(3, 3, 1, 1));
            __m128 vIrR_swap = _mm_shuffle_ps(vIrR, vIrR, _MM_SHUFFLE(2, 3, 0, 1));

            __m128 t1R = _mm_mul_ps(vInR_rr, vIrR);
            __m128 t2R = _mm_xor_ps(_mm_mul_ps(vInR_ii, vIrR_swap), kSignMask);
            vAccR = _mm_add_ps(vAccR, _mm_add_ps(t1R, t2R));
            _mm_storeu_ps(pAccR + k * 2, vAccR);
        }
#else
        for (int k = 0; k < FFT_SIZE; ++k) {
            accum[k] += inFreqR[k] * irBlockR[k];
        }
#endif
    }
}

void ConvolutionReverb::processLeftChannelPartition(int numPartitions) {
    if (!preparedIr_) return;
    const int allocated = historyPartitionCount_.load(std::memory_order_acquire);
    const int effectivePartitions = std::min(numPartitions, allocated);
    if (effectivePartitions <= 0 || allocated <= 0) return;
    // Item 8: fixed ring geometry (see accumulatePartitionLeft).
    constexpr int kRing = MAX_PREALLOC_PARTITIONS;
    if (historyHead_ < 0 || historyHead_ >= kRing) historyHead_ = 0;

    FftUtil::fft(fftWorkL_);
    inputHistoryFreqL_[historyHead_] = fftWorkL_;

    accumulatePartitionLeft(preparedIr_.get(), accumFreqL_, effectivePartitions);
    const bool crossfade =
        isIrCrossfadeActive() && crossfadeIr_ &&
        crossfadeIr_->numPartitions > 0;
    if (crossfade) {
        accumulatePartitionLeft(crossfadeIr_.get(), accumFreqL2_,
                                crossfadeIr_->numPartitions);
        FftUtil::fft(accumFreqL2_, true);
    }
    FftUtil::fft(accumFreqL_, true);
}

void ConvolutionReverb::processRightChannelPartition(int numPartitions) {
    if (!preparedIr_) return;
    const int allocated = historyPartitionCount_.load(std::memory_order_acquire);
    const int effectivePartitions = std::min(numPartitions, allocated);
    if (effectivePartitions <= 0 || allocated <= 0) return;
    // Item 8: fixed ring geometry (see accumulatePartitionLeft).
    constexpr int kRing = MAX_PREALLOC_PARTITIONS;
    if (historyHead_ < 0 || historyHead_ >= kRing) historyHead_ = 0;

    FftUtil::fft(fftWorkR_);
    inputHistoryFreqR_[historyHead_] = fftWorkR_;

    accumulatePartitionRight(preparedIr_.get(), accumFreqR_, effectivePartitions);
    const bool crossfade =
        isIrCrossfadeActive() && crossfadeIr_ &&
        crossfadeIr_->numPartitions > 0;
    if (crossfade) {
        accumulatePartitionRight(crossfadeIr_.get(), accumFreqR2_,
                                 crossfadeIr_->numPartitions);
        FftUtil::fft(accumFreqR2_, true);
    }
    FftUtil::fft(accumFreqR_, true);
}

void ConvolutionReverb::accumulateComplexSpectrum(
        const std::vector<FftUtil::Complex>& inFreq,
        const std::vector<FftUtil::Complex>& irBlock,
        std::vector<FftUtil::Complex>& accum) {
#if defined(PULSR_HAS_NEON)
    const float* pIn = reinterpret_cast<const float*>(inFreq.data());
    const float* pIr = reinterpret_cast<const float*>(irBlock.data());
    float* pAcc = reinterpret_cast<float*>(accum.data());
    for (int k = 0; k < FFT_SIZE; k += 4) {
        float32x4x2_t vIn = vld2q_f32(pIn + k * 2);
        float32x4x2_t vIr = vld2q_f32(pIr + k * 2);
        float32x4x2_t vAcc = vld2q_f32(pAcc + k * 2);
        vAcc.val[0] = vfmaq_f32(vAcc.val[0], vIn.val[0], vIr.val[0]);
        vAcc.val[0] = vfmsq_f32(vAcc.val[0], vIn.val[1], vIr.val[1]);
        vAcc.val[1] = vfmaq_f32(vAcc.val[1], vIn.val[0], vIr.val[1]);
        vAcc.val[1] = vfmaq_f32(vAcc.val[1], vIn.val[1], vIr.val[0]);
        vst2q_f32(pAcc + k * 2, vAcc);
    }
#elif defined(PULSR_HAS_SSE)
    const float* pIn = reinterpret_cast<const float*>(inFreq.data());
    const float* pIr = reinterpret_cast<const float*>(irBlock.data());
    float* pAcc = reinterpret_cast<float*>(accum.data());
    const __m128 kSignMask = _mm_set_ps(0.0f, -0.0f, 0.0f, -0.0f);
    for (int k = 0; k < FFT_SIZE; k += 2) {
        __m128 vIn = _mm_loadu_ps(pIn + k * 2);
        __m128 vIr = _mm_loadu_ps(pIr + k * 2);
        __m128 vAcc = _mm_loadu_ps(pAcc + k * 2);
        __m128 vIn_rr = _mm_shuffle_ps(vIn, vIn, _MM_SHUFFLE(2, 2, 0, 0));
        __m128 vIn_ii = _mm_shuffle_ps(vIn, vIn, _MM_SHUFFLE(3, 3, 1, 1));
        __m128 vIr_swap = _mm_shuffle_ps(vIr, vIr, _MM_SHUFFLE(2, 3, 0, 1));
        __m128 t1 = _mm_mul_ps(vIn_rr, vIr);
        __m128 t2 = _mm_xor_ps(_mm_mul_ps(vIn_ii, vIr_swap), kSignMask);
        vAcc = _mm_add_ps(vAcc, _mm_add_ps(t1, t2));
        _mm_storeu_ps(pAcc + k * 2, vAcc);
    }
#else
    for (int k = 0; k < FFT_SIZE; ++k) {
        accum[k] += inFreq[k] * irBlock[k];
    }
#endif
}

void ConvolutionReverb::processTrueStereoPartition(int numPartitions) {
    const TrueStereoIr* ts = trueStereoIr_.get();
    if (!ts || ts->numPartitions <= 0) return;
    const int allocated = historyPartitionCount_.load(std::memory_order_acquire);
    const int effectivePartitions = std::min(numPartitions, std::min(ts->numPartitions, allocated));
    if (effectivePartitions <= 0 || allocated <= 0) return;
    constexpr int kRing = MAX_PREALLOC_PARTITIONS;
    if (historyHead_ < 0 || historyHead_ >= kRing) historyHead_ = 0;

    // Both input channel spectra must be stored before cross-channel matrix accumulation.
    FftUtil::fft(fftWorkL_);
    inputHistoryFreqL_[historyHead_] = fftWorkL_;
    FftUtil::fft(fftWorkR_);
    inputHistoryFreqR_[historyHead_] = fftWorkR_;

    std::fill(accumFreqL_.begin(), accumFreqL_.end(), FftUtil::Complex(0.0f, 0.0f));
    std::fill(accumFreqR_.begin(), accumFreqR_.end(), FftUtil::Complex(0.0f, 0.0f));

    for (int p = 0; p < effectivePartitions; ++p) {
        int histIdx = historyHead_ - p;
        if (histIdx < 0) histIdx += kRing;
        const auto& inFreqL = inputHistoryFreqL_[histIdx];
        const auto& inFreqR = inputHistoryFreqR_[histIdx];

        // True-Stereo matrix: outL = inL*LL + inR*RL, outR = inL*LR + inR*RR
        accumulateComplexSpectrum(inFreqL, ts->irFreqLL[p], accumFreqL_);
        accumulateComplexSpectrum(inFreqR, ts->irFreqRL[p], accumFreqL_);
        accumulateComplexSpectrum(inFreqL, ts->irFreqLR[p], accumFreqR_);
        accumulateComplexSpectrum(inFreqR, ts->irFreqRR[p], accumFreqR_);
    }

    const bool crossfade =
        isIrCrossfadeActive() && crossfadeIr_ &&
        crossfadeIr_->numPartitions > 0;
    if (crossfade) {
        accumulatePartitionLeft(crossfadeIr_.get(), accumFreqL2_, crossfadeIr_->numPartitions);
        accumulatePartitionRight(crossfadeIr_.get(), accumFreqR2_, crossfadeIr_->numPartitions);
        FftUtil::fft(accumFreqL2_, true);
        FftUtil::fft(accumFreqR2_, true);
    }
    FftUtil::fft(accumFreqL_, true);
    FftUtil::fft(accumFreqR_, true);
}

void ConvolutionReverb::drainRetiredIrs() {
    std::vector<std::shared_ptr<const PreparedIr>> overflowBatch;
    {
        std::lock_guard<std::mutex> drainLock(drainMutex_);
        int tail = retiredTail_.load(std::memory_order_relaxed);
        while (tail != retiredHead_.load(std::memory_order_acquire)) {
            retiredRing_[tail].reset();
            tail = (tail + 1) % kMaxRetired;
        }
        retiredTail_.store(tail, std::memory_order_release);

        // Item 7: always empty the render-thread emergency stash.
        if (!emergencyLock_.test_and_set(std::memory_order_acquire)) {
            for (int i = 0; i < kMaxEmergencyRetained; ++i) {
                emergencyIr_[i].reset();
            }
            emergencyLock_.clear(std::memory_order_release);
        }

        std::lock_guard<std::mutex> ovLock(overflowMutex_);
        if (!retiredOverflow_.empty()) {
            overflowBatch.swap(retiredOverflow_);
            retiredOverflow_.reserve(kMaxRetired * 4);
        }
    }
    overflowBatch.clear();
}

void ConvolutionReverb::ensurePredelayCapacity() {
    // Fixed max capacity (153,600) pre-allocated in constructor (Sr up to 768kHz * 0.200).
    // Real-time audio thread never re-allocates.
    const int requiredCap = std::max(4096, static_cast<int>(coreRate_ * 0.150) + 16);
    if (static_cast<int>(predelayRingL_.size()) < requiredCap) {
        predelayRingL_.assign(MAX_PREDELAY_SAMPLES, 0.0f);
        predelayRingR_.assign(MAX_PREDELAY_SAMPLES, 0.0f);
    }
}

void ConvolutionReverb::prepareForBlockSize(int maxFrames) {
    ensureScratchCapacity(maxFrames * 4);
}

void ConvolutionReverb::ensureScratchCapacity(int frames) {
    const int req = std::max(frames, 32768);
    if (static_cast<int>(scratchInL_.size()) < req) {
        scratchInL_.resize(req, 0.0f);
        scratchInR_.resize(req, 0.0f);
        scratchOutL_.resize(req, 0.0f);
        scratchOutR_.resize(req, 0.0f);
        resampleInL_.resize(req, 0.0f);
        resampleInR_.resize(req, 0.0f);
        resampleWetL_.resize(req, 0.0f);
        resampleWetR_.resize(req, 0.0f);
        resampleOutL_.resize(req, 0.0f);
        resampleOutR_.resize(req, 0.0f);
    }
}

void ConvolutionReverb::setSampleRate(double sampleRate, bool updateIr) {
    if (sampleRate <= 0.0 || std::abs(sampleRate_ - sampleRate) < 1.0) return;
    sampleRate_ = sampleRate;
    coreRate_ = std::min(sampleRate_, 48000.0);
    setPredelay(predelayMs_);
    ensurePredelayCapacity();

    if (sampleRate_ > 48000.0) {
        wetInResampler_.setRates(sampleRate_, coreRate_);
        wetInResampler_.setEnabled(true);
        wetInResampler_.reset();
        wetOutResampler_.setRates(coreRate_, sampleRate_);
        wetOutResampler_.setEnabled(true);
        wetOutResampler_.reset();
    } else {
        wetInResampler_.setEnabled(false);
        wetInResampler_.reset();
        wetOutResampler_.setEnabled(false);
        wetOutResampler_.reset();
    }

    // FIX M-14: the native-referred latency depends on sampleRate_/coreRate_ and
    // the resampler enable state set just above, so refresh it on every rate
    // change (even when the IR itself is not regenerated below).
    updateReverbLatency();

    if (!updateIr) return; // RT-safe path: defer IR swap to applyParams

    // A2 (B-05): Regenerate prepared IR for non-custom presets if not matching effective core rate
    if (preset_ != ReverbPreset::Custom) {
        if (!preparedIr_ || preparedIr_->createdSampleRate != static_cast<int>(std::round(coreRate_))) {
            updatePreparedIr();
        }
    } else if (!rawCustomIr_.empty()) {
        if (!preparedIr_ || preparedIr_->createdSampleRate != static_cast<int>(std::round(coreRate_))) {
            if (rawCustomChannels_ == 4) {
                auto tsIr = createTrueStereoIr(rawCustomSampleRate_, rawCustomIr_.data(), rawCustomFrames_, coreRate_);
                if (tsIr) {
                    auto customIr = PreparedIr::create(tsIr->irLL.data(), tsIr->irRR.data(), tsIr->totalTaps);
                    if (customIr) {
                        const_cast<PreparedIr*>(customIr.get())->createdSampleRate = tsIr->createdSampleRate;
                        trueStereoIr_ = std::move(tsIr);
                        setPreparedIrPtr(customIr);
                        preparePartitions();
                    }
                }
            } else {
                trueStereoIr_.reset();
                auto customIr = PreparedIr::createCustom(
                    rawCustomSampleRate_, rawCustomIr_.data(), rawCustomFrames_, rawCustomChannels_, coreRate_);
                if (customIr) {
                    setPreparedIrPtr(customIr);
                    preparePartitions();
                }
            }
        }
    }
}

void ConvolutionReverb::setPreset(ReverbPreset preset) {
    preset_ = preset;
    updatePreparedIr();
}

void ConvolutionReverb::updatePreparedIr() {
    if (preset_ == ReverbPreset::Custom) return;
    trueStereoIr_.reset();
    coreRate_ = std::min(sampleRate_, 48000.0);
    setPreparedIrPtr(PreparedIr::createSynthetic(coreRate_, static_cast<int>(preset_), static_cast<float>(damping_)));
    preparePartitions();
}

void ConvolutionReverb::ensurePartitionCapacity(int numPartitions) {
    if (numPartitions <= 0) return;
    const int targetPartitions = std::min(numPartitions, MAX_PREALLOC_PARTITIONS);

    // Item 8: the ring is allocated once, in full, and never addressed against a
    // different modulus afterwards. `historyPartitionCount_` only bounds how many
    // partitions the accumulator reads, so raising it for a longer IR can never
    // reinterpret an existing slot. The cost is the fixed 512-slot ring
    // (512 * FFT_SIZE * 2 channels * 8 bytes = ~8 MB), allocated the first time a
    // partitioned IR is prepared and never on the render thread.
    if (!historyRingAllocated_) {
        for (int p = 0; p < kHistoryRingSlots; ++p) {
            inputHistoryFreqL_[p].assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
            inputHistoryFreqR_[p].assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
        }
        historyRingAllocated_ = true;
        historyHead_ = 0;
    }

    const int currentPartitions = historyPartitionCount_.load(std::memory_order_acquire);
    if (currentPartitions >= targetPartitions) return;
    historyPartitionCount_.store(targetPartitions, std::memory_order_release);
}

size_t ConvolutionReverb::getHistoryAllocatedBytes() const {
    // Item 8: report the real ring footprint (fixed slots), not the effective
    // partition count, so the fixed-stride trade-off stays visible.
    if (!historyRingAllocated_) return 0;
    size_t bytes = 0;
    for (int p = 0; p < kHistoryRingSlots; ++p) {
        bytes += inputHistoryFreqL_[p].capacity() * sizeof(FftUtil::Complex) + sizeof(inputHistoryFreqL_[p]);
        bytes += inputHistoryFreqR_[p].capacity() * sizeof(FftUtil::Complex) + sizeof(inputHistoryFreqR_[p]);
    }
    return bytes;
}

size_t ConvolutionReverb::getRetiredPendingCount() const {
    std::lock_guard<std::mutex> drainLock(drainMutex_);
    size_t pending = 0;
    int tail = retiredTail_.load(std::memory_order_acquire);
    const int head = retiredHead_.load(std::memory_order_acquire);
    while (tail != head) {
        if (retiredRing_[tail]) ++pending;
        tail = (tail + 1) % kMaxRetired;
    }
    {
        std::lock_guard<std::mutex> ovLock(overflowMutex_);
        pending += retiredOverflow_.size();
    }
    // The emergency slots are written by the render thread under emergencyLock_, so
    // read them only while holding the same guard (a diagnostic must not race the
    // shared_ptr swap).
    if (!emergencyLock_.test_and_set(std::memory_order_acquire)) {
        for (int i = 0; i < kMaxEmergencyRetained; ++i) {
            if (emergencyIr_[i]) ++pending;
        }
        emergencyLock_.clear(std::memory_order_release);
    }
    return pending;
}

void ConvolutionReverb::retireIr(std::shared_ptr<const PreparedIr> ir) {
    if (!ir) return;
    const int head = retiredHead_.load(std::memory_order_relaxed);
    const int nextHead = (head + 1) % kMaxRetired;
    if (nextHead != retiredTail_.load(std::memory_order_acquire) &&
        !retiredRing_[head]) {
        retiredRing_[head] = std::move(ir);
        retiredHead_.store(nextHead, std::memory_order_release);
        return;
    }
    // Ring full: defer to the control-thread overflow vector. Item 7: the
    // render thread must never take overflowMutex_ unconditionally, so this is a
    // try_lock only.
    {
        std::unique_lock<std::mutex> lock(overflowMutex_, std::try_to_lock);
        if (lock.owns_lock() && retiredOverflow_.size() < retiredOverflow_.capacity()) {
            retiredOverflow_.push_back(std::move(ir));
            return;
        }
    }
    // Item 7 fallback: stash into the bounded emergency pair that
    // drainRetiredIrs() always empties. The guard is only a few instructions
    // around the two shared_ptr swaps; it never waits on the control thread.
    if (!emergencyLock_.test_and_set(std::memory_order_acquire)) {
        for (int i = 0; i < kMaxEmergencyRetained; ++i) {
            if (!emergencyIr_[i]) {
                emergencyIr_[i] = std::move(ir);
                emergencyLock_.clear(std::memory_order_release);
                return;
            }
        }
        emergencyLock_.clear(std::memory_order_release);
    }
    // Both emergency slots are occupied. Second bounded attempt on the overflow
    // (the control thread only holds it for a pointer swap), and as the final
    // act retain the NEWEST pointer in slot 0 by displacing the old entry into
    // that same vector. Retention bound stays kMaxRetired + overflow + 2; the
    // displaced IR is the only object that can be released here, and only if the
    // control thread has not drained 512 ring slots + the overflow + both
    // emergency slots (it drains on every telemetry block).
    {
        std::unique_lock<std::mutex> lock(overflowMutex_, std::try_to_lock);
        if (lock.owns_lock() && retiredOverflow_.size() < retiredOverflow_.capacity()) {
            retiredOverflow_.push_back(std::move(ir));
            return;
        }
    }
    if (!emergencyLock_.test_and_set(std::memory_order_acquire)) {
        emergencyIr_[0] = std::move(ir);
        emergencyLock_.clear(std::memory_order_release);
    }
}

void ConvolutionReverb::advanceIrCrossfade() {
    if (irCrossfadeTotal_ <= 0) return;
    ++irCrossfadeSamples_;
    if (irCrossfadeSamples_ >= irCrossfadeTotal_) {
        // The cosine blend has fully reached the new kernel: retire the old IR
        // and stop the dual-partition evaluation immediately instead of
        // continuing to compute a weighted branch that is already silent.
        irCrossfadeTotal_ = 0;
        irCrossfadeSamples_ = 0;
        retireIr(std::move(crossfadeIr_));
    }
}

void ConvolutionReverb::setPreparedIrPtr(std::shared_ptr<const PreparedIr> ir) {
    if (ir && ir->numPartitions > 0) {
        ensurePartitionCapacity(ir->numPartitions);
    }
    const bool liveWetPath =
        targetEnabledMix_.load(std::memory_order_relaxed) > 1e-4f;
    const bool samePartitionMode =
        preparedIr_ && ir &&
        ((preparedIr_->numPartitions > 0) == (ir->numPartitions > 0));
    if (preparedIr_ && ir && preparedIr_.get() != ir.get() && liveWetPath &&
        samePartitionMode) {
        // Swap under a live wet path: keep the old kernel and run both for a
        // short cosine crossfade so preset/IR changes cannot click. Cross-mode
        // swaps (direct <-> partitioned) change the wet latency itself and are
        // not blended.
        retireIr(std::move(crossfadeIr_));
        crossfadeIr_ = preparedIr_;
        // The convolution runs at core rate for >48 kHz streams.
        const double fadeRate = (sampleRate_ > 48000.0) ? coreRate_ : sampleRate_;
        irCrossfadeTotal_ = std::max(
            1, static_cast<int>(fadeRate * 0.015));  // 15 ms
        irCrossfadeSamples_ = 0;
    } else {
        retireIr(std::move(crossfadeIr_));
        irCrossfadeTotal_ = 0;
        irCrossfadeSamples_ = 0;
    }
    retireIr(std::move(preparedIr_));
    preparedIr_ = std::move(ir);
    updateReverbLatency();
}

void ConvolutionReverb::updateReverbLatency() {
    // FIX M-14: report the latency the reverb actually introduces, in native
    // frames. The overlap-save core adds one PARTITION_SIZE of latency (0 for the
    // direct <=1024-tap path) at the CORE rate. For >48kHz the wet signal is
    // down-resampled to the 48k core and up-resampled back, so the core block
    // and the wet-OUT resampler both run at the core rate and scale up to native
    // by srScale; the wet-IN resampler consumes native samples so its group
    // delay is already native. getLatencyFrames() reports the kernel half-width
    // (HALF_TAPS) in input samples, or 0 when the resampler is linear/bypassed.
    // The dominant, exact term is coreBlockLatency*srScale; the resampler terms
    // are the (smaller) measured group delays. The <=48k reporting is unchanged.
    const int coreBlockLatency =
        (preparedIr_ && preparedIr_->numPartitions > 0) ? PARTITION_SIZE : 0;
    int nativeLatency = coreBlockLatency;
    if (sampleRate_ > 48000.0 && coreRate_ > 0.0) {
        const double srScale = sampleRate_ / coreRate_;
        nativeLatency = wetInResampler_.getLatencyFrames()
            + static_cast<int>(std::lround(
                (coreBlockLatency + wetOutResampler_.getLatencyFrames()) * srScale));
    }
    reverbLatencyFrames_.store(nativeLatency, std::memory_order_relaxed);
}

void ConvolutionReverb::setWetDry(double wet) {
    targetWet_ = std::clamp(wet, 0.0, 1.0);
    smoothedWet_ = targetWet_;
}

void ConvolutionReverb::setPredelay(double predelayMs) {
    predelayMs_ = std::clamp(predelayMs, 0.0, 150.0);
    targetPredelaySamples_ = static_cast<float>(predelayMs_ * 0.001 * coreRate_);
}

void ConvolutionReverb::setDamping(double damping) {
    damping_ = std::clamp(damping, 0.0, 1.0);
    updatePreparedIr();
}

void ConvolutionReverb::applyParams(const ReverbParamSet& params) {
    setEnabled(params.enabled);
    targetWet_ = std::clamp(params.wetDry, 0.0, 1.0);
    setPredelay(params.predelayMs);
    damping_ = std::clamp(params.damping, 0.0, 1.0);
    setCrossChannel(params.crossChannel);

    // BUG-001 / [A1]: Audio-thread RT safety:
    // If preparedIr is provided, apply it. If null, DO NOT allocate or lock cache on audio thread.
    if (params.preparedIr) {
        if (params.preparedIr != preparedIr_) {
            trueStereoIr_.reset();
            setPreparedIrPtr(params.preparedIr);
            preset_ = static_cast<ReverbPreset>(params.preset);
            preparePartitions();
        }
    } else if (params.preset == static_cast<int>(ReverbPreset::Custom)) {
        // N3: If custom preset is requested without an IR, clear the stale IR so it plays dry
        if (preparedIr_ != nullptr) {
            trueStereoIr_.reset();
            setPreparedIrPtr(nullptr);
            preset_ = ReverbPreset::Custom;
            preparePartitions();
        }
    }
}

bool ConvolutionReverb::loadCustomIR(const float* irInterleaved, int frames, int channels, double irSampleRate) {
    if (!irInterleaved || frames <= 0 || channels < 1) return false;
    coreRate_ = std::min(sampleRate_, 48000.0);
    const double sourceRate = (irSampleRate > 0.0) ? irSampleRate : sampleRate_;

    rawCustomIr_.assign(irInterleaved, irInterleaved + static_cast<size_t>(frames) * channels);
    rawCustomFrames_ = frames;
    rawCustomChannels_ = channels;
    rawCustomSampleRate_ = sourceRate;

    if (channels == 4) {
        auto tsIr = createTrueStereoIr(sourceRate, irInterleaved, frames, coreRate_);
        if (!tsIr) return false;
        auto customIr = PreparedIr::create(tsIr->irLL.data(), tsIr->irRR.data(), tsIr->totalTaps);
        if (!customIr) return false;
        const_cast<PreparedIr*>(customIr.get())->createdSampleRate = tsIr->createdSampleRate;

        trueStereoIr_ = std::move(tsIr);
        setPreparedIrPtr(customIr);
        preset_ = ReverbPreset::Custom;
        preparePartitions();
        return true;
    }

    trueStereoIr_.reset();
    auto customIr = PreparedIr::createCustom(sourceRate, irInterleaved, frames, channels, coreRate_);
    if (!customIr) return false;

    setPreparedIrPtr(customIr);
    preset_ = ReverbPreset::Custom;
    preparePartitions();
    return true;
}

void ConvolutionReverb::preparePartitions() {
    if (!preparedIr_) return;

    if (preparedIr_->numPartitions == 0) {
        const int ringSize = preparedIr_->totalTaps * 2 + 16;
        bool ringCleared = false;
        if (static_cast<int>(directRingL_.size()) < ringSize) {
            directRingL_.resize(ringSize, 0.0f);
            directRingR_.resize(ringSize, 0.0f);
            directPos_ = 0;
            std::fill(directRingL_.begin(), directRingL_.end(), 0.0f);
            std::fill(directRingR_.begin(), directRingR_.end(), 0.0f);
            ringCleared = true;
        }
        if (!ringCleared &&
            (preparedIr_->totalTaps < lastDirectTaps_ ||
             (preparedIr_->totalTaps > 0 && directPos_ >= preparedIr_->totalTaps))) {
            directPos_ = 0;
            std::fill(directRingL_.begin(), directRingL_.end(), 0.0f);
            std::fill(directRingR_.begin(), directRingR_.end(), 0.0f);
        }
        lastDirectTaps_ = preparedIr_->totalTaps;
        return;
    }
    lastDirectTaps_ = 0;

    // B-06: RT-alloc guard — cap effective partitions to preallocated max (2048) to avoid
    // unbounded allocation on the audio thread.
    if (preparedIr_->numPartitions > MAX_PREALLOC_PARTITIONS) {
#if defined(__ANDROID__)
        __android_log_print(ANDROID_LOG_WARN, "ConvolutionReverb",
            "IR partitions (%d) exceed MAX_PREALLOC_PARTITIONS (%d); tail truncated for RT safety",
            preparedIr_->numPartitions, MAX_PREALLOC_PARTITIONS);
#endif
    }

    ensurePartitionCapacity(preparedIr_->numPartitions);

    // Preserving active audio buffers (inputBlock, prevBlock, accumFreq) during live playback
    // ensures seamless, click-free continuity across IR preset switches.
    // Item 8: the head is bounded by the fixed ring, never by the effective count.
    if (historyHead_ < 0 || historyHead_ >= kHistoryRingSlots) {
        historyHead_ = 0;
    }
}

void ConvolutionReverb::reset() {
    ensurePredelayCapacity();
    ensureScratchCapacity(32768);
    std::fill(predelayRingL_.begin(), predelayRingL_.end(), 0.0f);
    std::fill(predelayRingR_.begin(), predelayRingR_.end(), 0.0f);
    predelayWritePos_ = 0;
    smoothedPredelaySamples_ = targetPredelaySamples_;
    smoothedWet_ = targetWet_;
    smoothedEnabledMix_ = targetEnabledMix_.load(std::memory_order_relaxed);
    irCrossfadeSamples_ = 0;
    irCrossfadeTotal_ = 0;
    retireIr(std::move(crossfadeIr_));
    std::fill(accumFreqL2_.begin(), accumFreqL2_.end(), FftUtil::Complex(0.0f, 0.0f));
    std::fill(accumFreqR2_.begin(), accumFreqR2_.end(), FftUtil::Complex(0.0f, 0.0f));
    wetFifoWrite_ = 0;
    wetFifoRead_ = 0;
    wetFifoCount_ = 0;
    surroundDelayIdx_ = 0;
    for (auto& channel : surroundDelay_) {
        std::fill(std::begin(channel), std::end(channel), 0.0f);
    }

    wetInResampler_.reset();
    wetOutResampler_.reset();

    if (!preparedIr_) return;

    if (preparedIr_->numPartitions == 0) {
        std::fill(directRingL_.begin(), directRingL_.end(), 0.0f);
        std::fill(directRingR_.begin(), directRingR_.end(), 0.0f);
        directPos_ = 0;
    } else {
        std::fill(prevBlockL_.begin(), prevBlockL_.end(), 0.0f);
        std::fill(prevBlockR_.begin(), prevBlockR_.end(), 0.0f);
        std::fill(inputBlockL_.begin(), inputBlockL_.end(), 0.0f);
        std::fill(inputBlockR_.begin(), inputBlockR_.end(), 0.0f);
        const int ringSlots = historyRingAllocated_ ? kHistoryRingSlots : 0;
        for (int p = 0; p < ringSlots; ++p) {
            std::fill(inputHistoryFreqL_[p].begin(), inputHistoryFreqL_[p].end(), FftUtil::Complex(0.0f, 0.0f));
            std::fill(inputHistoryFreqR_[p].begin(), inputHistoryFreqR_[p].end(), FftUtil::Complex(0.0f, 0.0f));
        }
        std::fill(accumFreqL_.begin(), accumFreqL_.end(), FftUtil::Complex(0.0f, 0.0f));
        std::fill(accumFreqR_.begin(), accumFreqR_.end(), FftUtil::Complex(0.0f, 0.0f));
        inputBlockPos_ = 0;
        historyHead_ = 0;
    }
    std::fill(dryDelayL_.begin(), dryDelayL_.end(), 0.0f);
    std::fill(dryDelayR_.begin(), dryDelayR_.end(), 0.0f);
    dryDelayPos_ = 0;
    // FIX M-14: clear the native-rate dry delay used by the >48kHz path.
    std::fill(hqDryL_.begin(), hqDryL_.end(), 0.0f);
    std::fill(hqDryR_.begin(), hqDryR_.end(), 0.0f);
    hqDryPos_ = 0;
}

void ConvolutionReverb::process(const float* inL, const float* inR, float* outL, float* outR, int frames) {
    // FIX M-24: flush denormals to zero for the whole reverb block (restored on
    // return via RAII). Covers the FFT overlap-add accumulators whose fading
    // tail would otherwise spill denormals into recursive downstream stages.
    DenormalFlushGuard denormGuard;

    if (!preparedIr_ || preparedIr_->totalTaps == 0 || frames <= 0) {
        if (inL != outL) std::memcpy(outL, inL, frames * sizeof(float));
        if (inR != outR) std::memcpy(outR, inR, frames * sizeof(float));
        return;
    }

    const float targetMix = targetEnabledMix_.load(std::memory_order_relaxed);
    if (!isRamping() && targetMix < 1e-4f) {
        smoothedEnabledMix_ = 0.0f;
        if (inL != outL) std::memcpy(outL, inL, frames * sizeof(float));
        if (inR != outR) std::memcpy(outR, inR, frames * sizeof(float));
        return;
    }

    // When enabling from cold bypass, zero the dry delay line so delayedDry starts clean
    if (smoothedEnabledMix_ < 1e-4f && targetMix > 1e-4f) {
        std::fill(std::begin(dryDelayL_), std::end(dryDelayL_), 0.0f);
        std::fill(std::begin(dryDelayR_), std::end(dryDelayR_), 0.0f);
        dryDelayPos_ = 0;
        // FIX M-14: prime the >48kHz native dry delay the same way.
        if (sampleRate_ > 48000.0) {
            std::fill(hqDryL_.begin(), hqDryL_.end(), 0.0f);
            std::fill(hqDryR_.begin(), hqDryR_.end(), 0.0f);
            hqDryPos_ = 0;
        }
        // Surround alignment delay belongs to the previous session too.
        for (auto& channel : surroundDelay_) {
            std::fill(std::begin(channel), std::end(channel), 0.0f);
        }
        surroundDelayIdx_ = 0;
        wetFifoWrite_ = 0;
        wetFifoRead_ = 0;
        wetFifoCount_ = 0;
    }

    const float startMix = smoothedEnabledMix_;
    const double mixSmoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * 0.035));
    smoothedEnabledMix_ += static_cast<float>(mixSmoothFactor * (targetMix - smoothedEnabledMix_));
    if (std::abs(smoothedEnabledMix_ - targetMix) < 1e-4f) {
        smoothedEnabledMix_ = targetMix;
    }
    const float endMix = smoothedEnabledMix_;
    const float mixStep = (frames > 0) ? ((endMix - startMix) / frames) : 0.0f;

    const double startWet = smoothedWet_;
    const double wetSmoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * 0.025));
    smoothedWet_ += wetSmoothFactor * (targetWet_ - smoothedWet_);
    const double endWet = smoothedWet_;
    const double wetStep = (frames > 0) ? ((endWet - startWet) / frames) : 0.0;

    if (sampleRate_ <= 48000.0) {
        processCore(inL, inR, outL, outR, frames, startMix, mixStep, startWet, wetStep);
        return;
    }

    // High sample rates (>48kHz): stream pure wet reverberation path through 48kHz core
    if (frames > static_cast<int>(scratchInL_.size())) {
        // Safety guard: preallocated capacity exceeded, fallback to dry
        if (inL != outL) std::memcpy(outL, inL, frames * sizeof(float));
        if (inR != outR) std::memcpy(outR, inR, frames * sizeof(float));
        return;
    }

    // 1. Resample wet input down to 48kHz core
    const float* inPlanar[2] = { inL, inR };
    float* inResampled[2] = { resampleInL_.data(), resampleInR_.data() };
    int coreCapacity = static_cast<int>(resampleInL_.size());
    int coreFrames = wetInResampler_.processPlanar(inPlanar, inResampled, frames, 2, coreCapacity);

    // 2. Process core convolution at 48kHz with pure wet output (pure wet: startMix=1, mixStep=0, startWet=1, wetStep=0)
    if (coreFrames > 0) {
        processCore(resampleInL_.data(), resampleInR_.data(), resampleWetL_.data(), resampleWetR_.data(), coreFrames, 1.0f, 0.0f, 1.0, 0.0);
    }

    // 3. Resample wet output back up to source sample rate
    const float* wetPlanar[2] = { resampleWetL_.data(), resampleWetR_.data() };
    float* outResampled[2] = { resampleOutL_.data(), resampleOutR_.data() };
    const int outCapacity = static_cast<int>(resampleOutL_.size());
    int outWetFrames = wetOutResampler_.processPlanar(wetPlanar, outResampled, coreFrames, 2, outCapacity);

    // 4. Mix at native rate: native dry (time-aligned with the wet path) +
    //    resampled pure wet reverberation.
    // FIX M-14: delay the native dry by the full wet-path latency
    // (reverbLatencyFrames_: wet-in resample + core partition + wet-out resample,
    // referred to native frames) so dry and wet no longer comb/double at mix<1.
    // Mirror the <=48k crossfade (processCore): lean on undelayed dry while
    // curMix is low (enable/disable ramp), on delayed dry once fully wet.
    const int hqCap = static_cast<int>(hqDryL_.size());
    const int hqDelay = std::clamp(reverbLatencyFrames_.load(std::memory_order_relaxed), 0, hqCap - 1);
    int fifoIn = 0;
    for (int i = 0; i < frames; ++i) {
        const float curMix = startMix + mixStep * (i + 1);
        const double curWet = startWet + wetStep * (i + 1);
        const double effectiveWet = curWet * static_cast<double>(curMix);
        const float dryGain = static_cast<float>(std::cos(effectiveWet * (M_PI / 2.0)));
        const float wetGain = static_cast<float>(std::sin(effectiveWet * (M_PI / 2.0)));

        hqDryL_[hqDryPos_] = inL[i];
        hqDryR_[hqDryPos_] = inR[i];
        int readIdx = hqDryPos_ - hqDelay;
        if (readIdx < 0) readIdx += hqCap;
        const float delayedDryL = hqDryL_[readIdx];
        const float delayedDryR = hqDryR_[readIdx];
        hqDryPos_ = (hqDryPos_ + 1) % hqCap;

        const float effectiveDryL = curMix * delayedDryL + (1.0f - curMix) * inL[i];
        const float effectiveDryR = curMix * delayedDryR + (1.0f - curMix) * inR[i];

        // FIFO absorbs the rational-resampler's +/-1 sample jitter. Push one
        // sample per output frame unconditionally (the previous "only when
        // empty" guard inserted extra latency and skipped samples whenever the
        // resampler produced a surplus).
        if (fifoIn < outWetFrames) {
            pushWetFifo(resampleOutL_[fifoIn], resampleOutR_[fifoIn]);
            ++fifoIn;
        }
        float wetL = 0.0f;
        float wetR = 0.0f;
        popWetFifo(wetL, wetR);

        outL[i] = effectiveDryL * dryGain + wetL * wetGain;
        outR[i] = effectiveDryR * dryGain + wetR * wetGain;
    }
    // Carry the sub-sample surplus into the next block (bounded by the FIFO).
    while (fifoIn < outWetFrames && wetFifoCount_ < WET_FIFO_SAMPLES) {
        pushWetFifo(resampleOutL_[fifoIn], resampleOutR_[fifoIn]);
        ++fifoIn;
    }
}

void ConvolutionReverb::processCore(const float* inL, const float* inR, float* outL, float* outR, int frames,
                                   float startMix, float mixStep, double startWet, double wetStep) {
    if (!preparedIr_ || preparedIr_->totalTaps == 0 || frames <= 0) {
        if (inL != outL) std::memcpy(outL, inL, frames * sizeof(float));
        if (inR != outR) std::memcpy(outR, inR, frames * sizeof(float));
        return;
    }

    const int totalTaps = preparedIr_->totalTaps;
    const int predelayCap = static_cast<int>(predelayRingL_.size());
    const float predelaySmoothCoeff = 1.0f - std::exp(-2.0f * static_cast<float>(M_PI) * 20.0f / static_cast<float>(coreRate_));

    // Direct FIR convolution path (for IR <= 1024) - BUG-006 vectorized contiguous loop
    if (preparedIr_->numPartitions == 0) {
        const float* irL = preparedIr_->irL.data();
        const float* irR = preparedIr_->irR.data();

        for (int i = 0; i < frames; ++i) {
            float inSampleL = inL[i];
            float inSampleR = inR[i];

            // Smooth predelay interpolation (time constant independent of sample rate)
            smoothedPredelaySamples_ += predelaySmoothCoeff * (targetPredelaySamples_ - smoothedPredelaySamples_);
            if (smoothedPredelaySamples_ > 0.5f && predelayCap > 0) {
                predelayRingL_[predelayWritePos_] = inSampleL;
                predelayRingR_[predelayWritePos_] = inSampleR;

                float exactReadPos = static_cast<float>(predelayWritePos_) - smoothedPredelaySamples_;
                while (exactReadPos < 0.0f) exactReadPos += static_cast<float>(predelayCap);
                int readPos0 = static_cast<int>(exactReadPos) % predelayCap;
                int readPos1 = (readPos0 + 1) % predelayCap;
                float frac = exactReadPos - static_cast<float>(static_cast<int>(exactReadPos));

                inSampleL = (1.0f - frac) * predelayRingL_[readPos0] + frac * predelayRingL_[readPos1];
                inSampleR = (1.0f - frac) * predelayRingR_[readPos0] + frac * predelayRingR_[readPos1];

                predelayWritePos_ = (predelayWritePos_ + 1) % predelayCap;
            }

            directRingL_[directPos_] = inSampleL;
            directRingL_[directPos_ + totalTaps] = inSampleL;
            directRingR_[directPos_] = inSampleR;
            directRingR_[directPos_ + totalTaps] = inSampleR;

            float convL = 0.0f;
            float convR = 0.0f;

            // Direct contiguous pointer loop with zero branches and zero modulo (BUG-006)
            const float* rL = &directRingL_[directPos_ + totalTaps];
            const float* rR = &directRingR_[directPos_ + totalTaps];

            const TrueStereoIr* tsDirect = trueStereoIr_.get();
            if (tsDirect && tsDirect->numPartitions == 0 && tsDirect->totalTaps == totalTaps) {
                const float* irLL = tsDirect->irLL.data();
                const float* irLR = tsDirect->irLR.data();
                const float* irRL = tsDirect->irRL.data();
                const float* irRR = tsDirect->irRR.data();
                int tap = 0;
#if defined(PULSR_HAS_NEON)
                float32x4_t vConvL = vdupq_n_f32(0.0f);
                float32x4_t vConvR = vdupq_n_f32(0.0f);
                for (; tap + 4 <= totalTaps; tap += 4) {
                    float32x4_t vRL = vld1q_f32(rL - tap - 3);
                    float32x4_t vRR = vld1q_f32(rR - tap - 3);
                    float32x4_t vRL_rev = vcombine_f32(vget_high_f32(vrev64q_f32(vRL)), vget_low_f32(vrev64q_f32(vRL)));
                    float32x4_t vRR_rev = vcombine_f32(vget_high_f32(vrev64q_f32(vRR)), vget_low_f32(vrev64q_f32(vRR)));
                    vConvL = vfmaq_f32(vConvL, vld1q_f32(&irLL[tap]), vRL_rev);
                    vConvL = vfmaq_f32(vConvL, vld1q_f32(&irRL[tap]), vRR_rev);
                    vConvR = vfmaq_f32(vConvR, vld1q_f32(&irLR[tap]), vRL_rev);
                    vConvR = vfmaq_f32(vConvR, vld1q_f32(&irRR[tap]), vRR_rev);
                }
                convL = vaddvq_f32(vConvL);
                convR = vaddvq_f32(vConvR);
#elif defined(PULSR_HAS_SSE)
                __m128 vConvL = _mm_setzero_ps();
                __m128 vConvR = _mm_setzero_ps();
                for (; tap + 4 <= totalTaps; tap += 4) {
                    __m128 vRL = _mm_loadu_ps(rL - tap - 3);
                    __m128 vRR = _mm_loadu_ps(rR - tap - 3);
                    __m128 vRL_rev = _mm_shuffle_ps(vRL, vRL, _MM_SHUFFLE(0, 1, 2, 3));
                    __m128 vRR_rev = _mm_shuffle_ps(vRR, vRR, _MM_SHUFFLE(0, 1, 2, 3));
                    vConvL = _mm_add_ps(vConvL, _mm_mul_ps(_mm_loadu_ps(&irLL[tap]), vRL_rev));
                    vConvL = _mm_add_ps(vConvL, _mm_mul_ps(_mm_loadu_ps(&irRL[tap]), vRR_rev));
                    vConvR = _mm_add_ps(vConvR, _mm_mul_ps(_mm_loadu_ps(&irLR[tap]), vRL_rev));
                    vConvR = _mm_add_ps(vConvR, _mm_mul_ps(_mm_loadu_ps(&irRR[tap]), vRR_rev));
                }
                alignas(16) float sumL[4], sumR[4];
                _mm_store_ps(sumL, vConvL);
                _mm_store_ps(sumR, vConvR);
                convL = sumL[0] + sumL[1] + sumL[2] + sumL[3];
                convR = sumR[0] + sumR[1] + sumR[2] + sumR[3];
#endif
                for (; tap < totalTaps; ++tap) {
                    const float xL = rL[-tap];
                    const float xR = rR[-tap];
                    convL += xL * irLL[tap] + xR * irRL[tap];
                    convR += xL * irLR[tap] + xR * irRR[tap];
                }
            } else {
                int tap = 0;
#if defined(PULSR_HAS_NEON)
                float32x4_t vConvL = vdupq_n_f32(0.0f);
                float32x4_t vConvR = vdupq_n_f32(0.0f);
                for (; tap + 4 <= totalTaps; tap += 4) {
                    float32x4_t vIrL = vld1q_f32(&irL[tap]);
                    float32x4_t vIrR = vld1q_f32(&irR[tap]);
                    float32x4_t vRL = vld1q_f32(rL - tap - 3);
                    float32x4_t vRR = vld1q_f32(rR - tap - 3);
                    float32x4_t vRL_rev = vcombine_f32(vget_high_f32(vrev64q_f32(vRL)), vget_low_f32(vrev64q_f32(vRL)));
                    float32x4_t vRR_rev = vcombine_f32(vget_high_f32(vrev64q_f32(vRR)), vget_low_f32(vrev64q_f32(vRR)));
                    vConvL = vfmaq_f32(vConvL, vIrL, vRL_rev);
                    vConvR = vfmaq_f32(vConvR, vIrR, vRR_rev);
                }
                convL = vaddvq_f32(vConvL);
                convR = vaddvq_f32(vConvR);
#elif defined(PULSR_HAS_SSE)
                __m128 vConvL = _mm_setzero_ps();
                __m128 vConvR = _mm_setzero_ps();
                for (; tap + 4 <= totalTaps; tap += 4) {
                    __m128 vIrL = _mm_loadu_ps(&irL[tap]);
                    __m128 vIrR = _mm_loadu_ps(&irR[tap]);
                    __m128 vRL = _mm_loadu_ps(rL - tap - 3);
                    __m128 vRR = _mm_loadu_ps(rR - tap - 3);
                    __m128 vRL_rev = _mm_shuffle_ps(vRL, vRL, _MM_SHUFFLE(0, 1, 2, 3));
                    __m128 vRR_rev = _mm_shuffle_ps(vRR, vRR, _MM_SHUFFLE(0, 1, 2, 3));
                    vConvL = _mm_add_ps(vConvL, _mm_mul_ps(vIrL, vRL_rev));
                    vConvR = _mm_add_ps(vConvR, _mm_mul_ps(vIrR, vRR_rev));
                }
                alignas(16) float sumL[4], sumR[4];
                _mm_store_ps(sumL, vConvL);
                _mm_store_ps(sumR, vConvR);
                convL = sumL[0] + sumL[1] + sumL[2] + sumL[3];
                convR = sumR[0] + sumR[1] + sumR[2] + sumR[3];
#endif
                for (; tap < totalTaps; ++tap) {
                    convL += rL[-tap] * irL[tap];
                    convR += rR[-tap] * irR[tap];
                }
            }

            float wetSampleL = convL;
            float wetSampleR = convR;
            // Item 2: the blend may never be gated on the OLD kernel fitting in
            // the new one. A swap to a SHORTER direct IR (1000 -> 500 taps) used
            // to skip this whole block, so advanceIrCrossfade() never ran: the old
            // kernel stayed pinned forever at weight 1 and its shared_ptr was
            // never retired. Both direct kernels read the same history ring, so
            // the shared span min(oldTaps, totalTaps) is safe, and the fade always
            // advances once per frame so it completes and retires the old IR.
            if (isIrCrossfadeActive() && crossfadeIr_ &&
                crossfadeIr_->numPartitions == 0 &&
                crossfadeIr_->totalTaps > 0) {
                const int oldTaps = std::min(crossfadeIr_->totalTaps, totalTaps);
                const float* oldIrL = crossfadeIr_->irL.data();
                const float* oldIrR = crossfadeIr_->irR.data();
                float oldL = 0.0f;
                float oldR = 0.0f;
                for (int tap = 0; tap < oldTaps; ++tap) {
                    oldL += rL[-tap] * oldIrL[tap];
                    oldR += rR[-tap] * oldIrR[tap];
                }
                const float progress = static_cast<float>(irCrossfadeSamples_) /
                                       static_cast<float>(irCrossfadeTotal_);
                const float oldW =
                    0.5f * (1.0f + std::cos(static_cast<float>(M_PI) * progress));
                wetSampleL = oldW * oldL + (1.0f - oldW) * wetSampleL;
                wetSampleR = oldW * oldR + (1.0f - oldW) * wetSampleR;
                advanceIrCrossfade();
            }
            if (crossChannel_ > 0.001) {
                const float cross = static_cast<float>(crossChannel_);
                const float cL = (1.0f - 0.5f * cross) * wetSampleL + (0.5f * cross) * wetSampleR;
                const float cR = (1.0f - 0.5f * cross) * wetSampleR + (0.5f * cross) * wetSampleL;
                wetSampleL = cL;
                wetSampleR = cR;
            }
            // FIX M-21: flush subnormal reverb-tail output so decaying energy
            // can't feed denormals into downstream recursive stages (ARM CPU
            // spikes), matching the <1e-30 flush idiom used across the modules.
            if (std::abs(wetSampleL) < 1e-30f) wetSampleL = 0.0f;
            if (std::abs(wetSampleR) < 1e-30f) wetSampleR = 0.0f;

            const float curMix = startMix + mixStep * (i + 1);
            const double curWet = startWet + wetStep * (i + 1);
            const double effectiveWet = curWet * static_cast<double>(curMix);
            const float dryGain = static_cast<float>(std::cos(effectiveWet * (M_PI / 2.0)));
            float curWetGain = static_cast<float>(std::sin(effectiveWet * (M_PI / 2.0)));

            // Direct FIR has zero partition latency; dryDelay_ is not used on
            // this path (writing it here only polluted the partitioned state).
            outL[i] = inL[i] * dryGain + wetSampleL * curWetGain;
            outR[i] = inR[i] * dryGain + wetSampleR * curWetGain;

            directPos_ = (directPos_ + 1) % totalTaps;
        }
        return;
    }

    // Textbook Uniform-Partitioned Overlap-Save FFT Convolution (for IR > 1024)
    // B-06 clamp: keep effective partitions within the published capacity.
    const int numPartitions = std::min(
        preparedIr_->numPartitions, historyPartitionCount_.load(std::memory_order_acquire));

    for (int i = 0; i < frames; ++i) {
        float inSampleL = inL[i];
        float inSampleR = inR[i];

        // Smooth predelay interpolation (time constant independent of sample rate)
        smoothedPredelaySamples_ += predelaySmoothCoeff * (targetPredelaySamples_ - smoothedPredelaySamples_);
        if (smoothedPredelaySamples_ > 0.5f && predelayCap > 0) {
            predelayRingL_[predelayWritePos_] = inSampleL;
            predelayRingR_[predelayWritePos_] = inSampleR;

            float exactReadPos = static_cast<float>(predelayWritePos_) - smoothedPredelaySamples_;
            while (exactReadPos < 0.0f) exactReadPos += static_cast<float>(predelayCap);
            int readPos0 = static_cast<int>(exactReadPos) % predelayCap;
            int readPos1 = (readPos0 + 1) % predelayCap;
            float frac = exactReadPos - static_cast<float>(static_cast<int>(exactReadPos));

            inSampleL = (1.0f - frac) * predelayRingL_[readPos0] + frac * predelayRingL_[readPos1];
            inSampleR = (1.0f - frac) * predelayRingR_[readPos0] + frac * predelayRingR_[readPos1];

            predelayWritePos_ = (predelayWritePos_ + 1) % predelayCap;
        }

        inputBlockL_[inputBlockPos_] = inSampleL;
        inputBlockR_[inputBlockPos_] = inSampleR;

        // Overlap-save retrieval: valid linear convolution output is at index PARTITION_SIZE + inputBlockPos_
        const float convSampleL = accumFreqL_[PARTITION_SIZE + inputBlockPos_].real();
        const float convSampleR = accumFreqR_[PARTITION_SIZE + inputBlockPos_].real();

        float wetSampleL = convSampleL;
        float wetSampleR = convSampleR;
        if (isIrCrossfadeActive() && crossfadeIr_ &&
            crossfadeIr_->numPartitions > 0) {
            const float oldL =
                accumFreqL2_[PARTITION_SIZE + inputBlockPos_].real();
            const float oldR =
                accumFreqR2_[PARTITION_SIZE + inputBlockPos_].real();
            const float progress = static_cast<float>(irCrossfadeSamples_) /
                                   static_cast<float>(irCrossfadeTotal_);
            const float oldW =
                0.5f * (1.0f + std::cos(static_cast<float>(M_PI) * progress));
            wetSampleL = oldW * oldL + (1.0f - oldW) * wetSampleL;
            wetSampleR = oldW * oldR + (1.0f - oldW) * wetSampleR;
            advanceIrCrossfade();
        }
        if (crossChannel_ > 0.001) {
            const float cross = static_cast<float>(crossChannel_);
            const float cL = (1.0f - 0.5f * cross) * wetSampleL + (0.5f * cross) * wetSampleR;
            const float cR = (1.0f - 0.5f * cross) * wetSampleR + (0.5f * cross) * wetSampleL;
            wetSampleL = cL;
            wetSampleR = cR;
        }
        // FIX M-21: flush subnormal reverb-tail output (see direct path above).
        if (std::abs(wetSampleL) < 1e-30f) wetSampleL = 0.0f;
        if (std::abs(wetSampleR) < 1e-30f) wetSampleR = 0.0f;

        // Delay the dry signal by the partition latency so dry and wet are time-aligned.
        // During enable/disable transitions, crossfade smoothly between delayed and direct
        // dry to eliminate click/pop discontinuities.
        const float delayedDryL = dryDelayL_[dryDelayPos_];
        const float delayedDryR = dryDelayR_[dryDelayPos_];
        dryDelayL_[dryDelayPos_] = inL[i];
        dryDelayR_[dryDelayPos_] = inR[i];
        dryDelayPos_ = (dryDelayPos_ + 1) % PARTITION_SIZE;

        const float curMix = startMix + mixStep * (i + 1);
        const double curWet = startWet + wetStep * (i + 1);
        const double effectiveWet = curWet * static_cast<double>(curMix);
        const float dryGain = static_cast<float>(std::cos(effectiveWet * (M_PI / 2.0)));
        float curWetGain = static_cast<float>(std::sin(effectiveWet * (M_PI / 2.0)));

        const float effectiveDryL = curMix * delayedDryL + (1.0f - curMix) * inL[i];
        const float effectiveDryR = curMix * delayedDryR + (1.0f - curMix) * inR[i];

        outL[i] = effectiveDryL * dryGain + wetSampleL * curWetGain;
        outR[i] = effectiveDryR * dryGain + wetSampleR * curWetGain;

        inputBlockPos_++;

        if (inputBlockPos_ == PARTITION_SIZE) {
            // Assemble FFT input buffer = [prevBlock (0..P-1) | inputBlock (P..2P-1)]
            for (int k = 0; k < PARTITION_SIZE; ++k) {
                fftWorkL_[k] = FftUtil::Complex(prevBlockL_[k], 0.0f);
                fftWorkR_[k] = FftUtil::Complex(prevBlockR_[k], 0.0f);
                fftWorkL_[PARTITION_SIZE + k] = FftUtil::Complex(inputBlockL_[k], 0.0f);
                fftWorkR_[PARTITION_SIZE + k] = FftUtil::Complex(inputBlockR_[k], 0.0f);
            }

            // Realtime safety: never block the audio callback on a worker thread
            // or condition variable (priority inversion / dropouts under load).
            // Both channels are convolved inline on the calling thread. The
            // threading mode is retained for API compatibility only.
            if (trueStereoIr_ && trueStereoIr_->numPartitions > 0) {
                processTrueStereoPartition(numPartitions);
            } else {
                processLeftChannelPartition(numPartitions);
                processRightChannelPartition(numPartitions);
            }

            // Overlap-save block advance: current block becomes previous block.
            // Element-wise copy into preallocated storage (no reallocation).
            std::copy(inputBlockL_.begin(), inputBlockL_.end(), prevBlockL_.begin());
            std::copy(inputBlockR_.begin(), inputBlockR_.end(), prevBlockR_.begin());

            const int ringSlots = historyRingAllocated_ ? kHistoryRingSlots : 0;
            if (ringSlots > 0) {
                historyHead_ = (historyHead_ + 1) % ringSlots;
            }
            inputBlockPos_ = 0;
        }
    }
}

void ConvolutionReverb::processInterleaved(float* buffer, int frames, int channels) {
    if (!buffer || frames <= 0 || channels < 1 || !preparedIr_ || preparedIr_->totalTaps == 0) return;
    if (!isRamping() && targetEnabledMix_.load(std::memory_order_relaxed) < 1e-4f) return;
    if (frames > static_cast<int>(scratchInL_.size())) return; // Safety guard: capacity exceeded, bypass

    float* inL = scratchInL_.data();
    float* inR = scratchInR_.data();
    float* outL = scratchOutL_.data();
    float* outR = scratchOutR_.data();

    if (channels == 1) {
        for (int i = 0; i < frames; ++i) {
            inL[i] = buffer[i];
            inR[i] = buffer[i];
        }
        process(inL, inR, outL, outR, frames);
        for (int i = 0; i < frames; ++i) {
            buffer[i] = 0.5f * (outL[i] + outR[i]);
        }
    } else {
        for (int i = 0; i < frames; ++i) {
            inL[i] = buffer[i * channels];
            inR[i] = buffer[i * channels + 1];
        }
        const float startMix = smoothedEnabledMix_;
        process(inL, inR, outL, outR, frames);
        const float endMix = smoothedEnabledMix_;
        const float mixStep = (endMix - startMix) / static_cast<float>(frames);
        for (int i = 0; i < frames; ++i) {
            buffer[i * channels] = outL[i];
            buffer[i * channels + 1] = outR[i];
        }
        // The reverb convolves only L/R; dry surround channels must be delayed
        // by the same wet-path latency or the multichannel image skews. Crossfade
        // between undelayed and delayed using the block's enable mix ramp
        // (matching L/R's effectiveDry) so toggling reverb is click-free.
        if (channels > 2) {
            const int delay = std::clamp(
                reverbLatencyFrames_.load(std::memory_order_relaxed), 0,
                MAX_HQ_DRY_DELAY - 1);
            const int surroundChannels = std::min(channels, 8);
            for (int i = 0; i < frames; ++i) {
                const float curMix = startMix + mixStep * static_cast<float>(i + 1);
                const int readIdx = (surroundDelayIdx_ - delay + MAX_HQ_DRY_DELAY) % MAX_HQ_DRY_DELAY;
                for (int ch = 2; ch < surroundChannels; ++ch) {
                    const int slot = ch - 2;
                    const float current = buffer[i * channels + ch];
                    const float delayed = (delay > 0) ? surroundDelay_[slot][readIdx] : current;
                    surroundDelay_[slot][surroundDelayIdx_] = current;
                    buffer[i * channels + ch] = (delay > 0)
                        ? (curMix * delayed + (1.0f - curMix) * current)
                        : current;
                }
                surroundDelayIdx_ = (surroundDelayIdx_ + 1) % MAX_HQ_DRY_DELAY;
            }
        }
    }
}
