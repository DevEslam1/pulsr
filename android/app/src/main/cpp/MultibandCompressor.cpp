// android/app/src/main/cpp/MultibandCompressor.cpp
#include "MultibandCompressor.h"
#include "DspParamRanges.h"

// Item 4: short alias for the shared parameter contract (DspParamRanges.h).
namespace dsp = pulsr::dsp;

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

MultibandCompressor::MultibandCompressor() {
    setSampleRate(48000.0);
    reset();
}

void MultibandCompressor::setSampleRate(double sampleRate) {
    if (sampleRate < 8000.0) sampleRate = 8000.0;
    if (sampleRate > 768000.0) sampleRate = 768000.0;
    sampleRate_ = sampleRate;
    updateCoefficients();
    // FIX M-7: the crossovers were just reconfigured for the new rate; their
    // retained LR4 filter registers belong to the old coefficients and would
    // thump on the first block. LinkwitzRiley4::configure() already resets on a
    // rate change, but flush explicitly here so a stale register set can never
    // survive a rate swap (mirrors SubCrossover/LookaheadLimiter).
    for (int p = 0; p < MAX_PAIRS; ++p) {
        crossoverMid_[p].reset();
        crossoverLow_[p].reset();
        crossoverHigh_[p].reset();
        // FIX M-11: the phase-compensation allpasses hold recursive state too; flush
        // them on a rate swap alongside the crossovers so no stale register survives.
        allpassLowPath_[p].reset();
        allpassHighPath_[p].reset();
    }
    // Item 5: the odd-channel chain is reconfigured by updateCoefficients() above
    // and carries its own registers, so flush it here too.
    crossoverOddMid_.reset();
    crossoverOddLow_.reset();
    crossoverOddHigh_.reset();
    allpassOddLowPath_.reset();
    allpassOddHighPath_.reset();
}

void MultibandCompressor::applyParams(const MultibandCompressorParamSet& params) {
    enabled_ = params.enabled;
    pendingParams_ = params;
    paramsChanged_.store(true, std::memory_order_release);
}

void MultibandCompressor::updateCoefficients() {
    // Validate and sort crossover frequencies. Guard std::clamp's lo <= hi
    // precondition: f2's upper bound is never allowed below its lower bound.
    double f0 = std::clamp(params_.crossoverFreqs[0], 20.0, std::min(1000.0, sampleRate_ * 0.40));
    double f1 = std::clamp(params_.crossoverFreqs[1], f0 + 50.0,
                           std::max(f0 + 50.0, std::min(8000.0, sampleRate_ * 0.44)));
    double f2lo = f1 + 100.0;
    double f2hi = std::max(f2lo, sampleRate_ * 0.45);
    double f2 = std::clamp(params_.crossoverFreqs[2], f2lo, f2hi);

    for (int p = 0; p < MAX_PAIRS; ++p) {
        crossoverMid_[p].configure(sampleRate_, f1);
        crossoverLow_[p].configure(sampleRate_, f0);
        crossoverHigh_[p].configure(sampleRate_, f2);
        // FIX M-11: phase-compensation allpasses mirror the sibling sub-crossover
        // cutoffs (and Butterworth Q) so their allpass phase matches exactly: the low
        // half is given crossoverHigh_'s allpass (f2), the high half crossoverLow_'s
        // allpass (f0). configure() resets the LR4 state when the cutoff/rate moves.
        allpassLowPath_[p].configure(sampleRate_, f2);
        allpassHighPath_[p].configure(sampleRate_, f0);
    }

    // Item 5: the odd channel runs the same three-way split off its own chain, with
    // the same cross-applied allpasses (see the header note), so an odd layout
    // reproduces the pairs' phase compensation exactly without sharing state.
    crossoverOddMid_.configure(sampleRate_, f1);
    crossoverOddLow_.configure(sampleRate_, f0);
    crossoverOddHigh_.configure(sampleRate_, f2);
    allpassOddLowPath_.configure(sampleRate_, f2);
    allpassOddHighPath_.configure(sampleRate_, f0);

    for (int b = 0; b < NUM_BANDS; ++b) {
        const double attSec = dsp::ranges::kMultibandAttackMs.clamp(params_.bands[b].attackMs) * 0.001;
        const double relSec = dsp::ranges::kMultibandReleaseMs.clamp(params_.bands[b].releaseMs) * 0.001;
        attackCoeff_[b] = std::exp(-1.0 / (attSec * sampleRate_));
        releaseCoeff_[b] = std::exp(-1.0 / (relSec * sampleRate_));
    }
    rmsCoeff_ = std::exp(-1.0 / (0.010 * sampleRate_)); // 10 ms RMS integration window
    // Makeup gain follows user changes and fades out when a band/stage is
    // disabled; a fixed 20 ms ramp avoids both parameter zipper noise and the
    // level jump caused by dropping makeup instantly on bypass.
    makeupSmoothCoeff_ = std::exp(-1.0 / (0.020 * sampleRate_));
}

