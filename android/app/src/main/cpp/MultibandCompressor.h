// android/app/src/main/cpp/MultibandCompressor.h
#pragma once

#include "DspParams.h"
#include <cmath>
#include <algorithm>
#include <cstring>
#include <vector>

#include "CrossoverUtil.h"

class MultibandCompressor {
public:
    static constexpr int NUM_BANDS = 4;
    static constexpr int MAX_CHANNELS = 8;
    static constexpr int MAX_PAIRS = MAX_CHANNELS / 2;
    static constexpr int MAX_CHUNK_FRAMES = 256;

    MultibandCompressor();

    void setSampleRate(double sampleRate);
    void applyParams(const MultibandCompressorParamSet& params);
    void setEnabled(bool enabled) {
        enabled_ = enabled;
        pendingParams_.enabled = enabled;
        params_.enabled = enabled;
    }
    bool isEnabled() const { return enabled_; }
    bool isRamping() const {
        return (!enabled_ && smoothedEnabledMix_ >= 1e-4f) ||
               (enabled_ && smoothedEnabledMix_ < 0.9999f);
    }
    void reset();

    void processInterleaved(float* buffer, int frames, int channels = 2);

    double getBandGainReductionDb(int band) const {
        if (band >= 0 && band < NUM_BANDS) return currentGainReductionDb_[band];
        return 0.0;
    }

private:
    void updateCoefficients();
    double computeBandGain(int band, double envDb);

    bool enabled_ = false;
    float smoothedEnabledMix_ = 0.0f;
    double sampleRate_ = 48000.0;

    std::atomic<bool> paramsChanged_{false};
    MultibandCompressorParamSet pendingParams_;
    MultibandCompressorParamSet params_;

    // 3 Crossovers to split into 4 bands per stereo pair
    LinkwitzRiley4 crossoverMid_[MAX_PAIRS]; // splits at crossoverFreqs[1] into LowHalf and HighHalf
    LinkwitzRiley4 crossoverLow_[MAX_PAIRS]; // splits LowHalf at crossoverFreqs[0] into Band 0 & Band 1
    LinkwitzRiley4 crossoverHigh_[MAX_PAIRS];// splits HighHalf at crossoverFreqs[2] into Band 2 & Band 3

    // FIX M-11: allpass phase-compensation for flat (unity-bypass) reconstruction.
    // When each half's two sub-bands recombine they are multiplied by the allpass
    // of their own sub-crossover (an LR4 section's LP+HP is a 2nd-order allpass):
    // the low half gains AP_f0 (from crossoverLow_), the high half gains AP_f2
    // (from crossoverHigh_). Those differ (f0 != f2), so the halves meet at the f1
    // split with mismatched phase -> magnitude ripple near the crossovers. To
    // match them, cross-apply each sibling's complementary allpass:
    //   - allpassLowPath_  (configured at f2) filters the LOW  half -> adds AP_f2
    //   - allpassHighPath_ (configured at f0) filters the HIGH half -> adds AP_f0
    // Both halves then carry the common factor AP_f0*AP_f2 and sum to
    // AP_f0*AP_f2*(LP_f1 + HP_f1) = AP_f0*AP_f2*AP_f1 -> unity magnitude.
    // We reuse LinkwitzRiley4 (no dedicated allpass exists in CrossoverUtil) and
    // read its allpass as the lp+hp output sum; same cutoff + Butterworth Q as the
    // sibling crossover guarantees an exact phase match.
    LinkwitzRiley4 allpassLowPath_[MAX_PAIRS];  // allpass @ f2, applied to the low half
    LinkwitzRiley4 allpassHighPath_[MAX_PAIRS]; // allpass @ f0, applied to the high half

    // Item 5: the odd channel (1/3/5/7-channel layouts) owns its own crossover
    // chain instead of indexing the pair arrays with chLast/2. Sharing a pair's
    // instance meant the odd channel and a stereo pair updated the same LR4 /
    // allpass registers, so an instance could be clocked twice in one frame and
    // the odd channel inherited the pair's state on a layout change. Sized like
    // the pairs, so nothing allocates on the audio thread; even layouts never
    // touch these.
    LinkwitzRiley4 crossoverOddMid_;            // splits at crossoverFreqs[1]
    LinkwitzRiley4 crossoverOddLow_;            // splits LowHalf at crossoverFreqs[0]
    LinkwitzRiley4 crossoverOddHigh_;           // splits HighHalf at crossoverFreqs[2]
    LinkwitzRiley4 allpassOddLowPath_;          // allpass @ f2, applied to the odd low half
    LinkwitzRiley4 allpassOddHighPath_;         // allpass @ f0, applied to the odd high half

    // Per-band ballistics
    static constexpr double kDefaultSoftKneeDb = 6.0;
    double attackCoeff_[NUM_BANDS] = {};
    double releaseCoeff_[NUM_BANDS] = {};
    double rmsCoeff_ = 0.0;
    double rmsEnergy_[NUM_BANDS] = {};     // stereo-linked mean-square energy for peak/RMS hybrid detection
    double envelope_[NUM_BANDS] = {};      // linear amplitude envelope per band (attack/release smoothed)
    double smoothedGainDb_[NUM_BANDS] = {};
    double smoothedMakeupDb_[NUM_BANDS] = {};
    double currentGainReductionDb_[NUM_BANDS] = {};
    double makeupSmoothCoeff_ = 0.0;

    // Scratch buffers for chunked processing (zero heap allocation during audio stream)
    float bandBuffer_[NUM_BANDS][MAX_CHANNELS][MAX_CHUNK_FRAMES] = {};
};
