// android/app/src/main/cpp/DspParams.h
#pragma once

#include <cstdint>
#include <memory>
#include <atomic>
#include <vector>
#include <string>
#include <utility>
#include "FftUtil.h"

enum class FilterType {
    Peaking = 0,
    LowShelf = 1,
    HighShelf = 2,
    LowPass = 3,
    HighPass = 4,
    Notch = 5,
    BandPass = 6,
    AllPass = 7
};

struct EqBandParam {
    double frequency = 1000.0;
    double gainDb = 0.0;
    double q = 1.0;
    FilterType type = FilterType::Peaking;
    bool enabled = true;
    bool solo = false;
    bool mute = false;
};

struct EqParamSet {
    static constexpr int MAX_BANDS = 64;
    EqBandParam bands[MAX_BANDS];
    int bandCount = 10;
    double preampDb = 0.0;
    EqParamSet() {
        static constexpr double kDefaultFreqs[10] = {
            31.5, 63.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0
        };
        for (int i = 0; i < 10; ++i) {
            bands[i].frequency = kDefaultFreqs[i];
            bands[i].gainDb = 0.0;
            bands[i].q = (i == 0 || i == 9) ? 0.7071 : 1.0;
            bands[i].type = (i == 0) ? FilterType::LowShelf
                          : (i == 9) ? FilterType::HighShelf
                                     : FilterType::Peaking;
            bands[i].enabled = true;
        }
    }
    bool enabled = true;
    // Exact cascaded transfer-function auto-headroom (evaluates max |H_total(e^jw)|
    // across log-spaced frequencies on param updates) so overlapping boosts never
    // pump the downstream limiter.
    bool exactAutoHeadroom = true;
    // Vicanek matched-biquad upper-octave Nyquist decramping for Peaking filters.
    bool matchedNyquist = true;
};

enum class CrossfeedMode {
    Bs2bDefault = 0,   // 700 Hz, 4.5 dB
    Bs2bChuMoy = 1,    // 700 Hz, 6.0 dB
    Bs2bJanMeier = 2,  // 650 Hz, 9.5 dB
    Custom = 3         // User-configured fcut, feedDb, delayUs
};

struct CrossfeedParamSet {
    CrossfeedMode mode = CrossfeedMode::Bs2bDefault;
    double delayUs = 350.0;
    double feedDb = -9.0;
    double fcut = 650.0;
    bool enabled = true;
};

struct LimiterParamSet {
    double lookaheadMs = 5.0;
    double thresholdDb = -0.2;
    double releaseMs = 50.0;
    bool truePeakMode = true;
    bool enabled = true;
    // Automatic -1.0 dBTP ceiling on Bluetooth routes to prevent downstream
    // AAC/SBC/LDAC codec inter-sample overshoot clipping.
    bool bluetoothHeadroomGuard = true;
};

struct PreparedIr {
    static constexpr int PARTITION_SIZE = 512;
    static constexpr int FFT_SIZE = PARTITION_SIZE * 2; // 1024

    int totalTaps = 0;
    int createdSampleRate = 0;
    std::vector<float> irL;
    std::vector<float> irR;
    int numPartitions = 0;
    std::vector<std::vector<FftUtil::Complex>> irFreqL;
    std::vector<std::vector<FftUtil::Complex>> irFreqR;

    static std::shared_ptr<const PreparedIr> create(
        const float* irLData, const float* irRData, int totalTaps);
    static std::shared_ptr<const PreparedIr> createSynthetic(
        double sampleRate, int preset, float damping);
    static std::shared_ptr<const PreparedIr> createCustom(
        double sampleRate, const float* irInterleaved, int frames, int channels, double targetRate = 48000.0);

