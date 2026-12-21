// android/app/src/main/cpp/ArbitraryResponseEq.cpp
#include "ArbitraryResponseEq.h"
#include <sstream>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <locale>
#include <atomic>

#if defined(__ANDROID__)
#include <android/log.h>
#endif

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#define PULSR_HAS_NEON 1
#elif defined(__x86_64__) || defined(_M_X64) || defined(__i386__) || defined(_M_IX86)
#include <emmintrin.h>
#include <xmmintrin.h>
#define PULSR_HAS_SSE 1
#endif

namespace {
// A GraphicEq/EqualizerAPO string is untrusted input. Clamp the requested gain
// so a crafted value can never overflow pow() to +inf and poison the FIR taps.
constexpr double kMaxGainDb = 30.0;

// Item 4: bound on the GraphicEq text retained by the render thread.
// applyParams() runs on the audio thread and must never let loadedString_ grow
// there: a std::string realloc is an xrun at best, and with -fno-exceptions a
// failed allocation is std::terminate. MAX_NODES (1024) entries of "freq gain; "
// are at most ~17 chars each (~17 KB) plus the "GraphicEq:" prefix, so 24 KB
// covers every string parseGraphicEq() can accept. Anything longer cannot come
// from a valid preset, so it is rejected without touching the retained text.
constexpr size_t kMaxGraphicEqStringChars = 24576;

// Rate-limited (once per process) diagnostic for the case above. Called only
// from the render-thread applyParams() path, never per block.
void logGraphicEqTooLongOnce(size_t length, size_t capacity) {
    static std::atomic<bool> sWarned{false};
    if (sWarned.exchange(true)) return;
#if defined(__ANDROID__)
    __android_log_print(ANDROID_LOG_WARN, "PulsrDSPArbitraryEq",
        "GraphicEq string (%zu chars) exceeds the retained capacity (%zu); keeping the previous response",
        length, capacity);
#else
    fprintf(stderr,
        "ArbitraryResponseEq: GraphicEq string (%zu chars) exceeds the retained capacity (%zu); keeping the previous response\n",
        length, capacity);
#endif
}

double clampGainDb(double gainDb) {
    if (!std::isfinite(gainDb)) return 0.0;
    return std::clamp(gainDb, -kMaxGainDb, kMaxGainDb);
}

double interpolateGain(const std::vector<std::pair<double, double>>& nodes, double f) {
    if (nodes.empty()) return 0.0;
    if (f <= nodes.front().first) return nodes.front().second;
    if (f >= nodes.back().first) return nodes.back().second;

    // Binary search for interval
    auto it = std::upper_bound(nodes.begin(), nodes.end(), f,
        [](double val, const std::pair<double, double>& elem) {
            return val < elem.first;
        });

    if (it == nodes.begin()) return it->second;
    auto prev = it - 1;

    // Log-frequency interpolation. Guard f1 <= f0: duplicate node frequencies
    // would otherwise produce 0/0 = NaN taps.
    double f0 = std::max(prev->first, 1.0);
    double f1 = std::max(it->first, 1.0);
    if (f1 <= f0) return prev->second;
    double curF = std::max(f, 1.0);
    double t = (std::log(curF) - std::log(f0)) / (std::log(f1) - std::log(f0));
    return prev->second + t * (it->second - prev->second);
}
} // namespace

ArbitraryResponseEq::ArbitraryResponseEq() {
    firFilter_.assign(FIR_TAPS, 0.0f);
    firFilter_[0] = 1.0f; // Passthrough impulse
    oldFirFilter_.assign(FIR_TAPS, 0.0f);
    oldFirFilter_[0] = 1.0f;
    spectrumScratch_.assign(FFT_SIZE, FftUtil::Complex(0.0f, 0.0f));
    tailSpec_.assign(static_cast<size_t>(TAIL_PARTS) * PART_BINS, FftUtil::Complex(0.0f, 0.0f));
    oldTailSpec_.assign(static_cast<size_t>(TAIL_PARTS) * PART_BINS, FftUtil::Complex(0.0f, 0.0f));
    fdlL_.assign(static_cast<size_t>(TAIL_PARTS) * PART_BINS, FftUtil::Complex(0.0f, 0.0f));
    fdlR_.assign(static_cast<size_t>(TAIL_PARTS) * PART_BINS, FftUtil::Complex(0.0f, 0.0f));
    partFftScratch_.assign(PART_FFT, FftUtil::Complex(0.0f, 0.0f));
    nodes_.reserve(MAX_NODES);
    // Item 4: reserve the retained GraphicEq text here so the render-thread
    // applyParams() capacity check below never has to grow it (see
    // kMaxGraphicEqStringChars). clear() keeps this capacity for the session.
    loadedString_.reserve(kMaxGraphicEqStringChars);
    setSampleRate(48000.0);
    reset();
}

void ArbitraryResponseEq::setSampleRate(double sampleRate, bool resynthesize) {
    if (sampleRate < 8000.0) sampleRate = 8000.0;
    if (sampleRate > 768000.0) sampleRate = 768000.0;
    sampleRate_ = sampleRate;
    // Only re-derive the FIR when requested (off-audio-thread) and a response is loaded;
    // otherwise the constructor's passthrough impulse must be preserved.
    if (resynthesize && hasResponse_) {
        synthesizeFir();
        needsResynthesis_.store(false, std::memory_order_release);
    }
    reset();
}

void ArbitraryResponseEq::reset() {
    std::memset(historyL_, 0, sizeof(historyL_));
    std::memset(historyR_, 0, sizeof(historyR_));
    historyIdx_ = 0;
    std::memset(phaseDelayL_, 0, sizeof(phaseDelayL_));
    std::memset(phaseDelayR_, 0, sizeof(phaseDelayR_));
    phaseDelayIdx_ = 0;
    std::memset(surroundDelay_, 0, sizeof(surroundDelay_));
    surroundDelayIdx_ = 0;
    clearPartitionState();
    smoothedEnabledMix_ = (enabled_ && hasResponse_) ? 1.0f : 0.0f;
    filterCrossfadeProgress_ = 1.0f;
    oldLinearPhase_ = linearPhase_;
}

