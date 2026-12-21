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
    _proxyPasswordLoaded = false;
    _proxyPassword = '';
    _dirtyFields.clear();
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

  // FIX-H01: Modularized preferences loaders with isolated try-catch blocks.

  SettingsState _loadThemePrefs(SharedPreferences prefs,
      [SettingsState? baseState]) {
    final current = baseState ?? state;
    final themeModeStr =
        prefs.getString(_keyThemeMode) ?? AppThemeMode.dark.name;
    final themeMode = AppThemeMode.values.firstWhere(
      (e) => e.name == themeModeStr,
      orElse: () => AppThemeMode.dark,
    );
    final visualDensityStr = prefs.getString(PrefsKeys.visualDensityMode);
    final visualDensityMode = VisualDensityMode.values.firstWhere(
      (e) => e.name == visualDensityStr,
      orElse: () => VisualDensityMode.comfortable,
    );
    final customAccentValue = prefs.getInt(_keyCustomAccent) ?? 0xFF9B9EF5;

    final rawPlayerThemeStr = prefs.getString(_keyPlayerThemeMode);
    final playerThemeMode = PlayerThemeMode.fromName(rawPlayerThemeStr);
    if (rawPlayerThemeStr != null &&
        rawPlayerThemeStr != playerThemeMode.name) {
      unawaited(prefs.setString(_keyPlayerThemeMode, playerThemeMode.name));
    }
    final playerSliderStyleStr = prefs.getString(_keyPlayerSliderStyle);
    final playerSliderStyle = PlayerSliderStyle.values.firstWhere(
      (e) => e.name == playerSliderStyleStr,
      orElse: () => PlayerSliderStyle.capsule,
    );
    final appButtonStyleStr = prefs.getString(_keyAppButtonStyle);
    final appButtonStyle = AppButtonStyle.values.firstWhere(
      (e) => e.name == appButtonStyleStr,
      orElse: () => AppButtonStyle.rectangular,
    );

    final visualizerStyleStr =
        prefs.getString(_keyVisualizerStyle) ?? VisualizerStyle.off.name;
    final visualizerStyle = VisualizerStyle.values.firstWhere(
      (e) => e.name == visualizerStyleStr,
      orElse: () => VisualizerStyle.off,
    );

    final miniPlayerSwipeLeftStr = prefs.getString(_keyMiniPlayerSwipeLeft) ??
        MiniPlayerSwipeAction.next.name;
    final miniPlayerSwipeLeft = MiniPlayerSwipeAction.values.firstWhere(
      (e) => e.name == miniPlayerSwipeLeftStr,
      orElse: () => MiniPlayerSwipeAction.next,
    );

    final miniPlayerSwipeRightStr = prefs.getString(_keyMiniPlayerSwipeRight) ??
        MiniPlayerSwipeAction.prev.name;
    final miniPlayerSwipeRight = MiniPlayerSwipeAction.values.firstWhere(
      (e) => e.name == miniPlayerSwipeRightStr,
      orElse: () => MiniPlayerSwipeAction.prev,
    );

    final nowPlayingDoubleTapStr = prefs.getString(_keyNowPlayingDoubleTap) ??
        NowPlayingDoubleTapAction.toggleFavorite.name;
    final nowPlayingDoubleTap = NowPlayingDoubleTapAction.values.firstWhere(
      (e) => e.name == nowPlayingDoubleTapStr,
      orElse: () => NowPlayingDoubleTapAction.toggleFavorite,
    );

    final nowPlayingArtworkSwipeStr =
        prefs.getString(_keyNowPlayingArtworkSwipe) ??
            NowPlayingArtworkSwipeAction.nextPrev.name;
    final nowPlayingArtworkSwipe =
        NowPlayingArtworkSwipeAction.values.firstWhere(
      (e) => e.name == nowPlayingArtworkSwipeStr,
      orElse: () => NowPlayingArtworkSwipeAction.nextPrev,
    );

    final ThemeColorSource themeColorSource;
    final sourceStr = prefs.getString(_keyThemeColorSource);
    if (sourceStr != null) {
      themeColorSource = ThemeColorSource.values.firstWhere(
        (e) => e.name == sourceStr,
        orElse: () => ThemeColorSource.artwork,
      );
    } else if (prefs.containsKey(_keyDynamicTheme)) {
      themeColorSource = (prefs.getBool(_keyDynamicTheme) ?? true)
          ? ThemeColorSource.artwork
          : ThemeColorSource.custom;
    } else {
      themeColorSource = ThemeColorSource.artwork;
    }

    return current.copyWith(
      themeMode: themeMode,
      visualDensityMode: visualDensityMode,
      autoThemeByTime:
          prefs.getBool(_keyAutoThemeByTime) ?? current.autoThemeByTime,
      highContrast: prefs.getBool(_keyHighContrast) ?? current.highContrast,
      dimWhitePoint: prefs.getBool(_keyDimWhitePoint) ?? current.dimWhitePoint,
      reduceMotion:
          prefs.getBool('setting_reduce_motion') ?? current.reduceMotion,
      hapticsEnabled:
          prefs.getBool(PrefsKeys.hapticsEnabled) ?? current.hapticsEnabled,
      liquidGlassTint:
          prefs.getDouble(_keyLiquidGlassTint) ?? current.liquidGlassTint,
      disableBlur: prefs.getBool(PrefsKeys.disableBlur) ?? current.disableBlur,
      languageCode: prefs.getString(_keyLanguageCode) ?? current.languageCode,
      customAccentColorValue: customAccentValue,
      customThemeRadius:
          prefs.getDouble(_keyCustomThemeRadius) ?? current.customThemeRadius,
      customThemeGlow:
          prefs.getBool(_keyCustomThemeGlow) ?? current.customThemeGlow,
      playerThemeMode: playerThemeMode,
      playerSliderStyle: playerSliderStyle,
      appButtonStyle: appButtonStyle,
      visualizerStyle: visualizerStyle,
      miniPlayerSwipeLeft: miniPlayerSwipeLeft,
      miniPlayerSwipeRight: miniPlayerSwipeRight,
      nowPlayingDoubleTap: nowPlayingDoubleTap,
      nowPlayingArtworkSwipe: nowPlayingArtworkSwipe,
      themeColorSource: themeColorSource,
      waveformSeekBarEnabled:
          prefs.getBool(_keyWaveformSeekBar) ?? current.waveformSeekBarEnabled,
      canvasEnabled: prefs.getBool(_keyCanvasEnabled) ?? current.canvasEnabled,
      canvasAsBackdrop:
          prefs.getBool(_keyCanvasAsBackdrop) ?? current.canvasAsBackdrop,
    );
  }

  Future<SettingsState> _loadAudioPrefs(
    SharedPreferences prefs,
    EqualizerManager? effectManager, [
    SettingsState? baseState,
  ]) async {
    final current = baseState ?? state;
    final replayGainModeStr =
        prefs.getString(_keyReplayGainMode) ?? ReplayGainMode.off.name;
    final replayGainMode = ReplayGainMode.values.firstWhere(
      (e) => e.name == replayGainModeStr,
      orElse: () => ReplayGainMode.off,
    );
    final replayGainPreampWithRgRaw =
        prefs.getDouble(_keyReplayGainPreampWithRg) ?? 0.0;
    final replayGainPreampWithoutRgRaw =
        prefs.getDouble(_keyReplayGainPreampWithoutRg) ?? -3.0;
    final replayGainPreampWithRg = replayGainPreampWithRgRaw.isFinite
        ? replayGainPreampWithRgRaw.clamp(-12.0, 12.0)
        : 0.0;
    final replayGainPreampWithoutRg = replayGainPreampWithoutRgRaw.isFinite
        ? replayGainPreampWithoutRgRaw.clamp(-12.0, 12.0)
        : -3.0;

    // Max-quality first launch: BT Hi-Res defaults ON and DSD prefers DoP. Each
    // is gated by the native probe, so an incapable route degrades instead of
    // breaking. Bit-Perfect/Strict stay opt-in (see SettingsState).
    final strictBitPerfectLoaded =
        prefs.getBool(PrefsKeys.strictBitPerfect) ?? false;
    _preStrictBypass = prefs.containsKey(PrefsKeys.preStrictBypass)
        ? prefs.getBool(PrefsKeys.preStrictBypass)
        : null;
    _preStrictFollowRate = prefs.containsKey(PrefsKeys.preStrictFollowRate)
        ? prefs.getBool(PrefsKeys.preStrictFollowRate)
        : null;
    final followTrackSampleRateLoaded =
        prefs.getBool(PrefsKeys.followTrackSampleRate) ?? true;
    final dsdOutputModeLoaded = DsdOutputMode.values.firstWhere(
      (e) => e.name == (prefs.getString(PrefsKeys.dsdOutputMode) ?? 'dop'),
      orElse: () => DsdOutputMode.dop,
    );
    final experienceModeLoaded = ExperienceMode.fromName(
      prefs.getString(PrefsKeys.experienceMode),
    );

    final loadedCrossfade =
        prefs.getDouble(_keyCrossfade) ?? current.crossfadeSeconds;
    final loadedBitPerfect =
        prefs.getBool(PrefsKeys.bitPerfectOutput) ?? current.bitPerfectOutput;
    final effectiveCrossfade =
        (loadedBitPerfect && loadedCrossfade > 0.01) ? 0.0 : loadedCrossfade;
    if (effectiveCrossfade != loadedCrossfade) {
      try {
        await prefs.setDouble(_keyCrossfade, effectiveCrossfade);
      } catch (e, st) {
        // FIX-A05: Log crossfade normalization persistence failure
        ErrorLogger.log('Failed to persist normalized crossfade setting',
            error: e, stackTrace: st, category: 'SettingsCubit');
      }
    }

    return current.copyWith(
      gaplessPlayback: (effectiveCrossfade > 0.01)
          ? false
          : (prefs.getBool(_keyGapless) ?? current.gaplessPlayback),
      crossfadeSeconds: effectiveCrossfade,
      minDurationSec: prefs.getInt(_keyMinDuration) ?? current.minDurationSec,
      autoHideSystemMedia:
          prefs.getBool(_keyAutoHideSystemMedia) ?? current.autoHideSystemMedia,
      resumeAfterInterruption: prefs.getBool(_keyResumeAfterInterruption) ??
          current.resumeAfterInterruption,
      replayGainMode: replayGainMode,
      replayGainPreampWithRg: replayGainPreampWithRg,
      replayGainPreampWithoutRg: replayGainPreampWithoutRg,
      bitPerfectOutput: strictBitPerfectLoaded
          ? true
          : (prefs.getBool(PrefsKeys.bitPerfectOutput) ??
              current.bitPerfectOutput),
      bypassDspOnBitPerfect: strictBitPerfectLoaded
          ? true
          : (prefs.getBool(PrefsKeys.bypassDspOnBitPerfect) ??
              current.bypassDspOnBitPerfect),
      strictBitPerfect: strictBitPerfectLoaded,
      followTrackSampleRate:
          strictBitPerfectLoaded ? true : followTrackSampleRateLoaded,
      dsdOutputMode: dsdOutputModeLoaded,
      experienceMode: experienceModeLoaded,
      currentOutputDevice:
          _hiResAudioService.currentOutputInfo ?? current.currentOutputDevice,
      crossfeedEnabled: effectManager?.isCrossfeedEnabled ??
          (prefs.getBool(PrefsKeys.crossfeedEnabled) ??
              current.crossfeedEnabled),
      crossfeedDelayUs: effectManager?.crossfeedDelayUs ??
          (prefs.getDouble(PrefsKeys.crossfeedDelayUs) ??
              current.crossfeedDelayUs),
      crossfeedFeedDb: effectManager?.crossfeedFeedDb ??
          (prefs.getDouble(PrefsKeys.crossfeedFeedDb) ??
              current.crossfeedFeedDb),
      limiterEnabled: effectManager?.isLimiterEnabled ??
          (prefs.getBool(PrefsKeys.lookaheadLimiterEnabled) ??
              current.limiterEnabled),
      limiterLookaheadMs: effectManager?.limiterLookaheadMs ??
          (prefs.getDouble('setting_lookahead_limiter_lookahead_ms') ??
              current.limiterLookaheadMs),
      limiterThresholdDb: effectManager?.limiterThresholdDb ??
          (prefs.getDouble(PrefsKeys.lookaheadLimiterThresholdDb) ??
              current.limiterThresholdDb),
      limiterReleaseMs: effectManager?.limiterReleaseMs ??
          (prefs.getDouble(PrefsKeys.lookaheadLimiterReleaseMs) ??
              current.limiterReleaseMs),
      reverbEnabled: effectManager?.isReverbEnabled ??
          (prefs.getBool(PrefsKeys.convolutionReverbEnabled) ??
              current.reverbEnabled),
      reverbPreset: effectManager?.reverbPreset ??
          (prefs.getInt(PrefsKeys.convolutionReverbPreset) ??
              current.reverbPreset),
      reverbWetDry: effectManager?.reverbWetDry ??
          (prefs.getDouble(PrefsKeys.convolutionReverbWetDry) ??
              current.reverbWetDry),
      stereoBalance: effectManager?.stereoBalance ??
          (prefs.getDouble(PrefsKeys.stereoBalance) ?? current.stereoBalance),
      monoMix: effectManager?.monoMix ??
          (prefs.getBool(PrefsKeys.monoMix) ?? current.monoMix),
      sincResamplerEnabled: effectManager?.isSincResamplerEnabled ??
          (prefs.getBool(PrefsKeys.sincResamplerEnabled) ??
              current.sincResamplerEnabled),
      dspPreference:
          prefs.getString(_keyDspPreference) ?? current.dspPreference,
      systemEffectsPolicy: prefs.getString(PrefsKeys.systemEffectsPolicy) ??
          current.systemEffectsPolicy,
      bluetoothLatencyOffsetMs:
          prefs.getInt(PrefsKeys.bluetoothLatencyOffsetMs) ??
              current.bluetoothLatencyOffsetMs,
      bluetoothHiResEnabled:
          prefs.getBool(PrefsKeys.bluetoothHiResEnabled) ?? true,
      hedgedResolutionEnabled:
          prefs.getBool(PrefsKeys.hedgedResolutionEnabled) ?? true,
      adaptiveQualityEnabled:
          prefs.getBool(PrefsKeys.adaptiveQualityEnabled) ?? true,
      duckingMode: prefs.getString(PrefsKeys.duckingMode) ?? 'duck',
      duckingLevel: prefs.getDouble(PrefsKeys.duckingLevel) ?? 0.3,
      multiOutputMode:
          prefs.getString(PrefsKeys.multiOutputMode) ?? 'systemDefault',
      dspSnapshotEnabled: prefs.getBool(PrefsKeys.dspSnapshotEnabled) ?? true,
      silenceSkipSensitivity:
          prefs.getInt(PrefsKeys.silenceSkipSensitivity) ?? 0,
      sessionLogEnabled:
          prefs.getBool(PrefsKeys.audioSessionLogEnabled) ?? true,
      outputFormatNegotiationEnabled:
          prefs.getBool(PrefsKeys.outputFormatNegotiationEnabled) ?? true,
      floatOutputEnabled: strictBitPerfectLoaded ||
          (prefs.getBool(PrefsKeys.floatOutputEnabled) ?? true),
      aaudioOutputEnabled:
          prefs.getBool(PrefsKeys.aaudioOutputEnabled) ?? false,
      dvcEnabled: prefs.getBool(PrefsKeys.dvcEnabled) ?? false,
      usbHardwareVolumeEnabled:
          prefs.getBool(PrefsKeys.usbHardwareVolumeEnabled) ?? false,
      aaudioPreferExclusive:
          prefs.getBool(PrefsKeys.aaudioPreferExclusive) ?? true,
      // 120 ms prevents exclusive-mode XRuns on hi-res PCM while staying within
      // a single AudioTrack prefill; 150 ms+ remains configurable for Bluetooth.
      aaudioTargetBufferMs: prefs.getInt(PrefsKeys.aaudioTargetBufferMs) ?? 120,
      sincResamplerQuality: prefs.getInt(PrefsKeys.sincResamplerQuality) ?? 3,
      bpmSyncCrossfadeEnabled:
          prefs.getBool(PrefsKeys.bpmSyncCrossfadeEnabled) ?? false,
      automixEnabled: prefs.getBool(PrefsKeys.automixEnabled) ?? false,
    );
  }

  SettingsState _loadNetworkPrefs(SharedPreferences prefs,
      [SettingsState? baseState]) {
    final current = baseState ?? state;
    final streamingQualityStr =
        prefs.getString(_keyStreamingQuality) ?? YtmAudioQuality.high.name;
    final streamingQuality = YtmAudioQuality.values.firstWhere(
      (e) => e.name == streamingQualityStr,
      orElse: () => YtmAudioQuality.high,
    );

    final downloadQualityStr =
        prefs.getString(_keyDownloadQuality) ?? YtmAudioQuality.high.name;
    final downloadQuality = YtmAudioQuality.values.firstWhere(
      (e) => e.name == downloadQualityStr,
      orElse: () => YtmAudioQuality.high,
    );

    return current.copyWith(
      streamingQuality: streamingQuality,
      downloadQuality: downloadQuality,
      wifiOnlyMode: prefs.getBool(_keyWifiOnlyMode) ?? current.wifiOnlyMode,
      offlineOnlyMode:
          prefs.getBool(_keyOfflineOnlyMode) ?? current.offlineOnlyMode,
    );
  }

  Future<({SettingsState state, String proxyPassword})> _loadProxyPrefs(
    SharedPreferences prefs,
    String initialPassword, [
    SettingsState? baseState,
  ]) async {
    final current = baseState ?? state;
    String proxyPassword = initialPassword;

    // Migration verification for proxy password protected by _migrationMutex
    await _migrationMutex.protect(() async {
      if (prefs.containsKey(_keyProxyPassword) && proxyPassword.isEmpty) {
        final legacyPass = prefs.getString(_keyProxyPassword) ?? '';
        if (legacyPass.isNotEmpty) {
          try {
            await _secureStorage.write(
              key: _keyProxyPasswordSecure,
              value: legacyPass,
            );
            final verify = await _secureStorage.read(
              key: _keyProxyPasswordSecure,
            );
            if (verify == legacyPass) {
              await prefs.remove(_keyProxyPassword);
              proxyPassword = legacyPass;
            } else {
              ErrorLogger.log(
                'Secure storage migration mismatch for proxy password',
                category: 'SettingsCubit',
              );
              proxyPassword = legacyPass;
            }
          } catch (e) {
            proxyPassword = legacyPass;
          }
        }
      }
    });

    final proxyTypeStr =
        prefs.getString(_keyProxyType) ?? AppProxyType.http.name;
    final proxyType = AppProxyType.values.firstWhere(
      (e) => e.name == proxyTypeStr,
      orElse: () => AppProxyType.http,
    );
    final proxyHost = prefs.getString(_keyProxyHost) ?? '';
    final proxyPortRaw = prefs.getInt(_keyProxyPort) ?? 8080;
    final proxyPort = proxyPortRaw.clamp(1, 65535);
    final proxyUsername = prefs.getString(_keyProxyUsername) ?? '';

    // Remote yt-dlp backend was removed: purge any legacy backend prefs so
    // upgraded installs don't carry stale configuration forward. Keep the
    // secure-storage delete independent so its failure (e.g. no keystore)
    // can never block the SharedPreferences cleanup.
    try {
      await _secureStorage.delete(key: 'xdm_backend_token_secure');
    } catch (e, st) {
      ErrorLogger.log('Failed to purge legacy secure backend token',
          error: e, stackTrace: st, category: 'Settings');
    }
    try {
      await prefs.remove(PrefsKeys.ytdlpBackendToken);
      await prefs.remove(PrefsKeys.ytdlpBackendEnabled);
      await prefs.remove(PrefsKeys.ytdlpBackendUrl);
      await prefs.remove(PrefsKeys.extractorEngine);
      await prefs.remove(PrefsKeys.syncCookiesToBackend);
    } catch (e, st) {
      ErrorLogger.log('Failed to purge legacy yt-dlp prefs',
          error: e, stackTrace: st, category: 'Settings');
    }

    final proxyBypassHosts =
        prefs.getString(_keyProxyBypassHosts) ?? 'localhost, 127.0.0.1';

    List<ProxyEntry> proxyList = [];
    final proxyListRaw = prefs.getString(_keyProxyList);
    if (proxyListRaw != null && proxyListRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(proxyListRaw) as List<dynamic>;
        final maps = decoded.cast<Map<String, dynamic>>();
        final secrets = await _readProxyPoolSecrets();

        // Builds before the credential split wrote pool passwords straight
        // into this JSON. Harvest them so the re-save below can move them
        // into secure storage and strip them from prefs.
        var hadPlaintext = false;
        for (final map in maps) {
          final legacy = map['password'] as String?;
          final id = map['id'] as String?;
          if (legacy != null && legacy.isNotEmpty && id != null) {
            hadPlaintext = true;
            secrets.putIfAbsent(id, () => legacy);
          }
        }

        proxyList = maps
            .map(ProxyEntry.fromMap)
            .map(
              (e) => secrets.containsKey(e.id)
                  ? e.copyWith(password: secrets[e.id])
                  : e,
            )
            .where((e) => e.isValid)
            .toList();

        if (hadPlaintext) {
          await _saveProxyList(proxyList);
        }
      } catch (e, st) {
        // FIX-A05: Log proxy list decode failure
        ErrorLogger.log('Failed to decode proxy list from preferences',
            error: e, stackTrace: st, category: 'SettingsCubit');
      }
    }

    final proxyEnabled = prefs.getBool(_keyProxyEnabled) ?? false;

    final updatedState = current.copyWith(
      proxyEnabled: proxyEnabled,
      proxyType: proxyType,
      proxyHost: proxyHost,
      proxyPort: proxyPort,
      proxyUsername: proxyUsername,
      hasProxyPassword: proxyPassword.isNotEmpty,
      proxyBypassHosts: proxyBypassHosts,
      proxyList: proxyList,
    );

    return (state: updatedState, proxyPassword: proxyPassword);
  }

  Future<void> _loadPreferences() async {
    final gen = ++_loadPreferencesGen;
    await _loadMutex.protect(() async {
      if (isClosed || gen != _loadPreferencesGen) {
        _markPrefsLoaded();
        return;
      }
      // FIX-H07 / B-07: Snapshot state before await and preserve dirty fields
      final preLoadState = state;
      final SharedPreferences prefs;
      try {
        prefs = await getPrefs();
      } catch (e, st) {
        ErrorLogger.log('Failed to get SharedPreferences',
            error: e, stackTrace: st, category: 'Settings');
        _markPrefsLoaded();
        return;
      }
      String proxyPassword = '';
      try {
        proxyPassword = (await _safeSecureRead(_keyProxyPasswordSecure)) ?? '';
      } catch (e, st) {
        ErrorLogger.log('Failed to read proxy password from secure storage',
            error: e, stackTrace: st, category: 'Settings');
      }

      if (isClosed || gen != _loadPreferencesGen) {
        _markPrefsLoaded();
        return;
      }

      try {
        var runningState = preLoadState;

        // FIX-H01: Load preferences in modular chunks with error isolation.
        try {
          runningState = _loadThemePrefs(prefs, runningState);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to load theme preferences',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }

        final effectManager = getIt.isRegistered<EqualizerManager>()
            ? getIt<EqualizerManager>()
            : null;
        try {
          runningState =
              await _loadAudioPrefs(prefs, effectManager, runningState);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to load audio preferences',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }

        try {
          runningState = _loadNetworkPrefs(prefs, runningState);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to load network preferences',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }

        try {
          final proxyLoaded =
              await _loadProxyPrefs(prefs, proxyPassword, runningState);
          runningState = proxyLoaded.state;
          if (!_dirtyFields.contains('proxy')) {
            _proxyPassword = proxyLoaded.proxyPassword;
            _proxyPasswordLoaded = true;
          }
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to load proxy preferences',
            error: e,
            stackTrace: st,
            category: 'SettingsCubit',
          );
        }

        // FIX-H07: Edits made while this load was in flight must win over the
        // on-disk snapshot, otherwise the user's changes silently revert.
        final previous = state;
        final reconciledDirty = Set<String>.from(_dirtyFields);
        var loadedState = runningState;
        if (reconciledDirty.contains('proxy')) {
          loadedState = loadedState.copyWith(
            proxyEnabled: previous.proxyEnabled,
            proxyType: previous.proxyType,
            proxyHost: previous.proxyHost,
            proxyPort: previous.proxyPort,
            proxyUsername: previous.proxyUsername,
            hasProxyPassword: previous.hasProxyPassword,
            proxyBypassHosts: previous.proxyBypassHosts,
            proxyList: previous.proxyList,
          );
        }
        if (reconciledDirty.contains('proxyList')) {
          loadedState = loadedState.copyWith(proxyList: previous.proxyList);
        }
        if (reconciledDirty.contains('themeMode')) {
          loadedState = loadedState.copyWith(themeMode: previous.themeMode);
        }
        if (reconciledDirty.contains('visualDensityMode')) {
          loadedState = loadedState.copyWith(
              visualDensityMode: previous.visualDensityMode);
        }
        if (reconciledDirty.contains('customAccentColorValue')) {
          loadedState = loadedState.copyWith(
              customAccentColorValue: previous.customAccentColorValue);
        }
        if (reconciledDirty.contains('themeColorSource')) {
          loadedState =
              loadedState.copyWith(themeColorSource: previous.themeColorSource);
        }
        if (reconciledDirty.contains('gaplessPlayback')) {
          loadedState =
              loadedState.copyWith(gaplessPlayback: previous.gaplessPlayback);
        }
        if (reconciledDirty.contains('crossfadeSeconds')) {
          loadedState =
              loadedState.copyWith(crossfadeSeconds: previous.crossfadeSeconds);
        }
        if (reconciledDirty.contains('minDurationSec')) {
          loadedState =
              loadedState.copyWith(minDurationSec: previous.minDurationSec);
        }
        if (reconciledDirty.contains('autoHideSystemMedia')) {
          loadedState = loadedState.copyWith(
              autoHideSystemMedia: previous.autoHideSystemMedia);
        }
        if (reconciledDirty.contains('resumeAfterInterruption')) {
          loadedState = loadedState.copyWith(
              resumeAfterInterruption: previous.resumeAfterInterruption);
        }
        if (reconciledDirty.contains('waveformSeekBarEnabled')) {
          loadedState = loadedState.copyWith(
              waveformSeekBarEnabled: previous.waveformSeekBarEnabled);
        }
        if (reconciledDirty.contains('canvasEnabled')) {
          loadedState =
              loadedState.copyWith(canvasEnabled: previous.canvasEnabled);
        }
        if (reconciledDirty.contains('canvasAsBackdrop')) {
          loadedState =
              loadedState.copyWith(canvasAsBackdrop: previous.canvasAsBackdrop);
        }
        if (reconciledDirty.contains('autoThemeByTime')) {
          loadedState =
              loadedState.copyWith(autoThemeByTime: previous.autoThemeByTime);
        }
        if (reconciledDirty.contains('highContrast')) {
          loadedState =
              loadedState.copyWith(highContrast: previous.highContrast);
        }
        if (reconciledDirty.contains('dimWhitePoint')) {
          loadedState =
              loadedState.copyWith(dimWhitePoint: previous.dimWhitePoint);
        }
        if (reconciledDirty.contains('reduceMotion')) {
          loadedState =
              loadedState.copyWith(reduceMotion: previous.reduceMotion);
        }
        if (reconciledDirty.contains('hapticsEnabled')) {
          loadedState =
              loadedState.copyWith(hapticsEnabled: previous.hapticsEnabled);
        }
        if (reconciledDirty.contains('liquidGlassTint')) {
          loadedState =
              loadedState.copyWith(liquidGlassTint: previous.liquidGlassTint);
        }
        if (reconciledDirty.contains('disableBlur')) {
          loadedState = loadedState.copyWith(disableBlur: previous.disableBlur);
        }
        AppBlur.setDisabled(loadedState.disableBlur);
        if (reconciledDirty.contains('languageCode')) {
          loadedState =
              loadedState.copyWith(languageCode: previous.languageCode);
        }
        if (reconciledDirty.contains('customThemeRadius')) {
          loadedState = loadedState.copyWith(
              customThemeRadius: previous.customThemeRadius);
        }
        if (reconciledDirty.contains('customThemeGlow')) {
          loadedState =
              loadedState.copyWith(customThemeGlow: previous.customThemeGlow);
        }
        if (reconciledDirty.contains('playerThemeMode')) {
          loadedState =
              loadedState.copyWith(playerThemeMode: previous.playerThemeMode);
        }
        if (reconciledDirty.contains('playerSliderStyle')) {
          loadedState = loadedState.copyWith(
              playerSliderStyle: previous.playerSliderStyle);
        }
        if (reconciledDirty.contains('appButtonStyle')) {
          loadedState =
              loadedState.copyWith(appButtonStyle: previous.appButtonStyle);
        }
        if (reconciledDirty.contains('visualizerStyle')) {
          loadedState =
              loadedState.copyWith(visualizerStyle: previous.visualizerStyle);
        }
        if (reconciledDirty.contains('miniPlayerSwipeLeft')) {
          loadedState = loadedState.copyWith(
              miniPlayerSwipeLeft: previous.miniPlayerSwipeLeft);
        }
        if (reconciledDirty.contains('miniPlayerSwipeRight')) {
          loadedState = loadedState.copyWith(
              miniPlayerSwipeRight: previous.miniPlayerSwipeRight);
        }
        if (reconciledDirty.contains('nowPlayingDoubleTap')) {
          loadedState = loadedState.copyWith(
              nowPlayingDoubleTap: previous.nowPlayingDoubleTap);
        }
        if (reconciledDirty.contains('nowPlayingArtworkSwipe')) {
          loadedState = loadedState.copyWith(
              nowPlayingArtworkSwipe: previous.nowPlayingArtworkSwipe);
        }
        if (reconciledDirty.contains('streamingQuality')) {
          loadedState =
              loadedState.copyWith(streamingQuality: previous.streamingQuality);
        }
        if (reconciledDirty.contains('downloadQuality')) {
          loadedState =
              loadedState.copyWith(downloadQuality: previous.downloadQuality);
        }
        if (reconciledDirty.contains('wifiOnlyMode')) {
          loadedState =
              loadedState.copyWith(wifiOnlyMode: previous.wifiOnlyMode);
        }
        if (reconciledDirty.contains('offlineOnlyMode')) {
          loadedState =
              loadedState.copyWith(offlineOnlyMode: previous.offlineOnlyMode);
        }
        if (reconciledDirty.contains('experienceMode')) {
          loadedState =
              loadedState.copyWith(experienceMode: previous.experienceMode);
        }
        if (reconciledDirty.contains('strictBitPerfect')) {
          loadedState =
              loadedState.copyWith(strictBitPerfect: previous.strictBitPerfect);
        }
        if (reconciledDirty.contains('bitPerfectOutput')) {
          loadedState =
              loadedState.copyWith(bitPerfectOutput: previous.bitPerfectOutput);
        }
        if (reconciledDirty.contains('bypassDspOnBitPerfect')) {
          loadedState = loadedState.copyWith(
              bypassDspOnBitPerfect: previous.bypassDspOnBitPerfect);
        }
        if (reconciledDirty.contains('followTrackSampleRate')) {
          loadedState = loadedState.copyWith(
              followTrackSampleRate: previous.followTrackSampleRate);
        }
        if (reconciledDirty.contains('dsdOutputMode')) {
          loadedState =
              loadedState.copyWith(dsdOutputMode: previous.dsdOutputMode);
        }
        if (reconciledDirty.contains('multiOutputMode')) {
          loadedState =
              loadedState.copyWith(multiOutputMode: previous.multiOutputMode);
        }
        if (reconciledDirty.contains('replayGainMode')) {
          loadedState =
              loadedState.copyWith(replayGainMode: previous.replayGainMode);
        }
        if (reconciledDirty.contains('replayGainPreampWithRg')) {
          loadedState = loadedState.copyWith(
              replayGainPreampWithRg: previous.replayGainPreampWithRg);
        }
        if (reconciledDirty.contains('replayGainPreampWithoutRg')) {
          loadedState = loadedState.copyWith(
              replayGainPreampWithoutRg: previous.replayGainPreampWithoutRg);
        }
        if (reconciledDirty.contains('dspPreference')) {
          loadedState =
              loadedState.copyWith(dspPreference: previous.dspPreference);
        }
        if (reconciledDirty.contains('systemEffectsPolicy')) {
          loadedState = loadedState.copyWith(
              systemEffectsPolicy: previous.systemEffectsPolicy);
        }
        if (reconciledDirty.contains('bluetoothLatencyOffsetMs')) {
          loadedState = loadedState.copyWith(
              bluetoothLatencyOffsetMs: previous.bluetoothLatencyOffsetMs);
        }
        if (reconciledDirty.contains('bluetoothHiResEnabled')) {
          loadedState = loadedState.copyWith(
              bluetoothHiResEnabled: previous.bluetoothHiResEnabled);
        }
        if (reconciledDirty.contains('hedgedResolutionEnabled')) {
          loadedState = loadedState.copyWith(
              hedgedResolutionEnabled: previous.hedgedResolutionEnabled);
        }
        if (reconciledDirty.contains('adaptiveQualityEnabled')) {
          loadedState = loadedState.copyWith(
              adaptiveQualityEnabled: previous.adaptiveQualityEnabled);
        }
        if (reconciledDirty.contains('duckingMode')) {
          loadedState = loadedState.copyWith(duckingMode: previous.duckingMode);
        }
        if (reconciledDirty.contains('duckingLevel')) {
          loadedState =
              loadedState.copyWith(duckingLevel: previous.duckingLevel);
        }
        if (reconciledDirty.contains('dspSnapshotEnabled')) {
          loadedState = loadedState.copyWith(
              dspSnapshotEnabled: previous.dspSnapshotEnabled);
        }
        if (reconciledDirty.contains('silenceSkipSensitivity')) {
          loadedState = loadedState.copyWith(
              silenceSkipSensitivity: previous.silenceSkipSensitivity);
        }
        if (reconciledDirty.contains('sessionLogEnabled')) {
          loadedState = loadedState.copyWith(
              sessionLogEnabled: previous.sessionLogEnabled);
        }
        if (reconciledDirty.contains('outputFormatNegotiationEnabled')) {
          loadedState = loadedState.copyWith(
              outputFormatNegotiationEnabled:
                  previous.outputFormatNegotiationEnabled);
        }
        if (reconciledDirty.contains('floatOutputEnabled')) {
          loadedState = loadedState.copyWith(
              floatOutputEnabled: previous.floatOutputEnabled);
        }
        if (reconciledDirty.contains('aaudioOutputEnabled')) {
          loadedState = loadedState.copyWith(
              aaudioOutputEnabled: previous.aaudioOutputEnabled);
        }
        if (reconciledDirty.contains('dvcEnabled')) {
          loadedState = loadedState.copyWith(dvcEnabled: previous.dvcEnabled);
        }
        if (reconciledDirty.contains('usbHardwareVolumeEnabled')) {
          loadedState = loadedState.copyWith(
              usbHardwareVolumeEnabled: previous.usbHardwareVolumeEnabled);
        }
        if (reconciledDirty.contains('aaudioPreferExclusive')) {
          loadedState = loadedState.copyWith(
              aaudioPreferExclusive: previous.aaudioPreferExclusive);
        }
        if (reconciledDirty.contains('aaudioTargetBufferMs')) {
          loadedState = loadedState.copyWith(
              aaudioTargetBufferMs: previous.aaudioTargetBufferMs);
        }
        if (reconciledDirty.contains('sincResamplerQuality')) {
          loadedState = loadedState.copyWith(
              sincResamplerQuality: previous.sincResamplerQuality);
        }
        if (reconciledDirty.contains('bpmSyncCrossfadeEnabled')) {
          loadedState = loadedState.copyWith(
              bpmSyncCrossfadeEnabled: previous.bpmSyncCrossfadeEnabled);
        }
        if (reconciledDirty.contains('automixEnabled')) {
          loadedState =
              loadedState.copyWith(automixEnabled: previous.automixEnabled);
        }
        if (reconciledDirty.contains('limiterEnabled')) {
          loadedState =
              loadedState.copyWith(limiterEnabled: previous.limiterEnabled);
        }
        if (reconciledDirty.contains('limiterLookaheadMs')) {
          loadedState = loadedState.copyWith(
              limiterLookaheadMs: previous.limiterLookaheadMs);
        }
        if (reconciledDirty.contains('limiterThresholdDb')) {
          loadedState = loadedState.copyWith(
              limiterThresholdDb: previous.limiterThresholdDb);
        }
        if (reconciledDirty.contains('limiterReleaseMs')) {
          loadedState =
              loadedState.copyWith(limiterReleaseMs: previous.limiterReleaseMs);
        }

        // Emit before the platform round-trips below: main.dart drives themeMode,
        // accent and locale from this state, so deferring it renders the default
        // theme and locale for as long as the native calls take. Defer enabling
        // bitPerfectOutput / strictBitPerfect until the active output route is
        // verified to be a USB DAC so speakers/BT boots never flash Bit-Perfect ON.
        if (isClosed || gen != _loadPreferencesGen) {
          _markPrefsLoaded();
          return;
        }
        final requestedBitPerfect = loadedState.bitPerfectOutput;
        final requestedStrictBitPerfect = loadedState.strictBitPerfect;
        safeEmit(requestedBitPerfect
            ? loadedState.copyWith(
                bitPerfectOutput: false,
                strictBitPerfect: false,
              )
            : loadedState);
        PulsrHaptics.setEnabled(loadedState.hapticsEnabled);
        _dirtyFields.removeAll(reconciledDirty);

        if (getIt.isRegistered<EqualizerManager>()) {
          await getIt<EqualizerManager>()
              .setDspPreference(loadedState.dspPreference);
        } else {
          await AudioEffectsChannel()
              .setDspPreference(loadedState.dspPreference);
        }
        try {
          final status = await AudioEffectsChannel().setSystemEffectsPolicy(
            loadedState.systemEffectsPolicy,
            isHiResOrBitPerfect: requestedBitPerfect,
          );
          safeEmit(state.copyWith(systemEffectsStatus: status));
        } catch (e, st) {
          ErrorLogger.log('Failed to apply system effects policy on load',
              error: e, stackTrace: st, category: 'Settings');
        }
        if (requestedStrictBitPerfect || requestedBitPerfect) {
          await setFloatOutputEnabled(true);
        }
        // A saved Bit-Perfect choice outlives this boot even when no DAC is
        // attached: the runtime transport below may stay off, but the intent is
        // what the route handler re-arms from when a USB DAC appears.
        _bitPerfectPreferred = requestedStrictBitPerfect || requestedBitPerfect;
        if (requestedBitPerfect) {
          // Resolve the current route before touching exclusive output. A
          // merely attached DAC must not steal a Bluetooth/speaker session;
          // on an unknown route the saved preference stays off.
          await refreshOutputDevice();
          if (state.currentOutputDevice?.isUsbDac != true) {
            // Boot without a DAC only leaves the runtime transport off. The
            // saved keys are the user's choice, not this boot's outcome, so
            // they stay for the next USB attach (and the next launch).
            loadedState = loadedState.copyWith(
              bitPerfectOutput: false,
              strictBitPerfect: false,
            );
            if (state.bitPerfectOutput || state.strictBitPerfect) {
              safeEmit(state.copyWith(
                  bitPerfectOutput: false, strictBitPerfect: false));
            }
          } else {
            await _disarmTapSrcRate();
            if (!state.aaudioOutputEnabled) {
              await UsbExclusiveService().getStatus();
            }
            final song = getIt.isRegistered<PulsrAudioHandler>()
                ? getIt<PulsrAudioHandler>().currentSong
                : null;
            final sourceBlock = AudioConflicts.bitPerfectSourceBlockedReason(
              path: song?.path,
              codec: song?.codec,
              bitDepth: effectiveSourceBitDepth(
                tagged: song?.bitDepth ?? 0,
                decoded: state.currentOutputDevice?.decodedBitDepth ?? 0,
              ),
              isRadio: song?.source == SongSource.radio,
              integer32DirectUsbEligible: _integer32DirectUsbEligible,
              requireConfirmedCodec: requestedStrictBitPerfect && song != null,
            );
            final effectiveRate = effectiveSourceSampleRate(
              tagged: song?.sampleRate ?? 0,
              decoded: state.currentOutputDevice?.decodedSampleRate ?? 0,
            );
            final unknownRate = requestedStrictBitPerfect &&
                song != null &&
                (effectiveRate <= 0 ||
                    !HiResAudioService.validTargetSampleRates
                        .contains(effectiveRate));
            if (sourceBlock != null || unknownRate) {
              await _rollbackBitPerfectEnable(
                  sourceBlock ?? 'Source sample rate is unconfirmed.');
              loadedState = state;
            } else {
              final applied = !_currentSourceNeedsRawInteger &&
                  await _hiResAudioService.setBitPerfectMode(true);
              if (applied) {
                safeEmit(state.copyWith(
                  bitPerfectOutput: true,
                  strictBitPerfect: requestedStrictBitPerfect,
                ));
              } else {
                // Same fallback as the manual toggle: DACs without platform
                // exclusive mixer attributes can still run Pulsr's direct USB sink.
                final direct = await _tryStartDirectUsbStreaming(
                    strict: requestedStrictBitPerfect);
                if (direct) {
                  safeEmit(state.copyWith(
                    bitPerfectOutput: true,
                    strictBitPerfect: requestedStrictBitPerfect,
                  ));
                } else {
                  // An unconfirmed start may still be holding the isochronous
                  // endpoint. Clearing the preference while it lives would
                  // orphan the stream, so keep the mode on unless teardown is
                  // actually confirmed.
                  final stillClaimed = _bitPerfectViaDirectStream &&
                      !await _stopDirectUsbStreaming();
                  if (stillClaimed) {
                    safeEmit(state.copyWith(
                      bitPerfectOutput: true,
                      strictBitPerfect: requestedStrictBitPerfect,
                      error: uiError(
                          'The USB stream could not be confirmed or released. '
                          'Bit-Perfect stays enabled; turn it off to release the DAC.'),
                    ));
                  } else {
                    await prefs.setBool(PrefsKeys.bitPerfectOutput, false);
                    await prefs.setBool(PrefsKeys.strictBitPerfect, false);
                    loadedState = loadedState.copyWith(
                      bitPerfectOutput: false,
                      strictBitPerfect: false,
                    );
                    if (state.bitPerfectOutput || state.strictBitPerfect) {
                      safeEmit(state.copyWith(
                          bitPerfectOutput: false, strictBitPerfect: false));
                    }
                  }
                }
              }
            }
          }
        }
        // MQA hook wiring (orphan 20-01): the decoder hook previously defaulted
        // ON with no owner; the preference now owns it.
        await loadMqaDecodingPreference();
        try {
          // Re-assert the DSP-bypass policy at boot: without this the Kotlin
          // effects plugin keeps its default (bypass off) after a restart and
          // the saved bit-perfect conflict rule is not enforced this session.
          await _pushBitPerfectBypass(
            state.bitPerfectOutput &&
                (state.bypassDspOnBitPerfect || state.strictBitPerfect),
            expectedUsbRoute: state.currentOutputDevice?.isUsbDac == true ||
                _bitPerfectViaDirectStream,
          );
          if (state.bitPerfectOutput &&
              getIt.isRegistered<PulsrAudioHandler>()) {
            await getIt<PulsrAudioHandler>().reconfigurePlaybackSink();
          }
        } catch (e, st) {
          ErrorLogger.log('Failed to restore native bit-perfect bypass',
              error: e, stackTrace: st, category: 'SettingsCubit');
          if (loadedState.bitPerfectOutput) {
            await _rollbackBitPerfectEnable(
                'Failed to restore native bit-perfect bypass.');
            loadedState = state;
          }
        }
        final savedSampleRate = prefs.getInt('target_output_sample_rate') ?? 0;
        final savedBitDepth = prefs.getInt('target_output_bit_depth') ?? 0;
        if (!state.strictBitPerfect &&
            !state.followTrackSampleRate &&
            !_bitPerfectViaDirectStream &&
            (savedSampleRate > 0 || savedBitDepth > 0)) {
          await _hiResAudioService.setTargetOutputFormat(
            sampleRate: savedSampleRate,
            bitDepth: savedBitDepth,
          );
        }
        await refreshOutputDevice();
        // FIX-E01 / M8: Wrap _syncProxySettings in try/catch so native proxy failure doesn't abort settings load
        try {
          await _syncProxySettings(activeProxyConfig);
        } catch (e, st) {
          ErrorLogger.log('Failed to sync proxy settings',
              error: e, stackTrace: st, category: 'Settings');
        }
        // Resume scheduled theming across restarts only when the user opted in.
        _themeScheduleController?.start();
      } catch (e, st) {
        ErrorLogger.log(
          'Failed to load settings preferences from SharedPreferences',
          error: e,
          stackTrace: st,
          category: 'SettingsCubit',
        );
      } finally {
        _markPrefsLoaded();
      }
    });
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
    final result = _applyCrossfadePreview(seconds);
    if (result.blocked) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyCrossfade, result.clamped);
    if (result.clearedGapless) {
      await prefs.setBool(_keyGapless, false);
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
