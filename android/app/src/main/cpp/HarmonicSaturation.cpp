// android/app/src/main/cpp/HarmonicSaturation.cpp
#include "HarmonicSaturation.h"
#include <cstring>

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#define PULSR_HAS_NEON 1
#elif defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(_M_IX86)
#include <emmintrin.h>
#include <xmmintrin.h>
#define PULSR_HAS_SSE 1
#endif

namespace {
constexpr double kMaxDrive = 5.0;
constexpr double kTiltHpHz = 1800.0;
} // namespace

// 64-tap polyphase sinc, Kaiser windowed (beta=9.0), across 4 phases
// (16 taps per phase). True linear-phase prototype (fc = 0.125*Fs_os, each phase
// normalized to unity DC gain); the combined interpolate->decimate impulse
// response is symmetric with its peak at base sample 15 (= DRY_DELAY) and total
// DC gain 1.0. Stopband attenuation: >90 dB above 0.18*Fs_os, >93 dB above 0.20*Fs_os.
const float HarmonicSaturation::polyphase4x_[OVERSAMPLE_FACTOR][TAPS_PER_PHASE] = {
    { -0.00001414f, +0.00025696f, -0.00126684f, +0.00410317f, -0.01053445f, +0.02362134f, -0.05091225f, +0.13209017f, +0.97345350f, -0.09925604f, +0.04186120f, -0.01945977f, +0.00845616f, -0.00314082f, +0.00089489f, -0.00015308f },  // Phase 0
    { -0.00009615f, +0.00098072f, -0.00422389f, +0.01275864f, -0.03141585f, +0.06902300f, -0.15078505f, +0.45809430f, +0.77668593f, -0.18775055f, +0.08346230f, -0.03853021f, +0.01622845f, -0.00571147f, +0.00148191f, -0.00020208f },  // Phase 1
    { -0.00020208f, +0.00148191f, -0.00571147f, +0.01622845f, -0.03853021f, +0.08346230f, -0.18775055f, +0.77668593f, +0.45809430f, -0.15078505f, +0.06902300f, -0.03141585f, +0.01275864f, -0.00422389f, +0.00098072f, -0.00009615f },  // Phase 2
    { -0.00015308f, +0.00089489f, -0.00314082f, +0.00845616f, -0.01945977f, +0.04186120f, -0.09925604f, +0.97345350f, +0.13209017f, -0.05091225f, +0.02362134f, -0.01053445f, +0.00410317f, -0.00126684f, +0.00025696f, -0.00001414f }   // Phase 3
};

HarmonicSaturation::HarmonicSaturation() {
    setSampleRate(48000.0);
    configure(0.0, 0.5, 0.0, 0);
    reset();
}

void HarmonicSaturation::setSampleRate(double sampleRate) {
    if (sampleRate < 8000.0) sampleRate = 8000.0;
    if (sampleRate > 768000.0) sampleRate = 768000.0;
    sampleRate_ = sampleRate;
    for (int c = 0; c < MAX_CHANNELS / 2; ++c) {
        crossover_[c].configure(sampleRate_, kMultibandCrossoverHz);
    }
    configure(drive_, mix_, tilt_, mode_, multiband_);
}

void HarmonicSaturation::configure(double drive, double mix, double tilt, int mode, bool multiband) {
    drive_ = std::clamp(std::isfinite(drive) ? drive : 0.0, 0.0, 1.0);
    mix_ = std::clamp(std::isfinite(mix) ? mix : 0.5, 0.0, 1.0);
    tilt_ = std::clamp(std::isfinite(tilt) ? tilt : 0.0, 0.0, 1.0);
    const int newMode = std::clamp(mode, 0, 2);
    if (newMode != mode_) {
        if ((enabled_ || smoothedEnabledMix_ >= 1e-4f) && k_ > 1e-9) {
            prevMode_ = mode_;
            modeCrossfadeProgress_ = 0.0f;
        } else {
            prevMode_ = newMode;
            modeCrossfadeProgress_ = 1.0f;
        }
        mode_ = newMode;
    }
    if (multiband != multiband_ && !enabled_ && smoothedEnabledMix_ < 1e-4f) {
        // Dormant stage: no audible transition to smooth.
        multibandMix_ = multiband ? 1.0f : 0.0f;
    }
    multiband_ = multiband;
    for (int c = 0; c < MAX_CHANNELS / 2; ++c) {
        crossover_[c].configure(sampleRate_, kMultibandCrossoverHz);
    }
    k_ = drive_ * kMaxDrive;

    const double fc = kTiltHpHz / (sampleRate_ * OVERSAMPLE_FACTOR);
    tiltHpCoeff_ = static_cast<float>(1.0 - std::exp(-2.0 * M_PI * fc));

    // DC blocker for the asymmetric modes. Runs at the base rate (after the
    // 4x decimation average), so its pole is derived from sampleRate_ to keep
    // a constant ~5 Hz corner instead of the previous fixed 0.9995 pole, whose
    // corner drifted from ~3.8 Hz @48k up to ~61 Hz @768k (audible bass loss).
    dcCoeff_ = static_cast<float>(std::exp(-2.0 * M_PI * 5.0 / sampleRate_));
}

