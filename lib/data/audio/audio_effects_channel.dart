// lib/data/audio/audio_effects_channel.dart
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:flutter/services.dart';
import '../../core/constants/channels.dart';
import '../../core/utils/error_logger.dart';
import '../../core/utils/platform_capabilities.dart';
import '../../domain/models/audio_effects_config.dart';
import '../../domain/models/dsp_battery_estimate.dart';
import '../../domain/models/dsp_debug_report.dart';
import '../../domain/models/dsp_telemetry.dart';
import '../../core/telemetry/dsp_reliability_tracker.dart';
import 'platform_audio_capabilities.dart';

export 'platform_audio_capabilities.dart';

part 'audio_effects_channel_telemetry.dart';
part 'audio_effects_channel_dsp_part.dart';

/// One STREAM_MUSIC level together with the route it belongs to.
///
/// `getStreamVolume()` has no device argument: it reports whichever route
/// AudioFlinger currently uses. During a sink rebuild or a Direct USB attach
/// that can briefly be the speaker while the app already streams to the DAC,
/// so a bare ratio is not safe to seed output gain from.
class SystemMusicVolumeReading {
  final double ratio;
  final bool routeKnown;
  final bool isUsb;
  final int deviceId;

  const SystemMusicVolumeReading({
    required this.ratio,
    this.routeKnown = false,
    this.isUsb = false,
    this.deviceId = 0,
  });

  bool get isKnown => ratio.isFinite && ratio >= 0.0;

  factory SystemMusicVolumeReading.fromNative(dynamic raw) {
    if (raw is num) {
      return SystemMusicVolumeReading(
        ratio: raw.isFinite ? raw.toDouble().clamp(0.0, 1.0) : -1.0,
      );
    }
    if (raw is Map) {
      final dynamic r = raw['ratio'];
      return SystemMusicVolumeReading(
        ratio: r is num && r.isFinite ? r.toDouble().clamp(0.0, 1.0) : -1.0,
        routeKnown: raw['routeKnown'] == true,
        isUsb: raw['isUsb'] == true,
        deviceId: (raw['deviceId'] as num?)?.toInt() ?? 0,
      );
    }
    return const SystemMusicVolumeReading(ratio: -1.0);
  }
}

