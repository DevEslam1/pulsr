// android/app/src/main/cpp/HarmonicSaturation.h
#pragma once

#include "DspParams.h"
#include "CrossoverUtil.h"
#include <cmath>
#include <algorithm>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// Harmonic Saturation & Warmth:
// - Mode 0 (Tape): Symmetric tanh waveshaping with HF tilt pre-emphasis (odd harmonics).
// - Mode 1 (Tube / 6J1 Triode): Asymmetric soft-curve generating rich 2nd-order even harmonics for vocal & instrument warmth.
// - Mode 2 (Analog Class-A): Asymmetric transistor soft-clip curve simulating Class-A single-ended amplification.
// All modes run with 4x polyphase Kaiser-windowed (beta=9.0) sinc oversampling
// using a 64-tap linear-phase decimation filter (>90 dB stopband attenuation
// above 0.18*Fs_os) plus 1st-order Antiderivative Antialiasing (ADAA) on the
// nonlinear waveshapers with ill-conditioning fallback for small deltas.
class HarmonicSaturation {
public:
    static constexpr int MAX_CHANNELS = 8;

    HarmonicSaturation();

    void setSampleRate(double sampleRate);
    // drive: 0..1 (0 = linear/transparent), mix: 0..1 wet/dry,
    // tilt: 0..1 HF pre-emphasis amount, mode: 0 = Tape, 1 = Tube, 2 = Analog,
    // multiband: true = 6-band crossover mid-band warmth mode
    void configure(double drive, double mix, double tilt, int mode = 0, bool multiband = false);
    void setEnabled(bool enabled) { enabled_ = enabled; }
    bool isEnabled() const { return enabled_; }
    bool isRamping() const {
        return (!enabled_ && smoothedEnabledMix_ >= 1e-4f) ||
               (enabled_ && smoothedEnabledMix_ < 0.9999f) ||
               (modeCrossfadeProgress_ < 1.0f);
    }
    int getLatencyFrames() const {
        return (enabled_ || smoothedEnabledMix_ >= 1e-4f) ? DRY_DELAY : 0;
    }
    bool isMultiband() const { return multiband_; }
    void applyParams(const SaturationParamSet& params);
    void reset();

    void process(float* L, float* R, int frames);
    void processInterleaved(float* buffer, int frames, int channels = 2);

    double getDriveK() const { return k_; }
    int getMode() const { return mode_; }

private:
    void smoothParameters(int frames);
    inline void processFrameStereo(float inL, float inR, float& outL, float& outR,
                                   float currentEnabledMix, float multibandMix,
                                   double k, float mix,
                                   float tilt, float hpCoeff, int mode, float invNorm);

    static constexpr int OVERSAMPLE_FACTOR = 4;
    // 64-tap (16 taps/phase x 4 phases) Kaiser-windowed (beta=9.0) linear-phase
    // polyphase FIR prototype (fc = 0.125*Fs_os, each phase normalized to unity
    // DC gain). Achieves >90 dB stopband attenuation above 0.18*Fs_os and >93 dB
    // above 0.20*Fs_os. Combined interpolate->decimate impulse response is
    // symmetric and peaks at exact base-rate sample 15 (= DRY_DELAY).
    static constexpr int FIR_TAPS = 64;
    static constexpr int TAPS_PER_PHASE = FIR_TAPS / OVERSAMPLE_FACTOR; // 16

    double sampleRate_ = 48000.0;
    double drive_ = 0.0;
    double mix_ = 0.5;
    double tilt_ = 0.0;
    double smoothedDrive_ = 0.0;
    double smoothedMix_ = 0.5;
    double smoothedTilt_ = 0.0;
    int mode_ = 0;              // 0 = Tape, 1 = Tube, 2 = Analog
    int prevMode_ = 0;
    float modeCrossfadeProgress_ = 1.0f;
    bool multiband_ = false;    // 6-band crossover mid-band warmth mode
    // Smoothed multiband routing weight (0 = full-band saturation, 1 = split).
    // Toggling multiband_ while the stage is audible ramps this over 15 ms so
    // the low-band re-injection and highpass-fed shaper cannot click.
    float multibandMix_ = 0.0f;
    double k_ = 0.0;            // drive sharpness
    float tiltHpCoeff_ = 0.0f;  // one-pole HP coeff for pre-emphasis
    float dcCoeff_ = 0.9995f;   // DC-blocker pole (rate-derived in configure)
    bool enabled_ = false;
    float smoothedEnabledMix_ = 0.0f;

    float hpState_[MAX_CHANNELS] = {};
    float history_[MAX_CHANNELS][TAPS_PER_PHASE] = {};
    // Previous oversampled pre-emphasized input per channel for 1st-order ADAA.
    float adaaPrevX_[MAX_CHANNELS] = {};

    // DC blocker states for asymmetric modes (Tube & Analog)
    float dcX_[MAX_CHANNELS] = {};
    float dcY_[MAX_CHANNELS] = {};

    // Decimation history: stores shaped oversampled outputs for proper
    // polyphase FIR decimation (replaces the boxcar average).
    // DECIM_HISTORY_LEN = TAPS_PER_PHASE * OVERSAMPLE_FACTOR = 64 entries
    static constexpr int DECIM_HISTORY_LEN = FIR_TAPS;  // 64
    float decimHistory_[MAX_CHANNELS][DECIM_HISTORY_LEN] = {};
    int decimIdx_ = 0;
    bool wasDriveActive_ = false;

    // FIX M-13: dry-path delay line. With the 64-tap linear-phase prototype the
    // combined impulse response is symmetric and peaks exactly at base sample 15.
    static constexpr int DRY_DELAY = 15;
    float dryDelay_[MAX_CHANNELS][DRY_DELAY] = {};
    int dryDelayPos_ = 0;
    static constexpr double kMultibandCrossoverHz = 150.0;
    LinkwitzRiley4 crossover_[MAX_CHANNELS / 2];
    float subDelay_[MAX_CHANNELS][DRY_DELAY] = {};

    static const float polyphase4x_[OVERSAMPLE_FACTOR][TAPS_PER_PHASE];
};