void MultibandCompressor::reset() {
    for (int p = 0; p < MAX_PAIRS; ++p) {
        crossoverMid_[p].reset();
        crossoverLow_[p].reset();
        crossoverHigh_[p].reset();
        allpassLowPath_[p].reset();
        allpassHighPath_[p].reset();
    }
    // Item 5: clear the odd-channel chain alongside the pairs so a reset (seek /
    // track start) cannot leave its registers loaded.
    crossoverOddMid_.reset();
    crossoverOddLow_.reset();
    crossoverOddHigh_.reset();
    allpassOddLowPath_.reset();
    allpassOddHighPath_.reset();
    smoothedEnabledMix_ = enabled_ ? 1.0f : 0.0f;
    for (int b = 0; b < NUM_BANDS; ++b) {
        rmsEnergy_[b] = 0.0;
        envelope_[b] = 0.0;          // linear amplitude envelope, starts at silence
        smoothedGainDb_[b] = 0.0;
        smoothedMakeupDb_[b] = 0.0;
        currentGainReductionDb_[b] = 0.0;
    }
}

double MultibandCompressor::computeBandGain(int band, double envDb) {
    const auto& bp = params_.bands[band];
    const bool bandEnabled = enabled_ && bp.enabled;
    const bool compressing = bandEnabled && bp.ratio > 1.001;

    const double makeupTarget = bandEnabled ? bp.makeupGainDb : 0.0;
    smoothedMakeupDb_[band] = makeupSmoothCoeff_ * smoothedMakeupDb_[band] +
                              (1.0 - makeupSmoothCoeff_) * makeupTarget;
    if (std::abs(smoothedMakeupDb_[band] - makeupTarget) < 0.001) {
        smoothedMakeupDb_[band] = makeupTarget;
    }

    if (!compressing) {
        return 0.0;
    }

    const double T = bp.thresholdDb;
    const double R = bp.ratio;
    const double W = (bp.kneeDb > 0.001) ? bp.kneeDb : kDefaultSoftKneeDb;

    double targetGainDb = 0.0;
    if (envDb > (T - W * 0.5) && envDb < (T + W * 0.5)) {
        // Smooth quadratic soft-knee region (C1 continuous at both boundaries)
        const double delta = envDb - T + W * 0.5;
        targetGainDb = (1.0 / R - 1.0) * (delta * delta) / (2.0 * W);
    } else if (envDb >= (T + W * 0.5)) {
        // Fully above knee
        targetGainDb = (T + (envDb - T) / R) - envDb;
    } else {
        targetGainDb = 0.0;
    }

    if (targetGainDb > 0.0) targetGainDb = 0.0; // compressor only cuts
    return targetGainDb;
}