void HarmonicSaturation::applyParams(const SaturationParamSet& params) {
    enabled_ = params.enabled;
    configure(params.drive, params.mix, params.tilt, params.mode, params.multiband);
}

void HarmonicSaturation::reset() {
    std::memset(hpState_, 0, sizeof(hpState_));
    std::memset(history_, 0, sizeof(history_));
    std::memset(adaaPrevX_, 0, sizeof(adaaPrevX_));
    std::memset(dcX_, 0, sizeof(dcX_));
    std::memset(dcY_, 0, sizeof(dcY_));
    std::memset(decimHistory_, 0, sizeof(decimHistory_));
    decimIdx_ = 0;
    wasDriveActive_ = false;
    std::memset(dryDelay_, 0, sizeof(dryDelay_));
    dryDelayPos_ = 0;
    for (int c = 0; c < MAX_CHANNELS / 2; ++c) {
        crossover_[c].reset();
    }
    std::memset(subDelay_, 0, sizeof(subDelay_));
    smoothedEnabledMix_ = enabled_ ? 1.0f : 0.0f;
    smoothedDrive_ = drive_;
    smoothedMix_ = mix_;
    smoothedTilt_ = tilt_;
    prevMode_ = mode_;
    modeCrossfadeProgress_ = 1.0f;
    multibandMix_ = multiband_ ? 1.0f : 0.0f;
}

void HarmonicSaturation::smoothParameters(int frames) {
    if (frames <= 0) return;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * 0.020));
    smoothedDrive_ += smoothFactor * (drive_ - smoothedDrive_);
    smoothedMix_ += smoothFactor * (mix_ - smoothedMix_);
    smoothedTilt_ += smoothFactor * (tilt_ - smoothedTilt_);
    if (std::abs(smoothedDrive_ - drive_) < 1e-5) smoothedDrive_ = drive_;
    if (std::abs(smoothedMix_ - mix_) < 1e-5) smoothedMix_ = mix_;
    if (std::abs(smoothedTilt_ - tilt_) < 1e-5) smoothedTilt_ = tilt_;
}

static inline float computeInvNorm(double k) {
    if (k <= 1e-9) return 1.0f;
    // Small-signal unity (lim_{k->0} tanh(k*x)/tanh(k) = x) combined with
    // soft crest-factor loudness compensation at higher drive so full-scale
    // signals retain musical warmth and body without -14 dB volume collapse.
    const double denom = std::tanh(k) * std::sqrt(1.0 + 0.12 * k * k);
    return (denom > 1e-9) ? static_cast<float>(1.0 / denom) : 1.0f;
}

static inline float shapeSample(float x, double k, float invNorm, int mode) {
    const float xin = static_cast<float>(k) * x;
    if (mode == 1) {
        // Tube (Triode / 6J1): biased soft clip. tanh is strictly monotonic
        // with a bounded (-1, 1) range, and the input bias makes the curve
        // asymmetric, generating even (2nd) harmonics. The resulting DC offset
        // is removed by the post de-emphasis DC blocker. (The previous
        // quadratic ratio was algebraically identical to x for any input, so
        // Tube mode produced no harmonics at all.)
        constexpr float kTubeBias = 0.40f;
        constexpr float kTubeQuiescent = 0.37994896f; // std::tanh(0.40f)
        return (std::tanh(xin + kTubeBias) - kTubeQuiescent) * invNorm;
    } else if (mode == 2) {
        // Analog Class-A single-ended transistor: stronger asymmetry for a
        // fatter even-harmonic ratio. Monotonic and bounded, unlike the old
        // cubic curve which folded back above |xin|~1.77 and changed sign.
        constexpr float kAnalogBias = 0.80f;
        constexpr float kAnalogQuiescent = 0.66403677f; // std::tanh(0.80f)
        return (std::tanh(xin + kAnalogBias) - kAnalogQuiescent) * invNorm;
    }
    // Mode 0: Tape (symmetric tanh)
    return std::tanh(xin) * invNorm;
}

