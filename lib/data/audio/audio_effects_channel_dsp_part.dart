// lib/data/audio/audio_effects_channel_dsp_part.dart
part of 'audio_effects_channel.dart';

/// Limiter, reverb, impulse response, stereo/mono, sinc resampler, saturation,
/// stereo width, loudness contour, crossover, multichannel, dynamic EQ,
/// multiband compressor, dynamic bass, DSD decode, dither, live-stream bypass,
/// and DAC voicing bridge methods mixed into [AudioEffectsChannel] so they
/// remain virtually dispatched and mockable while keeping the core file concise.
mixin _AudioEffectsChannelDspMixin {
  bool get _isAndroid;
  Future<dynamic> _invokeNativeSetter(
    String method, [
    Map<String, dynamic>? arguments,
  ]);

  // --- LOOKAHEAD BRICKWALL LIMITER ---

  Future<void> setLimiterEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setLimiterEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set limiter enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setLimiterParams(
    double lookaheadMs,
    double thresholdDb,
    double releaseMs, {
    double? ratio,
    double? attackMs,
    double? makeupGainDb,
  }) async {
    if (!_isAndroid ||
        !lookaheadMs.isFinite ||
        !thresholdDb.isFinite ||
        !releaseMs.isFinite ||
        (ratio != null && !ratio.isFinite) ||
        (attackMs != null && !attackMs.isFinite) ||
        (makeupGainDb != null && !makeupGainDb.isFinite)) {
      return;
    }
    try {
      await _invokeNativeSetter('setLimiterParams', {
        'lookaheadMs': lookaheadMs,
        'thresholdDb': thresholdDb,
        'releaseMs': releaseMs,
        // Compressor knobs (HAL DynamicsProcessing limiter). Omitted unless
        // the user owns them so the native brickwall defaults are preserved.
        if (ratio != null) 'ratio': ratio,
        if (attackMs != null) 'attackMs': attackMs,
        if (makeupGainDb != null) 'makeupGainDb': makeupGainDb,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set limiter params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- CONVOLUTION REVERB ---

  Future<void> setReverbEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setReverbEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set reverb enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setReverbPreset(int preset) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setReverbPreset', {'preset': preset})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set reverb preset ($preset)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setReverbWetDry(double wetRatio) async {
    if (!_isAndroid || !wetRatio.isFinite) return;
    try {
      await _invokeNativeSetter('setReverbWetDry', {'wetRatio': wetRatio})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set reverb wet/dry ($wetRatio)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  /// Loads a custom impulse response into the native convolution reverb.
  /// False when rejected (empty samples, no native DSP, channel error), so a
  /// caller never reports a successful custom-IR load untruthfully.
  Future<bool> loadImpulseResponse(List<double> irSamples) async {
    if (!_isAndroid) return false;
    if (irSamples.isEmpty) {
      ErrorLogger.log(
        'Cannot load an empty impulse response',
        category: 'AudioEffectsChannel',
      );
      return false;
    }
    try {
      final Float64List payload = irSamples is Float64List
          ? irSamples
          : Float64List.fromList(irSamples);
      final bool? result =
          await AudioEffectsChannel._channel.invokeMethod<bool>(
        'loadImpulseResponse',
        {
          'irSamples': payload,
          'channels': 1, // FIX C-1: ir_file_parser.dart always outputs mono
        },
      ).timeout(const Duration(seconds: 10)); // large payload
      // Older bridges return nothing on success; only an explicit false is a
      // failure signal.
      return result ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load impulse response',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  // --- STEREO BALANCE & MONO MIX ---

  Future<void> setStereoBalance(double balance) async {
    if (!_isAndroid || !balance.isFinite) return;
    try {
      await _invokeNativeSetter('setStereoBalance', {
        'balance': balance.clamp(-1.0, 1.0),
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set stereo balance ($balance)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setMonoMix(bool mono) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setMonoMix', {'mono': mono})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set mono mix ($mono)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- SINC RESAMPLER ---

  Future<void> setSincResamplerEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setSincResamplerEnabled', {
        'enabled': enabled,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set sinc resampler enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setSincResamplerRates(double inRate, double outRate) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setSincResamplerRates', {
        'inRate': inRate,
        'outRate': outRate,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set sinc resampler rates ($inRate -> $outRate)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  /// Resampler quality: 0 = Fast (linear), 1 = Standard (16-tap),
  /// 2 = High (32-tap), 3 = Ultra (64-tap). Best-effort on Android only.
  Future<void> setSincResamplerQuality(int quality) async {
    _userSincQuality = quality.clamp(0, 3);
    if (!_isAndroid) return;
    final effective = _liveStreamBypass ? 0 : _userSincQuality!;
    try {
      await _invokeNativeSetter('setSincResamplerQuality', {
        'quality': effective,
      });
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set sinc resampler quality ($quality)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  /// Probes the platform MediaCodec list for a decoder that advertises [mime].
  /// Returns false off Android and on any bridge failure: unknown support must
  /// never be reported as playable.
  Future<bool> probeAudioDecoder(String mime, {int sampleRate = 0}) async {
    // iOS AVFoundation decodes ALAC natively; the MediaCodec path is Android.
    if (!_isAndroid) return PlatformCapabilities.isIOS;
    try {
      final result = await AudioEffectsChannel._channel
          .invokeMethod<bool>('probeAudioDecoder', {
        'mime': mime,
        if (sampleRate > 0) 'sampleRate': sampleRate,
      }).timeout(const Duration(seconds: 2));
      return result ?? false;
    } catch (e, st) {
      ErrorLogger.log('probeAudioDecoder($mime) failed',
          error: e, stackTrace: st, category: 'AudioEffectsChannel');
      return false;
    }
  }

  // --- PHASE 1 DSP EXPANSION: HARMONIC SATURATION / EXCITER ---

  Future<void> setSaturationEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setSaturationEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set saturation enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setSaturationParams(
    double drive,
    double mix,
    double tilt, {
    int mode = 0,
    bool? multiband,
  }) async {
    if (!_isAndroid || !drive.isFinite || !mix.isFinite || !tilt.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setSaturationParams', {
        'drive': drive,
        'mix': mix,
        'tilt': tilt,
        'mode': mode,
        if (multiband != null) 'multiband': multiband,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set saturation params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- PHASE 1 DSP EXPANSION: STEREO WIDTH (MID/SIDE) ---

  Future<void> setStereoWidthEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setStereoWidthEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set stereo width enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setStereoWidthParams(
    double width, {
    bool multiband = false,
    double lowWidth = 1.0,
    double midWidth = 1.0,
    double highWidth = 1.0,
    double lowCrossoverHz = 160.0,
    double highCrossoverHz = 2500.0,
  }) async {
    if (!_isAndroid ||
        !width.isFinite ||
        !lowWidth.isFinite ||
        !midWidth.isFinite ||
        !highWidth.isFinite ||
        !lowCrossoverHz.isFinite ||
        !highCrossoverHz.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setStereoWidthParams', {
        'width': width,
        'multiband': multiband,
        'lowWidth': lowWidth,
        'midWidth': midWidth,
        'highWidth': highWidth,
        'lowCrossoverHz': lowCrossoverHz,
        'highCrossoverHz': highCrossoverHz,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set stereo width ($width)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- PHASE 1 DSP EXPANSION: LOUDNESS CONTOUR (FLETCHER-MUNSON) ---

  /// Reads the Android STREAM_MUSIC volume as a 0..1 ratio. Returns 1.0
  /// off-Android or when unavailable, so the loudness contour defaults to
  /// "full volume = no lift" rather than engaging spuriously. Live changes
  /// arrive over [onSystemVolumeChanged]; this is the one-shot query.
  Future<double> getSystemMusicVolume() async {
    if (!_isAndroid) return 1.0;
    try {
      final dynamic ratio = await AudioEffectsChannel._channel
          .invokeMethod<dynamic>('getSystemMusicVolume')
          .timeout(const Duration(seconds: 2));
      if (ratio is num && ratio.isFinite) {
        return ratio.toDouble().clamp(0.0, 1.0);
      }
      return 1.0;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to get system music volume',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return 1.0;
    }
  }

  /// Route-tagged STREAM_MUSIC level. `ratio < 0` means the platform could not
  /// read it; callers must keep their existing level instead of treating that
  /// as silence or as full scale.
  Future<SystemMusicVolumeReading> getSystemMusicVolumeDetailed() async {
    if (!_isAndroid) {
      return const SystemMusicVolumeReading(ratio: 1.0, routeKnown: true);
    }
    try {
      final dynamic raw = await AudioEffectsChannel._channel
          .invokeMethod<dynamic>('getSystemMusicVolumeDetailed')
          .timeout(const Duration(seconds: 2));
      return SystemMusicVolumeReading.fromNative(raw);
    } on MissingPluginException {
      // Older native builds only expose the scalar. It carries no route tag,
      // so the caller must treat it as unverified but still usable.
      try {
        final dynamic ratio = await AudioEffectsChannel._channel
            .invokeMethod<dynamic>('getSystemMusicVolume')
            .timeout(const Duration(seconds: 2));
        return SystemMusicVolumeReading.fromNative(ratio);
      } catch (_) {
        return const SystemMusicVolumeReading(ratio: -1.0);
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to read route-aware system music volume',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return const SystemMusicVolumeReading(ratio: -1.0);
    }
  }

  Future<void> setLoudnessContourEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setLoudnessContourEnabled', {
        'enabled': enabled,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set loudness contour enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setLoudnessContourParams(
    double intensity,
    double volumeLinear,
  ) async {
    if (!_isAndroid || !intensity.isFinite || !volumeLinear.isFinite) return;
    try {
      await _invokeNativeSetter('setLoudnessContourParams', {
        'intensity': intensity,
        'volumeLinear': volumeLinear,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set loudness contour params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- PHASE 1 DSP EXPANSION: SUBWOOFER / LFE CROSSOVER ---

  Future<void> setSubCrossoverEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setSubCrossoverEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set sub crossover enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setSubCrossoverParams(
    double cornerHz,
    double slopeDbPerOct,
    double subGain, {
    bool bassMono = false,
    bool antiPop = true,
  }) async {
    if (!_isAndroid ||
        !cornerHz.isFinite ||
        !slopeDbPerOct.isFinite ||
        !subGain.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setSubCrossoverParams', {
        'cornerHz': cornerHz,
        'slopeDbPerOct': slopeDbPerOct,
        'subGain': subGain,
        'bassMono': bassMono,
        'antiPop': antiPop,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set sub crossover params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- MULTICHANNEL CHANNEL MANAGER & LFE CROSSOVER ---

  Future<void> setChannelManagerEnabled(bool enabled,
      {int channelCount = 2}) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setChannelManagerEnabled', {
        'enabled': enabled,
        'channelCount': channelCount,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set channel manager enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setChannelManagerChannel(
    int channel, {
    double trimDb = 0.0,
    double delayMs = 0.0,
  }) async {
    if (!_isAndroid || !trimDb.isFinite || !delayMs.isFinite) return;
    try {
      await _invokeNativeSetter('setChannelManagerChannel', {
        'channel': channel,
        'trimDb': trimDb,
        'delayMs': delayMs,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set channel manager channel ($channel)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getChannelManagerState() async {
    if (!_isAndroid) return null;
    try {
      final res = await AudioEffectsChannel._channel
          .invokeMapMethod<String, dynamic>('getChannelManagerState')
          .timeout(const Duration(seconds: 3));
      return res;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to get channel manager state',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return null;
    }
  }

  Future<void> setLfeCrossoverEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setLfeCrossoverEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set LFE crossover enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setLfeCrossoverParams({
    double crossoverHz = 80.0,
    double lfeLowPassHz = 120.0,
    double slopeDbPerOct = 24.0,
    double lfeGainDb = 0.0,
    int lfeChannelIndex = 3,
    bool redirectBass = true,
  }) async {
    if (!_isAndroid ||
        !crossoverHz.isFinite ||
        !lfeLowPassHz.isFinite ||
        !slopeDbPerOct.isFinite ||
        !lfeGainDb.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setLfeCrossoverParams', {
        'crossoverHz': crossoverHz,
        'lfeLowPassHz': lfeLowPassHz,
        'slopeDbPerOct': slopeDbPerOct,
        'lfeGainDb': lfeGainDb,
        'lfeChannelIndex': lfeChannelIndex,
        'redirectBass': redirectBass,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set LFE crossover params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getLfeCrossoverState() async {
    if (!_isAndroid) return null;
    try {
      final res = await AudioEffectsChannel._channel
          .invokeMapMethod<String, dynamic>('getLfeCrossoverState')
          .timeout(const Duration(seconds: 3));
      return res;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to get LFE crossover state',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return null;
    }
  }

  // --- PHASE 1 DSP EXPANSION: DYNAMIC EQ ---

  Future<void> setDynamicEqEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setDynamicEqEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dynamic EQ enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setDynamicEqBandCount(int count) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setDynamicEqBandCount', {'count': count})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dynamic EQ band count ($count)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setDynamicEqBand(
    int index, {
    required double frequency,
    required double q,
    required double thresholdDb,
    required double ratio,
    required double attackMs,
    required double releaseMs,
    required double maxCutDb,
    double maxBoostDb = 12.0,
    int mode = 0,
    int filterType = 0,
    bool enabled = true,
  }) async {
    if (!_isAndroid ||
        !frequency.isFinite ||
        !q.isFinite ||
        !thresholdDb.isFinite ||
        !ratio.isFinite ||
        !attackMs.isFinite ||
        !releaseMs.isFinite ||
        !maxCutDb.isFinite ||
        !maxBoostDb.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setDynamicEqBand', {
        'index': index,
        'frequency': frequency,
        'q': q,
        'thresholdDb': thresholdDb,
        'ratio': ratio,
        'attackMs': attackMs,
        'releaseMs': releaseMs,
        'maxCutDb': maxCutDb,
        'maxBoostDb': maxBoostDb,
        'mode': mode,
        'filterType': filterType,
        'enabled': enabled,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dynamic EQ band $index',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- NATIVE C++ 4-BAND MULTIBAND COMPRESSOR ---

  Future<void> setMultibandCompressorEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter(
              'setMultibandCompressorEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set multiband compressor enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setMultibandCompressorBand(
    int bandIndex, {
    required double thresholdDb,
    required double ratio,
    required double attackMs,
    required double releaseMs,
    required double kneeDb,
    required double makeupGainDb,
    bool enabled = true,
  }) async {
    if (!_isAndroid ||
        !thresholdDb.isFinite ||
        !ratio.isFinite ||
        !attackMs.isFinite ||
        !releaseMs.isFinite ||
        !kneeDb.isFinite ||
        !makeupGainDb.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setMultibandCompressorBand', {
        'bandIndex': bandIndex,
        'thresholdDb': thresholdDb,
        'ratio': ratio,
        'attackMs': attackMs,
        'releaseMs': releaseMs,
        'kneeDb': kneeDb,
        'makeupGainDb': makeupGainDb,
        'enabled': enabled,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set multiband compressor band $bandIndex',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setMultibandCompressorCrossovers({
    required double f0,
    required double f1,
    required double f2,
  }) async {
    if (!_isAndroid || !f0.isFinite || !f1.isFinite || !f2.isFinite) return;
    try {
      await _invokeNativeSetter('setMultibandCompressorCrossovers', {
        'f0': f0,
        'f1': f1,
        'f2': f2,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set multiband compressor crossovers',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setDynamicBassParams({
    required bool enabled,
    required double strength,
    required int xLow,
    required int xHigh,
    required int yLow,
    required int yHigh,
    required double sideGainLow,
    required double sideGainHigh,
    required int devicePreset,
  }) async {
    if (!_isAndroid ||
        !strength.isFinite ||
        !sideGainLow.isFinite ||
        !sideGainHigh.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setDynamicBassParams', {
        'enabled': enabled,
        'strength': strength,
        'xLow': xLow,
        'xHigh': xHigh,
        'yLow': yLow,
        'yHigh': yHigh,
        'sideGainLow': sideGainLow,
        'sideGainHigh': sideGainHigh,
        'devicePreset': devicePreset,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dynamic bass params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- DSD DECODING ---

  Future<List<double>?> decodeDsd(
    Uint8List dsdL,
    Uint8List dsdR, {
    int dsdRate = 64,
    int targetSampleRate = 176400,
    // 0 = LSB first (DSF), 1 = MSB first (DFF) - must match eq_jni_bridge.cpp
    // (the native decodeDsd contract maps 0 -> LSB_FIRST). DSF, the common
    // format, is LSB-first, so the default 0 is correct.
    int bitOrder = 0,
    int? streamId,
    bool resetState = false,
  }) async {
    if (!_isAndroid) return null;
    try {
      final int totalBytes = dsdL.length;
      if (totalBytes != dsdR.length) return null;
      if (totalBytes == 0) return <double>[];
      final int effectiveStreamId =
          streamId ?? (AudioEffectsChannel._nextDsdStreamId++);

      const int maxChunkBytes =
          64 * 1024; // 64 KB chunking prevents UI thread stalls
      if (totalBytes <= maxChunkBytes) {
        final dynamic res = await AudioEffectsChannel._channel
            .invokeMethod<dynamic>('decodeDsd', {
          'dsdL': dsdL,
          'dsdR': dsdR,
          'byteCount': totalBytes,
          'dsdRate': dsdRate,
          'targetSampleRate': targetSampleRate,
          'bitOrder': bitOrder,
          'streamId': effectiveStreamId,
          'resetState': streamId == null || resetState,
        }).timeout(const Duration(seconds: 10));
        if (res is Float32List) return res;
        if (res is List) {
          return res.map((e) => (e as num).toDouble()).toList();
        }
        return null;
      }

      // Chunked decoding — accumulate typed Float32List slices directly when
      // native returns them, falling back to boxed doubles only for legacy
      // mock handlers that return List<dynamic>.
      final List<Float32List> typedChunks = <Float32List>[];
      int totalTypedSamples = 0;
      List<double>? legacyPcm;
      int offset = 0;
      while (offset < totalBytes) {
        final int chunkSize = (totalBytes - offset).clamp(0, maxChunkBytes);
        final Uint8List chunkL =
            Uint8List.sublistView(dsdL, offset, offset + chunkSize);
        final Uint8List chunkR =
            Uint8List.sublistView(dsdR, offset, offset + chunkSize);

        final dynamic res = await AudioEffectsChannel._channel
            .invokeMethod<dynamic>('decodeDsd', {
          'dsdL': chunkL,
          'dsdR': chunkR,
          'byteCount': chunkSize,
          'dsdRate': dsdRate,
          'targetSampleRate': targetSampleRate,
          'bitOrder': bitOrder,
          'streamId': effectiveStreamId,
          'resetState': offset == 0 ? (streamId == null || resetState) : false,
        }).timeout(const Duration(seconds: 10));

        if (res is Float32List) {
          if (legacyPcm != null) {
            legacyPcm.addAll(res);
          } else {
            typedChunks.add(res);
            totalTypedSamples += res.length;
          }
        } else if (res is List) {
          if (legacyPcm == null) {
            legacyPcm = <double>[];
            for (final Float32List chunk in typedChunks) {
              legacyPcm.addAll(chunk);
            }
            typedChunks.clear();
          }
          for (final dynamic sample in res) {
            legacyPcm.add((sample as num).toDouble());
          }
        } else {
          return null;
        }
        offset += chunkSize;
      }
      if (legacyPcm != null) return legacyPcm;
      final Float32List merged = Float32List(totalTypedSamples);
      int writeOffset = 0;
      for (final Float32List chunk in typedChunks) {
        merged.setRange(writeOffset, writeOffset + chunk.length, chunk);
        writeOffset += chunk.length;
      }
      return merged;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to decode DSD stream',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
    return null;
  }

  Future<int> getPipelineLatencyFrames() async {
    if (!_isAndroid) return 0;
    try {
      final dynamic latency = await AudioEffectsChannel._channel
          .invokeMethod<dynamic>('getPipelineLatencyFrames')
          .timeout(const Duration(seconds: 2));
      if (latency is num) return latency.toInt();
      return 0;
    } catch (_) {
      return 0;
    }
  }

  Future<double> getAppliedSampleRate() async {
    if (!_isAndroid) return 48000.0;
    try {
      final dynamic rate = await AudioEffectsChannel._channel
          .invokeMethod<dynamic>('getAppliedSampleRate')
          .timeout(const Duration(seconds: 2));
      if (rate is num && rate > 0) return rate.toDouble();
      return 48000.0;
    } catch (_) {
      return 48000.0;
    }
  }

  Future<void> setBandSolo(int index, bool solo) async {
    if (!_isAndroid) return;
    try {
      await AudioEffectsChannel._channel.invokeMethod('setBandSolo',
          {'index': index, 'solo': solo}).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'setBandSolo failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  Future<void> setBandMute(int index, bool mute) async {
    if (!_isAndroid) return;
    try {
      await AudioEffectsChannel._channel.invokeMethod('setBandMute',
          {'index': index, 'mute': mute}).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'setBandMute failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  Future<void> setReverbCrossChannel(double crossChannel) async {
    if (!_isAndroid || !crossChannel.isFinite) return;
    try {
      await _invokeNativeSetter(
              'setReverbCrossChannel', {'crossChannel': crossChannel})
          .timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'setReverbCrossChannel failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  /// Pushes reverb predelay, damping and cross-channel blend in one native
  /// call (Kotlin `setReverbParams` -> nativeSetReverbPredelay/Damping/
  /// CrossChannel). The native side dedups on the (predelay, damping,
  /// crossChannel) triple, so re-sending unchanged values is cheap.
  Future<void> setReverbParams({
    required double predelayMs,
    required double damping,
    required double crossChannel,
  }) async {
    if (!_isAndroid ||
        !predelayMs.isFinite ||
        !damping.isFinite ||
        !crossChannel.isFinite) {
      return;
    }
    try {
      await _invokeNativeSetter('setReverbParams', {
        'predelayMs': predelayMs,
        'damping': damping,
        'crossChannel': crossChannel,
      }).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'setReverbParams failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setDspPreference(String preference) async {
    if (!_isAndroid) return;
    // Called during settings load, which can run before the native effects
    // plugin has attached to the engine. Retry once after a short delay instead
    // of surfacing a startup TimeoutException crash report.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await AudioEffectsChannel._channel.invokeMethod('setDspPreference', {
          'preference': preference
        }).timeout(Duration(seconds: attempt == 0 ? 2 : 4));
        return;
      } catch (e, st) {
        if (attempt == 1) {
          ErrorLogger.log(
            'setDspPreference failed',
            error: e,
            stackTrace: st,
            category: 'AudioEffectsChannel',
          );
        } else {
          await Future.delayed(const Duration(milliseconds: 800));
        }
      }
    }
  }

  Future<String> getDspPreference() async {
    if (!_isAndroid) return 'default';
    try {
      final res = await AudioEffectsChannel._channel
          .invokeMethod<String>('getDspPreference')
          .timeout(const Duration(seconds: 3));
      return res ?? 'default';
    } catch (e, st) {
      ErrorLogger.log(
        'getDspPreference failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return 'default';
    }
  }

  // --- DITHER (TPDF) + BIT-PERFECT SNAPSHOT ---

  /// True when the native dither stage accepted the params. Dither is skipped
  /// on BT routes unless [allowBluetoothDither] (the Hi-Res opt-in) is true,
  /// and is always false off Android. This is the single reachable entry point:
  /// enable flag, target depth and route travel together.
  Future<bool> setDitherParams({
    required bool enabled,
    required int targetBitDepth,
    required bool isBluetooth,
    bool allowBluetoothDither = false,
  }) async {
    _lastDitherArgs = (
      enabled: enabled,
      targetBitDepth: targetBitDepth,
      isBluetooth: isBluetooth,
      allowBluetoothDither: allowBluetoothDither,
    );
    if (!_isAndroid) return false;
    try {
      final bool? applied = await AudioEffectsChannel._channel
          .invokeMethod<bool>('setDitherParams', {
        // Live radio streams bypass TPDF dither: it adds audible noise there.
        'enabled': enabled && !_liveStreamBypass,
        'targetBitDepth': targetBitDepth,
        'isBluetooth': isBluetooth,
        'allowBluetoothDither': allowBluetoothDither,
      }).timeout(const Duration(seconds: 5));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dither params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  // --- LIVE STREAM (RADIO) BYPASS ---

  bool _liveStreamBypass = false;
  ({
    bool enabled,
    int targetBitDepth,
    bool isBluetooth,
    bool allowBluetoothDither
  })? _lastDitherArgs;
  int? _userSincQuality;

  /// Whether TPDF dither and resampler quality are currently
  /// forced off because a live radio stream is playing.
  bool get liveStreamBypass => _liveStreamBypass;

  /// Forces TPDF dither and resampler quality to neutral while a live radio
  /// stream plays (they introduce audible noise on radio), and restores the
  /// user's saved values when a non-radio track plays again. Idempotent; the
  /// user's stored settings are never modified.
  Future<void> setLiveStreamBypass(bool bypass) async {
    if (_liveStreamBypass == bypass) return;
    _liveStreamBypass = bypass;
    if (!_isAndroid) return;
    final dither = _lastDitherArgs;
    if (dither != null) {
      await setDitherParams(
        enabled: dither.enabled,
        targetBitDepth: dither.targetBitDepth,
        isBluetooth: dither.isBluetooth,
        allowBluetoothDither: dither.allowBluetoothDither,
      );
    }
    final sinc = _userSincQuality;
    if (bypass) {
      try {
        await _invokeNativeSetter('setSincResamplerQuality', {'quality': 0});
      } catch (e, st) {
        ErrorLogger.logSwallowed(
            'AudioEffectsChannel.setLiveStreamBypass.zeroSinc', e, st);
      }
    } else if (sinc != null) {
      try {
        await setSincResamplerQuality(sinc);
      } catch (e, st) {
        ErrorLogger.logSwallowed(
            'AudioEffectsChannel.setLiveStreamBypass.restoreSinc', e, st);
      }
    }
  }

  // --- DAC VOICING (opt-in reconstruction character + even-harmonic warmth) ---

  /// Turns the native DAC voicing stage on or off. The stage is bit-exact
  /// passthrough when off and settled, so this never changes the audio when the
  /// user leaves it off. Returns false off Android.
  Future<bool> setDacVoicingEnabled(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final applied = await AudioEffectsChannel._channel.invokeMethod<bool>(
          'setDacVoicingEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 5));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set DAC voicing enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Selects the reconstruction [character] (0 = Sharp/linear-phase,
  /// 1 = Slow/NOS-like, 2 = MinimumPhase — same magnitude as Sharp, no
  /// pre-ringing) and how much even-order [voicingAmount] (0..1) to add.
  /// [voicingAmount] 0 changes only the filter character.
  Future<bool> setDacVoicingParams({
    required int character,
    required double voicingAmount,
  }) async {
    if (!_isAndroid || !voicingAmount.isFinite) return false;
    try {
      final applied = await AudioEffectsChannel._channel
          .invokeMethod<bool>('setDacVoicingParams', {
        'character': character.clamp(0, 2),
        'voicingAmount': voicingAmount.clamp(0.0, 1.0),
      }).timeout(const Duration(seconds: 5));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set DAC voicing params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Mirrors bypass into the native snapshot (plus optional DoP flag).
  Future<void> setBitPerfectParams({
    required bool enabled,
    required bool isDop,
  }) async {
    if (!_isAndroid) return;
    try {
      await AudioEffectsChannel._channel.invokeMethod('setBitPerfectParams', {
        'enabled': enabled,
        'isDop': isDop,
      }).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set bit-perfect params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }
}
