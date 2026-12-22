// android/app/src/main/cpp/DsdDecoder.cpp
#include "DsdDecoder.h"
#include <cstring>
#include <cmath>

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#define PULSR_HAS_NEON 1
#elif defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(_M_IX86)
#include <emmintrin.h>
#include <xmmintrin.h>
#define PULSR_HAS_SSE 1
#endif

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

DsdDecoder::DsdDecoder() {
    configure(DsdRate::DSD64, 176400, DsdBitOrder::LSB_FIRST);
}

void DsdDecoder::generateFilters() {
    // Dynamic CIC decimation keeps Stage 1 at a constant 352.8 kHz so the
    // Stage 2 FIR cutoff/transition band is identical for every DSD rate.
    const double stage1Rate =
        (44100.0 * static_cast<double>(dsdRate_)) / static_cast<double>(cicDecimFactor_);
    // Scarlet Book SACD ultrasonic filter: cap Stage-2 cutoff at <= 50 kHz for
    // high-rate PCM (>= 176.4 kHz) so DSD sigma-delta noise above 50 kHz is
    // strongly attenuated; keep 0.42 * targetRate_ for lower PCM rates.
    double cutoffHz = 0.42 * static_cast<double>(targetRate_);
    if (targetRate_ >= 176400) {
        cutoffHz = std::min(cutoffHz, 50000.0);
    }
    const double cutoff = std::clamp(cutoffHz / stage1Rate, 0.01, 0.48);

    // Frequency-sampled linear-phase design with inverse-CIC sinc^3 droop
    // compensation across the passband [0, cutoff], followed by a 4-term
    // Blackman-Harris window (> 92 dB stopband attenuation).
    constexpr int kGridHalf = 2048;
    constexpr int kCicOrder = 3;
    const double R = static_cast<double>(cicDecimFactor_);
    std::vector<double> targetMag(kGridHalf + 1, 0.0);
    int maxPassBin = 0;
    for (int k = 0; k <= kGridHalf; ++k) {
        const double f = 0.5 * static_cast<double>(k) / static_cast<double>(kGridHalf);
        if (f <= cutoff) {
            double cicMag = 1.0;
            if (f > 1e-12) {
                const double num = std::sin(M_PI * f);
                const double den = R * std::sin(M_PI * f / R);
                if (std::abs(den) > 1e-15) {
                    const double ratio = std::abs(num / den);
                    cicMag = std::pow(ratio, static_cast<double>(kCicOrder));
                }
            }
            targetMag[k] = 1.0 / std::max(cicMag, 0.25);
            maxPassBin = k;
        }
    }

    // Symmetric cosine-sum IDFT (computed on half-kernel, mirrored for exact linear phase)
    double sum = 0.0;
    for (int i = 0; i <= DECIMATION_HALF; ++i) {
        const int n = i - DECIMATION_HALF;
        double acc = 0.5 * targetMag[0];
        for (int k = 1; k <= maxPassBin && k < kGridHalf; ++k) {
            acc += targetMag[k] * std::cos(M_PI * static_cast<double>(k * n) / static_cast<double>(kGridHalf));
        }
        if (maxPassBin == kGridHalf) {
            acc += 0.5 * targetMag[kGridHalf] * ((n & 1) ? -1.0 : 1.0);
        }
        const double hIdeal = acc / static_cast<double>(kGridHalf);

        // 4-term Blackman-Harris window for > 92 dB stopband attenuation
        const double w = 2.0 * M_PI * static_cast<double>(i) / static_cast<double>(DECIMATION_TAPS - 1);
        const double win = 0.35875 - 0.48829 * std::cos(w) + 0.14128 * std::cos(2.0 * w) - 0.01168 * std::cos(3.0 * w);
        const float coeff = static_cast<float>(hIdeal * win);
        decimationCoeffs_[i] = coeff;
        decimationCoeffs_[DECIMATION_TAPS - 1 - i] = coeff;
    }

    for (int i = 0; i < DECIMATION_TAPS; ++i) {
        sum += decimationCoeffs_[i];
    }

    if (std::abs(sum) > 1e-6) {
        const float invSum = static_cast<float>(1.0 / sum);
        for (int i = 0; i < DECIMATION_TAPS; ++i) {
            decimationCoeffs_[i] *= invSum;
        }
    }

    for (int i = 0; i < DECIMATION_TAPS; ++i) {
        reversedDecimationCoeffs_[i] = decimationCoeffs_[DECIMATION_TAPS - 1 - i];
    }

    // 5Hz DC blocker pole: R = 1 - 2*pi*5 / targetRate
    dcPole_ = static_cast<float>(1.0 - (2.0 * M_PI * 5.0 / targetRate_));
}