// Numerically stable ln(cosh(u)) = |u| + ln(1 + exp(-2|u|)) - ln(2)
static inline double logCosh(double u) {
    constexpr double kLn2 = 0.69314718055994530941723212145818;
    const double a = std::abs(u);
    return a + std::log1p(std::exp(-2.0 * a)) - kLn2;
}

// 1st-order Antiderivative Antialiasing (ADAA) for the tanh / biased-triode /
// Class-A waveshapers. Evaluated in double precision to suppress cancellation
// near small differences; falls back to midpoint evaluation when
// |x - xPrev| < 1e-5f or |k*(x - xPrev)| < 1e-5.
static inline float shapeSampleAdaa(float x, float xPrev, double k, float invNorm, int mode) {
    const float dxF = x - xPrev;
    const double u = k * static_cast<double>(x);
    const double uPrev = k * static_cast<double>(xPrev);
    const double du = u - uPrev;
    if (std::abs(dxF) < 1e-5f || std::abs(du) < 1e-5) {
        return shapeSample(0.5f * (x + xPrev), k, invNorm, mode);
    }

    double adaa = 0.0;
    if (mode == 1) {
        constexpr double kTubeBias = 0.40;
        constexpr double kTubeQuiescent = 0.3799489622552249; // std::tanh(0.40)
        const double F1 = logCosh(u + kTubeBias) - kTubeQuiescent * u;
        const double F0 = logCosh(uPrev + kTubeBias) - kTubeQuiescent * uPrev;
        adaa = (F1 - F0) / du;
    } else if (mode == 2) {
        constexpr double kAnalogBias = 0.80;
        constexpr double kAnalogQuiescent = 0.6640367702678489; // std::tanh(0.80)
        const double F1 = logCosh(u + kAnalogBias) - kAnalogQuiescent * u;
        const double F0 = logCosh(uPrev + kAnalogBias) - kAnalogQuiescent * uPrev;
        adaa = (F1 - F0) / du;
    } else {
        adaa = (logCosh(u) - logCosh(uPrev)) / du;
    }
    const float out = static_cast<float>(adaa) * invNorm;
    return std::isfinite(out) ? out : shapeSample(x, k, invNorm, mode);
}

inline void HarmonicSaturation::processFrameStereo(float inL, float inR, float& outL, float& outR,
                                                   float currentEnabledMix, float multibandMix,
                                                   double k, float mix,
                                                   float tilt, float hpCoeff, int mode, float invNorm) {
    if (!std::isfinite(inL)) inL = 0.0f;
    if (!std::isfinite(inR)) inR = 0.0f;

    float satInL = inL;
    float satInR = inR;
    float subL = 0.0f;
    float subR = 0.0f;

    if (multibandMix > 0.0001f) {
        double outLpL = 0.0, outLpR = 0.0, outHpL = 0.0, outHpR = 0.0;
        crossover_[0].process(inL, inR, outLpL, outLpR, outHpL, outHpR);
        // Blend the split routing with the full-band path so a live multiband
        // toggle is continuous instead of switching the shaper's input source.
        subL = static_cast<float>(outLpL) * multibandMix;
        subR = static_cast<float>(outLpR) * multibandMix;
        satInL = multibandMix * static_cast<float>(outHpL) + (1.0f - multibandMix) * inL;
        satInR = multibandMix * static_cast<float>(outHpR) + (1.0f - multibandMix) * inR;
    }

    const float dryL = dryDelay_[0][dryDelayPos_];
    const float dryR = dryDelay_[1][dryDelayPos_];
    dryDelay_[0][dryDelayPos_] = satInL;
    dryDelay_[1][dryDelayPos_] = satInR;

    const float delayedSubL = subDelay_[0][dryDelayPos_];
    const float delayedSubR = subDelay_[1][dryDelayPos_];
    subDelay_[0][dryDelayPos_] = subL;
    subDelay_[1][dryDelayPos_] = subR;

    dryDelayPos_ = (dryDelayPos_ + 1) % DRY_DELAY;

    for (int t = TAPS_PER_PHASE - 1; t > 0; --t) {
        history_[0][t] = history_[0][t - 1];
        history_[1][t] = history_[1][t - 1];
    }
    history_[0][0] = satInL;
    history_[1][0] = satInR;

    float dryTapL = dryL;
    float dryTapR = dryR;
    // Scale the delayed low-band re-injection by the current routing weight so
    // the ring's residual (written at the previous weight) cannot leak a
    // double-bass transient after a multiband toggle-off.
    float subTapL = delayedSubL * multibandMix;
    float subTapR = delayedSubR * multibandMix;
    float wetL = dryL;
    float wetR = dryR;

    if (k > 1e-9) {
        float& hpL = hpState_[0];
        float& hpR = hpState_[1];

        for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
            float sub_sL = 0.0f;
            float sub_sR = 0.0f;
#if defined(PULSR_HAS_NEON)
            float32x2_t vSub = vdup_n_f32(0.0f);
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const float coeff = polyphase4x_[p][t];
                float32x2_t vHist = { history_[0][t], history_[1][t] };
                vSub = vfma_n_f32(vSub, vHist, coeff);
            }
            sub_sL = vget_lane_f32(vSub, 0);
            sub_sR = vget_lane_f32(vSub, 1);
#elif defined(PULSR_HAS_SSE)
            __m128 vSub = _mm_setzero_ps();
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const float coeff = polyphase4x_[p][t];
                __m128 vHist = _mm_set_ps(0.0f, 0.0f, history_[1][t], history_[0][t]);
                __m128 vC = _mm_set1_ps(coeff);
                vSub = _mm_add_ps(vSub, _mm_mul_ps(vHist, vC));
            }
            alignas(16) float subArr[4];
            _mm_store_ps(subArr, vSub);
            sub_sL = subArr[0];
            sub_sR = subArr[1];