    static size_t getSyntheticCacheBytes();
    static size_t getSyntheticCacheEntryCount();
    static void clearSyntheticCache();
    static void setCacheBudgetBytes(size_t budgetBytes);
    static size_t getCacheBudgetBytes();
    static uint64_t getCacheMutexLockCount();
    static void resetCacheMutexLockCount();
    size_t getEstimatedBytes() const {
        // Storage: irL + irR float taps (4 bytes each) plus two partition sets
        // of FFT_SIZE complex<float> bins (8 bytes per complex bin). The old
        // accounting used *12 total taps and a single 8-byte partition set,
        // under-reporting the cache footprint by ~30%.
        return static_cast<size_t>(totalTaps) * 8 +
               static_cast<size_t>(numPartitions) * FFT_SIZE * 16;
    }
};

struct ReverbParamSet {
    int preset = 0;
    double wetDry = 0.20;
    double predelayMs = 0.0;
    double damping = 0.5;
    double crossChannel = 0.0; // 0.0 to 1.0 (binaural crosstalk blend)
    bool enabled = false;
    std::shared_ptr<const PreparedIr> preparedIr = nullptr;
};

struct PannerParamSet {
    double balance = 0.0; // -1.0 (Left) to +1.0 (Right)
    bool monoMix = false;
};

struct ResamplerParamSet {
    double inRate = 48000.0;
    double outRate = 48000.0;
    bool enabled = false;
    // User-selectable resampler quality: 0 = Fast (linear interpolation),
    // 1 = Standard (16-tap polyphase), 2 = High (32-tap), 3 = Ultra (64-tap,
    // full table; the historical behaviour and default).
    int quality = 3;
};

struct SaturationParamSet {
    double drive = 0.0; // 0..1 (0 = linear/transparent)
    double mix = 0.5;   // 0..1 wet/dry blend
    double tilt = 0.0;  // 0..1 HF pre-emphasis into the shaper (tape-style)
    int mode = 0;       // 0 = Tape (odd harmonics), 1 = Tube (even+odd triode), 2 = Analog (Class-A)
    bool multiband = false; // true = 6-band crossover mid-band warmth mode (JamesDSP)
    bool enabled = false;
};

struct StereoWidthParamSet {
    double width = 1.0; // 0 = mono, 1 = normal, up to 2 = widened
    bool enabled = false;
    // 3-Band Multiband Stereo Imager with Bass Mono
    bool multiband = false;
    double lowWidth = 0.0;           // default 0.0 (Bass Mono)
    double midWidth = 1.0;           // 0..2
    double highWidth = 1.5;          // 0..2
    double lowCrossoverHz = 160.0;   // Low/Mid cutoff
    double highCrossoverHz = 4000.0; // Mid/High cutoff
};

// Fletcher-Munson equal-loudness compensation. `volumeLinear` is the current
// playback volume-stage value (0..1) pushed from Dart; the contour lift scales
// with (1 - volume) so a full-volume signal gets zero compensation.
struct LoudnessContourParamSet {
    double intensity = 0.0;    // 0..1
    double volumeLinear = 1.0; // current volume-stage value
    bool enabled = false;
};

// Subwoofer / LFE crossover & Bass Management
struct SubCrossoverParamSet {
    double cornerHz = 80.0;      // 60..150
    double slopeDbPerOct = 24.0; // 12 or 24 (Linkwitz-Riley 2/4)
    double subGain = 0.8;        // 0..1 gain of the redirected sub tap
    bool bassMono = true;        // collapse low-end below cornerHz to pure mono
    bool antiPop = true;         // soft-knee saturation on sub transients to protect voice coils
    bool enabled = false;
};

struct ChannelManagerParamSet {
    bool enabled = false;
    int channelCount = 2;
    // Per-channel trim in dB and delay in ms. Index 0 = first interleaved
    // channel. The engine clamps channelCount to 2..8.
    float trimDb[8] = {};
    float delayMs[8] = {};
};

// Multichannel LFE Bass Management Crossover (3..8 channels).
struct LfeCrossoverParamSet {
    bool enabled = false;
    double crossoverHz = 80.0;    // 40..200 Hz (satellite HPF + redirected LPF)
    double lfeLowPassHz = 120.0;  // 60..250 Hz (LPF on dedicated LFE channel)
    double slopeDbPerOct = 24.0;  // 12 or 24 (LR2 / LR4)
    double lfeGainDb = 0.0;       // -12..+12 dB
    int lfeChannelIndex = 3;      // 0..7 (default 3 = SMPTE 5.1/7.1 LFE)
    bool redirectBass = true;     // high-pass satellites and redirect low bass to LFE
};