bool ArbitraryResponseEq::parseGraphicEq(
    const std::string& eqString, std::vector<std::pair<double, double>>& outNodes) {
    outNodes.clear();
    if (eqString.empty()) return false;

    // Strip "GraphicEq:" prefix if present
    std::string text = eqString;
    auto prefixPos = text.find("GraphicEq:");
    if (prefixPos != std::string::npos) {
        text = text.substr(prefixPos + 10);
    }

    // Replace ';' with space
    for (char& c : text) {
        if (c == ';') c = ' ';
    }

    std::stringstream ss(text);
    ss.imbue(std::locale::classic());
    double freq, gain;
    while (ss >> freq >> gain) {
        if (freq > 0.0 && std::isfinite(freq)) {
            outNodes.push_back({freq, clampGainDb(gain)});
            if (static_cast<int>(outNodes.size()) >= ArbitraryResponseEq::MAX_NODES) break;
        }
    }

    std::sort(outNodes.begin(), outNodes.end(),
        [](const std::pair<double, double>& a, const std::pair<double, double>& b) {
            return a.first < b.first;
        });
    // Drop exact duplicate frequencies (log-frequency interpolation is
    // undefined for a zero-width interval).
    outNodes.erase(std::unique(outNodes.begin(), outNodes.end(),
        [](const std::pair<double, double>& a, const std::pair<double, double>& b) {
            return a.first == b.first;
        }), outNodes.end());

    return !outNodes.empty();
}

bool ArbitraryResponseEq::loadGraphicEqString(const std::string& eqString, bool linearPhase) {
    if (eqString.empty()) {
        // Clearing a live response must crossfade from the old kernel to the
        // passthrough impulse. Dropping straight to firFilter_ made the wet
        // path bit-identical to dry, so the audible EQ vanished instantly even
        // though smoothedEnabledMix_ still needed to ramp down.
        if (hasResponse_ && smoothedEnabledMix_ > 1e-4f) {
            std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
            std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
            filterCrossfadeProgress_ = 0.0f;
            oldLinearPhase_ = linearPhase_;
        } else {
            filterCrossfadeProgress_ = 1.0f;
            oldLinearPhase_ = linearPhase;
        }
        nodes_.clear();
        loadedString_.clear();
        preparedNodesRef_.reset();
        preparedFilterRef_.reset();
        hasResponse_ = false;
        std::fill(firFilter_.begin(), firFilter_.end(), 0.0f);
        firFilter_[0] = 1.0f;
        std::fill(tailSpec_.begin(), tailSpec_.end(), FftUtil::Complex(0.0f, 0.0f));
        if (hasFdlHistory_) {
            const int latest = (fdlIdx_ + TAIL_PARTS - 1) % TAIL_PARTS;
            computeTailBlockFromFdl(tailSpec_, latest, tailOutL_, tailOutR_);
            if (filterCrossfadeProgress_ < 1.0f) computeTailBlockFromFdl(oldTailSpec_, latest, oldTailOutL_, oldTailOutR_);
        }
        firSynthesizedRate_ = sampleRate_;
        return false;
    }

    if (eqString == loadedString_ && linearPhase == linearPhase_) {
        return true;
    }

    std::vector<std::pair<double, double>> parsed;
    if (!parseGraphicEq(eqString, parsed)) {
        return false;
    }

    if (hasResponse_) {
        std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
            std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
        filterCrossfadeProgress_ = 0.0f;
        oldLinearPhase_ = linearPhase_;
    } else {
        filterCrossfadeProgress_ = 1.0f;
        oldLinearPhase_ = linearPhase;
    }

    loadedString_ = eqString;
    linearPhase_ = linearPhase;
    nodes_.assign(parsed.begin(), parsed.end());
    hasResponse_ = !nodes_.empty();
    synthesizeFir();
    return hasResponse_;
}

void ArbitraryResponseEq::applyPreparedNodes(
    const std::shared_ptr<const std::vector<std::pair<double, double>>>& nodes,
    bool linearPhase) {
    if (!nodes) return;
    if (nodes == preparedNodesRef_ && std::abs(firSynthesizedRate_ - sampleRate_) < 0.5) {
        // Same nodes and rate: only re-synthesize if the phase MODE flipped.
        // Linear- and minimum-phase now produce genuinely different kernels, so a
        // bare flag update (as before) would leave the old kernel in place.
        if (linearPhase != linearPhase_ && hasResponse_) {
            std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
            std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
            filterCrossfadeProgress_ = 0.0f;
            oldLinearPhase_ = linearPhase_;
            linearPhase_ = linearPhase;
            synthesizeFir();
        } else {
            linearPhase_ = linearPhase;
        }
        return;
    }
    if (hasResponse_) {
        std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
            std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
        filterCrossfadeProgress_ = 0.0f;
        oldLinearPhase_ = linearPhase_;
    } else {
        filterCrossfadeProgress_ = 1.0f;
        oldLinearPhase_ = linearPhase;
    }
    preparedNodesRef_ = nodes;
    linearPhase_ = linearPhase;
    // nodes_ has enough reserved capacity for MAX_NODES, so this is allocation
    // free for any parsed list.
    nodes_.assign(nodes->begin(), nodes->end());
    hasResponse_ = !nodes_.empty();
    synthesizeFir();
}