#else
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const float coeff = polyphase4x_[p][t];
                sub_sL += history_[0][t] * coeff;
                sub_sR += history_[1][t] * coeff;
            }
#endif

            float emphL = sub_sL;
            float emphR = sub_sR;
            if (tilt > 0.0f) {
                hpL += hpCoeff * (sub_sL - hpL);
                hpR += hpCoeff * (sub_sR - hpR);
                if (!std::isfinite(hpL)) hpL = 0.0f;
                if (!std::isfinite(hpR)) hpR = 0.0f;
                emphL = sub_sL + tilt * (sub_sL - hpL);
                emphR = sub_sR + tilt * (sub_sR - hpR);
            }

            const int dIdx = (decimIdx_ + p) % DECIM_HISTORY_LEN;
            float shL = shapeSampleAdaa(emphL, adaaPrevX_[0], k, invNorm, mode);
            float shR = shapeSampleAdaa(emphR, adaaPrevX_[1], k, invNorm, mode);
            if (modeCrossfadeProgress_ < 1.0f) {
                const float oldShL = shapeSampleAdaa(emphL, adaaPrevX_[0], k, invNorm, prevMode_);
                const float oldShR = shapeSampleAdaa(emphR, adaaPrevX_[1], k, invNorm, prevMode_);
                const float cfAngle = modeCrossfadeProgress_ * (static_cast<float>(M_PI) * 0.5f);
                const float oldW = std::cos(cfAngle);
                const float newW = std::sin(cfAngle);
                shL = oldW * oldShL + newW * shL;
                shR = oldW * oldShR + newW * shR;
            }
            adaaPrevX_[0] = emphL;
            adaaPrevX_[1] = emphR;
            decimHistory_[0][dIdx] = shL;
            decimHistory_[1][dIdx] = shR;
        }
        decimIdx_ = (decimIdx_ + OVERSAMPLE_FACTOR) % DECIM_HISTORY_LEN;

        wetL = 0.0f;
        wetR = 0.0f;
#if defined(PULSR_HAS_NEON)
        float32x2_t vWet = vdup_n_f32(0.0f);
        for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const int k_idx = t * OVERSAMPLE_FACTOR + p;
                const int hIdx = (decimIdx_ - 1 - k_idx + DECIM_HISTORY_LEN * 2) % DECIM_HISTORY_LEN;
                float32x2_t vDecim = { decimHistory_[0][hIdx], decimHistory_[1][hIdx] };
                vWet = vfma_n_f32(vWet, vDecim, polyphase4x_[p][t]);
            }
        }
        wetL = vget_lane_f32(vWet, 0) * 0.25f;
        wetR = vget_lane_f32(vWet, 1) * 0.25f;
