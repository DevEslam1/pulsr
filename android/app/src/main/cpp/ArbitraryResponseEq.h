// android/app/src/main/cpp/ArbitraryResponseEq.h
#pragma once

#include "DspParams.h"
#include "FftUtil.h"
#include <vector>
#include <string>
#include <memory>
#include <utility>
#include <atomic>

class ArbitraryResponseEq {
public:
    // 4096 taps / 8192-pt FFT: ~5.9 Hz bins at 48 kHz, enough for AutoEQ's
    // low-frequency correction (the old 1024 taps gave ~47 Hz bins and lost
    // several dB at 20 Hz). FIR_TAPS stays a multiple of 8 for the SIMD stride.
    static constexpr int FIR_TAPS = 4096;
    static constexpr int FFT_SIZE = FIR_TAPS * 2; // 8192
    // 2x oversampled synthesis grid (16384-pt FFT): ~2.93 Hz bins at 48 kHz and
    // ~5.86 Hz bins at 96 kHz, drastically reducing real-cepstrum wrap-around
    // aliasing in minimum-phase mode while keeping FIR_TAPS / latency unchanged.
    static constexpr int SYNTH_FFT_SIZE = FIR_TAPS * 4; // 16384
    static constexpr int MAX_NODES = 1024;

    // Zero-latency hybrid partitioned convolution geometry:
    //   Head: 128 taps direct time-domain SIMD (0 latency)
    //   Tail: 31 uniform overlap-save partitions x 128 taps (256-pt FFT, 129 r2c bins)
    //   Total: 128 + 31 * 128 = 4096 taps exact.
    static constexpr int HEAD_TAPS = 128;
    static constexpr int PART_SIZE = 128;
    static constexpr int PART_FFT = PART_SIZE * 2; // 256
    static constexpr int PART_BINS = PART_FFT / 2 + 1; // 129
    static constexpr int TAIL_PARTS = (FIR_TAPS - HEAD_TAPS) / PART_SIZE; // 31

    ArbitraryResponseEq();
    void setSampleRate(double sampleRate, bool resynthesize = true);
    void setEnabled(bool enabled) { enabled_ = enabled; }
    bool isEnabled() const { return enabled_; }
    bool isRamping() const {
        if (!hasResponse_) return smoothedEnabledMix_ >= 1e-4f;
        return (!enabled_ && smoothedEnabledMix_ >= 1e-4f) ||
               (enabled_ && smoothedEnabledMix_ < 0.9999f) ||
               (filterCrossfadeProgress_ < 1.0f);
    }
    // Linear-phase mode uses a symmetric FIR with an (FIR_TAPS-1)/2 ≈ FIR_TAPS/2
    // group delay; integer transport reports round up so compensation never
    // underestimates it. Minimum-phase mode (the AutoEQ import default) front-
    // loads its energy at n=0 and is effectively zero-latency, so it reports 0.
    int getLatencyFrames() const {
        // A fully disabled stage contributes zero latency even if an old
        // kernel is still parked mid-crossfade.
        if ((!enabled_ && smoothedEnabledMix_ < 1e-4f) || !hasResponse_) return 0;
        if (filterCrossfadeProgress_ < 1.0f) {
            return (linearPhase_ || oldLinearPhase_) ? (FIR_TAPS / 2) : 0;
        }
        return linearPhase_ ? (FIR_TAPS / 2) : 0;
    }
    void applyParams(const ArbitraryEqParamSet& params);
    void reset();

    /**
     * True when applyParams deferred a kernel rebuild (sample-rate mismatch).
     * The control thread resolves it by publishing a PreparedArbitraryEqFilter
     * through the param snapshot; applyParams clears the flag when it swaps in
     * a matching kernel. The live stage must never be mutated off-thread.
     */
    bool needsResynthesis() const { return needsResynthesis_.load(std::memory_order_acquire); }

    bool loadGraphicEqString(const std::string& eqString, bool linearPhase = false);

    /// Applies an already-parsed and sorted node list (prepared off the audio
    /// thread by the JNI setter). This is the audio-thread entry point: it only
    /// copies the nodes into pre-reserved storage and runs the small FIR
    /// synthesis, with no heap allocation when the node count stays within
    /// capacity.
    void applyPreparedNodes(
        const std::shared_ptr<const std::vector<std::pair<double, double>>>& nodes,
        bool linearPhase);

    int getNodeCount() const { return static_cast<int>(nodes_.size()); }
    const std::string& getLoadedString() const { return loadedString_; }
    const std::vector<float>& getFirFilter() const { return firFilter_; }