std::vector<float> ArbitraryResponseEq::synthesizeFirKernel(
    const std::vector<std::pair<double, double>>& nodes,
    bool linearPhase,
    double sampleRate) {
    std::vector<float> filter(FIR_TAPS, 0.0f);
    if (nodes.empty()) {
        filter[0] = 1.0f;
        return filter;
    }

    std::vector<FftUtil::Complex> spectrum(FFT_SIZE);
    const int half = FFT_SIZE / 2;

    if (linearPhase) {
        const double delay = static_cast<double>(FIR_TAPS - 1) * 0.5;
        for (int k = 0; k <= half; ++k) {
            double f = static_cast<double>(k) * sampleRate / static_cast<double>(FFT_SIZE);
            double gainDb = clampGainDb(interpolateGain(nodes, f));
            float mag = static_cast<float>(std::pow(10.0, gainDb / 20.0));
            if (!std::isfinite(mag)) mag = 1.0f;

            if (k == half) {
                spectrum[k] = FftUtil::Complex(mag, 0.0f);
            } else {
                double phase = 2.0 * M_PI * static_cast<double>(k) * delay / static_cast<double>(FFT_SIZE);
                spectrum[k] = FftUtil::Complex(
                    mag * static_cast<float>(std::cos(phase)),
                    mag * static_cast<float>(std::sin(phase))
                );
                if (k > 0) {
                    spectrum[FFT_SIZE - k] = std::conj(spectrum[k]);
                }
            }
        }

        FftUtil::fft(spectrum, true);

        for (int i = 0; i < FIR_TAPS; ++i) {
            float w = 0.5f * (1.0f - std::cos(2.0f * static_cast<float>(M_PI) * i / (FIR_TAPS - 1)));
            float tap = spectrum[i].real() * w;
            filter[i] = std::isfinite(tap) ? tap : 0.0f;
        }
    } else {
        for (int k = 0; k <= half; ++k) {
            double f = static_cast<double>(k) * sampleRate / static_cast<double>(FFT_SIZE);
            double gainDb = clampGainDb(interpolateGain(nodes, f));
            double mag = std::pow(10.0, gainDb / 20.0);
            if (!std::isfinite(mag) || mag < 1e-9) mag = 1e-9;
            float logMag = static_cast<float>(std::log(mag));
            spectrum[k] = FftUtil::Complex(logMag, 0.0f);
            if (k > 0 && k < half) {
                spectrum[FFT_SIZE - k] = FftUtil::Complex(logMag, 0.0f);
            }
        }

        FftUtil::fft(spectrum, true);

        spectrum[0] = FftUtil::Complex(spectrum[0].real(), 0.0f);
        for (int n = 1; n < half; ++n) {
            spectrum[n] = FftUtil::Complex(spectrum[n].real() * 2.0f, 0.0f);
        }
        spectrum[half] = FftUtil::Complex(spectrum[half].real(), 0.0f);
        for (int n = half + 1; n < FFT_SIZE; ++n) {
            spectrum[n] = FftUtil::Complex(0.0f, 0.0f);
        }

        FftUtil::fft(spectrum, false);

        for (int k = 0; k < FFT_SIZE; ++k) {
            float re = spectrum[k].real();
            float im = spectrum[k].imag();
            if (re > 80.0f) re = 80.0f;
            if (re < -80.0f) re = -80.0f;
            float mag = std::exp(re);
            spectrum[k] = FftUtil::Complex(mag * std::cos(im), mag * std::sin(im));
        }

        FftUtil::fft(spectrum, true);

        const int fadeStart = FIR_TAPS - FIR_TAPS / 8;
        for (int i = 0; i < FIR_TAPS; ++i) {
            double w = 1.0;
            if (i >= fadeStart) {
                double t = static_cast<double>(i - fadeStart) /
                           static_cast<double>(FIR_TAPS - fadeStart);
                w = 0.5 * (1.0 + std::cos(M_PI * t));
            }
            float tap = static_cast<float>(spectrum[i].real() * w);
            filter[i] = std::isfinite(tap) ? tap : 0.0f;
        }
    }
    return filter;
}

void ArbitraryResponseEq::synthesizeFir() {
    // Use the scratch-buffer synthesizers, not synthesizeFirKernel(): the
    // latter allocates two vectors (filter + spectrum) and is only safe for
    // off-thread preparation. This path runs from applyPreparedNodes on the
    // audio thread.
    if (linearPhase_) {
        synthesizeLinearPhaseFir();
    } else {
        synthesizeMinPhaseFir();
    }
    hasResponse_ = !nodes_.empty();
    firSynthesizedRate_ = sampleRate_;
    rebuildTailSpectrum(firFilter_, tailSpec_);
    if (hasFdlHistory_) {
        const int latest = (fdlIdx_ + TAIL_PARTS - 1) % TAIL_PARTS;
        computeTailBlockFromFdl(tailSpec_, latest, tailOutL_, tailOutR_);
        if (filterCrossfadeProgress_ < 1.0f) {
            computeTailBlockFromFdl(oldTailSpec_, latest, oldTailOutL_, oldTailOutR_);
        }
    }
}

void ArbitraryResponseEq::synthesizeLinearPhaseFir() {
    // Linear-phase (symmetric) impulse response centred at (FIR_TAPS-1)/2. The
    // first FIR_TAPS samples form a complete symmetric kernel (h[m]==h[N-1-m]),
    // giving exact linear phase at the cost of an FIR_TAPS/2 group delay.
    const double delay = static_cast<double>(FIR_TAPS - 1) * 0.5;
    const int half = FFT_SIZE / 2;

    FftUtil::Complex* spectrum = spectrumScratch_.data();
    for (int k = 0; k <= half; ++k) {
        double f = static_cast<double>(k) * sampleRate_ / static_cast<double>(FFT_SIZE);
        double gainDb = clampGainDb(interpolateGain(nodes_, f));
        float mag = static_cast<float>(std::pow(10.0, gainDb / 20.0));
        if (!std::isfinite(mag)) mag = 1.0f;

        if (k == half) {
            // Nyquist bin must be real for a real-valued impulse response.
            spectrum[k] = FftUtil::Complex(mag, 0.0f);
        } else {
            // FftUtil's inverse transform computes h[n] = (1/N) Σ X[k] e^{-j2πkn/N},
            // so a POSITIVE phase term e^{+j2πkd/N} places the impulse at n = d.
            double phase = 2.0 * M_PI * static_cast<double>(k) * delay / static_cast<double>(FFT_SIZE);
            spectrum[k] = FftUtil::Complex(
                mag * static_cast<float>(std::cos(phase)),
                mag * static_cast<float>(std::sin(phase))
            );
            if (k > 0) {
                spectrum[FFT_SIZE - k] = std::conj(spectrum[k]);
            }
        }
    }

    FftUtil::fft(spectrumScratch_, true); // IFFT

    for (int i = 0; i < FIR_TAPS; ++i) {
        // Hann window tapering to avoid Gibbs phenomenon ringing
        float w = 0.5f * (1.0f - std::cos(2.0f * static_cast<float>(M_PI) * i / (FIR_TAPS - 1)));
        float tap = spectrum[i].real() * w;
        firFilter_[i] = std::isfinite(tap) ? tap : 0.0f;
    }
}

