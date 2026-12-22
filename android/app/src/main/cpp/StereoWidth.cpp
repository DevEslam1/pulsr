// android/app/src/main/cpp/StereoWidth.cpp
#include "StereoWidth.h"
#include <algorithm>
#include <cmath>

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#define PULSR_HAS_NEON 1
#elif defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(_M_IX86)
#include <emmintrin.h>
#include <xmmintrin.h>
#define PULSR_HAS_SSE 1
#endif

StereoWidth::StereoWidth() {
    setSampleRate(48000.0);
    configure(1.0);
    reset();
}

void StereoWidth::setSampleRate(double sampleRate) {
    if (sampleRate < 8000.0) sampleRate = 8000.0;
    if (sampleRate > 768000.0) sampleRate = 768000.0;
    sampleRate_ = sampleRate;
    corrCoeff_ = std::exp(-1.0 / (0.050 * sampleRate_));
    updateCrossovers();
}

void StereoWidth::configure(double width) {
    if (!std::isfinite(width)) width = 1.0;
    targetWidth_ = std::clamp(width, 0.0, 2.0);
}

void StereoWidth::configureMultiband(bool multiband, double lowWidth, double midWidth, double highWidth,
                                    double lowCrossoverHz, double highCrossoverHz) {
    multiband_ = multiband;
    targetLowWidth_ = std::clamp(std::isfinite(lowWidth) ? lowWidth : 0.0, 0.0, 2.0);
    targetMidWidth_ = std::clamp(std::isfinite(midWidth) ? midWidth : 1.0, 0.0, 2.0);
    targetHighWidth_ = std::clamp(std::isfinite(highWidth) ? highWidth : 1.5, 0.0, 2.0);
    lowCrossoverHz_ = std::clamp(std::isfinite(lowCrossoverHz) ? lowCrossoverHz : 160.0, 40.0, 1000.0);
    highCrossoverHz_ = std::clamp(std::isfinite(highCrossoverHz) ? highCrossoverHz : 4000.0,
                                  lowCrossoverHz_ + 100.0, sampleRate_ * 0.45);
    updateCrossovers();
}

void StereoWidth::updateCrossovers() {
    for (int p = 0; p < MAX_PAIRS; ++p) {
        crossoverLow_[p].configure(sampleRate_, lowCrossoverHz_);
        crossoverHigh_[p].configure(sampleRate_, highCrossoverHz_);
        lowBandAllpass_[p].configure(sampleRate_, highCrossoverHz_);
    }
}

void StereoWidth::applyParams(const StereoWidthParamSet& params) {
    enabled_ = params.enabled;
    configure(params.width);
    configureMultiband(params.multiband, params.lowWidth, params.midWidth, params.highWidth,
                       params.lowCrossoverHz, params.highCrossoverHz);
}

void StereoWidth::reset() {
    smoothedWidth_ = targetWidth_;
    smoothedLowWidth_ = targetLowWidth_;
    smoothedMidWidth_ = targetMidWidth_;
    smoothedHighWidth_ = targetHighWidth_;
    corrLR_ = 0.0;
    corrLL_ = 0.0;
    corrRR_ = 0.0;
    smoothedCorrGuard_ = 1.0;
    for (int p = 0; p < MAX_PAIRS; ++p) {
        crossoverLow_[p].reset();
        crossoverHigh_[p].reset();
        lowBandAllpass_[p].reset();
    }
}

float StereoWidth::computeSafeWidthPlanar(const float* L, const float* R, int frames, float w) {
    const double blockAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.050 * sampleRate_));
    double sumLR = 0.0;
    double sumLL = 0.0;
    double sumRR = 0.0;
    for (int i = 0; i < frames; ++i) {
        const double l = std::isfinite(L[i]) ? static_cast<double>(L[i]) : 0.0;
        const double r = std::isfinite(R[i]) ? static_cast<double>(R[i]) : 0.0;
        sumLR += l * r;
        sumLL += l * l;
        sumRR += r * r;
    }
    const double invFrames = 1.0 / static_cast<double>(frames);
    corrLR_ += blockAlpha * (sumLR * invFrames - corrLR_);
    corrLL_ += blockAlpha * (sumLL * invFrames - corrLL_);
    corrRR_ += blockAlpha * (sumRR * invFrames - corrRR_);
    if (corrLL_ < 1e-24) corrLL_ = 0.0;
    if (corrRR_ < 1e-24) corrRR_ = 0.0;
    if (std::abs(corrLR_) < 1e-24) corrLR_ = 0.0;

    if (w <= 1.0f) {
        const double guardAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.025 * sampleRate_));
        smoothedCorrGuard_ += guardAlpha * (1.0 - smoothedCorrGuard_);
        return w;
    }

    const double denom = std::sqrt(corrLL_ * corrRR_) + 1e-12;
    const double corr = std::clamp(corrLR_ / denom, -1.0, 1.0);
    double targetGuard = 1.0;
    if (corr < -0.2) {
        targetGuard = std::clamp((corr + 0.8) / 0.6, 0.0, 1.0);
    }
    const double guardAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.025 * sampleRate_));
    smoothedCorrGuard_ += guardAlpha * (targetGuard - smoothedCorrGuard_);
    return static_cast<float>(1.0 + (static_cast<double>(w) - 1.0) * smoothedCorrGuard_);
}