    /// Parses a "GraphicEq: f g; f g; ..." string into sorted, clamped nodes.
    /// Performed on the control thread so the audio thread never allocates.
    static bool parseGraphicEq(const std::string& eqString,
                               std::vector<std::pair<double, double>>& outNodes);

    /// Synthesizes the FIR kernel on the control thread so the real-time audio
    /// thread never executes FFTs or trigonometric functions.
    static std::vector<float> synthesizeFirKernel(
        const std::vector<std::pair<double, double>>& nodes,
        bool linearPhase,
        double sampleRate);

    /// Precomputes the partitioned overlap-save tail FFT spectrum off-RT so
    /// applyParams() only copies prepared bins on the real-time audio thread.
    static std::vector<FftUtil::Complex> buildTailSpectrum(
        const std::vector<float>& kernel);

    void process(float* L, float* R, int frames);
    void processInterleaved(float* buffer, int frames, int channels = 2);

private:
    double sampleRate_ = 48000.0;
    bool enabled_ = false;
    bool linearPhase_ = false;
    bool hasResponse_ = false;
    std::string loadedString_;
    std::vector<std::pair<double, double>> nodes_; // {freqHz, gainDb}

    std::vector<float> firFilter_; // FIR_TAPS length
    std::vector<float> oldFirFilter_; // FIR_TAPS length for crossfade
    float filterCrossfadeProgress_ = 1.0f;
    float smoothedEnabledMix_ = 0.0f;
    bool oldLinearPhase_ = false;

    // Reusable FFT scratch so synthesis never allocates on the audio thread.
    std::vector<FftUtil::Complex> spectrumScratch_;

    // Doubled convolution state for contiguous reads without modulo
    float historyL_[FIR_TAPS * 2] = {};
    float historyR_[FIR_TAPS * 2] = {};
    int historyIdx_ = 0;  // Circular buffer write position

    static constexpr int PHASE_DELAY_TAPS = (FIR_TAPS - 1) / 2;
    float phaseDelayL_[PHASE_DELAY_TAPS] = {};
    float phaseDelayR_[PHASE_DELAY_TAPS] = {};
    int phaseDelayIdx_ = 0;

    // Linear-phase dry alignment for channels 2..7 (stereo paths are delayed
    // inside processFrame via historyL_/R_).
    static constexpr int MAX_SURROUND_CHANNELS = 6;
    static constexpr int SURROUND_DRY_DELAY = (FIR_TAPS - 1) / 2;
    float surroundDelay_[MAX_SURROUND_CHANNELS][SURROUND_DRY_DELAY] = {};
    int surroundDelayIdx_ = 0;
    std::atomic<bool> needsResynthesis_{false};

    // Pre-allocated zero-RT-alloc partitioned convolution buffers
    std::vector<FftUtil::Complex> tailSpec_;      // TAIL_PARTS * PART_BINS
    std::vector<FftUtil::Complex> oldTailSpec_;   // TAIL_PARTS * PART_BINS
    std::vector<FftUtil::Complex> fdlL_;          // TAIL_PARTS * PART_BINS
    std::vector<FftUtil::Complex> fdlR_;          // TAIL_PARTS * PART_BINS
    std::vector<FftUtil::Complex> partFftScratch_;// PART_FFT
    float tailOutL_[PART_SIZE] = {};
    float tailOutR_[PART_SIZE] = {};
    float oldTailOutL_[PART_SIZE] = {};
    float oldTailOutR_[PART_SIZE] = {};
    int fdlIdx_ = 0;
    int partPos_ = 0;
    bool hasFdlHistory_ = false;

    std::shared_ptr<const std::vector<std::pair<double, double>>> preparedNodesRef_;
    std::shared_ptr<const PreparedArbitraryEqFilter> preparedFilterRef_;
    double firSynthesizedRate_ = 0.0;

    void rebuildTailSpectrum(const std::vector<float>& kernel, std::vector<FftUtil::Complex>& outSpec);
    void computeTailBlockFromFdl(const std::vector<FftUtil::Complex>& spec, int latestFdlIdx,
                                 float* outL, float* outR);
    void advancePartitionBlock();
    void clearPartitionState();

    void synthesizeFir();
    // Both run only on the control-thread applyParams path (never in process())
    // and reuse spectrumScratch_/firFilter_ in place, so neither allocates.
    void synthesizeLinearPhaseFir();
    void synthesizeMinPhaseFir();

    inline void processFrame(float inL, float inR, float& outL, float& outR, float currentEnabledMix, float crossfadeStep);
};