void ArbitraryResponseEq::synthesizeMinPhaseFir() {
    // True minimum-phase synthesis via the real-cepstrum (homomorphic) method:
    //   1. log|H(k)| on the full FFT grid (magnitude is even, so log is real/even)
    //   2. IFFT  -> real cepstrum c[n]
    //   3. causal "lifter": double n>0, keep n=0 and Nyquist, zero the n<0 half
    //      (the wrapped tail n in (N/2, N)) -> complex cepstrum of a min-phase seq
    //   4. FFT   -> complex log spectrum (Re = log|H|, Im = min-phase phase)
    //   5. exp   -> H_min(k) (Hermitian-symmetric, so its IFFT is real)
    //   6. IFFT  -> causal, front-loaded impulse response; keep the first FIR_TAPS
    // This matches |H| exactly (|H_min| == |H|) but removes the linear-phase
    // pre-ringing and the FIR_TAPS/2 latency of the symmetric kernel.
    const int half = FFT_SIZE / 2;
    FftUtil::Complex* spectrum = spectrumScratch_.data();

    // Step 1: even-symmetric log-magnitude across all FFT_SIZE bins.
    for (int k = 0; k <= half; ++k) {
        double f = static_cast<double>(k) * sampleRate_ / static_cast<double>(FFT_SIZE);
        double gainDb = clampGainDb(interpolateGain(nodes_, f));
        double mag = std::pow(10.0, gainDb / 20.0);
        // Gains are clamped to ±30 dB so mag never approaches 0, but floor it
        // anyway so a pathological value can never produce log(0) = -inf.
        if (!std::isfinite(mag) || mag < 1e-9) mag = 1e-9;
        float logMag = static_cast<float>(std::log(mag));
        spectrum[k] = FftUtil::Complex(logMag, 0.0f);
        if (k > 0 && k < half) {
            spectrum[FFT_SIZE - k] = FftUtil::Complex(logMag, 0.0f);
        }
    }

    // Step 2: IFFT -> real cepstrum.
    FftUtil::fft(spectrumScratch_, true);

    // Step 3: fold to the minimum-phase (causal) cepstrum. Zero the imaginary
    // residue so the subsequent exp()/IFFT stay numerically clean.
    spectrum[0] = FftUtil::Complex(spectrum[0].real(), 0.0f);
    for (int n = 1; n < half; ++n) {
        spectrum[n] = FftUtil::Complex(spectrum[n].real() * 2.0f, 0.0f);
    }
    spectrum[half] = FftUtil::Complex(spectrum[half].real(), 0.0f);
    for (int n = half + 1; n < FFT_SIZE; ++n) {
        spectrum[n] = FftUtil::Complex(0.0f, 0.0f);
    }

    // Step 4: FFT -> complex log spectrum.
    FftUtil::fft(spectrumScratch_, false);

    // Step 5: exponentiate. Re stays log|H| so exp(Re) restores the magnitude;
    // Im carries the minimum phase. Hermitian symmetry is preserved by exp().
    for (int k = 0; k < FFT_SIZE; ++k) {
        float re = spectrum[k].real();
        float im = spectrum[k].imag();
        if (re > 80.0f) re = 80.0f;
        if (re < -80.0f) re = -80.0f;
        float m = std::exp(re);
        if (!std::isfinite(m)) m = 1.0f;
        spectrum[k] = FftUtil::Complex(m * std::cos(im), m * std::sin(im));
    }

    // Step 6: IFFT -> causal impulse response; keep the leading FIR_TAPS taps.
    FftUtil::fft(spectrumScratch_, true);

    // Energy is concentrated near n=0, so no symmetric window (it would zero the
    // dominant first tap). Taper only the final eighth so the hard truncation at
    // FIR_TAPS introduces no step, leaving the response-defining head untouched.
    const int fadeStart = FIR_TAPS - FIR_TAPS / 8;
    for (int i = 0; i < FIR_TAPS; ++i) {
        double w = 1.0;
        if (i >= fadeStart) {
            double t = static_cast<double>(i - fadeStart) /
                       static_cast<double>(FIR_TAPS - fadeStart);
            w = 0.5 * (1.0 + std::cos(M_PI * t)); // 1 -> 0
        }
        float tap = static_cast<float>(spectrum[i].real() * w);
        firFilter_[i] = std::isfinite(tap) ? tap : 0.0f;
    }
}

