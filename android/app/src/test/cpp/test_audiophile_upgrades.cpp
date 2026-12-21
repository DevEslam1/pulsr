// android/app/src/test/cpp/test_audiophile_upgrades.cpp
//
// Comprehensive mathematical & performance verification for the 5 audiophile DSP upgrades:
//   1. True Lipshitz-Wannamaker 2nd-order & 9-tap Wannamaker F-weighted noise shaping
//   2. Zero-latency Hybrid Partitioned FFT Convolution in ArbitraryResponseEq
//   3. Vicanek Matched Peaking Biquad + Exact Cascaded Transfer-Function Auto-Headroom
//   4. Automatic Bluetooth -1.0 dBTP True-Peak Headroom Guard
//   5. SIMD-vectorized HighQualityResampler (NEON / SSE)

#include "../../main/cpp/AudioDspEngine.h"
#include "../../main/cpp/ArbitraryResponseEq.h"
#include "../../main/cpp/ParametricEQ.h"
#include "../../main/cpp/HighQualityResampler.h"
#include "../../main/cpp/FftUtil.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <iostream>
#include <memory>
#include <vector>

namespace {

constexpr double kPi = 3.14159265358979323846;
int gFailures = 0;

void check(bool cond, const char* msg) {
    if (!cond) {
        std::cout << "[FAIL] " << msg << std::endl;
        ++gFailures;
    } else {
        std::cout << "[PASS] " << msg << std::endl;
    }
}

// Compute average power (in dB) of a real sequence in [fLow, fHigh] via Hann-windowed FFT.
double bandPowerDb(const std::vector<float>& x, double fs, double fLow, double fHigh) {
    const int N = static_cast<int>(x.size());
    std::vector<FftUtil::Complex> spec(N);
    for (int i = 0; i < N; ++i) {
        const double w = 0.5 * (1.0 - std::cos(2.0 * kPi * i / (N - 1)));
        spec[i] = FftUtil::Complex(static_cast<float>(x[i] * w), 0.0f);
    }
    FftUtil::fft(spec, false);
    const int kLow = std::max(1, static_cast<int>(std::ceil(fLow * N / fs)));
    const int kHigh = std::min(N / 2 - 1, static_cast<int>(std::floor(fHigh * N / fs)));
    double sumP = 0.0;
    int count = 0;
    for (int k = kLow; k <= kHigh; ++k) {
        const double re = spec[k].real();
        const double im = spec[k].imag();
        sumP += re * re + im * im;
        ++count;
    }
    return 10.0 * std::log10(sumP / std::max(count, 1) + 1e-30);
}

void testDitherNoiseShaping() {
    std::cout << "\n=== [1] Lipshitz-Wannamaker & Wannamaker F-weighted Dither ===" << std::endl;
    auto runMode = [](int mode, double fs) -> std::vector<float> {
        auto engine = std::make_unique<AudioDspEngine>();
        auto snap = std::make_shared<DspParamSnapshot>();
        snap->sampleRate = fs;
        snap->activeStages = STAGE_DITHER;
        snap->dither.enabled = true;
        snap->dither.targetBitDepth = 16;
        snap->dither.shapingMode = mode;
        engine->setSampleRate(fs);
        engine->publishParams(snap);

        constexpr int kN = 16384;
        std::vector<float> inter(kN * 2, 0.0f);
        engine->processInterleaved(inter.data(), kN, 2);
        std::vector<float> mono(kN);
        for (int i = 0; i < kN; ++i) mono[i] = inter[i * 2];
        return mono;
    };

    const auto flat = runMode(0, 48000.0);
    const auto e2   = runMode(1, 48000.0);
    const auto f9   = runMode(2, 48000.0);
    const auto f9Hi = runMode(2, 96000.0);

    const double pFlatAud = bandPowerDb(flat, 48000.0, 1500.0, 5000.0);
    const double pE2Aud   = bandPowerDb(e2,   48000.0, 1500.0, 5000.0);
    const double pF9Aud   = bandPowerDb(f9,   48000.0, 1500.0, 5000.0);
    const double pE2Hi    = bandPowerDb(e2,   48000.0, 18000.0, 23000.0);
    const double pF9Hi    = bandPowerDb(f9,   48000.0, 18000.0, 23000.0);

    std::cout << "  1.5-5 kHz noise vs Flat TPDF: E2 = " << (pE2Aud - pFlatAud)
              << " dB, F9 = " << (pF9Aud - pFlatAud) << " dB" << std::endl;
    std::cout << "  18-23 kHz ultrasonic shelf:   E2 = " << (pE2Hi - pE2Aud)
              << " dB above midband, F9 = " << (pF9Hi - pF9Aud) << " dB above midband" << std::endl;

    check((pE2Aud - pFlatAud) < -12.0, "Mode 1 (2nd-order LW) drops 1.5-5 kHz noise by > 12 dB vs flat TPDF");
    check((pF9Aud - pFlatAud) < -16.0, "Mode 2 (9-tap F-weighted) drops 1.5-5 kHz noise by > 16 dB vs flat TPDF");
    check((pF9Aud < pE2Aud - 2.0), "Mode 2 achieves deeper audible-band noise notch than Mode 1");

    // Verify 96 kHz mode 2 falls back safely to 2nd-order without instability/NaN
    bool allFinite = true;
    double maxAbsLsb = 0.0;
    for (float v : f9Hi) {
        if (!std::isfinite(v)) allFinite = false;
        maxAbsLsb = std::max(maxAbsLsb, std::abs(static_cast<double>(v) * 32768.0));
    }
    check(allFinite && maxAbsLsb <= 4.0 + 1e-3, "Mode 2 at 96 kHz cleanly falls back to 2nd-order LW (<= 4 LSB)");
}

void testHybridPartitionedConvolver() {
    std::cout << "\n=== [2] Zero-Latency Hybrid Partitioned FFT Convolution ===" << std::endl;
    const std::string eqStr =
        "GraphicEq: 25 4.5; 63 3.0; 125 -2.0; 250 1.5; 1000 -3.5; 4000 4.0; 8000 -2.5; 16000 3.5";

    for (bool linearPhase : {false, true}) {
        ArbitraryResponseEq eq;
        eq.setSampleRate(48000.0);
        eq.setEnabled(true);
        eq.loadGraphicEqString(eqStr, linearPhase);
        eq.reset();

        const auto& kernel = eq.getFirFilter();
        constexpr int kFrames = 8192;
        // Deterministic pseudo-random excitation
        std::vector<float> inL(kFrames), inR(kFrames);
        uint32_t rng = linearPhase ? 0x12345678u : 0x87654321u;
        for (int i = 0; i < kFrames; ++i) {
            rng = rng * 1664525u + 1013904223u;
            inL[i] = (static_cast<float>(rng >> 8) / 8388608.0f) - 1.0f;
            rng = rng * 1664525u + 1013904223u;
            inR[i] = (static_cast<float>(rng >> 8) / 8388608.0f) - 1.0f;
        }

        // Reference direct 4096-tap FIR convolution
        std::vector<float> refL(kFrames, 0.0f), refR(kFrames, 0.0f);
        for (int n = 0; n < kFrames; ++n) {
            double sL = 0.0, sR = 0.0;
            const int maxT = std::min(n + 1, ArbitraryResponseEq::FIR_TAPS);
            for (int t = 0; t < maxT; ++t) {
                sL += static_cast<double>(kernel[t]) * static_cast<double>(inL[n - t]);
                sR += static_cast<double>(kernel[t]) * static_cast<double>(inR[n - t]);
            }
            refL[n] = static_cast<float>(sL);
            refR[n] = static_cast<float>(sR);
        }

        // Process in irregular block sizes to stress partition boundaries
        std::vector<float> outL = inL, outR = inR;
        const int blocks[] = {37, 128, 255, 64, 513, 19, 1024};
        int pos = 0, bi = 0;
        while (pos < kFrames) {
            int n = std::min(blocks[bi % 7], kFrames - pos);
            eq.process(outL.data() + pos, outR.data() + pos, n);
            pos += n;
            ++bi;
        }

        double maxErr = 0.0;
        for (int i = 0; i < kFrames; ++i) {
            maxErr = std::max(maxErr, std::abs(static_cast<double>(outL[i]) - static_cast<double>(refL[i])));
            maxErr = std::max(maxErr, std::abs(static_cast<double>(outR[i]) - static_cast<double>(refR[i])));
        }
        std::cout << "  " << (linearPhase ? "Linear-Phase" : "Min-Phase")
                  << " max error vs direct 4096-tap FIR: " << maxErr << std::endl;
        check(maxErr < 1e-4, linearPhase
              ? "Linear-phase hybrid partitioned FIR matches direct 4096-tap reference (< 1e-4)"
              : "Min-phase hybrid partitioned FIR matches direct 4096-tap reference (< 1e-4)");
    }

    // Performance benchmark: 10 seconds of 48 kHz stereo
    ArbitraryResponseEq benchEq;
    benchEq.setSampleRate(48000.0);
    benchEq.setEnabled(true);
    benchEq.loadGraphicEqString(eqStr, true);
    benchEq.reset();
    std::vector<float> buf(512 * 2, 0.1f);
    const auto t0 = std::chrono::steady_clock::now();
    constexpr int kBlocks = (48000 * 10) / 512;
    for (int b = 0; b < kBlocks; ++b) {
        benchEq.processInterleaved(buf.data(), 512, 2);
    }
    const auto t1 = std::chrono::steady_clock::now();
    const double ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    std::cout << "  Benchmark (10s @ 48kHz stereo, 4096 taps): " << ms
              << " ms (RTF = " << (ms / 10000.0) << ")" << std::endl;
    check(ms < 1500.0, "Hybrid partitioned 4096-tap FIR runs well below 0.15x real-time");
}

void testVicanekAndExactHeadroom() {
    std::cout << "\n=== [3] Vicanek Matched Peaking & Exact Auto-Headroom ===" << std::endl;
    constexpr double fs = 48000.0;
    constexpr int kFrames = 4096;

    auto measureToneDb = [&](ParametricEQ& eq, double freqHz) -> double {
        std::vector<float> buf(kFrames * 2);
        for (int i = 0; i < kFrames; ++i) {
            float s = 0.25f * static_cast<float>(std::sin(2.0 * kPi * freqHz * i / fs));
            buf[i * 2] = s;
            buf[i * 2 + 1] = s;
        }
        eq.reset();
        eq.processInterleaved(buf.data(), kFrames, 2);
        double sumIn = 0.0, sumOut = 0.0;
        for (int i = 1024; i < kFrames; ++i) {
            double ref = 0.25 * std::sin(2.0 * kPi * freqHz * i / fs);
            sumIn += ref * ref;
            sumOut += static_cast<double>(buf[i * 2]) * static_cast<double>(buf[i * 2]);
        }
        return 10.0 * std::log10((sumOut + 1e-30) / (sumIn + 1e-30));
    };

    // 16 kHz +6 dB Q=1.414 Vicanek matched peaking vs RBJ
    ParametricEQ eqMatched;
    eqMatched.setSampleRate(fs);
    eqMatched.setBandCount(1);
    eqMatched.setMatchedNyquist(true);
    eqMatched.setBand(0, 16000.0, 6.0, 1.414, FilterType::Peaking, true);

    const double gPeak = measureToneDb(eqMatched, 16000.0);
    const double gNearNyq = measureToneDb(eqMatched, 22000.0);
    const double gLow = measureToneDb(eqMatched, 200.0);
    std::cout << "  Vicanek 16 kHz +6 dB: @200Hz=" << gLow
              << " dB, @16kHz=" << gPeak << " dB, @22kHz=" << gNearNyq << " dB" << std::endl;
    check(std::abs(gPeak - 6.0) < 0.05, "Vicanek peaking hits exact +6.0 dB at 16 kHz");
    check(gNearNyq > 2.5, "Vicanek peaking preserves open analog treble response near Nyquist (22 kHz)");
    check(std::abs(gLow) < 0.05, "Vicanek peaking keeps DC/low-end at 0.0 dB");

    // Exact +6 dB / -6 dB reciprocal cancellation across treble
    ParametricEQ eqCancel;
    eqCancel.setSampleRate(fs);
    eqCancel.setBandCount(2);
    eqCancel.setMatchedNyquist(true);
    eqCancel.setBand(0, 16000.0, +6.0, 1.414, FilterType::Peaking, true);
    eqCancel.setBand(1, 16000.0, -6.0, 1.414, FilterType::Peaking, true);
    const double gCancel16 = measureToneDb(eqCancel, 16000.0);
    const double gCancel22 = measureToneDb(eqCancel, 22000.0);
    std::cout << "  Vicanek +6/-6 dB cancel: @16kHz=" << gCancel16
              << " dB, @22kHz=" << gCancel22 << " dB" << std::endl;
    check(std::abs(gCancel16) < 0.02 && std::abs(gCancel22) < 0.02,
          "Vicanek +6 dB / -6 dB bands cancel to < 0.02 dB across treble");

    // Exact Cascaded Auto-Headroom: two overlapping +6 dB bands at 100 Hz & 120 Hz sum to > 10 dB
    ParametricEQ eqAuto;
    eqAuto.setSampleRate(fs);
    eqAuto.setBandCount(5);
    eqAuto.setExactAutoHeadroom(true);
    eqAuto.setPreamp(0.0);
    eqAuto.setBand(0, 100.0, 6.0, 1.0, FilterType::Peaking, true);
    eqAuto.setBand(1, 120.0, 6.0, 1.0, FilterType::Peaking, true);
    eqAuto.setBand(2, 1000.0, 0.0, 1.414, FilterType::Peaking, true);
    eqAuto.setBand(3, 4000.0, 0.0, 1.414, FilterType::Peaking, true);
    eqAuto.setBand(4, 12000.0, 0.0, 1.414, FilterType::Peaking, true);
    eqAuto.reset();
    std::vector<float> dummy(512 * 2, 0.0f);
    eqAuto.processInterleaved(dummy.data(), 512, 2);
    const double ah = eqAuto.getAutoHeadroomDb();
    std::cout << "  Exact auto-headroom for overlapping 100Hz+120Hz (+6 dB each): " << ah << " dB" << std::endl;
    check(ah < -10.0 && ah > -12.5,
          "Exact cascaded auto-headroom catches overlapping +6/+6 dB sum (~-11.4 dB)");
}

void testBluetoothHeadroomGuard() {
    std::cout << "\n=== [4] Bluetooth -1.0 dBTP Headroom Guard ===" << std::endl;
    auto runPeak = [](bool isBt) -> float {
        auto engine = std::make_unique<AudioDspEngine>();
        auto snap = std::make_shared<DspParamSnapshot>();
        snap->sampleRate = 48000.0;
        snap->activeStages = STAGE_LIMITER;
        snap->limiter.enabled = true;
        snap->limiter.thresholdDb = -0.2;
        snap->limiter.bluetoothHeadroomGuard = true;
        snap->dither.isBluetooth = isBt;
        engine->setSampleRate(48000.0);
        engine->publishParams(snap);

        constexpr int kFrames = 4096;
        std::vector<float> buf(kFrames * 2);
        for (int i = 0; i < kFrames; ++i) {
            float s = 0.99f * static_cast<float>(std::sin(2.0 * kPi * 997.0 * i / 48000.0));
            buf[i * 2] = s;
            buf[i * 2 + 1] = s;
        }
        engine->processInterleaved(buf.data(), kFrames, 2);
        float peak = 0.0f;
        for (int i = 2048 * 2; i < kFrames * 2; ++i) {
            peak = std::max(peak, std::abs(buf[i]));
        }
        return peak;
    };

    const float wiredPeak = runPeak(false);
    const float btPeak = runPeak(true);
    std::cout << "  Wired peak = " << 20.0 * std::log10(wiredPeak)
              << " dBFS | Bluetooth peak = " << 20.0 * std::log10(btPeak) << " dBFS" << std::endl;
    check(wiredPeak > 0.94f, "Wired output preserves -0.2 dBTP limiter ceiling");
    check(btPeak <= 0.90f && btPeak >= 0.85f, "Bluetooth output automatically enforces -1.0 dBTP ceiling");
}

void testSimdResampler() {
    std::cout << "\n=== [5] SIMD HighQualityResampler (44.1 -> 48 kHz, 256 taps) ===" << std::endl;
    pulsr::HighQualityResampler src;
    check(src.configure(2, 256, 1024, 44100.0, 48000.0), "Configure 256-tap 1024-phase SRC");

    constexpr int kInFrames = 44100;
    std::vector<float> inL(kInFrames), inR(kInFrames);
    for (int i = 0; i < kInFrames; ++i) {
        inL[i] = static_cast<float>(0.5 * std::sin(2.0 * kPi * 1000.0 * i / 44100.0));
        inR[i] = static_cast<float>(0.5 * std::sin(2.0 * kPi * 3000.0 * i / 44100.0));
    }
    std::vector<float> outL(52000), outR(52000);
    const float* inPtrs[2] = {inL.data(), inR.data()};
    float* outPtrs[2] = {outL.data(), outR.data()};
    int consumed = 0;

    const auto t0 = std::chrono::steady_clock::now();
    const int produced = src.process(inPtrs, kInFrames, outPtrs, 52000, consumed);
    const auto t1 = std::chrono::steady_clock::now();
    const double ms = std::chrono::duration<double, std::milli>(t1 - t0).count();

    // Measure RMS in steady state
    double sumSqL = 0.0;
    const int start = 2000;
    const int end = produced - 2000;
    for (int i = start; i < end; ++i) sumSqL += outL[i] * outL[i];
    const double rmsDb = 10.0 * std::log10(sumSqL / (end - start) + 1e-30);
    const double expectedDb = 20.0 * std::log10(0.5 / std::sqrt(2.0));
    std::cout << "  Produced " << produced << " frames in " << ms << " ms (RTF=" << (ms / 1000.0)
              << "), gain err=" << std::abs(rmsDb - expectedDb) << " dB" << std::endl;
    check(produced > 47000 && std::abs(rmsDb - expectedDb) < 0.02,
          "SIMD SRC preserves unity passband gain within 0.02 dB");
}

} // namespace

int main() {
    testDitherNoiseShaping();
    testHybridPartitionedConvolver();
    testVicanekAndExactHeadroom();
    testBluetoothHeadroomGuard();
    testSimdResampler();

    std::cout << "\n=== Summary: " << gFailures << " failure(s) ===" << std::endl;
    return gFailures == 0 ? 0 : 1;
}
