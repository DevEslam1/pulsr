import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';
import 'package:mutex/mutex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/bloc/base_cubit.dart';
import '../../../core/constants/app_blur.dart';
import '../../../core/constants/channels.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/constants/prefs_keys.dart';
import '../../../core/services/ambient_sound_service.dart';
import '../../../core/services/settings_cache.dart';
import '../../../core/utils/pulsr_haptics.dart';
import '../../../data/audio/mqa_decoder_helper.dart';
import '../../../core/di/injection.dart';
import '../../../core/network/app_http_overrides.dart';
import '../../../core/network/proxy_config.dart';
import '../../../data/services/hires_audio_service.dart';
import '../../../core/services/sound_feedback_service.dart';
import '../../../core/services/theme_scheduler_service.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/l10n_holder.dart';
import '../../../core/utils/platform_capabilities.dart';
import '../../../data/audio/audio_effects_channel.dart';
import '../../../data/audio/audio_handler.dart';
import '../../../data/audio/bit_perfect_chain.dart';
import '../../../data/audio/bluetooth_quality_policy.dart';
import '../../../data/audio/output_format_negotiation.dart';
import '../../../data/audio/dsd_decoder_helper.dart';
import '../../../data/audio/tap_src_policy.dart';
import '../../../data/db/app_database.dart';
import '../../../data/audio/equalizer_manager.dart';
import '../../../data/audio/multi_output_router.dart';
import '../../../data/scanner/media_scanner_service.dart';
import '../../../domain/repositories/music_repository_interface.dart';
import '../../../data/services/usb_exclusive_service.dart';
import '../../usb_tools/usb_stream_mode.dart';
import '../../../domain/models/audio_output_info.dart';
import '../../../data/services/device_profile_service.dart';
import '../../../core/constants/audio_feature_info.dart';
import '../../player/presentation/widgets/audio_visualizer.dart';
import 'proxy_endpoint_validator.dart';
import 'settings_state.dart';
import 'theme_schedule_controller.dart';
part 'settings_proxy_actions.dart';
part 'settings_audio_actions.dart';
part 'settings_audio_dsp_actions.dart';
part 'settings_audio_output_sync.dart';
part 'settings_prefs_loader.dart';