void DsdDecoder::configure(DsdRate rate, int targetPcmSampleRate, DsdBitOrder bitOrder) {
    dsdRate_ = rate;
    targetRate_ = std::clamp(targetPcmSampleRate, 44100, 768000);
    bitOrder_ = bitOrder;

    const double dsdFrequencyHz = 44100.0 * static_cast<double>(dsdRate_);
    decimationRatio_ = dsdFrequencyHz / static_cast<double>(targetRate_);
    cicDecimFactor_ = std::max(8, static_cast<int>(dsdRate_) / 8);

    generateFilters();
    reset();
}

void DsdDecoder::reset() {
    cicL_ = {};
    cicR_ = {};
    cicCount_ = 0;
    std::memset(stage2RingL_, 0, sizeof(stage2RingL_));
    std::memset(stage2RingR_, 0, sizeof(stage2RingR_));
    stage2WriteIdx_ = 0;
    std::memset(interpHistL_, 0, sizeof(interpHistL_));
    std::memset(interpHistR_, 0, sizeof(interpHistR_));
    phaseAcc_ = 0.0;

    dcPrevInL_ = 0.0f;
    dcPrevOutL_ = 0.0f;
    dcPrevInR_ = 0.0f;
    dcPrevOutR_ = 0.0f;
}