struct DynamicEqBandParam {
    double frequency = 1000.0;
    double q = 2.0;
    double thresholdDb = -30.0; // band energy threshold
    double ratio = 3.0;         // compression or expansion ratio above threshold
    double attackMs = 5.0;
    double releaseMs = 120.0;
    double maxCutDb = -12.0;    // gain reduction ceiling (<= 0)
    double maxBoostDb = 12.0;   // gain boost ceiling (>= 0)
    int mode = 0;               // 0 = Cut (Compress), 1 = Boost (Expand/Lift)
    int filterType = 0;         // 0 = Peaking, 1 = LowShelf, 2 = HighShelf
    bool enabled = true;
};

struct DynamicEqParamSet {
    static constexpr int MAX_BANDS = 8;
    DynamicEqBandParam bands[MAX_BANDS];
    int bandCount = 1;
    bool enabled = false;
};

struct MultibandBandParam {
    double thresholdDb = -18.0;   // -60.0 to 0.0 dB
    double ratio = 2.0;           // 1.0 (bypass) to 20.0 (limiting)
    double attackMs = 15.0;       // 0.1 to 200.0 ms
    double releaseMs = 100.0;     // 5.0 to 1000.0 ms
    double kneeDb = 3.0;          // 0.0 to 12.0 dB
    double makeupGainDb = 0.0;    // 0.0 to 24.0 dB
    bool enabled = true;
};

struct MultibandCompressorParamSet {
    static constexpr int NUM_BANDS = 4;
    MultibandBandParam bands[NUM_BANDS];
    double crossoverFreqs[NUM_BANDS - 1] = {150.0, 1000.0, 5000.0};
    bool enabled = false;
};

// ViPER-modeled Dynamic System / Dynamic Bass
struct DynamicBassParamSet {
    bool enabled = false;
    double strength = 1.0;
    int xLow = 100;
    int xHigh = 5600;
    int yLow = 40;
    int yHigh = 80;
    double sideGainLow = 0.10;
    double sideGainHigh = 0.50;
    int devicePreset = 0; // 0 = Custom, 1..9 = Presets
};


enum class ReplayGainMode {
    Off = 0,
    Track = 1,
    Album = 2
};

struct ReplayGainParamSet {
    ReplayGainMode mode = ReplayGainMode::Off;
    double trackGainDb = 0.0;
    double albumGainDb = 0.0;
    double trackPeak = 1.0;
    double albumPeak = 1.0;
    // false = tag missing (JNI sends NaN). Album mode falls back to track gain;
    // with neither tag the gain is just preAmpDb (untagged).
    bool hasTrackGain = true;
    bool hasAlbumGain = true;
    double preAmpDb = 0.0;
    bool preventClipping = true;
    bool enabled = false;
};

struct DitherParamSet {
    bool enabled = false;
    int targetBitDepth = 16;  // 16, 24, 32
    bool isBluetooth = false;
    // Opt-in: permit the dither stage on a Bluetooth route. Default false keeps
    // the historical behaviour (dither skipped on BT, since the lossy codec
    // re-quantises downstream). Set true only when the user enables Bluetooth
    // Hi-Res, so the quantisation error at the codec depth is decorrelated.
    bool bluetoothEnabled = false;
    // Noise shaping mode: 0 = Flat TPDF, 1 = 2nd-order Lipshitz-Wannamaker
    // E-weighted (rate-independent default), 2 = 9-tap F-weighted psychoacoustic
    // (44.1/48 kHz, automatically falls back to 2nd-order above 64 kHz).
    int shapingMode = 1;
};