#elif defined(PULSR_HAS_SSE)
        __m128 vWet = _mm_setzero_ps();
        for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const int k_idx = t * OVERSAMPLE_FACTOR + p;
                const int hIdx = (decimIdx_ - 1 - k_idx + DECIM_HISTORY_LEN * 2) % DECIM_HISTORY_LEN;
                __m128 vDecim = _mm_set_ps(0.0f, 0.0f, decimHistory_[1][hIdx], decimHistory_[0][hIdx]);
                __m128 vC = _mm_set1_ps(polyphase4x_[p][t]);
                vWet = _mm_add_ps(vWet, _mm_mul_ps(vDecim, vC));
            }
        }
        alignas(16) float wetArr[4];
        _mm_store_ps(wetArr, vWet);
        wetL = wetArr[0] * 0.25f;
        wetR = wetArr[1] * 0.25f;
#else
        for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
            for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                const int k_idx = t * OVERSAMPLE_FACTOR + p;
                const int hIdx = (decimIdx_ - 1 - k_idx + DECIM_HISTORY_LEN * 2) % DECIM_HISTORY_LEN;
                wetL += polyphase4x_[p][t] * decimHistory_[0][hIdx];
                wetR += polyphase4x_[p][t] * decimHistory_[1][hIdx];
            }
        }
        wetL *= (1.0f / static_cast<float>(OVERSAMPLE_FACTOR));
        wetR *= (1.0f / static_cast<float>(OVERSAMPLE_FACTOR));
#endif

        if (mode != 0 || (modeCrossfadeProgress_ < 1.0f && prevMode_ != 0)) {
            float yL = wetL - dcX_[0] + dcCoeff_ * dcY_[0];
            float yR = wetR - dcX_[1] + dcCoeff_ * dcY_[1];
            if (!std::isfinite(yL) || std::abs(yL) < 1e-25f) {
                yL = 0.0f;
                dcX_[0] = 0.0f;
                dcY_[0] = 0.0f;
            } else {
                dcX_[0] = wetL;
                dcY_[0] = yL;
            }
            if (!std::isfinite(yR) || std::abs(yR) < 1e-25f) {
                yR = 0.0f;
                dcX_[1] = 0.0f;
                dcY_[1] = 0.0f;
            } else {
                dcX_[1] = wetR;
                dcY_[1] = yR;
            }
            wetL = yL;
            wetR = yR;
        } else {
            dcX_[0] = 0.0f; dcY_[0] = 0.0f;
            dcX_[1] = 0.0f; dcY_[1] = 0.0f;
        }

        dryTapL = dryL;
        dryTapR = dryR;
        subTapL = delayedSubL * multibandMix;
        subTapR = delayedSubR * multibandMix;
    }

    if (modeCrossfadeProgress_ < 1.0f) {
        const float modeCrossfadeStep = 1.0f / static_cast<float>(sampleRate_ * 0.020);
        modeCrossfadeProgress_ = std::min(1.0f, modeCrossfadeProgress_ + modeCrossfadeStep);
    }

    if (!std::isfinite(wetL)) wetL = 0.0f;
    if (!std::isfinite(wetR)) wetR = 0.0f;

    const float midHighL = (1.0f - mix) * dryTapL + mix * wetL;
    const float midHighR = (1.0f - mix) * dryTapR + mix * wetR;

    const float fullOutL = subTapL + midHighL;
    const float fullOutR = subTapR + midHighR;

    if (currentEnabledMix >= 0.9999f) {
        outL = fullOutL;
        outR = fullOutR;
    } else if (currentEnabledMix <= 0.0001f) {
        // Fully bypassed: bit-transparent, no delay applied.
        outL = inL;
        outR = inR;
    } else {
        // Ramp: use the delay-compensated dry tap, not the raw input, or the
        // dry and shaped paths comb-filter during the enable/disable fade.
        const float angle = currentEnabledMix * (static_cast<float>(M_PI) * 0.5f);
        const float dryW = std::cos(angle);
        const float wetW = std::sin(angle);
        outL = dryW * dryTapL + wetW * fullOutL;
        outR = dryW * dryTapR + wetW * fullOutR;
    }
}