void ArbitraryResponseEq::applyParams(const ArbitraryEqParamSet& params) {
    enabled_ = params.enabled;
    // Fast path: kernel pre-synthesized off the audio thread by the JNI setter
    // or rate-transition controller. Simply swaps coefficients with crossfade,
    // avoiding all FFTs, logarithms, and heap allocations on the audio thread.
    if (params.preparedFilter) {
        if (std::abs(params.preparedFilter->sampleRate - sampleRate_) < 0.5) {
            if (params.preparedFilter != preparedFilterRef_) {
                if (hasResponse_) {
                    std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
                    std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
                    filterCrossfadeProgress_ = 0.0f;
                    oldLinearPhase_ = linearPhase_;
                } else {
                    filterCrossfadeProgress_ = 1.0f;
                    oldLinearPhase_ = params.preparedFilter->linearPhase;
                }
                preparedFilterRef_ = params.preparedFilter;
                preparedNodesRef_ = params.preparedFilter->nodes;
                linearPhase_ = params.preparedFilter->linearPhase;
                if (params.preparedFilter->firFilter.size() == static_cast<size_t>(FIR_TAPS)) {
                    std::copy(params.preparedFilter->firFilter.begin(),
                              params.preparedFilter->firFilter.end(),
                              firFilter_.begin());
                } else {
                    // Zero-RT-allocation copy into pre-sized firFilter_
                    std::fill(firFilter_.begin(), firFilter_.end(), 0.0f);
                    const size_t copyCount = std::min(
                        params.preparedFilter->firFilter.size(),
                        static_cast<size_t>(FIR_TAPS));
                    std::copy_n(params.preparedFilter->firFilter.begin(), copyCount, firFilter_.begin());
                }
                hasResponse_ = true;
                firSynthesizedRate_ = params.preparedFilter->sampleRate;
                if (params.preparedFilter->tailSpec.size() == tailSpec_.size()) {
                    std::copy(params.preparedFilter->tailSpec.begin(),
                              params.preparedFilter->tailSpec.end(),
                              tailSpec_.begin());
                } else {
                    rebuildTailSpectrum(firFilter_, tailSpec_);
                }
                if (hasFdlHistory_) {
                    const int latest = (fdlIdx_ + TAIL_PARTS - 1) % TAIL_PARTS;
                    computeTailBlockFromFdl(tailSpec_, latest, tailOutL_, tailOutR_);
                    if (filterCrossfadeProgress_ < 1.0f) {
                        computeTailBlockFromFdl(oldTailSpec_, latest, oldTailOutL_, oldTailOutR_);
                    }
                }
            }
            // A matching kernel (published by the control thread) resolves a
            // deferred sample-rate rebuild.
            needsResynthesis_.store(false, std::memory_order_release);
            return;
        }
        // Sample rate mismatch: FFT synthesis must never run on the audio
        // thread. Keep the current kernel (or passthrough) and let the control
        // thread publish a matching PreparedArbitraryEqFilter.
        if (params.preparedFilter->nodes) {
            const bool hadResponse = hasResponse_;
            preparedNodesRef_ = params.preparedFilter->nodes;
            linearPhase_ = params.preparedFilter->linearPhase;
            nodes_.assign(params.preparedFilter->nodes->begin(),
                          params.preparedFilter->nodes->end());  // reserved capacity
            hasResponse_ = !nodes_.empty();
            if (hadResponse && smoothedEnabledMix_ > 1e-4f &&
                linearPhase_ != oldLinearPhase_) {
                // A phase-mode change across the rate boundary would otherwise
                // swap the dry alignment under the listener; let the resynth
                // resolve it at the new rate.
                filterCrossfadeProgress_ = 1.0f;
                oldLinearPhase_ = linearPhase_;
            }
        }
        needsResynthesis_.store(true, std::memory_order_release);
        return;
    }

    if (!params.preparedFilter && preparedFilterRef_) {
        if (hasResponse_ && smoothedEnabledMix_ > 1e-4f) {
            std::copy(firFilter_.begin(), firFilter_.end(), oldFirFilter_.begin());
            std::copy(tailSpec_.begin(), tailSpec_.end(), oldTailSpec_.begin());
            filterCrossfadeProgress_ = 0.0f;
            oldLinearPhase_ = linearPhase_;
        } else {
            filterCrossfadeProgress_ = 1.0f;
            oldLinearPhase_ = linearPhase_;
        }
        preparedFilterRef_.reset();
        preparedNodesRef_.reset();
        hasResponse_ = false;
        std::fill(firFilter_.begin(), firFilter_.end(), 0.0f);
        firFilter_[0] = 1.0f;
        std::fill(tailSpec_.begin(), tailSpec_.end(), FftUtil::Complex(0.0f, 0.0f));
        if (hasFdlHistory_) {
            const int latest = (fdlIdx_ + TAIL_PARTS - 1) % TAIL_PARTS;
            computeTailBlockFromFdl(tailSpec_, latest, tailOutL_, tailOutR_);
            if (filterCrossfadeProgress_ < 1.0f) computeTailBlockFromFdl(oldTailSpec_, latest, oldTailOutL_, oldTailOutR_);
        }
        nodes_.clear();
        loadedString_.clear();
        firSynthesizedRate_ = sampleRate_;
    }

    // Legacy paths: no FFT may run here (audio thread). Remember the requested
    // response; the control thread publishes a matching kernel in the snapshot.
    if (params.parsedNodes) {
        if (params.parsedNodes != preparedNodesRef_ ||
            params.linearPhase != linearPhase_ ||
            std::abs(firSynthesizedRate_ - sampleRate_) >= 0.5) {
            preparedNodesRef_ = params.parsedNodes;
            linearPhase_ = params.linearPhase;
            nodes_.assign(params.parsedNodes->begin(), params.parsedNodes->end());
            hasResponse_ = !nodes_.empty();
            needsResynthesis_.store(true, std::memory_order_release);
        }
        return;
    }
    if (!params.graphicEqString.empty()) {
        if (params.graphicEqString != loadedString_ || params.linearPhase != linearPhase_) {
            // Item 4: capacity-checked assign, never operator=. This is the audio
            // thread: reloading the retained text must not realloc. The ctor
            // reserves kMaxGraphicEqStringChars, which covers every string
            // parseGraphicEq() can accept. A longer payload keeps the previous
            // text (and the kernel built from it), is logged once, and is simply
            // re-evaluated on the next control-thread publish.
            if (params.graphicEqString.size() <= loadedString_.capacity()) {
                loadedString_.assign(params.graphicEqString);
                linearPhase_ = params.linearPhase;
                needsResynthesis_.store(true, std::memory_order_release);
            } else {
                logGraphicEqTooLongOnce(params.graphicEqString.size(), loadedString_.capacity());
            }
        }
    } else if (params.graphicEqString.empty() && (hasResponse_ || preparedNodesRef_ != nullptr)) {
        loadGraphicEqString("", params.linearPhase);
    }
}