struct BitPerfectParamSet {
    bool enabled = false;
    bool isDop = false;
    // Gates directUsbGain: true only while Direct USB PCM output is the live
    // endpoint. When false the engine ignores directUsbGain and runs that stage
    // at unity, so an attenuation left over from an unplugged DAC can never
    // scale (and silently de-bit-perfect) the current stream. Defaults false:
    // UsbAudioSink publishes true only while its stream is open, so
    // "no USB open => no USB attenuation" holds from cold start instead of
    // failing open on whatever gain a previous session left behind.
    bool directUsbActive = false;
    // Software attenuation fallback [0.0, 1.0] used ONLY when Direct USB PCM
    // output is active (`directUsbActive`) and UAC hardware volume does not own
    // the DAC level. Unity (1.0) guarantees bit-exact sample pass-through;
    // ignored on DoP.
    double directUsbGain = 1.0;
};

// Direct Volume Control (DVC). Android's media stream is pinned to maximum by
// the platform layer while the user's total desired output gain is applied here
// in the float DSP path. This keeps attenuation out of Android's digital volume
// stage (higher dynamic range / lower distortion at low hardware volumes).
// gainLinear is the fully-composed linear gain (user volume * ReplayGain).
struct DirectVolumeParamSet {
    bool enabled = false;
    double gainLinear = 1.0;
};

struct ViperDdcSection {
    double b0 = 1.0;
    double b1 = 0.0;
    double b2 = 0.0;
    double a1 = 0.0;
    double a2 = 0.0;
};

struct ViperDdcParamSet {
    bool enabled = false;
    std::string ddcContent; // Raw .vdc format text
    std::string profileName;
    // Pre-parsed coefficient sets, produced off the audio thread by the JNI
    // setter. When present, ViperDdc::applyParams swaps them in without parsing
    // or allocating in the audio callback.
    std::shared_ptr<const std::vector<ViperDdcSection>> sections441;
    std::shared_ptr<const std::vector<ViperDdcSection>> sections480;
};

struct PreparedArbitraryEqFilter {
    std::shared_ptr<const std::vector<std::pair<double, double>>> nodes;
    std::vector<float> firFilter;
    bool linearPhase = false;
    double sampleRate = 48000.0;
    // Precomputed partitioned-tail FFT spectrum (TAIL_PARTS * PART_BINS)
    // calculated on the control thread so applyParams() executes zero FFTs on RT.
    std::vector<FftUtil::Complex> tailSpec = {};
};

struct ArbitraryEqParamSet {
    bool enabled = false;
    std::string graphicEqString; // GraphicEq: 20 0; 100 2; ...
    bool linearPhase = false;
    // Node list pre-parsed off the audio thread by the JNI setter. When set,
    // ArbitraryResponseEq::applyParams swaps this in without parsing/allocating.
    std::shared_ptr<const std::vector<std::pair<double, double>>> parsedNodes;
    // Pre-synthesized FIR filter calculated on control thread. When present,
    // ArbitraryResponseEq::applyParams applies this instantly on the audio thread without FFT!
    std::shared_ptr<const PreparedArbitraryEqFilter> preparedFilter;
};

// A single LiveProg bytecode instruction in a neutral (audio-thread-safe) form.
struct LiveProgInstruction {
    int op = 0;
    double immValue = 0.0;
    int varIndex = -1;
    int targetPc = -1;
    int funcId = -1;
};

// A fully compiled LiveProg script. Compiled on the control thread and handed
// to the audio thread through the parameter snapshot, so applyParams never
// compiles, allocates or throws in the audio callback.
struct LiveProgProgram {
    std::vector<LiveProgInstruction> initBytecode;
    std::vector<LiveProgInstruction> sampleBytecode;
    int memorySlots = 0;
    int idxSpl0 = -1;
    int idxSpl1 = -1;
    int idxSrate = -1;
    int idxSliders[8] = {-1, -1, -1, -1, -1, -1, -1, -1};
};

