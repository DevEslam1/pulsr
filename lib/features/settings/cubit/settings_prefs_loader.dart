part of 'settings_cubit.dart';

/// Preference hydration helpers extracted from [SettingsCubit] to keep the
/// core cubit focused on state lifecycle and public mutators.
extension SettingsPrefsLoader on SettingsCubit {
  // FIX-H01: Modularized preferences loaders with isolated try-catch blocks.

  SettingsState _loadThemePrefs(SharedPreferences prefs,
      [SettingsState? baseState]) {
    final current = baseState ?? state;
    final themeModeStr =
        prefs.getString(SettingsCubit._keyThemeMode) ?? AppThemeMode.dark.name;
    final themeMode = AppThemeMode.values.firstWhere(
      (e) => e.name == themeModeStr,
      orElse: () => AppThemeMode.dark,
    );
    final visualDensityStr = prefs.getString(PrefsKeys.visualDensityMode);
    final visualDensityMode = VisualDensityMode.values.firstWhere(
      (e) => e.name == visualDensityStr,
      orElse: () => VisualDensityMode.comfortable,
    );
    // Default to AppColors.customAccents.first (Pulsr Crimson 0xFFE11D48)
    // instead of legacy 0xFF9B9EF5 lavender not present in customAccents.
    final customAccentValue =
        prefs.getInt(SettingsCubit._keyCustomAccent) ?? 0xFFE11D48;

    final rawPlayerThemeStr =
        prefs.getString(SettingsCubit._keyPlayerThemeMode);
    final playerThemeMode = PlayerThemeMode.fromName(rawPlayerThemeStr);
    if (rawPlayerThemeStr != null &&
        rawPlayerThemeStr != playerThemeMode.name) {
      unawaited(prefs.setString(
          SettingsCubit._keyPlayerThemeMode, playerThemeMode.name));
    }
    final playerSliderStyleStr =
        prefs.getString(SettingsCubit._keyPlayerSliderStyle);
    final playerSliderStyle = PlayerSliderStyle.values.firstWhere(
      (e) => e.name == playerSliderStyleStr,
      orElse: () => PlayerSliderStyle.capsule,
    );
    final appButtonStyleStr = prefs.getString(SettingsCubit._keyAppButtonStyle);
    final appButtonStyle = AppButtonStyle.values.firstWhere(
      (e) => e.name == appButtonStyleStr,
      orElse: () => AppButtonStyle.rectangular,
    );

    final visualizerStyleStr =
        prefs.getString(SettingsCubit._keyVisualizerStyle) ??
            VisualizerStyle.off.name;
    final visualizerStyle = VisualizerStyle.values.firstWhere(
      (e) => e.name == visualizerStyleStr,
      orElse: () => VisualizerStyle.off,
    );

    final miniPlayerSwipeLeftStr =
        prefs.getString(SettingsCubit._keyMiniPlayerSwipeLeft) ??
            MiniPlayerSwipeAction.next.name;
    final miniPlayerSwipeLeft = MiniPlayerSwipeAction.values.firstWhere(
      (e) => e.name == miniPlayerSwipeLeftStr,
      orElse: () => MiniPlayerSwipeAction.next,
    );

    final miniPlayerSwipeRightStr =
        prefs.getString(SettingsCubit._keyMiniPlayerSwipeRight) ??
            MiniPlayerSwipeAction.prev.name;
    final miniPlayerSwipeRight = MiniPlayerSwipeAction.values.firstWhere(
      (e) => e.name == miniPlayerSwipeRightStr,
      orElse: () => MiniPlayerSwipeAction.prev,
    );

    final nowPlayingDoubleTapStr =
        prefs.getString(SettingsCubit._keyNowPlayingDoubleTap) ??
            NowPlayingDoubleTapAction.toggleFavorite.name;
    final nowPlayingDoubleTap = NowPlayingDoubleTapAction.values.firstWhere(
      (e) => e.name == nowPlayingDoubleTapStr,
      orElse: () => NowPlayingDoubleTapAction.toggleFavorite,
    );

    final nowPlayingArtworkSwipeStr =
        prefs.getString(SettingsCubit._keyNowPlayingArtworkSwipe) ??
            NowPlayingArtworkSwipeAction.nextPrev.name;
    final nowPlayingArtworkSwipe =
        NowPlayingArtworkSwipeAction.values.firstWhere(
      (e) => e.name == nowPlayingArtworkSwipeStr,
      orElse: () => NowPlayingArtworkSwipeAction.nextPrev,
    );

    final ThemeColorSource themeColorSource;
    final sourceStr = prefs.getString(SettingsCubit._keyThemeColorSource);
    if (sourceStr != null) {
      themeColorSource = ThemeColorSource.values.firstWhere(
        (e) => e.name == sourceStr,
        orElse: () => ThemeColorSource.artwork,
      );
    } else if (prefs.containsKey(SettingsCubit._keyDynamicTheme)) {
      themeColorSource = (prefs.getBool(SettingsCubit._keyDynamicTheme) ?? true)
          ? ThemeColorSource.artwork
          : ThemeColorSource.custom;
    } else {
      themeColorSource = ThemeColorSource.artwork;
    }

    return current.copyWith(
      themeMode: themeMode,
      visualDensityMode: visualDensityMode,
      autoThemeByTime: prefs.getBool(SettingsCubit._keyAutoThemeByTime) ??
          current.autoThemeByTime,
      highContrast:
          prefs.getBool(SettingsCubit._keyHighContrast) ?? current.highContrast,
      dimWhitePoint: prefs.getBool(SettingsCubit._keyDimWhitePoint) ??
          current.dimWhitePoint,
      reduceMotion:
          prefs.getBool('setting_reduce_motion') ?? current.reduceMotion,
      hapticsEnabled:
          prefs.getBool(PrefsKeys.hapticsEnabled) ?? current.hapticsEnabled,
      liquidGlassTint: prefs.getDouble(SettingsCubit._keyLiquidGlassTint) ??
          current.liquidGlassTint,
      disableBlur: prefs.getBool(PrefsKeys.disableBlur) ?? current.disableBlur,
      languageCode: prefs.getString(SettingsCubit._keyLanguageCode) ??
          current.languageCode,
      customAccentColorValue: customAccentValue,
      customThemeRadius: prefs.getDouble(SettingsCubit._keyCustomThemeRadius) ??
          current.customThemeRadius,
      customThemeGlow: prefs.getBool(SettingsCubit._keyCustomThemeGlow) ??
          current.customThemeGlow,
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
          prefs.getBool(SettingsCubit._keyWaveformSeekBar) ??
              current.waveformSeekBarEnabled,
      canvasEnabled: prefs.getBool(SettingsCubit._keyCanvasEnabled) ??
          current.canvasEnabled,
      canvasAsBackdrop: prefs.getBool(SettingsCubit._keyCanvasAsBackdrop) ??
          current.canvasAsBackdrop,
    );
  }