namespace {
// Direct time-domain SIMD convolution for the zero-latency head (HEAD_TAPS = 128).
inline void convolveHeadStereo(
    const float* h,
    const float* ptrL,
    const float* ptrR,
    float& outL,
    float& outR)
{
#if defined(PULSR_HAS_NEON)
    float32x4_t accL0 = vdupq_n_f32(0.0f);
    float32x4_t accR0 = vdupq_n_f32(0.0f);
    float32x4_t accL1 = vdupq_n_f32(0.0f);
    float32x4_t accR1 = vdupq_n_f32(0.0f);

    for (int t = 0; t < ArbitraryResponseEq::HEAD_TAPS; t += 8) {
        float32x4_t vH0 = vld1q_f32(&h[t]);
        float32x4_t vPtrL0 = vld1q_f32(ptrL - t - 3);
        float32x4_t vPtrR0 = vld1q_f32(ptrR - t - 3);

        float32x4_t vRevL0 = vcombine_f32(vget_high_f32(vrev64q_f32(vPtrL0)), vget_low_f32(vrev64q_f32(vPtrL0)));
        float32x4_t vRevR0 = vcombine_f32(vget_high_f32(vrev64q_f32(vPtrR0)), vget_low_f32(vrev64q_f32(vPtrR0)));

        accL0 = vfmaq_f32(accL0, vH0, vRevL0);
        accR0 = vfmaq_f32(accR0, vH0, vRevR0);

        float32x4_t vH1 = vld1q_f32(&h[t + 4]);
        float32x4_t vPtrL1 = vld1q_f32(ptrL - t - 7);
        float32x4_t vPtrR1 = vld1q_f32(ptrR - t - 7);

        float32x4_t vRevL1 = vcombine_f32(vget_high_f32(vrev64q_f32(vPtrL1)), vget_low_f32(vrev64q_f32(vPtrL1)));
        float32x4_t vRevR1 = vcombine_f32(vget_high_f32(vrev64q_f32(vPtrR1)), vget_low_f32(vrev64q_f32(vPtrR1)));

        accL1 = vfmaq_f32(accL1, vH1, vRevL1);
        accR1 = vfmaq_f32(accR1, vH1, vRevR1);
    }

    outL = vaddvq_f32(vaddq_f32(accL0, accL1));
    outR = vaddvq_f32(vaddq_f32(accR0, accR1));

#elif defined(PULSR_HAS_SSE)
    __m128 accL0 = _mm_setzero_ps();
    __m128 accR0 = _mm_setzero_ps();
    __m128 accL1 = _mm_setzero_ps();
    __m128 accR1 = _mm_setzero_ps();

    for (int t = 0; t < ArbitraryResponseEq::HEAD_TAPS; t += 8) {
        __m128 vH0 = _mm_loadu_ps(&h[t]);
        __m128 vPtrL0 = _mm_loadu_ps(ptrL - t - 3);
        __m128 vPtrR0 = _mm_loadu_ps(ptrR - t - 3);

        __m128 vRevL0 = _mm_shuffle_ps(vPtrL0, vPtrL0, _MM_SHUFFLE(0, 1, 2, 3));
        __m128 vRevR0 = _mm_shuffle_ps(vPtrR0, vPtrR0, _MM_SHUFFLE(0, 1, 2, 3));

        accL0 = _mm_add_ps(accL0, _mm_mul_ps(vH0, vRevL0));
        accR0 = _mm_add_ps(accR0, _mm_mul_ps(vH0, vRevR0));

        __m128 vH1 = _mm_loadu_ps(&h[t + 4]);
        __m128 vPtrL1 = _mm_loadu_ps(ptrL - t - 7);
        __m128 vPtrR1 = _mm_loadu_ps(ptrR - t - 7);

        __m128 vRevL1 = _mm_shuffle_ps(vPtrL1, vPtrL1, _MM_SHUFFLE(0, 1, 2, 3));
        __m128 vRevR1 = _mm_shuffle_ps(vPtrR1, vPtrR1, _MM_SHUFFLE(0, 1, 2, 3));

        accL1 = _mm_add_ps(accL1, _mm_mul_ps(vH1, vRevL1));
        accR1 = _mm_add_ps(accR1, _mm_mul_ps(vH1, vRevR1));
    }

    __m128 sumL = _mm_add_ps(accL0, accL1);
    __m128 sumR = _mm_add_ps(accR0, accR1);

    alignas(16) float arrL[4], arrR[4];
    _mm_store_ps(arrL, sumL);
    _mm_store_ps(arrR, sumR);

    outL = arrL[0] + arrL[1] + arrL[2] + arrL[3];
    outR = arrR[0] + arrR[1] + arrR[2] + arrR[3];

#else
    float sumL = 0.0f;
    float sumR = 0.0f;
    for (int t = 0; t < ArbitraryResponseEq::HEAD_TAPS; ++t) {
        sumL += h[t] * ptrL[-t];
        sumR += h[t] * ptrR[-t];
    }
    outL = sumL;
    outR = sumR;
#endif
}
} // namespace

void ArbitraryResponseEq::clearPartitionState() {
    std::fill(fdlL_.begin(), fdlL_.end(), FftUtil::Complex(0.0f, 0.0f));
    std::fill(fdlR_.begin(), fdlR_.end(), FftUtil::Complex(0.0f, 0.0f));
    std::memset(tailOutL_, 0, sizeof(tailOutL_));
    std::memset(tailOutR_, 0, sizeof(tailOutR_));
    std::memset(oldTailOutL_, 0, sizeof(oldTailOutL_));
    std::memset(oldTailOutR_, 0, sizeof(oldTailOutR_));
    fdlIdx_ = 0;
    partPos_ = 0;
    hasFdlHistory_ = false;
}

std::vector<FftUtil::Complex> ArbitraryResponseEq::buildTailSpectrum(
    const std::vector<float>& kernel) {
    std::vector<FftUtil::Complex> outSpec(static_cast<size_t>(TAIL_PARTS) * PART_BINS);
    std::vector<FftUtil::Complex> scratch(PART_FFT);
    for (int p = 0; p < TAIL_PARTS; ++p) {
        const int base = HEAD_TAPS + p * PART_SIZE;
        for (int i = 0; i < PART_SIZE; ++i) {
            const float sample = (static_cast<size_t>(base + i) < kernel.size())
                ? kernel[static_cast<size_t>(base + i)]
                : 0.0f;
            scratch[i] = FftUtil::Complex(sample, 0.0f);
        }
        for (int i = PART_SIZE; i < PART_FFT; ++i) {
            scratch[i] = FftUtil::Complex(0.0f, 0.0f);
        }
        FftUtil::fft(scratch, false);
        FftUtil::Complex* dst = &outSpec[static_cast<size_t>(p) * PART_BINS];
        for (int k = 0; k < PART_BINS; ++k) {
            dst[k] = scratch[k];
        }
    }
    return outSpec;
}

void ArbitraryResponseEq::rebuildTailSpectrum(const std::vector<float>& kernel,
                                              std::vector<FftUtil::Complex>& outSpec) {
    for (int p = 0; p < TAIL_PARTS; ++p) {
        const int base = HEAD_TAPS + p * PART_SIZE;
        for (int i = 0; i < PART_SIZE; ++i) {
            partFftScratch_[i] = FftUtil::Complex(kernel[base + i], 0.0f);
        }
        for (int i = PART_SIZE; i < PART_FFT; ++i) {
            partFftScratch_[i] = FftUtil::Complex(0.0f, 0.0f);
        }
        FftUtil::fft(partFftScratch_, false);
        FftUtil::Complex* dst = &outSpec[static_cast<size_t>(p) * PART_BINS];
        for (int k = 0; k < PART_BINS; ++k) {
            dst[k] = partFftScratch_[k];
        }
    }
}