void DsdDecoder::convolveStage2(const float* bufL, const float* bufR,
                                float& outL, float& outR) {
    float decimationOutL = 0.0f;
    float decimationOutR = 0.0f;

#if defined(PULSR_HAS_NEON)
    float32x4_t accL0 = vdupq_n_f32(0.0f);
    float32x4_t accL1 = vdupq_n_f32(0.0f);
    float32x4_t accR0 = vdupq_n_f32(0.0f);
    float32x4_t accR1 = vdupq_n_f32(0.0f);
    int tap = 0;
    for (; tap <= DECIMATION_TAPS - 8; tap += 8) {
        float32x4_t c0 = vld1q_f32(&reversedDecimationCoeffs_[tap]);
        float32x4_t c1 = vld1q_f32(&reversedDecimationCoeffs_[tap + 4]);
        float32x4_t l0 = vld1q_f32(&bufL[tap]);
        float32x4_t l1 = vld1q_f32(&bufL[tap + 4]);
        float32x4_t r0 = vld1q_f32(&bufR[tap]);
        float32x4_t r1 = vld1q_f32(&bufR[tap + 4]);
        accL0 = vfmaq_f32(accL0, l0, c0);
        accL1 = vfmaq_f32(accL1, l1, c1);
        accR0 = vfmaq_f32(accR0, r0, c0);
        accR1 = vfmaq_f32(accR1, r1, c1);
    }
    accL0 = vaddq_f32(accL0, accL1);
    accR0 = vaddq_f32(accR0, accR1);
    for (; tap <= DECIMATION_TAPS - 4; tap += 4) {
        float32x4_t c = vld1q_f32(&reversedDecimationCoeffs_[tap]);
        float32x4_t l = vld1q_f32(&bufL[tap]);
        float32x4_t r = vld1q_f32(&bufR[tap]);
        accL0 = vfmaq_f32(accL0, l, c);
        accR0 = vfmaq_f32(accR0, r, c);
    }
    decimationOutL = vaddvq_f32(accL0);
    decimationOutR = vaddvq_f32(accR0);
    for (; tap < DECIMATION_TAPS; ++tap) {
        decimationOutL += bufL[tap] * reversedDecimationCoeffs_[tap];
        decimationOutR += bufR[tap] * reversedDecimationCoeffs_[tap];
    }
#elif defined(PULSR_HAS_SSE)
    __m128 accL0 = _mm_setzero_ps();
    __m128 accL1 = _mm_setzero_ps();
    __m128 accR0 = _mm_setzero_ps();
    __m128 accR1 = _mm_setzero_ps();
    int tap = 0;
    for (; tap <= DECIMATION_TAPS - 8; tap += 8) {
        __m128 c0 = _mm_loadu_ps(&reversedDecimationCoeffs_[tap]);
        __m128 c1 = _mm_loadu_ps(&reversedDecimationCoeffs_[tap + 4]);
        __m128 l0 = _mm_loadu_ps(&bufL[tap]);
        __m128 l1 = _mm_loadu_ps(&bufL[tap + 4]);
        __m128 r0 = _mm_loadu_ps(&bufR[tap]);
        __m128 r1 = _mm_loadu_ps(&bufR[tap + 4]);
        accL0 = _mm_add_ps(accL0, _mm_mul_ps(l0, c0));
        accL1 = _mm_add_ps(accL1, _mm_mul_ps(l1, c1));
        accR0 = _mm_add_ps(accR0, _mm_mul_ps(r0, c0));
        accR1 = _mm_add_ps(accR1, _mm_mul_ps(r1, c1));
    }
    accL0 = _mm_add_ps(accL0, accL1);
    accR0 = _mm_add_ps(accR0, accR1);
    for (; tap <= DECIMATION_TAPS - 4; tap += 4) {
        __m128 c = _mm_loadu_ps(&reversedDecimationCoeffs_[tap]);
        __m128 l = _mm_loadu_ps(&bufL[tap]);
        __m128 r = _mm_loadu_ps(&bufR[tap]);
        accL0 = _mm_add_ps(accL0, _mm_mul_ps(l, c));
        accR0 = _mm_add_ps(accR0, _mm_mul_ps(r, c));
    }
    alignas(16) float tmpL[4];
    alignas(16) float tmpR[4];
    _mm_store_ps(tmpL, accL0);
    _mm_store_ps(tmpR, accR0);
    decimationOutL = tmpL[0] + tmpL[1] + tmpL[2] + tmpL[3];
    decimationOutR = tmpR[0] + tmpR[1] + tmpR[2] + tmpR[3];
    for (; tap < DECIMATION_TAPS; ++tap) {
        decimationOutL += bufL[tap] * reversedDecimationCoeffs_[tap];
        decimationOutR += bufR[tap] * reversedDecimationCoeffs_[tap];
    }
#else
    for (int tap = 0; tap < DECIMATION_TAPS; ++tap) {
        decimationOutL += bufL[tap] * reversedDecimationCoeffs_[tap];
        decimationOutR += bufR[tap] * reversedDecimationCoeffs_[tap];
    }
#endif

    outL = decimationOutL;
    outR = decimationOutR;
}