float StereoWidth::computeSafeWidthInterleaved(const float* buffer, int frames, int channels, float w) {
    const double blockAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.050 * sampleRate_));
    double sumLR = 0.0;
    double sumLL = 0.0;
    double sumRR = 0.0;
    for (int i = 0; i < frames; ++i) {
        const float rawL = buffer[i * channels];
        const float rawR = buffer[i * channels + 1];
        const double l = std::isfinite(rawL) ? static_cast<double>(rawL) : 0.0;
        const double r = std::isfinite(rawR) ? static_cast<double>(rawR) : 0.0;
        sumLR += l * r;
        sumLL += l * l;
        sumRR += r * r;
    }
    const double invFrames = 1.0 / static_cast<double>(frames);
    corrLR_ += blockAlpha * (sumLR * invFrames - corrLR_);
    corrLL_ += blockAlpha * (sumLL * invFrames - corrLL_);
    corrRR_ += blockAlpha * (sumRR * invFrames - corrRR_);
    if (corrLL_ < 1e-24) corrLL_ = 0.0;
    if (corrRR_ < 1e-24) corrRR_ = 0.0;
    if (std::abs(corrLR_) < 1e-24) corrLR_ = 0.0;

    if (w <= 1.0f) {
        const double guardAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.025 * sampleRate_));
        smoothedCorrGuard_ += guardAlpha * (1.0 - smoothedCorrGuard_);
        return w;
    }

    const double denom = std::sqrt(corrLL_ * corrRR_) + 1e-12;
    const double corr = std::clamp(corrLR_ / denom, -1.0, 1.0);
    double targetGuard = 1.0;
    if (corr < -0.2) {
        targetGuard = std::clamp((corr + 0.8) / 0.6, 0.0, 1.0);
    }
    const double guardAlpha = 1.0 - std::exp(-static_cast<double>(frames) / (0.025 * sampleRate_));
    smoothedCorrGuard_ += guardAlpha * (targetGuard - smoothedCorrGuard_);
    return static_cast<float>(1.0 + (static_cast<double>(w) - 1.0) * smoothedCorrGuard_);
}

double StereoWidth::updateCorrelationGuardSample(double l, double r, double width) {
    const double oneMinus = 1.0 - corrCoeff_;
    corrLR_ = corrCoeff_ * corrLR_ + oneMinus * (l * r);
    corrLL_ = corrCoeff_ * corrLL_ + oneMinus * (l * l);
    corrRR_ = corrCoeff_ * corrRR_ + oneMinus * (r * r);
    if (corrLL_ < 1e-24) corrLL_ = 0.0;
    if (corrRR_ < 1e-24) corrRR_ = 0.0;
    if (std::abs(corrLR_) < 1e-24) corrLR_ = 0.0;

    const double denom = std::sqrt(corrLL_ * corrRR_) + 1e-12;
    const double corr = std::clamp(corrLR_ / denom, -1.0, 1.0);
    double targetGuard = 1.0;
    if (corr < -0.2) {
        targetGuard = std::clamp((corr + 0.8) / 0.6, 0.0, 1.0);
    }
    smoothedCorrGuard_ += 0.002 * (targetGuard - smoothedCorrGuard_);
    if (width <= 1.0) {
        return width;
    }
    return 1.0 + (width - 1.0) * smoothedCorrGuard_;
}