struct LiveProgParamSet {
    bool enabled = false;
    std::string code; // EEL script with @init and @sample
    double slider1 = 0.0;
    double slider2 = 0.0;
    double slider3 = 0.0;
    double slider4 = 0.0;
    double slider5 = 0.0;
    double slider6 = 0.0;
    double slider7 = 0.0;
    double slider8 = 0.0;
    std::shared_ptr<const LiveProgProgram> program;
};

// Headphone Safety & Sound Dose Tracking (EN 62368-1 / WHO-ITU H.870)
struct HeadphoneSafetyParamSet {
    bool enabled = false;
    double doseThreshold = 1.0; // 1.0 = 100% weekly dose (80 dBA for 40 hours)
    double safetyCeilingDb = -6.0; // Clamped output ceiling when dose >= threshold
    bool attenuationActive = false;
};

struct BypassCompareParamSet {
    bool enabled = false;
    double gainCompensationLinear = 1.0;
    double gainCompensationDb = 0.0;
    // When true (or when the caller sends the -999 dB "measure it" sentinel),
    // the A/B dry path is level-matched with the inverse of the measured
    // input/output loudness delta of the DSP chain instead of a static trim.
    bool autoGainMatch = false;
};

// DAC Voicing: an opt-in output stage emulating a premium DAC's selectable
// reconstruction filter plus subtle even-order harmonic warmth. See DacVoicing.h
// for the full rationale. Off by default; bit-perfect never reaches it.
struct DacVoicingParamSet {
    bool enabled = false;
    int character = 0;      // 0 = Sharp (linear-phase), 1 = Slow (NOS-like),
                            // 2 = Minimum-phase (no pre-ring)
    double voicingAmount = 0.0; // 0..1 even-order (2nd-harmonic) warmth; 0 = none
};

// HRTF / SOFA Binaural Virtualization
// Defined in HrtfBinaural.h; shared through the snapshot so every render engine
// can prepare its own resampled quad from the same immutable dataset.
namespace pulsr {
struct SofaDataset;
struct HrirQuad;
}

struct HrtfBinauralParamSet {
    bool enabled = false;
    double azimuthDeg = 30.0;
    double elevationDeg = 0.0;
    // Parsed SOFA dataset (immutable after parse). Loading publishes a new
    // pointer through the param snapshot instead of mutating state the render
    // thread reads; each engine's HrtfBinaural prepares its quad on the control
    // thread when it applies the snapshot.
    std::shared_ptr<const pulsr::SofaDataset> dataset;
    // Parsed WAV/raw custom HRIR quad (immutable after load), shared via snapshot
    // so live playback engines adopt the same custom HRIR as the singleton.
    std::shared_ptr<const pulsr::HrirQuad> customIr;
};

struct LowPowerParamSet {
    bool enabled = false;
};

struct DspParamSnapshot {
    uint64_t generation = 0;
    double sampleRate = 48000.0;
    bool resetRequested = false;
    uint32_t activeStages = 0xFFFFFFFF;
    EqParamSet eq;
    CrossfeedParamSet crossfeed;
    LimiterParamSet limiter;
    ReverbParamSet reverb;
    PannerParamSet panner;
    ResamplerParamSet resampler;
    SaturationParamSet saturation;
    StereoWidthParamSet stereoWidth;
    LoudnessContourParamSet loudness;
    SubCrossoverParamSet subCrossover;
    ChannelManagerParamSet channelManager;
    LfeCrossoverParamSet lfeCrossover;
    DynamicEqParamSet dynamicEq;
    MultibandCompressorParamSet multibandCompressor;
    DynamicBassParamSet dynamicBass;
    ReplayGainParamSet replayGain;
    DitherParamSet dither;
    BitPerfectParamSet bitPerfect;
    DirectVolumeParamSet directVolume;
    ViperDdcParamSet viperDdc;
    ArbitraryEqParamSet arbitraryEq;
    LiveProgParamSet liveProg;
    HeadphoneSafetyParamSet headphoneSafety;
    BypassCompareParamSet bypassCompare;
    DacVoicingParamSet dacVoicing;
    HrtfBinauralParamSet hrtf;
    LowPowerParamSet lowPower;
};

