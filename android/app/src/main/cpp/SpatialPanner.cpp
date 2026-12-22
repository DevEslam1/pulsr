// android/app/src/main/cpp/SpatialPanner.cpp
#include "SpatialPanner.h"
#include <algorithm>
#include <cmath>

namespace {
constexpr double kSqrt2 = 1.41421356237309504880;
} // namespace

SpatialPanner::SpatialPanner() {
    setSampleRate(48000.0);
    setBalance(0.0);
    setMono(false);
    reset();
}

void SpatialPanner::computePanGains(double balance, float& outL, float& outR) {
    const double clamped = std::clamp(std::isfinite(balance) ? balance : 0.0, -1.0, 1.0);
    if (clamped == 0.0) {
        // Exact unity at center so balanced stereo bypass is bit-transparent.
        outL = 1.0f;
        outR = 1.0f;
        return;
    }
    const double theta = (clamped + 1.0) * (M_PI / 4.0); // 0 (left) to pi/2 (right)
    const float gL = static_cast<float>(std::cos(theta) * kSqrt2);
    const float gR = static_cast<float>(std::sin(theta) * kSqrt2);
    outL = std::isfinite(gL) ? gL : 1.0f;
    outR = std::isfinite(gR) ? gR : 1.0f;
}

void SpatialPanner::setSampleRate(double sampleRate) {
    if (!std::isfinite(sampleRate)) sampleRate = 48000.0;
    if (sampleRate < 8000.0) sampleRate = 8000.0;
    if (sampleRate > 768000.0) sampleRate = 768000.0;
    sampleRate_ = sampleRate;
}

void SpatialPanner::setBalance(double balance) {
    targetBalance_ = std::clamp(std::isfinite(balance) ? balance : 0.0, -1.0, 1.0);
}

void SpatialPanner::setMono(bool mono) {
    mono_ = mono;
}

void SpatialPanner::applyParams(const PannerParamSet& params) {
    targetBalance_ = std::clamp(std::isfinite(params.balance) ? params.balance : 0.0, -1.0, 1.0);
    mono_ = params.monoMix;
}

void SpatialPanner::reset() {
    smoothedBalance_ = targetBalance_;
    computePanGains(smoothedBalance_, gainL_, gainR_);
}

void SpatialPanner::process(float* L, float* R, int frames) {
    if (!L || !R || frames <= 0) return;

    // Bit-exact bypass when centered with no mono fold-down and no active ramp.
    if (!mono_ && targetBalance_ == 0.0 && smoothedBalance_ == 0.0 &&
        gainL_ == 1.0f && gainR_ == 1.0f) {
        return;
    }

    // Explicit 15ms time-constant smoothing derived from sampleRate_ and frame count
    constexpr double kTau = 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));
    smoothedBalance_ += smoothFactor * (targetBalance_ - smoothedBalance_);
    if (std::abs(targetBalance_ - smoothedBalance_) < 1e-6) {
        smoothedBalance_ = targetBalance_;
    }
    if (std::abs(smoothedBalance_) < 1e-25) smoothedBalance_ = 0.0;

    // Constant-power pan law with per-sample linear gain ramping (zero zipper noise).
    float targetGainL = 1.0f;
    float targetGainR = 1.0f;
    computePanGains(smoothedBalance_, targetGainL, targetGainR);
    const float stepL = (targetGainL - gainL_) / static_cast<float>(frames);
    const float stepR = (targetGainR - gainR_) / static_cast<float>(frames);
    float gL = gainL_;
    float gR = gainR_;

    for (int i = 0; i < frames; ++i) {
        float l = std::isfinite(L[i]) ? L[i] : 0.0f;
        float r = std::isfinite(R[i]) ? R[i] : 0.0f;

        if (mono_) {
            const float monoSample = 0.5f * (l + r);
            l = monoSample;
            r = monoSample;
        }

        const float outL = l * gL;
        const float outR = r * gR;
        L[i] = std::isfinite(outL) ? outL : 0.0f;
        R[i] = std::isfinite(outR) ? outR : 0.0f;
        gL += stepL;
        gR += stepR;
    }

    gainL_ = targetGainL;
    gainR_ = targetGainR;
}

void SpatialPanner::processInterleaved(float* buffer, int frames, int channels) {
    if (!buffer || frames <= 0 || channels < 2) return;

    // Bit-exact bypass when centered with no mono fold-down and no active ramp.
    if (!mono_ && targetBalance_ == 0.0 && smoothedBalance_ == 0.0 &&
        gainL_ == 1.0f && gainR_ == 1.0f) {
        return;
    }

    // Explicit 15ms time-constant smoothing derived from sampleRate_ and frame count
    constexpr double kTau = 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));
    smoothedBalance_ += smoothFactor * (targetBalance_ - smoothedBalance_);
    if (std::abs(targetBalance_ - smoothedBalance_) < 1e-6) {
        smoothedBalance_ = targetBalance_;
    }
    if (std::abs(smoothedBalance_) < 1e-25) smoothedBalance_ = 0.0;

    // Constant-power pan law with per-sample linear gain ramping (zero zipper noise).
    float targetGainL = 1.0f;
    float targetGainR = 1.0f;
    computePanGains(smoothedBalance_, targetGainL, targetGainR);
    const float stepL = (targetGainL - gainL_) / static_cast<float>(frames);
    const float stepR = (targetGainR - gainR_) / static_cast<float>(frames);
    float gL = gainL_;
    float gR = gainR_;

    // Process pairwise channels (0/1, 2/3, etc.)
    for (int i = 0; i < frames; ++i) {
        for (int ch = 0; ch < channels - 1; ch += 2) {
            float l = std::isfinite(buffer[i * channels + ch]) ? buffer[i * channels + ch] : 0.0f;
            float r = std::isfinite(buffer[i * channels + ch + 1]) ? buffer[i * channels + ch + 1] : 0.0f;

            if (mono_) {
                const float monoSample = 0.5f * (l + r);
                l = monoSample;
                r = monoSample;
            }

            const float outL = l * gL;
            const float outR = r * gR;
            buffer[i * channels + ch] = std::isfinite(outL) ? outL : 0.0f;
            buffer[i * channels + ch + 1] = std::isfinite(outR) ? outR : 0.0f;
        }
        gL += stepL;
        gR += stepR;
    }

    gainL_ = targetGainL;
    gainR_ = targetGainR;
}