class AudioEffectsChannel
    with _AudioEffectsChannelTelemetryMixin, _AudioEffectsChannelDspMixin {
  Future<bool> awaitControlUpdates() async {
    if (!PlatformCapabilities.isAndroid) return false;
    // Documented as a bool result: a timeout or platform error must report
    // `false` rather than throw a raw TimeoutException/PlatformException at
    // callers that only check the return value.
    try {
      return await _channel
              .invokeMethod<bool>('awaitDspControlUpdates')
              .timeout(const Duration(seconds: 5)) ??
          false;
    } catch (e, st) {
      ErrorLogger.log(
        'awaitDspControlUpdates failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Test-only observation of the last value pushed to the native
  /// bit-perfect DSP-bypass switch (null = nothing pushed yet).
  @visibleForTesting
  static bool? lastPushedBypassDspForBitPerfect;

  static const MethodChannel _channel = MethodChannel(
    PulsrChannels.audioEffects,
  );

  static AudioEffectsChannel? _instance;
  factory AudioEffectsChannel() =>
      _instance ??= AudioEffectsChannel._internal();
  AudioEffectsChannel._internal() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  final StreamController<void> _routeChangedController =
      StreamController<void>.broadcast();

  /// Stream emitting whenever the native audio route changes (earpods/headphones connected/disconnected).
  Stream<void> get onRouteChanged => _routeChangedController.stream;

  final StreamController<SystemMusicVolumeReading> _systemVolumeController =
      StreamController<SystemMusicVolumeReading>.broadcast();

  /// Stream emitting the Android STREAM_MUSIC volume as a 0..1 ratio whenever
  /// the user changes the hardware media volume. Used to drive the loudness
  /// contour from the system volume instead of the in-app software slider.
  /// Off-Android this never emits (the native observer only exists there).
  Stream<SystemMusicVolumeReading> get onSystemVolumeChanged =>
      _systemVolumeController.stream;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onRouteChanged') {
      if (!_routeChangedController.isClosed) {
        _routeChangedController.add(null);
      }
      return;
    }
    if (call.method == 'onSystemVolumeChanged') {
      final reading = SystemMusicVolumeReading.fromNative(call.arguments);
      if (reading.isKnown && !_systemVolumeController.isClosed) {
        _systemVolumeController.add(reading);
      }
      return;
    }
  }

  /// Whether the platform can apply native audio effects at all. Every
  /// bool-returning setter must report `false` here instead of pretending the
  /// effect was applied, so callers can gate the UI truthfully.
  @override
  bool get _isAndroid => PlatformCapabilities.isAndroid;

  @override
  Future<dynamic> _invokeNativeSetter(String method,
      [Map<String, dynamic>? arguments]) async {
    // Built-in ceiling so a caller that forgets its own .timeout() can never
    // hang forever (setSincResamplerQuality did, and the audio handler awaits
    // it during cold-start init). Callers may still apply a tighter timeout.
    try {
      final result = await _channel
          .invokeMethod<dynamic>(method, arguments)
          .timeout(const Duration(seconds: 5));
      if (result == false) {
        throw PlatformException(
          code: 'DSP_NOT_APPLIED',
          message: '$method was rejected by the native audio engine',
        );
      }
      return result;
    } on PlatformException catch (e) {
      if (e.code == 'DSP_NOT_APPLIED') {
        DspReliabilityTracker.instance
            .recordNativeSetterRejection(method, e.message);
      } else {
        DspReliabilityTracker.instance
            .recordBridgeTimeoutFailure(method, e.message);
      }
      rethrow;
    } on TimeoutException catch (e) {
      DspReliabilityTracker.instance
          .recordBridgeTimeoutFailure(method, 'Timeout: $e');
      rethrow;
    } catch (e) {
      DspReliabilityTracker.instance.recordBridgeTimeoutFailure(method, e);
      rethrow;
    }
  }

  /// Drops the singleton and closes its streams (BUG-25). Production keeps one
  /// long-lived instance; tests call it so a recreated instance starts clean.
  void dispose() {
    if (!_routeChangedController.isClosed) {
      _routeChangedController.close();
    }
    if (!_systemVolumeController.isClosed) {
      _systemVolumeController.close();
    }
    if (!_autoDegradeStreamController.isClosed) {
      _autoDegradeStreamController.close();
    }
    // Unbind the static channel's method-call handler so a recreated instance
    // (tests) does not leave the previous handler dangling.
    _channel.setMethodCallHandler(null);
    _isVirtualizerSupported = false;
    _isDynamicsSupported = false;
    _isSpatializerSupported = false;
    _isHeadTrackerAvailable = false;
    _isVolumeBoostSupported = false;
    _isBassBoostSupported = false;
    _isFloatOutputSupported = true;
    _isHardwareOffloadSupported = true;
    _isPcmDspAttached = false;
    _hasPcmDspPath = false;
    _hasOemAudio = false;
    _detectedOemEngines = [];
    _lastKnownDegradedStages = 0;
    if (identical(_instance, this)) {
      _instance = null;
    }
  }

  bool _isVirtualizerSupported = false;
  bool _isDynamicsSupported = false;
  bool _isSpatializerSupported = false;
  bool _isHeadTrackerAvailable = false;
  bool _isVolumeBoostSupported = false;
  bool _isBassBoostSupported = false;
  bool _isFloatOutputSupported = true;
  bool _isHardwareOffloadSupported = true;
  // Health of the session-bound AudioEffect (HAL) chain: EQ, dynamics,
  // virtualizer, bass boost, loudness enhancer.
  bool _isPcmDspAttached = false;

  /// Whether the native C++ chain is in the audible path. The vendored
  /// just_audio fork splices NativeDspAudioProcessor into ExoPlayer's audio
  /// sink, so this is true whenever libpulsr_dsp loaded.
  bool _hasPcmDspPath = false;
  bool _hasOemAudio = false;
  List<String> _detectedOemEngines = [];

  bool get isVirtualizerSupported => _isVirtualizerSupported;
  bool get isDynamicsSupported => _isDynamicsSupported;
  bool get isSpatializerSupported => _isSpatializerSupported;
  bool get isHeadTrackerAvailable => _isHeadTrackerAvailable;
  bool get isVolumeBoostSupported => _isVolumeBoostSupported;
  bool get isBassBoostSupported => _isBassBoostSupported;
  bool get isFloatOutputSupported => _isFloatOutputSupported;
  bool get isHardwareOffloadSupported => _isHardwareOffloadSupported;
  bool get isPcmDspAttached => _isPcmDspAttached;

  /// Explicit tri-state capability matrix (`supported`, `unsupported`,
  /// `requiresPermission`) for the active host platform.
  PlatformAudioCapabilities get platformCapabilities =>
      PlatformAudioCapabilities.detect(
        isAndroid: _isAndroid,
        floatOutputSupported: _isFloatOutputSupported,
        hardwareOffloadSupported: _isHardwareOffloadSupported,
      );

  Future<bool> isVolumeBoostSupportedLive() async {
    if (!_isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('isVolumeBoostSupported')
              .timeout(const Duration(seconds: 3)) ??
          false;
    } catch (e, st) {
      ErrorLogger.log('isVolumeBoostSupported failed',
          error: e, stackTrace: st, category: 'AudioEffectsChannel');
      return false;
    }
  }

  Future<bool> isBassBoostSupportedLive() async {
    if (!_isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('isBassBoostSupported')
              .timeout(const Duration(seconds: 3)) ??
          false;
    } catch (e, st) {
      ErrorLogger.log('isBassBoostSupported failed',
          error: e, stackTrace: st, category: 'AudioEffectsChannel');
      return false;
    }
  }

  Future<bool> isVirtualizerSupportedLive() async {
    if (!_isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('isVirtualizerSupported')
              .timeout(const Duration(seconds: 3)) ??
          false;
    } catch (e, st) {
      ErrorLogger.log('isVirtualizerSupported failed',
          error: e, stackTrace: st, category: 'AudioEffectsChannel');
      return false;
    }
  }

  Future<bool> isDynamicsSupportedLive() async {
    if (!_isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('isDynamicsSupported')
              .timeout(const Duration(seconds: 3)) ??
          false;
    } catch (e, st) {
      ErrorLogger.log('isDynamicsSupported failed',
          error: e, stackTrace: st, category: 'AudioEffectsChannel');
      return false;
    }
  }

  /// Notifier mirroring [hasPcmDspPath] so UI sheets opened before cold-start
  /// `init()` completes (or after a transient probe timeout) rebuild as soon as
  /// the native C++ DSP path is confirmed.
  final ValueNotifier<bool> hasPcmDspPathNotifier = ValueNotifier<bool>(false);

  void _setHasPcmDspPath(bool value) {
    _hasPcmDspPath = value;
    if (hasPcmDspPathNotifier.value != value) {
      hasPcmDspPathNotifier.value = value;
    }
  }

  /// Whether the native C++ DSP chain is in ExoPlayer's audible path.
  bool get hasPcmDspPath => _hasPcmDspPath;

  /// Re-probes `getProcessingCapabilities` (and falls back to `getCapabilities`
  /// `hasNativeDsp`) when the native DSP path has not yet been confirmed.
  Future<bool> refreshProcessingCapabilities({bool force = false}) async {
    if (!_isAndroid) return _hasPcmDspPath;
    if (_hasPcmDspPath && !force) return true;
    try {
      final pipeline = await _channel
          .invokeMapMethod<String, dynamic>('getProcessingCapabilities');
      if (pipeline != null) {
        _isPcmDspAttached = pipeline['isPcmDspAttached'] == true;
        final hasPath = pipeline['hasPcmDspPath'] == true;
        _setHasPcmDspPath(hasPath);
        if (hasPath) return true;
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to refresh DSP processing capabilities',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
    return _hasPcmDspPath;
  }

  // The playback processor cannot emit a variable number of output frames;
  // planar sinc conversion stays internal to the reverb.
  bool get isPlaybackSincResamplerSupported => false;
  bool get hasOemAudio => _hasOemAudio;
  List<String> get detectedOemEngines => List.unmodifiable(_detectedOemEngines);

  Future<void> init() async {
    if (!_isAndroid) return;
    // Probe in parallel so timeouts do not stack (32s worst case -> 8s).
    await Future.wait([
      () async {
        try {
          final caps = await _channel
              .invokeMapMethod<String, dynamic>('getCapabilities')
              .timeout(const Duration(seconds: 8));
          if (caps != null) {
            _isVirtualizerSupported = (caps['isVirtualizerSupported'] == true ||
                caps['isVirtualizerSupported'] == 1);
            _isDynamicsSupported = (caps['isDynamicsSupported'] == true ||
                caps['isDynamicsSupported'] == 1);
            _isVolumeBoostSupported = (caps['isVolumeBoostSupported'] == true ||
                caps['isVolumeBoostSupported'] == 1);
            _isBassBoostSupported = (caps['isBassBoostSupported'] == true ||
                caps['isBassBoostSupported'] == 1);
            _isFloatOutputSupported = (caps['isFloatOutputSupported'] == true ||
                caps['isFloatOutputSupported'] == 1);
            _isHardwareOffloadSupported =
                (caps['isHardwareOffloadSupported'] == true ||
                    caps['isHardwareOffloadSupported'] == 1);
            if (caps['hasNativeDsp'] == true || caps['hasNativeDsp'] == 1) {
              _setHasPcmDspPath(true);
            }
          }
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to getCapabilities',
            error: e,
            stackTrace: st,
            category: 'AudioEffectsChannel',
          );
        }
      }(),
      () async {
        try {
          final pipeline = await _channel
              .invokeMapMethod<String, dynamic>('getProcessingCapabilities')
              .timeout(const Duration(seconds: 8));
          _isPcmDspAttached = pipeline?['isPcmDspAttached'] == true;
          if (pipeline != null) {
            _setHasPcmDspPath(
                pipeline['hasPcmDspPath'] == true || _hasPcmDspPath);
          }
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to get DSP processing capabilities',
            error: e,
            stackTrace: st,
            category: 'AudioEffectsChannel',
          );
        }
      }(),
      () async {
        try {
          final spatialMap = await _channel
              .invokeMapMethod<String, dynamic>('getSpatializerState')
              .timeout(const Duration(seconds: 8));
          if (spatialMap != null) {
            _isSpatializerSupported = (spatialMap['isSupported'] == true);
            _isHeadTrackerAvailable =
                (spatialMap['isHeadTrackerAvailable'] == true);
          }
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to getSpatializerState',
            error: e,
            stackTrace: st,
            category: 'AudioEffectsChannel',
          );
        }
      }(),
      () async {
        try {
          final oemMap = await detectOemAudio();
          _hasOemAudio = (oemMap['hasOemAudio'] == true);
          // Eager copy: .cast<String>() is a lazy view that throws later, at
          // read time, if the native list contains a non-String.
          _detectedOemEngines = (oemMap['detectedEngines'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              <String>[];
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to detectOemAudio',
            error: e,
            stackTrace: st,
            category: 'AudioEffectsChannel',
          );
        }
      }(),
    ]);
  }

  Future<Map<String, dynamic>> detectOemAudio() async {
    if (!_isAndroid) {
      return {'hasOemAudio': false, 'detectedEngines': <String>[]};
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('detectOemAudio')
          .timeout(const Duration(seconds: 8));
      return result ?? {'hasOemAudio': false, 'detectedEngines': <String>[]};
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to detect OEM audio engines',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return {'hasOemAudio': false, 'detectedEngines': <String>[]};
    }
  }

  /// Query installed vendor / Dolby Atmos effects.
  Future<Map<String, dynamic>> detectSystemEffects() async {
    if (!_isAndroid) {
      return {
        'status': 'unsupportedDevice',
        'detectedBundles': <String>[],
        'hasDolbyOrVendor': false,
      };
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('detectSystemEffects')
          .timeout(const Duration(seconds: 5));
      return result ??
          {
            'status': 'unsupportedDevice',
            'detectedBundles': <String>[],
            'hasDolbyOrVendor': false,
          };
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to detect system audio effects',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return {
        'status': 'unknown',
        'detectedBundles': <String>[],
        'hasDolbyOrVendor': false,
      };
    }
  }

  /// Configure policy for vendor Dolby/system effects ('auto', 'tryDisable', 'leaveOn').
  Future<String> setSystemEffectsPolicy(String policy,
      {bool isHiResOrBitPerfect = false}) async {
    if (!_isAndroid) return 'unsupportedDevice';
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'setSystemEffectsPolicy',
        {
          'policy': policy,
          'isHiResOrBitPerfect': isHiResOrBitPerfect,
        },
      ).timeout(const Duration(seconds: 5));
      return result?['status'] as String? ?? 'unknown';
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set system effects policy',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return 'unknown';
    }
  }

  /// Get current live status of system effects ('bypassed', 'active', 'unknown', 'unsupportedDevice').
  Future<Map<String, dynamic>> getSystemEffectsStatus() async {
    if (!_isAndroid) {
      return {'status': 'unsupportedDevice', 'detectedBundles': <String>[]};
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('getSystemEffectsStatus')
          .timeout(const Duration(seconds: 5));
      return result ?? {'status': 'unknown', 'detectedBundles': <String>[]};
    } catch (_) {
      return {'status': 'unknown', 'detectedBundles': <String>[]};
    }
  }

  Future<bool> hasActiveEffects() async {
    if (!_isAndroid) return false;
    try {
      final active = await _channel
          .invokeMethod<bool>('hasActiveEffects')
          .timeout(const Duration(seconds: 5));
      return active ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Pushes the active player's audio session id to the native effect stack.
  /// Ids <= 0 mean "no session" and would bind AudioEffect to the global output
  /// mix, so they are ignored; the native side recreates the effects on a new id.
  Future<void> setAudioSessionId(int sessionId) async {
    if (!_isAndroid) return;
    if (sessionId <= 0) {
      ErrorLogger.log(
        'Ignoring invalid audio session id ($sessionId)',
        category: 'AudioEffectsChannel',
      );
      return;
    }
    try {
      ErrorLogger.log(
        'Calling native setAudioSessionId($sessionId)',
        category: 'AudioEffectsChannel',
      );
      final result = await _channel.invokeMethod('setAudioSessionId',
          {'audioSessionId': sessionId}).timeout(const Duration(seconds: 2));
      ErrorLogger.log(
        'Native setAudioSessionId($sessionId) returned: $result',
        category: 'AudioEffectsChannel',
      );
    } catch (e, st) {
      DspReliabilityTracker.instance.recordSessionReattachFailure(e);
      ErrorLogger.log(
        'Failed to set audioSessionId ($sessionId)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow; // Re-throw so reapplyToSession knows this failed
    }
  }

  /// True when the native layer confirmed the boost. `false` means no
  /// LoudnessEnhancer, no attached session, a failed build or non-Android; a
  /// missing return (older bridges) is treated as success so nothing regresses.
  Future<bool> setVolumeBoost(int milliBels) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>('setVolumeBoost',
          {'milliBels': milliBels}).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set volume boost ($milliBels mB)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Whether the native Direct Volume Control float stage is available on this
  /// device (requires the native DSP engine).
  Future<bool> isDvcSupported() async {
    if (!_isAndroid) return false;
    try {
      final bool? supported = await _channel
          .invokeMethod<bool>('isDvcSupported')
          .timeout(const Duration(seconds: 2));
      return supported ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Enables Direct Volume Control: pins Android's media stream to maximum and
  /// routes the composed output gain through the native float DSP stage.
  Future<bool> setDvcEnabled(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>('setDvcEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 5));
      return applied ?? false;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set DVC enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Pushes the composed linear output gain (user volume * ReplayGain) to the
  /// native direct-volume stage. Only meaningful while DVC is enabled.
  Future<bool> setDvcGain(double gainLinear) async {
    if (!_isAndroid) return false;
    // A NaN/inf gain would poison the native smoothed gain for the session.
    if (!gainLinear.isFinite) {
      ErrorLogger.log(
        'Ignoring non-finite DVC gain ($gainLinear)',
        category: 'AudioEffectsChannel',
      );
      return false;
    }
    try {
      final bool? applied = await _channel.invokeMethod<bool>('setDvcGain',
          {'gain': gainLinear}).timeout(const Duration(seconds: 3));
      return applied ?? false;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set DVC gain ($gainLinear)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Pushes linear attenuation [0.0..1.0] for the Direct USB software fallback
  /// path when DAC hardware volume is unavailable or disabled. Unity (1.0)
  /// keeps PCM/DoP bit-exact.
  Future<bool> setDirectUsbVolume(double gainLinear) async {
    if (!_isAndroid) return false;
    if (!gainLinear.isFinite) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>(
        'setDirectUsbVolume',
        {'gain': gainLinear.clamp(0.0, 1.0)},
      ).timeout(const Duration(seconds: 3));
      return applied ?? false;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set Direct USB volume ($gainLinear)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when the native BassBoost was actually applied.
  Future<bool> setBassBoost(int strength) async {
    if (!_isAndroid) return false;
    try {
      // android.media.audiofx.BassBoost only accepts 0..1000; out-of-range
      // values make the native call throw and the boost silently not apply.
      final bool? applied = await _channel.invokeMethod<bool>('setBassBoost', {
        'strength': strength.clamp(0, 1000)
      }).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set bass boost strength ($strength)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when the native Virtualizer was actually enabled/disabled.
  Future<bool> setVirtualizerEnabled(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>(
          'setVirtualizerEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set virtualizer enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when the native Virtualizer strength was actually applied.
  Future<bool> setVirtualizerStrength(double strength0to1) async {
    if (!_isAndroid) return false;
    try {
      final intStrength = (strength0to1.clamp(0.0, 1.0) * 1000).round();
      final bool? applied =
          await _channel.invokeMethod<bool>('setVirtualizerStrength', {
        'strength': intStrength,
      }).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set virtualizer strength ($strength0to1)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when DynamicsProcessing accepted the preset.
  Future<bool> setDynamicsPreset(DynamicsPreset preset, bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied =
          await _channel.invokeMethod<bool>('setDynamicsPreset', {
        'preset': preset.name,
        'enabled': enabled && preset != DynamicsPreset.off,
      }).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set dynamics preset (${preset.name})',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when the Spatializer (or its Virtualizer fallback) applied.
  Future<bool> setSpatializerEnabled(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>(
          'setSpatializerEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 3));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set spatializer enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Enables/disables the native 10-band graphic EQ (DynamicsProcessing postEq).
  Future<void> setEqEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setEqEnabled', {'enabled': enabled}).timeout(
          const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set EQ enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Sets the band center frequencies (Hz); length defines the band count.
  /// Callers use the return value to decide whether the legacy mirror write is
  /// still needed as a fallback (single-application guarantee, 13-01).
  Future<bool> setEqBands(List<double> frequencies) async {
    if (!_isAndroid) return false;
    if (frequencies.any((f) => !f.isFinite || f <= 0)) return false;
    try {
      await _channel.invokeMethod('setEqBands',
          {'frequencies': frequencies}).timeout(const Duration(seconds: 3));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set EQ bands ($frequencies)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Live-updates a single band's gain (dB) without rebuilding the effect.
  Future<bool> setEqBandGain(int index, double gainDb) async {
    if (!_isAndroid) return false;
    if (!gainDb.isFinite) return false;
    try {
      await _channel.invokeMethod('setEqBandGain', {
        'index': index,
        'gainDb': gainDb,
      }).timeout(const Duration(seconds: 3));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set EQ band gain (index $index, $gainDb dB)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Sets all band gains (dB) at once. Length should match the band count.
  Future<bool> setEqBandGains(List<double> gains) async {
    if (!_isAndroid) return false;
    if (gains.any((g) => !g.isFinite)) return false;
    try {
      await _channel.invokeMethod('setEqBandGains', {'gains': gains}).timeout(
          const Duration(seconds: 3));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set EQ band gains ($gains)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Sets the EQ preamp (dB). Negative values attenuate as real headroom.
  Future<void> setEqPreamp(double preampDb) async {
    if (!_isAndroid || !preampDb.isFinite) return;
    try {
      await _channel.invokeMethod('setEqPreamp',
          {'preampDb': preampDb}).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set EQ preamp ($preampDb dB)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  // --- NATIVE PARAMETRIC EQ ---

  Future<bool> setNativeEqBand(
    int index,
    double freq,
    double gainDb,
    double q, {
    int type = 0,
    bool enabled = true,
  }) async {
    if (!_isAndroid) return false;
    if (!freq.isFinite || !gainDb.isFinite || !q.isFinite) return false;
    try {
      await _channel.invokeMethod('setNativeEqBand', {
        'index': index,
        'frequency': freq,
        'gainDb': gainDb,
        'q': q,
        'type': type,
        'enabled': enabled,
      }).timeout(const Duration(seconds: 3));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native EQ band ($index)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Bulk update for all bands in a single JNI hop (reduces 32 hops -> 1).
  /// Returns true on channel ACK so callers can skip the legacy mirror
  /// (single-application guarantee, defect 13-01). Previously void + swallowed,
  /// so the manager could never tell success from failure.
  Future<bool> setNativeEqBandsBulk({
    required List<double> frequencies,
    required List<double> gains,
    List<double>? qs,
    List<int>? types,
  }) async {
    if (!_isAndroid) return false;
    if (frequencies.any((f) => !f.isFinite || f <= 0) ||
        gains.any((g) => !g.isFinite) ||
        (qs != null && qs.any((q) => !q.isFinite || q <= 0))) {
      return false;
    }
    try {
      final defaultTypes = frequencies.length >= 5
          ? (List<int>.filled(frequencies.length, 0)
            ..[0] = 1
            ..[frequencies.length - 1] = 2)
          : List<int>.filled(frequencies.length, 0);
      await _channel.invokeMethod('setNativeEqBandsBulk', {
        'frequencies': frequencies,
        'gains': gains,
        'qs': qs ?? List<double>.filled(frequencies.length, 1.414),
        'types': types ?? defaultTypes,
      }).timeout(const Duration(seconds: 5));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native EQ bands bulk',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  Future<bool> setNativeEqBandCount(int count) async {
    if (!_isAndroid) return false;
    try {
      await _channel.invokeMethod('setNativeEqBandCount',
          {'count': count}).timeout(const Duration(seconds: 3));
      return true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native EQ band count ($count)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  Future<void> setNativeEqEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setNativeEqEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native EQ enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Platform reason for the last refused bit-perfect bypass request, or null
  /// when that request was accepted. Cleared on every push so a stale reason is
  /// never attached to a later failure.
  static String? lastBypassRejectionReason;

  /// Unified bypass for all DSP stages when bit-perfect is active.
  /// [isDop] mirrors the DoP lock into the native snapshot when known.
  Future<void> setBypassDspForBitPerfect(bool bypass, {bool? isDop}) async {
    if (!_isAndroid) return;
    lastBypassRejectionReason = null;
    try {
      final result = await _channel.invokeMethod('setBypassDspForBitPerfect', {
        'bypass': bypass,
        if (isDop != null) 'isDop': isDop,
      }).timeout(const Duration(seconds: 5));
      if (result == false || (result is Map && result['applied'] == false)) {
        // The plugin reports which owned stage refused; that is the only
        // actionable part of this error and it used to be dropped here.
        final reason = result is Map ? result['reason']?.toString() : null;
        lastBypassRejectionReason = reason;
        throw StateError(reason == null
            ? 'Native DSP rejected the bit-perfect bypass change'
            : 'Native DSP rejected the bit-perfect bypass change: $reason');
      }
      lastPushedBypassDspForBitPerfect = bypass;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set bypass DSP for bit-perfect ($bypass)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  /// Level-Matched A/B Bypass: instant level-matched A/B comparison without volume drop.
  /// When [bypass] is true, effects are bypassed and [gainCompensationDb] is applied
  /// to match perceptual loudness between DSP-on and DSP-off.
  Future<void> setBypassCompare({
    required bool bypass,
    double gainCompensationDb = 0.0,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setBypassCompare', {
        'bypass': bypass,
        'gainCompensationDb': gainCompensationDb,
      }).timeout(const Duration(seconds: 5));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set bypass compare ($bypass, $gainCompensationDb dB)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Retrieves the current status of the proactive RTF (Real-Time Factor) Governor.
  Future<Map<String, dynamic>> getRtfGovernorStatus() async {
    if (!_isAndroid) {
      return {
        'enabled': false,
        'rtf': 0.0,
        'consecutiveHighRtfCount': 0,
        'proactivelyDegradedStages': 0,
        'isDegraded': false,
      };
    }
    try {
      final res = await _channel
          .invokeMethod<Map>('getRtfGovernorStatus')
          .timeout(const Duration(seconds: 3));
      return Map<String, dynamic>.from(res ?? {});
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to get RTF governor status',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return {
        'enabled': false,
        'rtf': 0.0,
        'consecutiveHighRtfCount': 0,
        'proactivelyDegradedStages': 0,
        'isDegraded': false,
      };
    }
  }

  /// Enables or disables the proactive RTF Governor.
  Future<void> setRtfGovernorEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setRtfGovernorEnabled', {
        'enabled': enabled,
      }).timeout(const Duration(seconds: 5));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set RTF governor enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Live rolling RTF query from the native DSP engine.
  Future<double> getRollingRtf() async {
    if (!_isAndroid) return 0.0;
    try {
      final res = await _channel
          .invokeMethod<num>('getRollingRtf')
          .timeout(const Duration(seconds: 3));
      return res?.toDouble() ?? 0.0;
    } catch (e, st) {
      ErrorLogger.log(
        'getRollingRtf failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return 0.0;
    }
  }

  // --- NATIVE REPLAYGAIN (tag-supplied pre-gain in DSP) ---

  /// Pushes tag-supplied ReplayGain into the native DSP pre-gain stage; there
  /// is no EBU R128 measurement in the native path (Dart computes the
  /// multiplier). [mode]: 0=off, 1=track, 2=album. The Android mixer stays at
  /// unity so DoP markers and bit-perfect PCM survive. `false` = engine not
  /// loaded; a missing return (older bridges) is treated as success.
  Future<bool> setReplayGainParams({
    required int mode,
    required double trackGainDb,
    required double albumGainDb,
    required double trackPeak,
    required double albumPeak,
    required double preAmpDb,
    bool preventClipping = true,
    required bool enabled,
  }) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied =
          await _channel.invokeMethod<bool>('setReplayGainParams', {
        'mode': mode,
        'trackGainDb': trackGainDb,
        'albumGainDb': albumGainDb,
        'trackPeak': trackPeak,
        'albumPeak': albumPeak,
        'preAmpDb': preAmpDb,
        'preventClipping': preventClipping,
        'enabled': enabled,
      }).timeout(const Duration(seconds: 5));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native ReplayGain params (mode=$mode)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Returns true when the native ReplayGain enable flag was applied.
  Future<bool> setReplayGainEnabled(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      final bool? applied = await _channel.invokeMethod<bool>(
          'setReplayGainEnabled',
          {'enabled': enabled}).timeout(const Duration(seconds: 5));
      return applied ?? true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set native ReplayGain enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  // --- HEADPHONE CROSSFEED ---

  Future<void> setCrossfeedEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setCrossfeedEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set crossfeed enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setCrossfeedParams(
    double delayUs,
    double feedDb, {
    double? fcut,
  }) async {
    if (!_isAndroid ||
        !delayUs.isFinite ||
        !feedDb.isFinite ||
        (fcut != null && !fcut.isFinite)) {
      return;
    }
    try {
      await _invokeNativeSetter('setCrossfeedParams', {
        'delayUs': delayUs,
        'feedDb': feedDb,
        // Custom-mode cutoff (Hz). Omitted keeps the native 650 Hz default.
        if (fcut != null) 'fcut': fcut,
      }).timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set crossfeed params',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  // --- HRTF / SOFA BINAURAL VIRTUALIZATION ---

  Future<void> setHrtfBinauralEnabled(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _invokeNativeSetter('setHrtfBinauralEnabled', {'enabled': enabled})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set HRTF binaural enabled ($enabled)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setHrtfAzimuth(double azimuth) async {
    if (!_isAndroid || !azimuth.isFinite) return;
    try {
      await _invokeNativeSetter('setHrtfAzimuth', {'azimuth': azimuth})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set HRTF azimuth ($azimuth)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<void> setHrtfElevation(double elevation) async {
    if (!_isAndroid || !elevation.isFinite) return;
    try {
      await _invokeNativeSetter('setHrtfElevation', {'elevation': elevation})
          .timeout(const Duration(seconds: 3));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to set HRTF elevation ($elevation)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      rethrow;
    }
  }

  Future<bool> loadHrtfSofa(String path) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
          'loadHrtfSofa', {'path': path}).timeout(const Duration(seconds: 5));
      if (ok != true) {
        // Fetch the native reason once for the caller/log; the bool contract is
        // unchanged so existing callers keep working.
        final reason = await getHrtfSofaLoadError();
        ErrorLogger.log(
          'Failed to load HRTF SOFA file ($path)'
          '${reason == null ? '' : ': $reason'}',
          category: 'AudioEffectsChannel',
        );
      }
      return ok == true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load HRTF SOFA file ($path)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  /// Reason for the most recent rejected HRTF dataset load, or null when the
  /// last load succeeded (or the platform does not report one).
  Future<String?> getHrtfSofaLoadError() async {
    if (!_isAndroid) return null;
    try {
      return await _channel
          .invokeMethod<String>('getHrtfSofaLoadError')
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  Future<bool> loadHrtfIr({
    required List<double> ll,
    required List<double> lr,
    required List<double> rl,
    required List<double> rr,
    int? taps,
    double sampleRate = 48000.0,
  }) async {
    if (!_isAndroid) return false;
    if (!sampleRate.isFinite ||
        sampleRate <= 0 ||
        ll.isEmpty ||
        lr.isEmpty ||
        rl.isEmpty ||
        rr.isEmpty ||
        !ll.every((v) => v.isFinite) ||
        !lr.every((v) => v.isFinite) ||
        !rl.every((v) => v.isFinite) ||
        !rr.every((v) => v.isFinite)) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('loadHrtfIr', {
        'll': ll,
        'lr': lr,
        'rl': rl,
        'rr': rr,
        if (taps != null) 'taps': taps,
        'sampleRate': sampleRate,
      }).timeout(const Duration(seconds: 5));
      return ok == true;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load custom HRTF IR',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
      return false;
    }
  }

  Future<int> getHrtfLatencyFrames() async {
    if (!_isAndroid) return 0;
    try {
      final frames = await _channel
          .invokeMethod<int>('getHrtfLatencyFrames')
          .timeout(const Duration(seconds: 3));
      return frames ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static int _nextDsdStreamId = 1;

  Future<void> releaseEffects() async {
    if (!_isAndroid) return;
    try {
      await _channel
          .invokeMethod('releaseEffects')
          .timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to release audio effects',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Call whenever audio format changes or on session resume/track switch.
  /// Forces native DSP generation bump, re-calculates all filter coefficients for [sampleRate],
  /// and flushes stale audio filter state.
  Future<void> resyncForTrack(double sampleRate, {int channels = 2}) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('resyncForTrack', {
        'sampleRate': sampleRate,
        'channels': channels,
      }).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      DspReliabilityTracker.instance.recordRouteResyncFailure(e);
      ErrorLogger.log(
        'Failed to resync DSP for track ($sampleRate Hz)',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }

  /// Configures native synthetic IR LRU cache budget (16MB on low RAM devices, 64MB default).
  Future<void> setCacheBudgetBytes(int budgetBytes) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setCacheBudgetBytes',
          {'budgetBytes': budgetBytes}).timeout(const Duration(seconds: 2));
    } catch (e, st) {
      ErrorLogger.log(
        'setCacheBudgetBytes failed',
        error: e,
        stackTrace: st,
        category: 'AudioEffectsChannel',
      );
    }
  }
}