@singleton
class SettingsCubit extends PulsrCubit<SettingsState>
    with SettingsProxyActions, SettingsAudioActions, SettingsAudioDspActions {
  final MediaScannerService _scannerService;
  @override
  final HiResAudioService _hiResAudioService;
  static const MethodChannel _proxyChannel = MethodChannel(PulsrChannels.proxy);

  static const String _keyGapless = 'setting_gapless';
  static const String _keyCrossfade = 'setting_crossfade';
  static const String _keyMinDuration = 'setting_min_duration';
  static const String _keyMinFileSizeKb = 'setting_min_file_size_kb';
  static const String _keyAutoHideSystemMedia =
      'setting_auto_hide_system_media';
  static const String _keyDynamicTheme = 'setting_dynamic_theme';
  static const String _keyThemeColorSource = 'setting_theme_color_source';
  static const String _keyResumeAfterInterruption =
      'setting_resume_after_interruption';
  static const String _keyWaveformSeekBar = 'setting_waveform_seek_bar';
  static const String _keyThemeMode = 'setting_theme_mode';
  static const String _keyAutoThemeByTime = 'setting_auto_theme_by_time';
  static const String _keyHighContrast = 'setting_high_contrast';
  static const String _keyDimWhitePoint = 'setting_dim_white_point';
  static const String _keyLiquidGlassTint = PrefsKeys.liquidGlassTint;
  static const String _keyLanguageCode = PrefsKeys.languageCode;
  static const String _keyCustomAccent = 'setting_custom_accent';
  static const String _keyCustomThemeRadius = 'setting_custom_theme_radius';
  static const String _keyCustomThemeGlow = 'setting_custom_theme_glow';
  static const String _keyPlayerThemeMode = 'setting_player_theme_mode';
  static const String _keyPlayerSliderStyle = PrefsKeys.playerSliderStyle;
  static const String _keyAppButtonStyle = PrefsKeys.appButtonStyle;
  static const String _keyVisualizerStyle = 'setting_visualizer_style';
  static const String _keyMiniPlayerSwipeLeft =
      'setting_mini_player_swipe_left';
  static const String _keyMiniPlayerSwipeRight =
      'setting_mini_player_swipe_right';
  static const String _keyNowPlayingDoubleTap =
      'setting_now_playing_double_tap';
  static const String _keyNowPlayingArtworkSwipe =
      'setting_now_playing_artwork_swipe';
  static const String _keyReplayGainMode = 'setting_replay_gain_mode';
  static const String _keyReplayGainPreampWithRg =
      'setting_replay_gain_preamp_with_rg';
  static const String _keyReplayGainPreampWithoutRg =
      'setting_replay_gain_preamp_without_rg';
  static const String _keyStreamingQuality = 'setting_streaming_quality';
  static const String _keyDownloadQuality = 'setting_download_quality';
  static const String _keyWifiOnlyMode = 'setting_wifi_only_mode';
  static const String _keyOfflineOnlyMode = 'setting_offline_only_mode';
  static const String _keyDspPreference = 'setting_dsp_preference';
  static const String _keyCanvasEnabled = 'setting_canvas_enabled';
  static const String _keyCanvasAsBackdrop = 'setting_canvas_as_backdrop';

  // Proxy Keys
  static const String _keyProxyEnabled = 'setting_proxy_enabled';
  static const String _keyProxyType = 'setting_proxy_type';
  static const String _keyProxyHost = 'setting_proxy_host';
  static const String _keyProxyPort = 'setting_proxy_port';
  static const String _keyProxyUsername = 'setting_proxy_username';
  static const String _keyProxyPassword = 'setting_proxy_password';
  static const String _keyProxyPasswordSecure = 'proxy_password_secure';
  static const String _keyProxyBypassHosts = 'setting_proxy_bypass_hosts';
  static const String _keyProxyList = 'setting_proxy_list';
  static const String _keyProxyListPasswordsSecure =
      'proxy_pool_passwords_secure';

  @override
  final FlutterSecureStorage _secureStorage;
  ThemeScheduleController? _themeScheduleController;
  SharedPreferences? _cachedPrefs;

  /// Cached SharedPreferences instance to avoid repeated disk lookup
  Future<SharedPreferences> getPrefs() async =>
      _cachedPrefs ??= await SharedPreferences.getInstance();

  @override
  String _proxyPassword = '';
  // FIX-C6: Flag to track if proxy password was loaded, preventing overwrites
  @override
  bool _proxyPasswordLoaded = false;
  @override
  int _proxyPasswordGen = 0;
  @override
  Future<String>? _inFlightProxyPasswordRead;
  final Mutex _migrationMutex = Mutex();
  final Mutex _loadMutex = Mutex();
  int _loadPreferencesGen = 0;

  /// FIX-H07: Track dirty fields modified while an async load is in flight.
  final Set<String> _dirtyFields = <String>{};

  /// C-07: Completes once the first preference load has been applied. UI can
  /// await this to avoid rendering persisted defaults (theme flash on cold
  /// start). Re-completion is guarded because [reloadSettings] may re-run the
  /// load.
  final Completer<void> _prefsLoaded = Completer<void>();

  /// Resolves after the initial preference load (or its failure) completes.
  Future<void> get preferencesReady => _prefsLoaded.future;

  void _markPrefsLoaded() {
    if (!_prefsLoaded.isCompleted) _prefsLoaded.complete();
  }

  @override
  // ignore: unused_element
  bool get _proxyDirty => _dirtyFields.contains('proxy');

  @override
  set _proxyDirty(bool value) {
    if (value) {
      _dirtyFields.add('proxy');
    } else {
      _dirtyFields.remove('proxy');
    }
  }

  @override
  void markDirty(String field) {
    _dirtyFields.add(field);
  }

  @override
  ProxyConfig get activeProxyConfig => ProxyConfig(
        enabled: state.proxyEnabled,
        type: state.proxyType,
        host: state.proxyHost,
        port: state.proxyPort,
        username: state.proxyUsername,
        password: _proxyPassword,
        bypassHosts: state.proxyBypassHosts,
      );

  Stream<double> get scanProgress => _scannerService.scanProgress;

  Future<String> getProxyPassword() async {
    if (_proxyPasswordLoaded || _proxyPassword.isNotEmpty) {
      return _proxyPassword;
    }
    if (_inFlightProxyPasswordRead != null) return _inFlightProxyPasswordRead!;
    final gen = _proxyPasswordGen;
    late final Future<String> future;
    future = () async {
      try {
        final pass = await _secureStorage.read(key: _keyProxyPasswordSecure);
        if (gen == _proxyPasswordGen) {
          if (pass != null) {
            _proxyPassword = pass;
          }
          _proxyPasswordLoaded = true;
        }
      } catch (e, st) {
        ErrorLogger.log('Failed to read proxy password from secure storage',
            error: e, stackTrace: st, category: 'SettingsCubit');
      } finally {
        if (identical(_inFlightProxyPasswordRead, future)) {
          _inFlightProxyPasswordRead = null;
        }
      }
      return _proxyPassword;
    }();
    _inFlightProxyPasswordRead = future;
    return future;
  }

  SettingsCubit({
    required MediaScannerService scannerService,
    HiResAudioService? hiResAudioService,
    FlutterSecureStorage secureStorage = const FlutterSecureStorage(),
  })  : _scannerService = scannerService,
        _secureStorage = secureStorage,
        _hiResAudioService = hiResAudioService ??
            (getIt.isRegistered<HiResAudioService>()
                ? getIt<HiResAudioService>()
                : HiResAudioService()),
        super(const SettingsState()) {
    // The Direct USB sink lives in a separate plugin; its start/stop does not
    // emit an AudioManager route event. Without this subscription the output
    // card kept claiming EXCLUSIVE after the endpoint had already gone IDLE.
    autoSub(UsbExclusiveService().statusStream, (status) {
      if (isClosed) return;
      _usbStatusRefreshDebounce?.cancel();
      _usbStatusRefreshDebounce = Timer(const Duration(milliseconds: 200), () {
        if (!isClosed) unawaited(refreshOutputDevice());
      });
    });
    autoSub(_hiResAudioService.outputDeviceStream, (device) {
      if (isClosed) return;
      // When Pulsr's Direct USB sink claims the USB interface, snd-usb-audio
      // detaches from Android's AudioManager so device.isUsbDac drops to false
      // even though the DAC is still physically attached. Never treat that
      // expected driver handoff as an unplug, or lostBitPerfect/gainedBitPerfect
      // will oscillate in an infinite open/close loop every ~300 ms.
      final usbPhysicallyAttached = UsbExclusiveService().lastStatus.attached;
      final lostBitPerfect = state.bitPerfectOutput &&
          (state.currentOutputDevice?.isBitPerfectActive == true ||
              state.currentOutputDevice?.isUsbDac == true) &&
          !device.isUsbDac &&
          !(_bitPerfectViaDirectStream && usbPhysicallyAttached) &&
          device.activeDeviceType != 'unknown';
      // A saved preference whose transport was never armed (boot without a
      // DAC) or was suspended by an unplug is re-armed by the DAC that appears.
      // An unknown route is not a DAC yet: arming there would point the sink
      // at nothing. Skip while a mode transition already holds _audioModeMutex
      // so intermediate route events never queue duplicate re-arms.
      final gainedBitPerfect = !state.bitPerfectOutput &&
          _bitPerfectPreferred &&
          !_audioModeMutex.isLocked &&
          device.isUsbDac &&
          device.activeDeviceType != 'unknown';
      safeEmit(state.copyWith(currentOutputDevice: device));
      unawaited(_applyPerDeviceBtLatency(device));
      // A DAC may have just been plugged/unplugged: re-probe DoP support so the
      // DSD output control enables/disables truthfully without a manual refresh.
      unawaited(_refreshDopSupport());
      // Same reason for the tap-side SRC: its target is the mixer rate of the
      // route that is now live, so a plug/unplug must re-derive it.
      unawaited(_syncTapSrcRate(device));
      if (lostBitPerfect) {
        // Suspend the transport without erasing the choice: the DAC may come
        // back, and a boot without one must not look like a user veto.
        // Serialize through _audioModeMutex so a route event cannot interleave
        // with an in-flight user toggle or format switch.
        unawaited(_audioModeMutex.protect(() =>
            _setBitPerfectOutput(false, keepPreferenceWhenDisabling: true)));
      }
      if (gainedBitPerfect) unawaited(_rearmBitPerfectPreference());
    });
    _initThemeScheduler();
    _loadPreferences();
  }

  Timer? _usbStatusRefreshDebounce;

  /// True while a Bit-Perfect / DSP-bypass transition owns the audio mode
  /// mutex. Route/profile observers must not arbitrate a mode in flight.
  bool get audioModeTransitionInFlight => _audioModeMutex.isLocked;

  /// Theme-schedule ownership lives in [ThemeScheduleController] (god-object
  /// split): the cubit only gates on [SettingsState.autoThemeByTime] and
  /// applies the resulting theme mode. The callback never overrides a manual
  /// theme mode unless the user has opted into scheduled switching.
  void _initThemeScheduler() {
    try {
      final scheduler = getIt.isRegistered<ThemeSchedulerService>()
          ? getIt<ThemeSchedulerService>()
          : ThemeSchedulerService();
      _themeScheduleController = ThemeScheduleController(
        scheduler: scheduler,
        isAutoEnabled: () => !isClosed && state.autoThemeByTime,
        onNightChanged: (isNight) {
          if (isClosed || !state.autoThemeByTime) return;
          setThemeMode(isNight ? AppThemeMode.dark : AppThemeMode.light);
        },
      );
      unawaited(_themeScheduleController!.init());
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to start theme scheduler',
        error: e,
        stackTrace: st,
        category: 'SettingsCubit',
      );
    }
  }

  /// Persists and applies a new dark-hours window. Restarts the scheduler so
  /// the change is reflected immediately when scheduled theming is on.
  Future<void> setThemeScheduleHours({required int start, required int end}) =>
      _themeScheduleController?.setHours(start: start, end: end) ??
      Future.value();

  @override
  Future<void> close() {
    _usbStatusRefreshDebounce?.cancel();
    _usbStatusRefreshDebounce = null;
    _themeScheduleController?.dispose();
    _themeScheduleController = null;
    return super.close();
  }

  void clearError() {
    safeEmit(state.copyWith(error: null));
  }

  Future<void> reloadSettings() async {
    final prev = state;
    _cachedPrefs = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      _cachedPrefs = prefs;
    } catch (e, st) {
      ErrorLogger.log('Failed to reload SharedPreferences from disk',
          error: e, stackTrace: st, category: 'SettingsCubit');
    }
    await _loadMutex.protect(() async {
      _proxyPasswordLoaded = false;
      _proxyPassword = '';
      _dirtyFields.clear();
    });
    await _loadPreferences();
    if (!isClosed && getIt.isRegistered<PulsrAudioHandler>()) {
      final handler = getIt<PulsrAudioHandler>();
      if (state.aaudioOutputEnabled != prev.aaudioOutputEnabled ||
          state.aaudioPreferExclusive != prev.aaudioPreferExclusive ||
          state.aaudioTargetBufferMs != prev.aaudioTargetBufferMs) {
        try {
          await handler.setAaudioOutputEnabled(
            state.aaudioOutputEnabled,
            preferExclusive: state.aaudioPreferExclusive,
            targetBufferMs: state.aaudioTargetBufferMs,
          );
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to push reloaded AAudio output settings',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }
      }
      if (state.dvcEnabled != prev.dvcEnabled) {
        try {
          await handler.setDvcEnabled(state.dvcEnabled);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to push reloaded DVC setting',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }
      }
      if (state.usbHardwareVolumeEnabled != prev.usbHardwareVolumeEnabled) {
        try {
          await handler
              .syncUsbHardwareVolumeState(state.usbHardwareVolumeEnabled);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to push reloaded USB hardware volume setting',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }
      }
    }
  }

  @override
  Future<void> setGapless(bool value) async {
    markDirty('gaplessPlayback');
    final previousState = state;
    // Prevent gapless + crossfade together — auto-disable crossfade and inform user
    if (value && state.crossfadeSeconds > 0.01) {
      markDirty('crossfadeSeconds');
      safeEmit(
        state.copyWith(
          gaplessPlayback: true,
          crossfadeSeconds: 0.0,
          error: uiError(AudioConflicts.gaplessBlockedByCrossfade(
                state.crossfadeSeconds,
              ) ??
              'Crossfade disabled: gapless requires 0 s.'),
        ),
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyGapless, true);
        await prefs.setDouble(_keyCrossfade, 0.0);
      } catch (e, st) {
        ErrorLogger.log('Failed to persist gapless/crossfade settings',
            error: e, stackTrace: st, category: 'SettingsCubit');
        safeEmit(previousState.copyWith(
            error: uiError('Failed to persist settings: $e')));
      }
      return;
    }
    safeEmit(state.copyWith(gaplessPlayback: value, error: null));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyGapless, value);
    } catch (e, st) {
      ErrorLogger.log('Failed to persist gapless setting',
          error: e, stackTrace: st, category: 'SettingsCubit');
      safeEmit(previousState.copyWith(
          error: uiError('Failed to persist settings: $e')));
    }
  }

  /// Updates in-memory crossfade state during slider drags without disk IO.
  void previewCrossfade(double seconds) {
    _applyCrossfadePreview(seconds);
  }

  ({bool blocked, bool clearedGapless, double clamped}) _applyCrossfadePreview(
      double seconds) {
    markDirty('crossfadeSeconds');
    final clamped = seconds.clamp(0.0, 12.0);
    final bitPerfectBlock = AudioConflicts.crossfadeBlockedByBitPerfect(
      bitPerfectOutput: state.bitPerfectOutput,
      bypassDspOnBitPerfect: state.bypassDspOnBitPerfect,
      device: state.currentOutputDevice,
      aaudioEnabled: state.aaudioOutputEnabled,
    );
    if (clamped > 0.01 && bitPerfectBlock != null) {
      safeEmit(state.copyWith(error: uiError(bitPerfectBlock)));
      return (blocked: true, clearedGapless: false, clamped: clamped);
    }
    if (clamped > 0.01 && state.gaplessPlayback) {
      markDirty('gaplessPlayback');
      safeEmit(
        state.copyWith(
          crossfadeSeconds: clamped,
          gaplessPlayback: false,
          error: uiError(AudioConflicts.crossfadeBlockedByGapless(true) ??
              'Gapless disabled: crossfade requires gapless OFF.'),
        ),
      );
      return (blocked: false, clearedGapless: true, clamped: clamped);
    }
    safeEmit(state.copyWith(crossfadeSeconds: clamped, error: null));
    return (blocked: false, clearedGapless: false, clamped: clamped);
  }

  @override
  Future<void> setCrossfade(double seconds) async {
    final previousState = state;
    final result = _applyCrossfadePreview(seconds);
    if (result.blocked) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyCrossfade, result.clamped);
      if (result.clearedGapless) {
        await prefs.setBool(_keyGapless, false);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to persist crossfade setting',
          error: e, stackTrace: st, category: 'SettingsCubit');
      safeEmit(previousState.copyWith(
          error: uiError('Failed to persist settings: $e')));
    }
  }

  /// Updates in-memory minimum duration filter during slider drags.
  void previewMinDuration(int seconds) {
    markDirty('minDurationSec');
    safeEmit(state.copyWith(minDurationSec: seconds.clamp(0, 300)));
  }

  Future<void> setMinDuration(int seconds) async {
    markDirty('minDurationSec');
    final clamped = seconds.clamp(0, 300);
    safeEmit(state.copyWith(minDurationSec: clamped));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMinDuration, clamped);
  }

  Future<int> getMinFileSizeKb() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyMinFileSizeKb) ?? 0;
  }

  Future<void> setMinFileSizeKb(int kb) async {
    final clamped = kb.clamp(0, 5000);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMinFileSizeKb, clamped);
  }

  Future<void> setAutoHideSystemMedia(bool value) async {
    markDirty('autoHideSystemMedia');
    MediaScannerService.clearNomediaCache();
    safeEmit(state.copyWith(autoHideSystemMedia: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoHideSystemMedia, value);
  }

  Future<void> setThemeColorSource(ThemeColorSource source) async {
    markDirty('themeColorSource');
    safeEmit(state.copyWith(themeColorSource: source));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeColorSource, source.name);
    await prefs.setBool(_keyDynamicTheme, source == ThemeColorSource.artwork);
  }

  Future<void> setDynamicTheming(bool value) => setThemeColorSource(
        value ? ThemeColorSource.artwork : ThemeColorSource.custom,
      );

  Future<void> setResumeAfterInterruption(bool value) async {
    markDirty('resumeAfterInterruption');
    safeEmit(state.copyWith(resumeAfterInterruption: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyResumeAfterInterruption, value);
  }

  Future<void> setWaveformSeekBar(bool value) async {
    markDirty('waveformSeekBarEnabled');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyWaveformSeekBar, value);
    if (value && state.playerSliderStyle != PlayerSliderStyle.normal) {
      markDirty('playerSliderStyle');
      await prefs.setString(
          _keyPlayerSliderStyle, PlayerSliderStyle.normal.name);
      safeEmit(state.copyWith(
        waveformSeekBarEnabled: true,
        playerSliderStyle: PlayerSliderStyle.normal,
      ));
    } else {
      safeEmit(state.copyWith(waveformSeekBarEnabled: value));
    }
  }

  Future<void> toggleCanvasEnabled([bool? enabled]) async {
    final next = enabled ?? !state.canvasEnabled;
    markDirty('canvasEnabled');
    safeEmit(state.copyWith(canvasEnabled: next));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCanvasEnabled, next);
  }

  Future<void> setCanvasAsBackdrop(bool asBackdrop) async {
    markDirty('canvasAsBackdrop');
    safeEmit(state.copyWith(canvasAsBackdrop: asBackdrop));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCanvasAsBackdrop, asBackdrop);
  }

  /// Switches between the curated Normal experience and the full Professional
  /// control surface. Emitting rebuilds every settings/player surface that
  /// watches [SettingsState.isProfessional].
  Future<void> setExperienceMode(ExperienceMode mode) async {
    markDirty('experienceMode');
    safeEmit(state.copyWith(experienceMode: mode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefsKeys.experienceMode, mode.name);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    markDirty('themeMode');
    safeEmit(state.copyWith(themeMode: mode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode.name);
    _syncSystemUiOverlay(mode);
  }

  /// Opt-in day/night theme switching. When enabled, the scheduler re-checks
  /// the schedule immediately so the toggle takes effect without waiting for
  /// the next 15-minute tick.
  Future<void> setAutoThemeByTime(bool value) async {
    markDirty('autoThemeByTime');
    safeEmit(state.copyWith(autoThemeByTime: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoThemeByTime, value);
    if (value) {
      _themeScheduleController?.start();
    } else {
      _themeScheduleController?.stop();
    }
  }

  Future<void> setHighContrast(bool value) async {
    markDirty('highContrast');
    safeEmit(state.copyWith(highContrast: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHighContrast, value);
  }

  Future<void> setDimWhitePoint(bool value) async {
    markDirty('dimWhitePoint');
    safeEmit(state.copyWith(dimWhitePoint: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDimWhitePoint, value);
  }

  /// Updates in-memory liquid-glass tint during slider drags without disk IO.
  void previewLiquidGlassTint(double value) {
    markDirty('liquidGlassTint');
    safeEmit(state.copyWith(liquidGlassTint: value.clamp(0.0, 1.0)));
  }

  Future<void> setLiquidGlassTint(double value) async {
    markDirty('liquidGlassTint');
    final clamped = value.clamp(0.0, 1.0);
    safeEmit(state.copyWith(liquidGlassTint: clamped));
    await SettingsCache().setDouble(_keyLiquidGlassTint, clamped);
  }

  Future<void> setDisableBlur(bool value) async {
    markDirty('disableBlur');
    AppBlur.setDisabled(value);
    safeEmit(state.copyWith(disableBlur: value));
    await SettingsCache().setBool(PrefsKeys.disableBlur, value);
  }

  /// Keeps the Android status/nav bars in sync with the app theme so a
  /// light theme never leaves light-on-light system chrome.
  void _syncSystemUiOverlay(AppThemeMode mode) {
    try {
      final isLight = mode == AppThemeMode.light;
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: isLight ? Colors.white : Colors.black,
        systemNavigationBarIconBrightness:
            isLight ? Brightness.dark : Brightness.light,
      ));
    } catch (e, st) {
      ErrorLogger.log('Failed to update system UI overlay style',
          error: e, stackTrace: st, category: 'Settings');
    }
  }

  Future<void> setLanguage(String languageCode) async {
    markDirty('languageCode');
    safeEmit(state.copyWith(languageCode: languageCode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguageCode, languageCode);
  }

  Future<void> setCustomAccentColor(Color color) async {
    markDirty('customAccentColorValue');
    markDirty('themeColorSource');
    int colorVal;
    try {
      colorVal = (color as dynamic).toARGB32() as int;
    } catch (_) {
      colorVal = color.toARGB32();
    }
    // Picking a swatch is an explicit request to use it. Without switching the
    // source, the default artwork theme kept overriding the selection.
    safeEmit(state.copyWith(
      customAccentColorValue: colorVal,
      themeColorSource: ThemeColorSource.custom,
    ));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyCustomAccent, colorVal);
    await prefs.setString(_keyThemeColorSource, ThemeColorSource.custom.name);
    await prefs.setBool(_keyDynamicTheme, false);
  }

  Future<void> setCustomThemeRadius(double radius) async {
    markDirty('customThemeRadius');
    markDirty('themeColorSource');
    final clamped = radius.clamp(0.0, 48.0);
    // The chrome only honours the custom radius while the accent source is
    // `custom`. Touching the slider is an explicit request to use it, so
    // promote the source instead of silently no-op'ing (the same rule
    // setCustomAccentColor already follows).
    safeEmit(state.copyWith(
      customThemeRadius: clamped,
      themeColorSource: ThemeColorSource.custom,
    ));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyCustomThemeRadius, clamped);
    await prefs.setString(_keyThemeColorSource, ThemeColorSource.custom.name);
    await prefs.setBool(_keyDynamicTheme, false);
  }

  Future<void> setCustomThemeGlow(bool enabled) async {
    markDirty('customThemeGlow');
    markDirty('themeColorSource');
    safeEmit(state.copyWith(
      customThemeGlow: enabled,
      themeColorSource: ThemeColorSource.custom,
    ));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCustomThemeGlow, enabled);
    await prefs.setString(_keyThemeColorSource, ThemeColorSource.custom.name);
    await prefs.setBool(_keyDynamicTheme, false);
  }

  Future<void> setPlayerSliderStyle(PlayerSliderStyle style) async {
    markDirty('playerSliderStyle');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPlayerSliderStyle, style.name);
    if (style != PlayerSliderStyle.normal && state.waveformSeekBarEnabled) {
      markDirty('waveformSeekBarEnabled');
      await prefs.setBool(_keyWaveformSeekBar, false);
      safeEmit(state.copyWith(
        playerSliderStyle: style,
        waveformSeekBarEnabled: false,
      ));
    } else {
      safeEmit(state.copyWith(playerSliderStyle: style));
    }
  }

  Future<void> setAppButtonStyle(AppButtonStyle style) async {
    markDirty('appButtonStyle');
    safeEmit(state.copyWith(appButtonStyle: style));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAppButtonStyle, style.name);
  }

  Future<void> setPlayerThemeMode(PlayerThemeMode mode) async {
    markDirty('playerThemeMode');
    safeEmit(state.copyWith(playerThemeMode: mode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPlayerThemeMode, mode.name);
  }

  Future<void> setVisualizerStyle(VisualizerStyle style) async {
    markDirty('visualizerStyle');
    safeEmit(state.copyWith(visualizerStyle: style));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyVisualizerStyle, style.name);
  }

  Future<void> setMiniPlayerSwipeLeft(MiniPlayerSwipeAction action) async {
    markDirty('miniPlayerSwipeLeft');
    safeEmit(state.copyWith(miniPlayerSwipeLeft: action));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMiniPlayerSwipeLeft, action.name);
  }

  Future<void> setMiniPlayerSwipeRight(MiniPlayerSwipeAction action) async {
    markDirty('miniPlayerSwipeRight');
    safeEmit(state.copyWith(miniPlayerSwipeRight: action));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMiniPlayerSwipeRight, action.name);
  }

  Future<void> setNowPlayingDoubleTap(NowPlayingDoubleTapAction action) async {
    markDirty('nowPlayingDoubleTap');
    safeEmit(state.copyWith(nowPlayingDoubleTap: action));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyNowPlayingDoubleTap, action.name);
  }

  Future<void> setNowPlayingArtworkSwipe(
    NowPlayingArtworkSwipeAction action,
  ) async {
    markDirty('nowPlayingArtworkSwipe');
    safeEmit(state.copyWith(nowPlayingArtworkSwipe: action));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyNowPlayingArtworkSwipe, action.name);
  }

  // --- Proxy Settings Actions ---

  /// Tests connectivity through the provided or current proxy config.
  Future<({bool success, int latencyMs, String? error})> testProxyConnection([
    ProxyConfig? config,
  ]) async {
    final configToTest = config ?? activeProxyConfig;
    return AppHttpOverrides.instance.testConnection(configToTest: configToTest);
  }

  Future<int> rescanLibrary() async => (await rescanLibraryWithResult()).count;

  /// Like [rescanLibrary], but also reports whether the scan failed. A failed
  /// scan returns 0 just like an empty library, so callers that display a
  /// success message must use this result instead of the raw count.
  Future<({int count, String? error})> rescanLibraryWithResult() async {
    MediaScannerService.clearNomediaCache();
    safeEmit(
      state.copyWith(
        isScanning: true,
        scanResultCount: null,
        error: null,
      ),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final minSizeKb = prefs.getInt(_keyMinFileSizeKb) ?? 0;
      final count = await _scannerService.scanDeviceLibrary(
        ignoreShortFiles: state.minDurationSec > 0,
        minDurationSec: state.minDurationSec,
        minSizeKb: minSizeKb,
        autoHideSystemMedia: state.autoHideSystemMedia,
      );
      SoundFeedbackService.playSuccess(mirrorHaptics: true);
      safeEmit(state.copyWith(isScanning: false, scanResultCount: count));
      return (count: count, error: null);
    } catch (e, st) {
      SoundFeedbackService.playError(mirrorHaptics: true);
      final error = classifyFailure(e, st);
      ErrorLogger.log('Device library scan failed',
          error: e, stackTrace: st, category: 'SettingsCubit');
      safeEmit(
          state.copyWith(isScanning: false, error: uiError(error.userMessage)));
      return (count: 0, error: error.userMessage);
    }
  }

  /// Rebuilds the FTS search index on demand. Resets the per-session retry
  /// budget and reports success so the UI can confirm. A no-op if the database
  /// is not available (e.g. tests).
  Future<bool> rebuildSearchIndex() async {
    try {
      if (!getIt.isRegistered<AppDatabase>()) return false;
      return await getIt<AppDatabase>().repairFtsIndex(force: true);
    } catch (e, st) {
      ErrorLogger.log('Failed to rebuild search index',
          error: e, stackTrace: st, category: 'SettingsCubit');
      return false;
    }
  }

  Future<int> getMissingFilesCount() async {
    try {
      if (!getIt.isRegistered<AppDatabase>()) return 0;
      final db = getIt<AppDatabase>();
      final countExpr = db.songsTable.id.count();
      final query = db.selectOnly(db.songsTable)
        ..addColumns([countExpr])
        ..where(db.songsTable.isMissing.equals(true) &
            db.songsTable.source.equals(SongSource.local));
      final row = await query.getSingleOrNull();
      final count = row?.read(countExpr) ?? 0;
      return count;
    } catch (_) {
      return 0;
    }
  }

  Future<int> removeMissingFiles() async {
    try {
      if (!getIt.isRegistered<IMusicRepository>()) return 0;
      final result = await getIt<IMusicRepository>().hardDeleteMissingSongs();
      return result.fold<int>((_) => 0, (count) => count);
    } catch (e, st) {
      ErrorLogger.log('Failed to remove missing files',
          error: e, stackTrace: st, category: 'SettingsCubit');
      return 0;
    }
  }

  /// MQA approximate-unfold toggle (orphan 20-01 wiring, tranche 5). Drives
  /// [MqaDecoderHelper.isMqaEnabled], which [FormatAwareDecoder] consults
  /// before running the approximate first-unfold. Defaults ON to preserve
  /// long-standing behaviour (hook defaulted to true via `?? true`).
  static bool mqaEnabledCache = true;
  static bool get isMqaDecodingEnabled => mqaEnabledCache;

  // ── Bluetooth codec control ──────────────────────────────────────────────
}