void HarmonicSaturation::process(float* L, float* R, int frames) {
    const float targetEnabledMix = enabled_ ? 1.0f : 0.0f;
    if (!enabled_ && smoothedEnabledMix_ < 1e-4f) return;
    if (!L || !R || frames <= 0) return;

    // Asymmetric smoothing: fast cut (15ms) on disable, smooth ramp (25ms) on enable
    const double kTau = (targetEnabledMix > smoothedEnabledMix_) ? 0.025 : 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));
    const float startEnabledMix = smoothedEnabledMix_;
    smoothedEnabledMix_ += static_cast<float>(smoothFactor) * (targetEnabledMix - smoothedEnabledMix_);
    if (std::abs(smoothedEnabledMix_ - targetEnabledMix) < 1e-4f) {
        smoothedEnabledMix_ = targetEnabledMix;
    }
    const float mixStep = (smoothedEnabledMix_ - startEnabledMix) / static_cast<float>(frames);
    float currentEnabledMix = startEnabledMix;

    // 15 ms multiband routing crossfade for click-free live toggles.
    const float mbTarget = multiband_ ? 1.0f : 0.0f;
    const double mbSmoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * 0.015));
    const float startMbMix = multibandMix_;
    multibandMix_ += static_cast<float>(mbSmoothFactor * (mbTarget - multibandMix_));
    if (std::abs(multibandMix_ - mbTarget) < 1e-4f) multibandMix_ = mbTarget;
    const float mbStep = (multibandMix_ - startMbMix) / static_cast<float>(frames);
    float currentMbMix = startMbMix;

    smoothParameters(frames);
    const double k = smoothedDrive_ * kMaxDrive;
    const bool driveActive = k > 1e-9;
    if (driveActive && !wasDriveActive_) {
        // Clear stale decimation/DC/tilt/ADAA history before re-entering saturation.
        std::memset(decimHistory_, 0, sizeof(decimHistory_));
        std::memset(adaaPrevX_, 0, sizeof(adaaPrevX_));
        std::memset(dcX_, 0, sizeof(dcX_));
        std::memset(dcY_, 0, sizeof(dcY_));
        std::memset(hpState_, 0, sizeof(hpState_));
        decimIdx_ = 0;
    }
    wasDriveActive_ = driveActive;
    const float mix = static_cast<float>(smoothedMix_);
    const float tilt = static_cast<float>(smoothedTilt_);
    const float hpCoeff = tiltHpCoeff_;
    const float invNorm = computeInvNorm(k);
    const int mode = mode_;

    for (int i = 0; i < frames; ++i) {
        float outL = 0.0f, outR = 0.0f;
        processFrameStereo(L[i], R[i], outL, outR,
                           currentEnabledMix, currentMbMix, k, mix, tilt, hpCoeff, mode, invNorm);
        L[i] = outL;
        R[i] = outR;
        currentEnabledMix += mixStep;
        currentMbMix += mbStep;
    }
}