void ArbitraryResponseEq::computeTailBlockFromFdl(const std::vector<FftUtil::Complex>& spec,
                                                  int latestFdlIdx,
                                                  float* outL, float* outR) {
    // Accumulate Left channel across all TAIL_PARTS partitions (129 r2c bins)
    for (int k = 0; k < PART_BINS; ++k) {
        partFftScratch_[k] = FftUtil::Complex(0.0f, 0.0f);
    }
    for (int p = 0; p < TAIL_PARTS; ++p) {
        int slot = latestFdlIdx - p;
        if (slot < 0) slot += TAIL_PARTS;
        const FftUtil::Complex* x = &fdlL_[static_cast<size_t>(slot) * PART_BINS];
        const FftUtil::Complex* h = &spec[static_cast<size_t>(p) * PART_BINS];
        for (int k = 0; k < PART_BINS; ++k) {
            partFftScratch_[k] += x[k] * h[k];
        }
    }
    for (int k = 1; k < PART_FFT / 2; ++k) {
        partFftScratch_[PART_FFT - k] = std::conj(partFftScratch_[k]);
    }
    FftUtil::fft(partFftScratch_, true);
    for (int i = 0; i < PART_SIZE; ++i) {
        outL[i] = partFftScratch_[PART_SIZE + i].real();
    }

    // Accumulate Right channel across all TAIL_PARTS partitions (129 r2c bins)
    for (int k = 0; k < PART_BINS; ++k) {
        partFftScratch_[k] = FftUtil::Complex(0.0f, 0.0f);
    }
    for (int p = 0; p < TAIL_PARTS; ++p) {
        int slot = latestFdlIdx - p;
        if (slot < 0) slot += TAIL_PARTS;
        const FftUtil::Complex* x = &fdlR_[static_cast<size_t>(slot) * PART_BINS];
        const FftUtil::Complex* h = &spec[static_cast<size_t>(p) * PART_BINS];
        for (int k = 0; k < PART_BINS; ++k) {
            partFftScratch_[k] += x[k] * h[k];
        }
    }
    for (int k = 1; k < PART_FFT / 2; ++k) {
        partFftScratch_[PART_FFT - k] = std::conj(partFftScratch_[k]);
    }
    FftUtil::fft(partFftScratch_, true);
    for (int i = 0; i < PART_SIZE; ++i) {
        outR[i] = partFftScratch_[PART_SIZE + i].real();
    }
}

void ArbitraryResponseEq::advancePartitionBlock() {
    // Load the 256 most recent samples [x[n-255] .. x[n]] from the doubled history buffer
    const float* histL = &historyL_[historyIdx_ + FIR_TAPS - PART_FFT];
    const float* histR = &historyR_[historyIdx_ + FIR_TAPS - PART_FFT];

    for (int i = 0; i < PART_FFT; ++i) {
        partFftScratch_[i] = FftUtil::Complex(histL[i], 0.0f);
    }
    FftUtil::fft(partFftScratch_, false);
    FftUtil::Complex* dstL = &fdlL_[static_cast<size_t>(fdlIdx_) * PART_BINS];
    for (int k = 0; k < PART_BINS; ++k) dstL[k] = partFftScratch_[k];

    for (int i = 0; i < PART_FFT; ++i) {
        partFftScratch_[i] = FftUtil::Complex(histR[i], 0.0f);
    }
    FftUtil::fft(partFftScratch_, false);
    FftUtil::Complex* dstR = &fdlR_[static_cast<size_t>(fdlIdx_) * PART_BINS];
    for (int k = 0; k < PART_BINS; ++k) dstR[k] = partFftScratch_[k];

    const int latest = fdlIdx_;
    fdlIdx_ = (fdlIdx_ + 1) % TAIL_PARTS;
    hasFdlHistory_ = true;

    computeTailBlockFromFdl(tailSpec_, latest, tailOutL_, tailOutR_);
    if (filterCrossfadeProgress_ < 1.0f) {
        computeTailBlockFromFdl(oldTailSpec_, latest, oldTailOutL_, oldTailOutR_);
    }
}

inline void ArbitraryResponseEq::processFrame(
        float inL, float inR, float& outL, float& outR,
        float currentEnabledMix, float crossfadeStep) {
    if (!std::isfinite(inL)) inL = 0.0f;
    if (!std::isfinite(inR)) inR = 0.0f;

    const int taps = FIR_TAPS;
    // Doubled circular buffer write: write at historyIdx_ and historyIdx_ + taps
    historyL_[historyIdx_] = inL;
    historyL_[historyIdx_ + taps] = inL;
    historyR_[historyIdx_] = inR;
    historyR_[historyIdx_ + taps] = inR;

    const float* ptrL = &historyL_[historyIdx_ + taps];
    const float* ptrR = &historyR_[historyIdx_ + taps];

    float convL = 0.0f;
    float convR = 0.0f;
    convolveHeadStereo(firFilter_.data(), ptrL, ptrR, convL, convR);
    convL += tailOutL_[partPos_];
    convR += tailOutR_[partPos_];

    if (filterCrossfadeProgress_ < 1.0f) {
        float oldOutL = 0.0f;
        float oldOutR = 0.0f;
        convolveHeadStereo(oldFirFilter_.data(), ptrL, ptrR, oldOutL, oldOutR);
        oldOutL += oldTailOutL_[partPos_];
        oldOutR += oldTailOutR_[partPos_];

        // Phase group-delay alignment:
        // When morphing between min-phase (0 latency) and linear-phase ((FIR_TAPS-1)/2 latency),
        // delay the minimum-phase signal so both signals align in time,
        // preventing destructive phase comb filtering during the crossfade.
        if (oldLinearPhase_ != linearPhase_) {
            if (!oldLinearPhase_ && linearPhase_) {
                const float dL = phaseDelayL_[phaseDelayIdx_];
                const float dR = phaseDelayR_[phaseDelayIdx_];
                phaseDelayL_[phaseDelayIdx_] = oldOutL;
                phaseDelayR_[phaseDelayIdx_] = oldOutR;
                oldOutL = dL;
                oldOutR = dR;
                phaseDelayIdx_ = (phaseDelayIdx_ + 1) % PHASE_DELAY_TAPS;
            } else if (oldLinearPhase_ && !linearPhase_) {
                const float dL = phaseDelayL_[phaseDelayIdx_];
                const float dR = phaseDelayR_[phaseDelayIdx_];
                phaseDelayL_[phaseDelayIdx_] = convL;
                phaseDelayR_[phaseDelayIdx_] = convR;
                convL = dL;
                convR = dR;
                phaseDelayIdx_ = (phaseDelayIdx_ + 1) % PHASE_DELAY_TAPS;
            }
        }

        const float cfAngle = filterCrossfadeProgress_ * (static_cast<float>(M_PI) * 0.5f);
        const float oldW = std::cos(cfAngle);
        const float newW = std::sin(cfAngle);
        convL = oldW * oldOutL + newW * convL;
        convR = oldW * oldOutR + newW * convR;
        filterCrossfadeProgress_ = std::min(1.0f, filterCrossfadeProgress_ + crossfadeStep);
        if (filterCrossfadeProgress_ >= 1.0f) {
            oldLinearPhase_ = linearPhase_;
            std::memset(phaseDelayL_, 0, sizeof(phaseDelayL_));
            std::memset(phaseDelayR_, 0, sizeof(phaseDelayR_));
            phaseDelayIdx_ = 0;
        }
    }

    // Delay the dry signal by (FIR_TAPS - 1) / 2 samples when linearPhase_ is active
    // so wet/dry crossfading is time-aligned and free of comb filtering.
    constexpr int dryDelay = (FIR_TAPS - 1) / 2;
    const float dryL = linearPhase_ ? historyL_[historyIdx_ + taps - dryDelay] : inL;
    const float dryR = linearPhase_ ? historyR_[historyIdx_ + taps - dryDelay] : inR;

    historyIdx_ = historyIdx_ + 1;
    if (historyIdx_ >= taps) historyIdx_ = 0;

    ++partPos_;
    if (partPos_ >= PART_SIZE) {
        partPos_ = 0;
        advancePartitionBlock();
    }

    if (!std::isfinite(convL)) convL = 0.0f;
    if (!std::isfinite(convR)) convR = 0.0f;

    // Equal-power crossfading for wet/dry enable/disable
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

    outL = dryW * dryL + wetW * convL;
    outR = dryW * dryR + wetW * convR;
}