void StereoWidth::process(float* L, float* R, int frames) {
    if (!L || !R || frames <= 0) return;

    constexpr double kTau = 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));

    if (!multiband_) {
        // Broadband mode
        const double prevWidth = smoothedWidth_;
        const double effTarget = enabled_ ? targetWidth_ : 1.0;
        smoothedWidth_ += smoothFactor * (effTarget - smoothedWidth_);
        if (smoothedWidth_ < 1e-15) smoothedWidth_ = 0.0;
        if (!enabled_ && std::abs(smoothedWidth_ - 1.0) < 1e-4) {
            smoothedWidth_ = 1.0;
            if (std::abs(prevWidth - 1.0) < 1e-4) return;
        }
        if (std::abs(prevWidth - 1.0) < 1e-5 && std::abs(smoothedWidth_ - 1.0) < 1e-5 &&
            std::abs(effTarget - 1.0) < 1e-5) {
            return;
        }

        const float wStart = static_cast<float>(prevWidth);
        const float wEnd = static_cast<float>(smoothedWidth_);
        if (std::abs(wEnd - wStart) < 1e-6f) {
            const float w = (wEnd > 1.0f) ? computeSafeWidthPlanar(L, R, frames, wEnd) : wEnd;
            int i = 0;
#if defined(PULSR_HAS_NEON)
            for (; i + 4 <= frames; i += 4) {
                float32x4_t vL = vld1q_f32(&L[i]);
                float32x4_t vR = vld1q_f32(&R[i]);
                float32x4_t vMid = vmulq_n_f32(vaddq_f32(vL, vR), 0.5f);
                float32x4_t vSide = vmulq_n_f32(vsubq_f32(vL, vR), 0.5f);
                float32x4_t vOutL = vfmaq_n_f32(vMid, vSide, w);
                float32x4_t vOutR = vfmsq_n_f32(vMid, vSide, w);
                vst1q_f32(&L[i], vOutL);
                vst1q_f32(&R[i], vOutR);
            }
#elif defined(PULSR_HAS_SSE)
            const __m128 vHalf = _mm_set1_ps(0.5f);
            const __m128 vW = _mm_set1_ps(w);
            for (; i + 4 <= frames; i += 4) {
                __m128 vL = _mm_loadu_ps(&L[i]);
                __m128 vR = _mm_loadu_ps(&R[i]);
                __m128 vMid = _mm_mul_ps(_mm_add_ps(vL, vR), vHalf);
                __m128 vSide = _mm_mul_ps(_mm_sub_ps(vL, vR), vHalf);
                __m128 vOutL = _mm_add_ps(vMid, _mm_mul_ps(vW, vSide));
                __m128 vOutR = _mm_sub_ps(vMid, _mm_mul_ps(vW, vSide));
                _mm_storeu_ps(&L[i], vOutL);
                _mm_storeu_ps(&R[i], vOutR);
            }
#endif
            for (; i < frames; ++i) {
                const float l = L[i];
                const float r = R[i];
                const float mid = 0.5f * (l + r);
                const float side = 0.5f * (l - r);
                L[i] = mid + w * side;
                R[i] = mid - w * side;
            }
        } else {
            const float wStep = (wEnd - wStart) / static_cast<float>(frames);
            float w = wStart;
            for (int i = 0; i < frames; ++i) {
                const float l = L[i];
                const float r = R[i];
                const float mid = 0.5f * (l + r);
                const float side = 0.5f * (l - r);
                L[i] = mid + w * side;
                R[i] = mid - w * side;
                w += wStep;
            }
        }
        return;
    }

    // 3-Band Multiband Stereo Imager with Bass Mono
    const double prevLow = smoothedLowWidth_;
    const double prevMid = smoothedMidWidth_;
    const double prevHigh = smoothedHighWidth_;
    const double effLow = enabled_ ? targetLowWidth_ : 1.0;
    const double effMid = enabled_ ? targetMidWidth_ : 1.0;
    const double effHigh = enabled_ ? targetHighWidth_ : 1.0;
    smoothedLowWidth_ += smoothFactor * (effLow - smoothedLowWidth_);
    smoothedMidWidth_ += smoothFactor * (effMid - smoothedMidWidth_);
    smoothedHighWidth_ += smoothFactor * (effHigh - smoothedHighWidth_);

    if (!enabled_ && std::abs(smoothedLowWidth_ - 1.0) < 1e-4 &&
        std::abs(smoothedMidWidth_ - 1.0) < 1e-4 && std::abs(smoothedHighWidth_ - 1.0) < 1e-4) {
        smoothedLowWidth_ = 1.0;
        smoothedMidWidth_ = 1.0;
        smoothedHighWidth_ = 1.0;
        if (std::abs(prevLow - 1.0) < 1e-4 &&
            std::abs(prevMid - 1.0) < 1e-4 &&
            std::abs(prevHigh - 1.0) < 1e-4) {
            return;
        }
    }

    const double invFrames = 1.0 / static_cast<double>(frames);
    const double stepLow = (smoothedLowWidth_ - prevLow) * invFrames;
    const double stepMid = (smoothedMidWidth_ - prevMid) * invFrames;
    const double stepHigh = (smoothedHighWidth_ - prevHigh) * invFrames;
    double wLow = prevLow;
    double wMid = prevMid;
    double wHigh = prevHigh;

    for (int i = 0; i < frames; ++i) {
        const double inL = std::isfinite(L[i]) ? static_cast<double>(L[i]) : 0.0;
        const double inR = std::isfinite(R[i]) ? static_cast<double>(R[i]) : 0.0;

        // 1. Split low vs (mid+high)
        double lowL, lowR, midHighL, midHighR;
        crossoverLow_[0].process(inL, inR, lowL, lowR, midHighL, midHighR);

        // 2. Split mid vs high
        double midL, midR, highL, highR;
        crossoverHigh_[0].process(midHighL, midHighR, midL, midR, highL, highR);

        // FIX M-22: allpass-compensate the low band for the high crossover it
        // bypasses. mid+high already reconstruct to HP_f1*(LP_f2+HP_f2) =
        // HP_f1*AP_f2; running the low band (LP_f1) through the matched allpass
        // AP_f2 (= LP+HP of lowBandAllpass_) makes the sum AP_f2*(LP_f1+HP_f1) =
        // AP_f1*AP_f2 -> exactly magnitude-flat and phase-coherent at neutral
        // width. (This is the full tree for this serial split; mid and high
        // already pass through both crossovers.)
        double apLpL, apLpR, apHpL, apHpR;
        lowBandAllpass_[0].process(lowL, lowR, apLpL, apLpR, apHpL, apHpR);
        lowL = apLpL + apHpL;
        lowR = apLpR + apHpR;

        // 3. Process each band with its dedicated stereo width (guarded when > 1.0)
        const double guardLow = updateCorrelationGuardSample(inL, inR, wLow);
        const double guardMid = (wMid > 1.0) ? (1.0 + (wMid - 1.0) * smoothedCorrGuard_) : wMid;
        const double guardHigh = (wHigh > 1.0) ? (1.0 + (wHigh - 1.0) * smoothedCorrGuard_) : wHigh;

        // Low band (defaults to mono when wLow == 0.0)
        const double mLow = 0.5 * (lowL + lowR);
        const double sLow = 0.5 * (lowL - lowR);
        const double outLowL = mLow + guardLow * sLow;
        const double outLowR = mLow - guardLow * sLow;

        // Mid band
        const double mMid = 0.5 * (midL + midR);
        const double sMid = 0.5 * (midL - midR);
        const double outMidL = mMid + guardMid * sMid;
        const double outMidR = mMid - guardMid * sMid;

        // High band
        const double mHigh = 0.5 * (highL + highR);
        const double sHigh = 0.5 * (highL - highR);
        const double outHighL = mHigh + guardHigh * sHigh;
        const double outHighR = mHigh - guardHigh * sHigh;

        // 4. Sum bands back together
        L[i] = static_cast<float>(outLowL + outMidL + outHighL);
        R[i] = static_cast<float>(outLowR + outMidR + outHighR);

        wLow += stepLow;
        wMid += stepMid;
        wHigh += stepHigh;
    }
}