void MultibandCompressor::processInterleaved(float* buffer, int frames, int channels) {
    if (paramsChanged_.load(std::memory_order_acquire)) {
        params_ = pendingParams_;
        enabled_ = params_.enabled;
        updateCoefficients();
        paramsChanged_.store(false, std::memory_order_release);
    }

    const float targetEnabledMix = enabled_ ? 1.0f : 0.0f;
    if (!enabled_ && smoothedEnabledMix_ < 1e-4f) return;
    if (!buffer || frames <= 0 || channels < 1) return;

    // Smooth stage bypass/enable over 20 ms to prevent clicks and phase jumps against dry signal
    constexpr double kTau = 0.020;
    const double smoothFactor = 1.0 - std::exp(-static_cast<double>(frames) / (sampleRate_ * kTau));
    const float startEnabledMix = smoothedEnabledMix_;
    smoothedEnabledMix_ += static_cast<float>(smoothFactor) * (targetEnabledMix - smoothedEnabledMix_);
    if (std::abs(smoothedEnabledMix_ - targetEnabledMix) < 1e-4f) {
        smoothedEnabledMix_ = targetEnabledMix;
    }
    const int stride = channels;
    const int activeChannels = std::min(channels, MAX_CHANNELS);
    const int numPairs = activeChannels / 2;
    const bool hasOddChannel = (activeChannels % 2) != 0;

    const float mixStep = (smoothedEnabledMix_ - startEnabledMix) / static_cast<float>(frames);
    float currentEnabledMix = startEnabledMix;

    int framesRemaining = frames;
    int offset = 0;

    while (framesRemaining > 0) {
        const int chunkFrames = std::min(framesRemaining, MAX_CHUNK_FRAMES);

        // 1. Split chunk into 4 frequency bands via Linkwitz-Riley 4th order
        //    crossovers, with allpass phase compensation for flat reconstruction.
        for (int i = 0; i < chunkFrames; ++i) {
            const int frameBase = (offset + i) * stride;
            for (int p = 0; p < numPairs; ++p) {
                const int ch0 = p * 2;
                const int ch1 = ch0 + 1;
                double inL = buffer[frameBase + ch0];
                double inR = buffer[frameBase + ch1];
                if (!std::isfinite(inL)) inL = 0.0;
                if (!std::isfinite(inR)) inR = 0.0;

                double lowHalfL, lowHalfR, highHalfL, highHalfR;
                crossoverMid_[p].process(inL, inR, lowHalfL, lowHalfR, highHalfL, highHalfR);

                double apLpL, apLpR, apHpL, apHpR;
                allpassLowPath_[p].process(lowHalfL, lowHalfR, apLpL, apLpR, apHpL, apHpR);
                const double lowCompL = apLpL + apHpL;
                const double lowCompR = apLpR + apHpR;

                allpassHighPath_[p].process(highHalfL, highHalfR, apLpL, apLpR, apHpL, apHpR);
                const double highCompL = apLpL + apHpL;
                const double highCompR = apLpR + apHpR;

                double b0L, b0R, b1L, b1R;
                crossoverLow_[p].process(lowCompL, lowCompR, b0L, b0R, b1L, b1R);

                double b2L, b2R, b3L, b3R;
                crossoverHigh_[p].process(highCompL, highCompR, b2L, b2R, b3L, b3R);

                bandBuffer_[0][ch0][i] = static_cast<float>(b0L);
                bandBuffer_[0][ch1][i] = static_cast<float>(b0R);
                bandBuffer_[1][ch0][i] = static_cast<float>(b1L);
                bandBuffer_[1][ch1][i] = static_cast<float>(b1R);
                bandBuffer_[2][ch0][i] = static_cast<float>(b2L);
                bandBuffer_[2][ch1][i] = static_cast<float>(b2R);
                bandBuffer_[3][ch0][i] = static_cast<float>(b3L);
                bandBuffer_[3][ch1][i] = static_cast<float>(b3R);
            }
            if (hasOddChannel) {
                const int chLast = activeChannels - 1;
                // Item 5: the odd channel has its own chain. Indexing the pair
                // arrays with chLast/2 coupled it to a stereo pair's instance, so
                // its LR4/allpass registers were shared with (and could be
                // advanced by) the pair loop in the same frame. Feeding a mono
                // sample as L=R keeps the phase-compensated split identical; the
                // chain is advanced exactly once per frame.
                double inLast = buffer[frameBase + chLast];
                if (!std::isfinite(inLast)) inLast = 0.0;

                double lowHalfL, lowHalfR, highHalfL, highHalfR;
                crossoverOddMid_.process(inLast, inLast, lowHalfL, lowHalfR, highHalfL, highHalfR);

                double apLpL, apLpR, apHpL, apHpR;
                allpassOddLowPath_.process(lowHalfL, lowHalfR, apLpL, apLpR, apHpL, apHpR);
                const double lowCompL = apLpL + apHpL;

                allpassOddHighPath_.process(highHalfL, highHalfR, apLpL, apLpR, apHpL, apHpR);
                const double highCompL = apLpL + apHpL;

                double b0L, b0R, b1L, b1R;
                crossoverOddLow_.process(lowCompL, lowCompL, b0L, b0R, b1L, b1R);

                double b2L, b2R, b3L, b3R;
                crossoverOddHigh_.process(highCompL, highCompL, b2L, b2R, b3L, b3R);

                bandBuffer_[0][chLast][i] = static_cast<float>(b0L);
                bandBuffer_[1][chLast][i] = static_cast<float>(b1L);
                bandBuffer_[2][chLast][i] = static_cast<float>(b2L);
                bandBuffer_[3][chLast][i] = static_cast<float>(b3L);
            }
        }

        // 2. Process dynamic compression per band (stereo-linked peak/RMS hybrid detector)
        const double invChannels = 1.0 / static_cast<double>(activeChannels);
        for (int b = 0; b < NUM_BANDS; ++b) {
            for (int i = 0; i < chunkFrames; ++i) {
                double peak = 0.0;
                double sumSq = 0.0;
                for (int ch = 0; ch < activeChannels; ++ch) {
                    const double sample = static_cast<double>(bandBuffer_[b][ch][i]);
                    const double mag = std::abs(sample);
                    if (mag > peak) peak = mag;
                    sumSq += sample * sample;
                }
                const double meanSq = sumSq * invChannels;
                rmsEnergy_[b] = rmsCoeff_ * rmsEnergy_[b] + (1.0 - rmsCoeff_) * meanSq;
                if (rmsEnergy_[b] < 1e-24) rmsEnergy_[b] = 0.0;
                const double rms = std::sqrt(rmsEnergy_[b]);
                const double detector = 0.35 * peak + 0.65 * rms;
                const double envDb = (detector > 1e-6) ? (20.0 * std::log10(detector)) : -120.0;
                const double targetGainDb = computeBandGain(b, envDb);

                const double coeff = (targetGainDb < smoothedGainDb_[b]) ? attackCoeff_[b] : releaseCoeff_[b];
                smoothedGainDb_[b] = coeff * smoothedGainDb_[b] + (1.0 - coeff) * targetGainDb;
                currentGainReductionDb_[b] = smoothedGainDb_[b];

                const double totalGainDb = smoothedGainDb_[b] + smoothedMakeupDb_[b];
                const float linearGain = static_cast<float>(std::pow(10.0, totalGainDb / 20.0));

                for (int ch = 0; ch < activeChannels; ++ch) {
                    bandBuffer_[b][ch][i] *= linearGain;
                }
            }
        }

        // 3. Recombine all 4 bands into output buffer with equal-power wet/dry crossfade
        for (int i = 0; i < chunkFrames; ++i) {
            const int frameBase = (offset + i) * stride;

            float dryW, wetW;
            if (currentEnabledMix >= 0.9999f) {
                dryW = 0.0f;
                wetW = 1.0f;
            } else if (currentEnabledMix <= 0.0001f) {
                dryW = 1.0f;
                wetW = 0.0f;
            } else {
                const float angle = currentEnabledMix * (static_cast<float>(M_PI) * 0.5f);
                dryW = std::cos(angle);
                wetW = std::sin(angle);
            }

            for (int ch = 0; ch < activeChannels; ++ch) {
                float inCh = buffer[frameBase + ch];
                if (!std::isfinite(inCh)) inCh = 0.0f;
                float wetCh = bandBuffer_[0][ch][i] + bandBuffer_[1][ch][i] +
                              bandBuffer_[2][ch][i] + bandBuffer_[3][ch][i];
                if (!std::isfinite(wetCh)) wetCh = 0.0f;
                buffer[frameBase + ch] = dryW * inCh + wetW * wetCh;
            }
            currentEnabledMix += mixStep;
        }

        offset += chunkFrames;
        framesRemaining -= chunkFrames;
    }
}