void HarmonicSaturation::processInterleaved(float* buffer, int frames, int channels) {
    const float targetEnabledMix = enabled_ ? 1.0f : 0.0f;
    if (!enabled_ && smoothedEnabledMix_ < 1e-4f) return;
    if (!buffer || frames <= 0 || channels <= 0) return;
    const int stride = channels;
    channels = std::clamp(channels, 1, MAX_CHANNELS);

    // Asymmetric smoothing: fast cut (15ms) on disable, smooth ramp (25ms) on enable
    const double kTau = (targetEnabledMix > smoothedEnabledMix_) ? 0.025 : 0.015;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));
    const float startEnabledMix = smoothedEnabledMix_;
    smoothedEnabledMix_ += static_cast<float>(smoothFactor) * (targetEnabledMix - smoothedEnabledMix_);
    if (std::abs(smoothedEnabledMix_ - targetEnabledMix) < 1e-4f) {
        smoothedEnabledMix_ = targetEnabledMix;
    }
    const float mixStep = (smoothedEnabledMix_ - startEnabledMix) / static_cast<float>(frames);
    float currentEnabledMix = startEnabledMix;

    // 15 ms multiband routing crossfade for click-free live toggles.
    const float mbTarget = multiband_ ? 1.0f : 0.0f;
    const double mbSmoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * 0.015));
    const float startMbMix = multibandMix_;
    multibandMix_ += static_cast<float>(mbSmoothFactor * (mbTarget - multibandMix_));
    if (std::abs(multibandMix_ - mbTarget) < 1e-4f) multibandMix_ = mbTarget;
    const float mbStep = (multibandMix_ - startMbMix) / static_cast<float>(frames);
    float currentMbMix = startMbMix;

    smoothParameters(frames);
    const double k = smoothedDrive_ * kMaxDrive;
    const bool driveActive = k > 1e-9;
    if (driveActive && !wasDriveActive_) {
        std::memset(decimHistory_, 0, sizeof(decimHistory_));
        std::memset(adaaPrevX_, 0, sizeof(adaaPrevX_));
        std::memset(dcX_, 0, sizeof(dcX_));
        std::memset(dcY_, 0, sizeof(dcY_));
        std::memset(hpState_, 0, sizeof(hpState_));
        decimIdx_ = 0;
    }
    wasDriveActive_ = driveActive;
    if (stride == 2) {
        const float mix = static_cast<float>(smoothedMix_);
        const float tilt = static_cast<float>(smoothedTilt_);
        const float hpCoeff = tiltHpCoeff_;
        const float invNorm = computeInvNorm(k);
        const int mode = mode_;

        for (int i = 0; i < frames; ++i) {
            float outL = 0.0f, outR = 0.0f;
            processFrameStereo(buffer[i * 2], buffer[i * 2 + 1], outL, outR,
                               currentEnabledMix, currentMbMix, k, mix, tilt, hpCoeff, mode, invNorm);
            buffer[i * 2] = outL;
            buffer[i * 2 + 1] = outR;
            currentEnabledMix += mixStep;
            currentMbMix += mbStep;
        }
        return;
    }

    const float mix = static_cast<float>(smoothedMix_);
    const float tilt = static_cast<float>(smoothedTilt_);
    const float hpCoeff = tiltHpCoeff_;
    const float invNorm = computeInvNorm(k);
    const int mode = mode_;

    for (int i = 0; i < frames; ++i) {
        float subArr[MAX_CHANNELS] = {};
        float satInArr[MAX_CHANNELS] = {};
        if (currentMbMix > 0.0001f) {
            for (int p = 0; p < channels / 2 && p < MAX_CHANNELS / 2; ++p) {
                const int ch0 = p * 2;
                const int ch1 = ch0 + 1;
                double outLpL = 0.0, outLpR = 0.0, outHpL = 0.0, outHpR = 0.0;
                crossover_[p].process(buffer[i * stride + ch0], buffer[i * stride + ch1],
                                      outLpL, outLpR, outHpL, outHpR);
                subArr[ch0] = currentMbMix * static_cast<float>(outLpL);
                subArr[ch1] = currentMbMix * static_cast<float>(outLpR);
                satInArr[ch0] = currentMbMix * static_cast<float>(outHpL) +
                                (1.0f - currentMbMix) * buffer[i * stride + ch0];
                satInArr[ch1] = currentMbMix * static_cast<float>(outHpR) +
                                (1.0f - currentMbMix) * buffer[i * stride + ch1];
            }
            if (channels % 2 != 0) {
                const int chLast = channels - 1;
                const int p = chLast / 2;
                if (p < MAX_CHANNELS / 2) {
                    double outLpL = 0.0, outLpR = 0.0, outHpL = 0.0, outHpR = 0.0;
                    crossover_[p].process(buffer[i * stride + chLast], buffer[i * stride + chLast],
                                          outLpL, outLpR, outHpL, outHpR);
                    subArr[chLast] = currentMbMix * static_cast<float>(outLpL);
                    satInArr[chLast] = currentMbMix * static_cast<float>(outHpL) +
                                       (1.0f - currentMbMix) * buffer[i * stride + chLast];
                }
            }
        }

        for (int ch = 0; ch < channels; ++ch) {
            const int idx = i * stride + ch;
            float inSample = (currentMbMix > 0.0001f) ? satInArr[ch] : buffer[idx];
            if (!std::isfinite(inSample)) inSample = 0.0f;
            float subSample = (currentMbMix > 0.0001f) ? subArr[ch] : 0.0f;

            // FIX M-13: per-channel dry delay (position advanced once per frame
            // below, after every channel of this frame is stored).
            const float dryDelayed = dryDelay_[ch][dryDelayPos_];
            dryDelay_[ch][dryDelayPos_] = inSample;

            const float delayedSub = subDelay_[ch][dryDelayPos_];
            subDelay_[ch][dryDelayPos_] = subSample;

            for (int t = TAPS_PER_PHASE - 1; t > 0; --t) {
                history_[ch][t] = history_[ch][t - 1];
            }
            history_[ch][0] = inSample;

            float wet = dryDelayed;
            float dryTap = dryDelayed;
            float subTap = delayedSub * currentMbMix;

            if (k > 1e-9) {
                // 4x oversampled nonlinear waveshaping with polyphase FIR decimation
                for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
                    float sub = 0.0f;
                    for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                        sub += history_[ch][t] * polyphase4x_[p][t];
                    }

                    float emph = sub;
                    if (tilt > 0.0f) {
                        float& hp = hpState_[ch];
                        hp += hpCoeff * (sub - hp);
                        if (!std::isfinite(hp)) hp = 0.0f;
                        emph = sub + tilt * (sub - hp);
                    }

                    // Store shaped output into decimation history ring buffer
                    const int dIdx = (decimIdx_ + p) % DECIM_HISTORY_LEN;
                    float sh = shapeSampleAdaa(emph, adaaPrevX_[ch], k, invNorm, mode);
                    if (modeCrossfadeProgress_ < 1.0f) {
                        const float oldSh = shapeSampleAdaa(emph, adaaPrevX_[ch], k, invNorm, prevMode_);
                        const float cfAngle = modeCrossfadeProgress_ * (static_cast<float>(M_PI) * 0.5f);
                        const float oldW = std::cos(cfAngle);
                        const float newW = std::sin(cfAngle);
                        sh = oldW * oldSh + newW * sh;
                    }
                    adaaPrevX_[ch] = emph;
                    decimHistory_[ch][dIdx] = sh;
                }
                // Only advance decimIdx_ once per frame (after all channels processed)
                if (ch == channels - 1) {
                    decimIdx_ = (decimIdx_ + OVERSAMPLE_FACTOR) % DECIM_HISTORY_LEN;
                }

                // Polyphase FIR decimation
                wet = 0.0f;
                for (int p = 0; p < OVERSAMPLE_FACTOR; ++p) {
                    for (int t = 0; t < TAPS_PER_PHASE; ++t) {
                        const int k_idx = t * OVERSAMPLE_FACTOR + p;
                        const int curDecimIdx = (ch == channels - 1)
                            ? decimIdx_
                            : (decimIdx_ + OVERSAMPLE_FACTOR) % DECIM_HISTORY_LEN;
                        const int hIdx = (curDecimIdx - 1 - k_idx + DECIM_HISTORY_LEN * 2) % DECIM_HISTORY_LEN;
                        wet += polyphase4x_[p][t] * decimHistory_[ch][hIdx];
                    }
                }
                wet *= (1.0f / static_cast<float>(OVERSAMPLE_FACTOR));

                if (mode != 0 || (modeCrossfadeProgress_ < 1.0f && prevMode_ != 0)) {
                    float y = wet - dcX_[ch] + dcCoeff_ * dcY_[ch];
                    if (!std::isfinite(y) || std::abs(y) < 1e-25f) {
                        y = 0.0f;
                        dcX_[ch] = 0.0f;
                        dcY_[ch] = 0.0f;
                    } else {
                        dcX_[ch] = wet;
                        dcY_[ch] = y;
                    }
                    wet = y;
                } else {
                    dcX_[ch] = 0.0f;
                    dcY_[ch] = 0.0f;
                }

                // Align dry tap with wet delay.
                dryTap = dryDelayed;
                subTap = delayedSub * currentMbMix;
            }

            if (!std::isfinite(wet)) wet = 0.0f;

            const float midHigh = (1.0f - mix) * dryTap + mix * wet;
            const float outCh = subTap + midHigh;

            // Equal-power crossfading for wet/dry enable/disable. Below the
            // bypass threshold the sample is left bit-identical: writing the
            // delayed dry tap here would start the 7-sample alignment delay
            // while the stage is supposed to be transparent.
            if (currentEnabledMix <= 0.0001f) {
                // untouched
            } else if (currentEnabledMix >= 0.9999f) {
                buffer[idx] = outCh;
            } else {
                const float angle = currentEnabledMix * (static_cast<float>(M_PI) * 0.5f);
                const float dryW = std::cos(angle);
                const float wetW = std::sin(angle);
                buffer[idx] = dryW * dryTap + wetW * outCh;
            }
        }
        currentEnabledMix += mixStep;
        currentMbMix += mbStep;
        if (modeCrossfadeProgress_ < 1.0f) {
            const float modeCrossfadeStep = 1.0f / static_cast<float>(sampleRate_ * 0.020);
            modeCrossfadeProgress_ = std::min(1.0f, modeCrossfadeProgress_ + modeCrossfadeStep);
        }
        // FIX M-13: advance the shared dry-delay position once per frame.
        dryDelayPos_ = (dryDelayPos_ + 1) % DRY_DELAY;
    }
}