int DsdDecoder::decodeDsdBytes(const uint8_t* dsdL, const uint8_t* dsdR, int byteCount,
                               float* pcmOutInterleaved, int maxPcmFrames) {
    if (!dsdL || !dsdR || byteCount <= 0 || !pcmOutInterleaved || maxPcmFrames <= 0) {
        return 0;
    }

    int outFrames = 0;

    // Normalization factor: 3dB headroom = 0.7071f
    const float headroomScale = 0.70710678f;

    for (int byteIdx = 0; byteIdx < byteCount; ++byteIdx) {
        const uint8_t bL = dsdL[byteIdx];
        const uint8_t bR = dsdR[byteIdx];

        // Extract 8 bits according to bitOrder
        for (int bit = 0; bit < 8; ++bit) {
            int bitValL = 0;
            int bitValR = 0;

            if (bitOrder_ == DsdBitOrder::LSB_FIRST) {
                // Sony DSF: bit 0 first
                bitValL = (bL >> bit) & 1;
                bitValR = (bR >> bit) & 1;
            } else {
                // Philips DFF: bit 7 first
                bitValL = (bL >> (7 - bit)) & 1;
                bitValR = (bR >> (7 - bit)) & 1;
            }

            // Convert 0/1 to bipolar -1/+1 unsigned two's-complement wrap-around
            const uint64_t xL = bitValL ? 1ULL : static_cast<uint64_t>(-1LL);
            const uint64_t xR = bitValR ? 1ULL : static_cast<uint64_t>(-1LL);

            // --- STAGE 1: CIC Integrators (order 3, unsigned 64-bit modular wrap-around) ---
            cicL_.int1 += xL;
            cicL_.int2 += cicL_.int1;
            cicL_.int3 += cicL_.int2;

            cicR_.int1 += xR;
            cicR_.int2 += cicR_.int1;
            cicR_.int3 += cicR_.int2;

            cicCount_++;

            // Decimate by the rate-dependent CIC factor so Stage 1 stays at
            // a constant 352.8 kHz for DSD64/128/256/512.
            if (cicCount_ >= cicDecimFactor_) {
                cicCount_ = 0;

                // CIC Comb filters (unsigned 64-bit wrap-around)
                uint64_t c1L = cicL_.int3 - cicL_.comb1_d;
                cicL_.comb1_d = cicL_.int3;
                uint64_t c2L = c1L - cicL_.comb2_d;
                cicL_.comb2_d = c1L;
                uint64_t c3L_u = c2L - cicL_.comb3_d;
                cicL_.comb3_d = c2L;
                const int64_t c3L = static_cast<int64_t>(c3L_u);

                uint64_t c1R = cicR_.int3 - cicR_.comb1_d;
                cicR_.comb1_d = cicR_.int3;
                uint64_t c2R = c1R - cicR_.comb2_d;
                cicR_.comb2_d = c1R;
                uint64_t c3R_u = c2R - cicR_.comb3_d;
                cicR_.comb3_d = c2R;
                const int64_t c3R = static_cast<int64_t>(c3R_u);

                // CIC gain is factor^3; normalize dynamically.
                const float cicNormScale =
                    1.0f / static_cast<float>(
                        static_cast<double>(cicDecimFactor_) *
                        static_cast<double>(cicDecimFactor_) *
                        static_cast<double>(cicDecimFactor_));
                const float cicOutL =
                    std::clamp(static_cast<float>(c3L) * cicNormScale, -2.0f, 2.0f);
                const float cicOutR =
                    std::clamp(static_cast<float>(c3R) * cicNormScale, -2.0f, 2.0f);

                // Push the CIC sample into the doubled Stage 2 ring for
                // contiguous SIMD FIR reads without modulo indexing.
                stage2RingL_[stage2WriteIdx_] = cicOutL;
                stage2RingL_[stage2WriteIdx_ + DECIMATION_TAPS] = cicOutL;
                stage2RingR_[stage2WriteIdx_] = cicOutR;
                stage2RingR_[stage2WriteIdx_ + DECIMATION_TAPS] = cicOutR;

                const float* bufL = &stage2RingL_[stage2WriteIdx_ + 1];
                const float* bufR = &stage2RingR_[stage2WriteIdx_ + 1];
                stage2WriteIdx_ = (stage2WriteIdx_ + 1) % DECIMATION_TAPS;

                // Evaluate Stage-2 FIR into the 4-sample Catmull-Rom history
                // [y[m-3], y[m-2], y[m-1], y[m]] (zero allocations).
                float decimationOutL = 0.0f;
                float decimationOutR = 0.0f;
                convolveStage2(bufL, bufR, decimationOutL, decimationOutR);
                if (!std::isfinite(decimationOutL) || std::abs(decimationOutL) < 1e-30f) decimationOutL = 0.0f;
                if (!std::isfinite(decimationOutR) || std::abs(decimationOutR) < 1e-30f) decimationOutR = 0.0f;

                interpHistL_[0] = interpHistL_[1];
                interpHistL_[1] = interpHistL_[2];
                interpHistL_[2] = interpHistL_[3];
                interpHistL_[3] = decimationOutL;

                interpHistR_[0] = interpHistR_[1];
                interpHistR_[1] = interpHistR_[2];
                interpHistR_[2] = interpHistR_[3];
                interpHistR_[3] = decimationOutR;

                phaseAcc_ += static_cast<double>(cicDecimFactor_);
                if (phaseAcc_ >= decimationRatio_) {
                    // Catmull-Rom / cubic Hermite coefficients over interval [y1, y2]
                    const float p0L = interpHistL_[0], p1L = interpHistL_[1];
                    const float p2L = interpHistL_[2], p3L = interpHistL_[3];
                    const float a0L = -0.5f * p0L + 1.5f * p1L - 1.5f * p2L + 0.5f * p3L;
                    const float a1L = p0L - 2.5f * p1L + 2.0f * p2L - 0.5f * p3L;
                    const float a2L = -0.5f * p0L + 0.5f * p2L;
                    const float a3L = p1L;

                    const float p0R = interpHistR_[0], p1R = interpHistR_[1];
                    const float p2R = interpHistR_[2], p3R = interpHistR_[3];
                    const float a0R = -0.5f * p0R + 1.5f * p1R - 1.5f * p2R + 0.5f * p3R;
                    const float a1R = p0R - 2.5f * p1R + 2.0f * p2R - 0.5f * p3R;
                    const float a2R = -0.5f * p0R + 0.5f * p2R;
                    const float a3R = p1R;

                    while (phaseAcc_ >= decimationRatio_ && outFrames < maxPcmFrames) {
                        phaseAcc_ -= decimationRatio_;

                        const float frac = std::clamp(
                            1.0f - static_cast<float>(phaseAcc_ / static_cast<double>(cicDecimFactor_)),
                            0.0f, 1.0f);
                        const float interpL = ((a0L * frac + a1L) * frac + a2L) * frac + a3L;
                        const float interpR = ((a0R * frac + a1R) * frac + a2R) * frac + a3R;

                        // --- STAGE 4: 5Hz DC Blocker Highpass Filter ---
                        // y[n] = x[n] - x[n-1] + R * y[n-1]
                        const float sL = interpL * headroomScale;
                        const float sR = interpR * headroomScale;

                        float dcOutL = sL - dcPrevInL_ + dcPole_ * dcPrevOutL_;
                        float dcOutR = sR - dcPrevInR_ + dcPole_ * dcPrevOutR_;
                        if (!std::isfinite(dcOutL)) dcOutL = 0.0f;
                        if (!std::isfinite(dcOutR)) dcOutR = 0.0f;

                        dcPrevInL_ = sL;
                        dcPrevOutL_ = dcOutL;
                        dcPrevInR_ = sR;
                        dcPrevOutR_ = dcOutR;

                        pcmOutInterleaved[outFrames * 2] = std::clamp(dcOutL, -1.0f, 1.0f);
                        pcmOutInterleaved[outFrames * 2 + 1] = std::clamp(dcOutR, -1.0f, 1.0f);
                        outFrames++;
                    }
                }
            }
        }
    }

    return outFrames;
}