void ArbitraryResponseEq::process(float* L, float* R, int frames) {
    const float targetEnabledMix = (enabled_ && hasResponse_) ? 1.0f : 0.0f;
    if (targetEnabledMix <= 0.0f && smoothedEnabledMix_ < 1e-4f) return;
    if (!L || !R || frames <= 0) return;
    if (smoothedEnabledMix_ < 1e-4f && targetEnabledMix > 0.0f) {
        // Cold enable: clear stale convolution/phase-delay history so the first
        // processed block does not comb against the previous session.
        std::memset(historyL_, 0, sizeof(historyL_));
        std::memset(historyR_, 0, sizeof(historyR_));
        std::memset(phaseDelayL_, 0, sizeof(phaseDelayL_));
        std::memset(phaseDelayR_, 0, sizeof(phaseDelayR_));
        std::memset(surroundDelay_, 0, sizeof(surroundDelay_));
        historyIdx_ = 0;
        phaseDelayIdx_ = 0;
        surroundDelayIdx_ = 0;
        clearPartitionState();
    }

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

    // When morphing between min-phase and linear-phase, extend the crossfade beyond
    // PHASE_DELAY_TAPS so the alignment delay line fills before the blend completes.
    const double minCfSamples = (oldLinearPhase_ != linearPhase_)
        ? std::max(sampleRate_ * 0.020, static_cast<double>(PHASE_DELAY_TAPS) * 1.5)
        : (sampleRate_ * 0.020);
    const float crossfadeStep = 1.0f / static_cast<float>(minCfSamples);

    for (int i = 0; i < frames; ++i) {
        processFrame(L[i], R[i], L[i], R[i], currentEnabledMix, crossfadeStep);
        currentEnabledMix += mixStep;
    }
}

void ArbitraryResponseEq::processInterleaved(float* buffer, int frames, int channels) {
    const float targetEnabledMix = (enabled_ && hasResponse_) ? 1.0f : 0.0f;
    if (targetEnabledMix <= 0.0f && smoothedEnabledMix_ < 1e-4f) return;
    if (!buffer || frames <= 0 || channels < 1) return;
    if (smoothedEnabledMix_ < 1e-4f && targetEnabledMix > 0.0f) {
        std::memset(historyL_, 0, sizeof(historyL_));
        std::memset(historyR_, 0, sizeof(historyR_));
        std::memset(phaseDelayL_, 0, sizeof(phaseDelayL_));
        std::memset(phaseDelayR_, 0, sizeof(phaseDelayR_));
        std::memset(surroundDelay_, 0, sizeof(surroundDelay_));
        historyIdx_ = 0;
        phaseDelayIdx_ = 0;
        surroundDelayIdx_ = 0;
        clearPartitionState();
    }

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

    // When morphing between min-phase and linear-phase, extend the crossfade beyond
    // PHASE_DELAY_TAPS so the alignment delay line fills before the blend completes.
    const double minCfSamples = (oldLinearPhase_ != linearPhase_)
        ? std::max(sampleRate_ * 0.020, static_cast<double>(PHASE_DELAY_TAPS) * 1.5)
        : (sampleRate_ * 0.020);
    const float crossfadeStep = 1.0f / static_cast<float>(minCfSamples);

    if (channels == 1) {
        float dummyR = 0.0f;
        for (int i = 0; i < frames; ++i) {
            processFrame(buffer[i], buffer[i], buffer[i], dummyR,
                         currentEnabledMix, crossfadeStep);
            currentEnabledMix += mixStep;
        }
    } else {
        for (int i = 0; i < frames; ++i) {
            processFrame(buffer[i * channels], buffer[i * channels + 1],
                         buffer[i * channels], buffer[i * channels + 1],
                         currentEnabledMix, crossfadeStep);
            // Linear-phase L/R are delayed via historyL_/R_ inside processFrame;
            // dry surround channels need the same delay to stay time-aligned
            // with the stereo pair.
            if (linearPhase_ && channels > 2) {
                const int surroundChannels = std::min(channels, 8);
                for (int ch = 2; ch < surroundChannels; ++ch) {
                    const int slot = ch - 2;
                    const float delayed = surroundDelay_[slot][surroundDelayIdx_];
                    surroundDelay_[slot][surroundDelayIdx_] =
                        buffer[i * channels + ch];
                    buffer[i * channels + ch] = delayed;
                }
                surroundDelayIdx_ = (surroundDelayIdx_ + 1) % SURROUND_DRY_DELAY;
            }
            currentEnabledMix += mixStep;
        }
    }
}