void StereoWidth::processInterleaved(float* buffer, int frames, int channels) {
    if (!buffer || frames <= 0 || channels < 2) return;

    constexpr double kTau = 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));

    if (!multiband_) {
        // Broadband mode
        const double prevWidth = smoothedWidth_;
        const double effTarget = enabled_ ? targetWidth_ : 1.0;
        smoothedWidth_ += smoothFactor * (effTarget - smoothedWidth_);
        if (smoothedWidth_ < 1e-15) smoothedWidth_ = 0.0;
        if (!enabled_ && std::abs(smoothedWidth_ - 1.0) < 1e-4) {
            smoothedWidth_ = 1.0;
            if (std::abs(prevWidth - 1.0) < 1e-4) return;
        }
        if (std::abs(prevWidth - 1.0) < 1e-5 && std::abs(smoothedWidth_ - 1.0) < 1e-5 &&
            std::abs(effTarget - 1.0) < 1e-5) {
            return;
        }

        const float wStart = static_cast<float>(prevWidth);
        const float wEnd = static_cast<float>(smoothedWidth_);
        const float wStep = (wEnd - wStart) / static_cast<float>(frames);
        const bool isSteady = std::abs(wEnd - wStart) < 1e-6f;
        if (channels == 2) {
            if (isSteady) {
                const float w = (wEnd > 1.0f) ? computeSafeWidthInterleaved(buffer, frames, channels, wEnd) : wEnd;
                int i = 0;
#if defined(PULSR_HAS_NEON)
                for (; i + 4 <= frames; i += 4) {
                    float32x4x2_t vIn = vld2q_f32(buffer + i * 2);
                    float32x4_t vMid = vmulq_n_f32(vaddq_f32(vIn.val[0], vIn.val[1]), 0.5f);
                    float32x4_t vSide = vmulq_n_f32(vsubq_f32(vIn.val[0], vIn.val[1]), 0.5f);
                    float32x4x2_t vOut;
                    vOut.val[0] = vfmaq_n_f32(vMid, vSide, w);
                    vOut.val[1] = vfmsq_n_f32(vMid, vSide, w);
                    vst2q_f32(buffer + i * 2, vOut);
                }
#elif defined(PULSR_HAS_SSE)
                const __m128 vHalf = _mm_set1_ps(0.5f);
                const __m128 vW = _mm_set1_ps(w);
                for (; i + 4 <= frames; i += 4) {
                    __m128 v0 = _mm_loadu_ps(buffer + i * 2);     // [L0, R0, L1, R1]
                    __m128 v1 = _mm_loadu_ps(buffer + i * 2 + 4); // [L2, R2, L3, R3]
                    __m128 vL = _mm_shuffle_ps(v0, v1, _MM_SHUFFLE(2, 0, 2, 0)); // [L0, L1, L2, L3]
                    __m128 vR = _mm_shuffle_ps(v0, v1, _MM_SHUFFLE(3, 1, 3, 1)); // [R0, R1, R2, R3]
                    __m128 vMid = _mm_mul_ps(_mm_add_ps(vL, vR), vHalf);
                    __m128 vSide = _mm_mul_ps(_mm_sub_ps(vL, vR), vHalf);
                    __m128 vOutL = _mm_add_ps(vMid, _mm_mul_ps(vW, vSide));
                    __m128 vOutR = _mm_sub_ps(vMid, _mm_mul_ps(vW, vSide));
                    __m128 out0 = _mm_unpacklo_ps(vOutL, vOutR); // [L0, R0, L1, R1]
                    __m128 out1 = _mm_unpackhi_ps(vOutL, vOutR); // [L2, R2, L3, R3]
                    _mm_storeu_ps(buffer + i * 2, out0);
                    _mm_storeu_ps(buffer + i * 2 + 4, out1);
                }
#endif
                for (; i < frames; ++i) {
                    const float l = buffer[i * 2];
                    const float r = buffer[i * 2 + 1];
                    const float mid = 0.5f * (l + r);
                    const float side = 0.5f * (l - r);
                    buffer[i * 2] = mid + w * side;
                    buffer[i * 2 + 1] = mid - w * side;
                }
            } else {
                float w = wStart;
                for (int i = 0; i < frames; ++i) {
                    const float l = buffer[i * 2];
                    const float r = buffer[i * 2 + 1];
                    const float mid = 0.5f * (l + r);
                    const float side = 0.5f * (l - r);
                    buffer[i * 2] = mid + w * side;
                    buffer[i * 2 + 1] = mid - w * side;
                    w += wStep;
                }
            }
        } else {
            float w = wStart;
            for (int i = 0; i < frames; ++i) {
                for (int ch = 0; ch + 1 < channels; ch += 2) {
                    const float l = buffer[i * channels + ch];
                    const float r = buffer[i * channels + ch + 1];
                    const float mid = 0.5f * (l + r);
                    const float side = 0.5f * (l - r);
                    buffer[i * channels + ch] = mid + w * side;
                    buffer[i * channels + ch + 1] = mid - w * side;
                }
                w += wStep;
            }
        }
        return;
    }

    // 3-Band Multiband Stereo Imager with Bass Mono
    const double prevLow = smoothedLowWidth_;
    const double prevMid = smoothedMidWidth_;
    const double prevHigh = smoothedHighWidth_;
    const double effLow = enabled_ ? targetLowWidth_ : 1.0;
    const double effMid = enabled_ ? targetMidWidth_ : 1.0;
    const double effHigh = enabled_ ? targetHighWidth_ : 1.0;
    smoothedLowWidth_ += smoothFactor * (effLow - smoothedLowWidth_);
    smoothedMidWidth_ += smoothFactor * (effMid - smoothedMidWidth_);
    smoothedHighWidth_ += smoothFactor * (effHigh - smoothedHighWidth_);

    if (!enabled_ && std::abs(smoothedLowWidth_ - 1.0) < 1e-4 &&
        std::abs(smoothedMidWidth_ - 1.0) < 1e-4 && std::abs(smoothedHighWidth_ - 1.0) < 1e-4) {
        smoothedLowWidth_ = 1.0;
        smoothedMidWidth_ = 1.0;
        smoothedHighWidth_ = 1.0;
        if (std::abs(prevLow - 1.0) < 1e-4 &&
            std::abs(prevMid - 1.0) < 1e-4 &&
            std::abs(prevHigh - 1.0) < 1e-4) {
            return;
        }
    }

    const double invFrames = 1.0 / static_cast<double>(frames);
    const double stepLow = (smoothedLowWidth_ - prevLow) * invFrames;
    const double stepMid = (smoothedMidWidth_ - prevMid) * invFrames;
    const double stepHigh = (smoothedHighWidth_ - prevHigh) * invFrames;
    double wLow = prevLow;
    double wMid = prevMid;
    double wHigh = prevHigh;

    for (int i = 0; i < frames; ++i) {
        for (int ch = 0; ch + 1 < channels; ch += 2) {
            const int p = std::min(ch / 2, MAX_PAIRS - 1);
            const float rawL = buffer[i * channels + ch];
            const float rawR = buffer[i * channels + ch + 1];
            const double inL = std::isfinite(rawL) ? static_cast<double>(rawL) : 0.0;
            const double inR = std::isfinite(rawR) ? static_cast<double>(rawR) : 0.0;

            double lowL, lowR, midHighL, midHighR;
            crossoverLow_[p].process(inL, inR, lowL, lowR, midHighL, midHighR);

            double midL, midR, highL, highR;
            crossoverHigh_[p].process(midHighL, midHighR, midL, midR, highL, highR);

            // FIX M-22: allpass-compensate the low band (see process()).
            double apLpL, apLpR, apHpL, apHpR;
            lowBandAllpass_[p].process(lowL, lowR, apLpL, apLpR, apHpL, apHpR);
            lowL = apLpL + apHpL;
            lowR = apLpR + apHpR;

            const double guardLow = (p == 0)
                ? updateCorrelationGuardSample(inL, inR, wLow)
                : ((wLow > 1.0) ? (1.0 + (wLow - 1.0) * smoothedCorrGuard_) : wLow);
            const double guardMid = (wMid > 1.0) ? (1.0 + (wMid - 1.0) * smoothedCorrGuard_) : wMid;
            const double guardHigh = (wHigh > 1.0) ? (1.0 + (wHigh - 1.0) * smoothedCorrGuard_) : wHigh;

            const double mLow = 0.5 * (lowL + lowR);
            const double sLow = 0.5 * (lowL - lowR);
            const double outLowL = mLow + guardLow * sLow;
            const double outLowR = mLow - guardLow * sLow;

            const double mMid = 0.5 * (midL + midR);
            const double sMid = 0.5 * (midL - midR);
            const double outMidL = mMid + guardMid * sMid;
            const double outMidR = mMid - guardMid * sMid;

            const double mHigh = 0.5 * (highL + highR);
            const double sHigh = 0.5 * (highL - highR);
            const double outHighL = mHigh + guardHigh * sHigh;
            const double outHighR = mHigh - guardHigh * sHigh;

            buffer[i * channels + ch] = static_cast<float>(outLowL + outMidL + outHighL);
            buffer[i * channels + ch + 1] = static_cast<float>(outLowR + outMidR + outHighR);
        }
        wLow += stepLow;
        wMid += stepMid;
        wHigh += stepHigh;
    }
}