  Future<SettingsState> _loadAudioPrefs(
    SharedPreferences prefs,
    EqualizerManager? effectManager, [
    SettingsState? baseState,
  ]) async {
    final current = baseState ?? state;
    final replayGainModeStr =
        prefs.getString(SettingsCubit._keyReplayGainMode) ??
            ReplayGainMode.off.name;
    final replayGainMode = ReplayGainMode.values.firstWhere(
      (e) => e.name == replayGainModeStr,
      orElse: () => ReplayGainMode.off,
    );
    final replayGainPreampWithRgRaw =
        prefs.getDouble(SettingsCubit._keyReplayGainPreampWithRg) ?? 0.0;
    final replayGainPreampWithoutRgRaw =
        prefs.getDouble(SettingsCubit._keyReplayGainPreampWithoutRg) ?? -3.0;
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

    final loadedCrossfade = prefs.getDouble(SettingsCubit._keyCrossfade) ??
        current.crossfadeSeconds;
    final loadedBitPerfect =
        prefs.getBool(PrefsKeys.bitPerfectOutput) ?? current.bitPerfectOutput;
    final effectiveCrossfade =
        (loadedBitPerfect && loadedCrossfade > 0.01) ? 0.0 : loadedCrossfade;
    if (effectiveCrossfade != loadedCrossfade) {
      try {
        await prefs.setDouble(SettingsCubit._keyCrossfade, effectiveCrossfade);
      } catch (e, st) {
        // FIX-A05: Log crossfade normalization persistence failure
        ErrorLogger.log('Failed to persist normalized crossfade setting',
            error: e, stackTrace: st, category: 'SettingsCubit');
      }
    }

    return current.copyWith(
      gaplessPlayback: (effectiveCrossfade > 0.01)
          ? false
          : (prefs.getBool(SettingsCubit._keyGapless) ??
              current.gaplessPlayback),
      crossfadeSeconds: effectiveCrossfade,
      minDurationSec:
          prefs.getInt(SettingsCubit._keyMinDuration) ?? current.minDurationSec,
      autoHideSystemMedia:
          prefs.getBool(SettingsCubit._keyAutoHideSystemMedia) ??
              current.autoHideSystemMedia,
      resumeAfterInterruption:
          prefs.getBool(SettingsCubit._keyResumeAfterInterruption) ??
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
      dspPreference: prefs.getString(SettingsCubit._keyDspPreference) ??
          current.dspPreference,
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
        prefs.getString(SettingsCubit._keyStreamingQuality) ??
            YtmAudioQuality.high.name;
    final streamingQuality = YtmAudioQuality.values.firstWhere(
      (e) => e.name == streamingQualityStr,
      orElse: () => YtmAudioQuality.high,
    );

    final downloadQualityStr =
        prefs.getString(SettingsCubit._keyDownloadQuality) ??
            YtmAudioQuality.high.name;
    final downloadQuality = YtmAudioQuality.values.firstWhere(
      (e) => e.name == downloadQualityStr,
      orElse: () => YtmAudioQuality.high,
    );

    return current.copyWith(
      streamingQuality: streamingQuality,
      downloadQuality: downloadQuality,
      wifiOnlyMode:
          prefs.getBool(SettingsCubit._keyWifiOnlyMode) ?? current.wifiOnlyMode,
      offlineOnlyMode: prefs.getBool(SettingsCubit._keyOfflineOnlyMode) ??
          current.offlineOnlyMode,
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
      if (prefs.containsKey(SettingsCubit._keyProxyPassword) &&
          proxyPassword.isEmpty) {
        final legacyPass =
            prefs.getString(SettingsCubit._keyProxyPassword) ?? '';
        if (legacyPass.isNotEmpty) {
          try {
            await _secureStorage.write(
              key: SettingsCubit._keyProxyPasswordSecure,
              value: legacyPass,
            );
            final verify = await _secureStorage.read(
              key: SettingsCubit._keyProxyPasswordSecure,
            );
            if (verify == legacyPass) {
              await prefs.remove(SettingsCubit._keyProxyPassword);
              proxyPassword = legacyPass;
            } else {
              ErrorLogger.log(
                'Secure storage migration mismatch for proxy password',
                category: 'SettingsCubit',
              );
              proxyPassword = legacyPass;
            }
          } catch (e, st) {
            ErrorLogger.log(
              'Failed to migrate legacy proxy password to secure storage',
              error: e,
              stackTrace: st,
              category: 'SettingsCubit',
            );
            proxyPassword = legacyPass;
          }
        }
      }
    });

    final proxyTypeStr =
        prefs.getString(SettingsCubit._keyProxyType) ?? AppProxyType.http.name;
    final proxyType = AppProxyType.values.firstWhere(
      (e) => e.name == proxyTypeStr,
      orElse: () => AppProxyType.http,
    );
    final proxyHost = prefs.getString(SettingsCubit._keyProxyHost) ?? '';
    final proxyPortRaw = prefs.getInt(SettingsCubit._keyProxyPort) ?? 8080;
    final proxyPort = proxyPortRaw.clamp(1, 65535);
    final proxyUsername =
        prefs.getString(SettingsCubit._keyProxyUsername) ?? '';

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
        prefs.getString(SettingsCubit._keyProxyBypassHosts) ??
            'localhost, 127.0.0.1';

    List<ProxyEntry> proxyList = [];
    final proxyListRaw = prefs.getString(SettingsCubit._keyProxyList);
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

    final proxyEnabled = prefs.getBool(SettingsCubit._keyProxyEnabled) ?? false;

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
        proxyPassword =
            (await _safeSecureRead(SettingsCubit._keyProxyPasswordSecure)) ??
                '';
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
}
