// lib/features/player/cubit/controllers/player_dsp_profiles.dart
part of 'player_dsp_controller.dart';

final Object _deviceChangeOrProfileZoneKey = Object();

extension _ReentrantMutex on Mutex {
  Future<T> protectReentrant<T>(
    Object zoneKey,
    Future<T> Function() criticalSection,
  ) {
    if (Zone.current[zoneKey] == true) {
      return criticalSection();
    }
    return protect(() => runZoned(
          criticalSection,
          zoneValues: {zoneKey: true},
        ));
  }
}

extension PlayerDspProfilesExtension on PlayerDspController {
  Future<void> onOutputDeviceChanged(AudioOutputInfo device) async {
    return _deviceChangeMutex.protectReentrant(_deviceChangeOrProfileZoneKey,
        () async {
      if (_isClosed()) return;
      final song = _getState().currentSong;
      if (song != null) {
        // AUDIT-FIX (P0-6): guard fire-and-forget follow-rate call on device switch.
        unawaited(maybeFollowTrackSampleRate(song)
            .catchError((Object e, StackTrace st) {
          ErrorLogger.log('Follow-track sample rate on device change failed',
              error: e, stackTrace: st, category: 'PlayerDspController');
        }));
      }
      // Route-aware DSP that must track EVERY device/codec change, independent of
      // the device-profile auto-switch services below (fix #1 crossfeed gating +
      // fix #2 codec-aware music compensation). Runs before the dedup/early
      // returns so a codec switch on the same device still re-gates.
      await reevaluateCrossfeedForRoute(device);
      if (_isClosed()) return;
      await applyCodecAwareMusicCompensation();
      if (_isClosed()) return;
      final service = _deviceProfileService;
      final profilesService = _settingsProfilesService;
      if (service == null || profilesService == null || _isClosed()) return;
      // When Pulsr's Direct USB sink claims the USB interface, snd-usb-audio
      // detaches from Android's AudioManager so outputDeviceStream briefly
      // reports the fallback speaker route even though the DAC is still
      // physically attached. Ignore that transient detach so we don't flip
      // _lastAutoAppliedDeviceKey and re-apply the USB profile in a loop.
      if (!device.isUsbDac &&
          _settingsCubit?.bitPerfectViaDirectStream == true &&
          UsbExclusiveService().lastStatus.attached) {
        return;
      }
      // A mode transition is mid-flight. Its interim route snapshot (paused
      // sink, Direct USB detaching snd-usb-audio) is not a user route change;
      // arbitrating on it would queue a disable behind the enable and make the
      // switch appear to turn itself off.
      if (_settingsCubit?.audioModeTransitionInFlight == true) {
        return;
      }
      try {
        final key = DeviceProfileService.deviceKeyFromInfo(device);
        // Engage tap-side high-quality SRC ahead of the native DSP chain so
        // Android AudioFlinger receives the mixer's native rate 1:1 (bypassed
        // automatically when Bit-Perfect or Bluetooth is active).
        final tapSrcRate = decideTapSrcTargetRate(
          enabled: true,
          nativeSampleRate: device.nativeSampleRate ?? 0,
          bitPerfectActive: device.isBitPerfectActive ||
              (_settingsCubit?.state.bitPerfectOutput ?? false),
          isBluetooth: device.isBluetooth,
          deviceSampleRates: device.supportedSampleRates,
        );
        try {
          await _audioHandler.setTapSrcRate(tapSrcRate);
        } catch (e, st) {
          ErrorLogger.log('Failed to push tap-side SRC target rate',
              error: e, stackTrace: st, category: 'PlayerDspController');
        }
        if (_isClosed()) return;

        await service.rememberDevice(key, device.deviceName);
        if (_isClosed()) return;
        if (_lastAutoAppliedDeviceKey == key) return;
        _lastAutoAppliedDeviceKey = null;

        if (_getState().isQuranModeEnabled) {
          // Quran Mode has an active recitation DSP chain tailored to voice.
          // Prevent generic music device profiles or AutoEQ from overwriting it.
          return;
        }

        final smart = _smartAudioService;
        final smartEnabled = smart != null && await smart.isEnabled();
        if (_isClosed()) return;

        if (await service.isAutoSwitchEnabled()) {
          if (_isClosed()) return;
          final link = await service.linkForDeviceKey(key);
          if (_isClosed()) return;
          if (link != null) {
            final profiles = await profilesService.getProfiles();
            if (_isClosed()) return;
            SettingsProfile? profile;
            for (final p in profiles) {
              if (p.id == link.profileId) {
                profile = p;
                break;
              }
            }
            if (profile != null) {
              _lastAutoAppliedDeviceKey = key;
              final applied = await applyProfile(profile);
              if (_isClosed()) return;
              if (!applied) {
                _lastAutoAppliedDeviceKey = null;
              } else {
                _showAutoSwitchToast(
                  'Switched to profile "${profile.name}" for ${device.deviceName}',
                );
              }
              if (smartEnabled) {
                await _applySmartQuality(device, profile.headphoneProfileId);
                if (_isClosed()) return;
              }
              return;
            }
          }
        }

        if (_isClosed()) return;
        // Auto-select DAC and engage Bit-Perfect (highest quality path)
        _lastAutoAppliedDeviceKey = key;
        if (await _shouldAutoSelectDac(device)) {
          if (_isClosed()) return;
          await _handleDacAutoRouting(device);
          if (_isClosed()) return;
        }

        if (smartEnabled) {
          final matched = await _applySmartAutoEq(smart, key, device);
          if (_isClosed()) return;
          await _applySmartQuality(device, matched?.id);
          if (_isClosed()) return;
        }
      } catch (e, st) {
        ErrorLogger.log('Device profile auto-switch failed',
            error: e, stackTrace: st, category: 'PlayerDspController');
      }
    });
  }

  Future<bool> _shouldAutoSelectDac(AudioOutputInfo device) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(PrefsKeys.autoDacSelectBitPerfect) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _handleDacAutoRouting(AudioOutputInfo device) async {
    final settings = _settingsCubit;
    if (settings == null || _isClosed()) return;
    if (settings.audioModeTransitionInFlight) return;

    // 1. If USB DAC is present among available devices but not active, route to it
    if (!device.isUsbDac) {
      final dacDevice = device.availableDevices
          .where((d) =>
              d.type == 11 || // TYPE_USB_DEVICE
              d.type == 22 || // TYPE_USB_HEADSET
              d.typeName.toLowerCase().contains('usb') ||
              d.name.toLowerCase().contains('dac') ||
              d.name.toLowerCase().contains('usb'))
          .firstOrNull;

      if (dacDevice != null && !dacDevice.isCurrent) {
        await settings.selectOutputDevice(dacDevice.id);
      }
    }

    // 2. If the current route is a USB DAC, activate Bit-Perfect mode for bit-exact highest fidelity
    final currentDevice = _settingsCubit?.state.currentOutputDevice ?? device;
    if (currentDevice.isUsbDac || currentDevice.activeDeviceType == 'usb') {
      // Same no-conflict guard Smart Audio uses: bit-perfect bypasses the whole
      // chain, so plugging in a DAC must not silently silence an EQ, limiter or
      // crossfeed the user already has active.
      if (_getState().isDspActive) return;
      // A 24/32-bit source is decoded to 16-bit before the chain when the
      // float path is off; engaging Bit-Perfect without it would open an
      // exclusive 16-bit stream and claim the source depth. Depth first.
      if (!settings.state.floatOutputEnabled) {
        await settings.setFloatOutputEnabled(true);
      }
      if (!settings.state.bitPerfectOutput) {
        await settings.setBitPerfectOutput(true);
        if (settings.state.bitPerfectOutput) {
          _showAutoSwitchToast(
            'Bit-Perfect enabled for ${currentDevice.deviceName}',
          );
        }
      }
    }
  }

  Future<HeadphoneProfile?> _applySmartAutoEq(
    SmartAudioService smart,
    String key,
    AudioOutputInfo device,
  ) async {
    try {
      final repo = _headphoneProfilesRepo;
      await repo.loadProfiles();
      if (_isClosed() || repo.profiles.isEmpty) return null;

      HeadphoneProfile? profile;
      final saved = await smart.linkForDeviceKey(key);
      if (saved != null) {
        profile = repo.getProfileById(saved.profileId);
      }
      if (profile == null) {
        final match = HeadphoneDeviceMatcher.match(
          deviceName: device.deviceName,
          profiles: repo.profiles,
        );
        profile = match?.profile;
        if (profile == null) return null;
        await smart.rememberAutoEqLink(
          deviceKey: key,
          deviceLabel: device.deviceName,
          profileId: profile.id,
          score: match!.score,
        );
      }

      if (_isClosed()) return null;
      _lastAutoAppliedDeviceKey = key;
      await applyHeadphoneProfile(profile, showErrorOnGuard: false);
      return profile;
    } catch (e, st) {
      ErrorLogger.log('Smart Auto AutoEQ match failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
      return null;
    }
  }

  Future<void> _applySmartQuality(
    AudioOutputInfo device,
    String? matchedProfileId,
  ) async {
    final settings = _settingsCubit;
    if (settings == null || _isClosed()) return;
    // Never arbitrate a mode the transition is still applying. The mutex
    // serialises the eventual write, but the decision must not be taken on an
    // interim snapshot.
    if (settings.audioModeTransitionInFlight) return;
    final song = _getState().currentSong;
    final plan = resolveSmartAudioPlan(
      mode: SmartAudioMode.auto,
      device: device,
      matchedHeadphoneProfileId: matchedProfileId,
      trackIsHiRes: smartAudioTrackIsHiRes(
        sampleRate: song?.sampleRate ?? 0,
        bitDepth: song?.bitDepth ?? 0,
      ),
      deviceSupportsBitPerfect: device.isBitPerfectSupported,
      // No-conflict guard: never auto-engage bit-perfect (which bypasses the
      // whole DSP chain) while the user has any coloring DSP active.
      hasActiveDspEffect: _getState().isDspActive,
    );
    try {
      if (plan.preferBitPerfect) {
        if (!settings.state.bitPerfectOutput) {
          await settings.setBitPerfectOutput(true);
          // Only remember the auto-application when the route actually accepted
          // it; otherwise a later "de-arbitration" would disable a mode that
          // was never on and the next device change would re-attempt blindly.
          _smartAutoBitPerfectApplied = settings.state.bitPerfectOutput;
          if (_smartAutoBitPerfectApplied) {
            _showAutoSwitchToast(
              'Bit-Perfect enabled for ${device.deviceName}',
            );
          }
        }
      } else if (_smartAutoBitPerfectApplied) {
        // A still-attached / still-armed DAC is not a reason to erase the mode
        // just because the route snapshot went non-USB for one event. The route
        // handler owns transport suspension; Smart Audio only revokes what it
        // itself enabled when the DAC is genuinely gone.
        final usb = UsbExclusiveService().lastStatus;
        final dacStillOwnsPath =
            usb.attached || settings.bitPerfectViaDirectStream;
        if (!dacStillOwnsPath && settings.state.bitPerfectOutput) {
          await settings.setBitPerfectOutput(false);
        }
        if (!settings.state.bitPerfectOutput) {
          _smartAutoBitPerfectApplied = false;
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Smart Audio quality arbitration failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
    }
  }

  Future<bool> applyProfile(SettingsProfile profile,
      {bool manual = false}) async {
    return _deviceChangeMutex.protectReentrant(_deviceChangeOrProfileZoneKey,
        () async {
      // Transactional snapshot of the full pre-apply state (DSP slice + the two
      // transport settings this method touches). A failure at ANY step rolls the
      // whole profile back in a single reconciliation pass via [_rollbackProfile]
      // instead of leaving a half-applied mix of DSP stages.
      final PlayerState snapshot = _getState();
      final settings = _settingsCubit;
      final double prevCrossfade = settings?.state.crossfadeSeconds ?? 0.0;
      final bool prevBitPerfect = settings?.state.bitPerfectOutput ?? false;

      try {
        // Apply the output/transport settings FIRST. The guarded DSP setters
        // below no-op while an exclusive bit-perfect bitstream is active, whereas
        // crossfade / bit-perfect do not — applying transport first lets us gate
        // every DSP stage on the RESULTING guard state and apply them
        // all-or-nothing, instead of the old mixed state (DSP silently skipped
        // while bit-perfect still flipped).
        if (settings != null) {
          await settings.setCrossfade(
              profile.crossfadeEnabled ? profile.crossfadeSeconds : 0.0);
          if (settings.state.bitPerfectOutput != profile.bitPerfectEnabled) {
            await settings.setBitPerfectOutput(profile.bitPerfectEnabled);
          }
        }

        // Null-field policy: a stage the profile leaves null is RESET TO DEFAULT
        // (effect OFF / value 0), NOT left at its previous value. A profile
        // therefore yields a deterministic, fully-specified DSP chain regardless
        // of what was active before. (This supersedes the earlier "null = don't
        // manage this stage / leave as-is" behaviour, which made profile results
        // depend on prior state.)
        if (dspBlockedReason() == null) {
          EqPreset preset = EqPreset.defaultPresets.first;
          for (final p in EqPreset.defaultPresets) {
            if (p.name == profile.eqPresetName) {
              preset = p;
              break;
            }
          }
          final okEq = await setEqualizerEnabled(true);
          final okPreset = await applyPreset(preset);
          await setPreamp(0.0);
          await setBassBoost(0.0);
          await setVolumeBoost(profile.volumeBoost);
          await setVirtualizerEnabled(false);
          await setDynamicsPreset(DynamicsPreset.off, enabled: false);
          await setSpatializerEnabled(false);
          await setLookaheadLimiter(false);
          await setReverb(false);
          await setSaturation(profile.saturationEnabled ?? false);
          await setStereoWidth(profile.stereoWidthEnabled ?? false);
          await setLoudnessContour(profile.loudnessContourEnabled ?? false);
          await setSubCrossover(profile.subCrossoverEnabled ?? false);
          await setDynamicEq(profile.dynamicEqEnabled ?? false);
          await setStereoBalance(0.0);
          await setMonoMix(false);
          await setSincResampler(false);
          await setDither(false);
          await setDynamicBass(false);
          await setViperDdcEnabled(false);
          await setArbitraryEqEnabled(false);
          await setLiveProgEnabled(false);
          await setMultibandCompressor(false);
          if (profile.crossfeedEnabled != null) {
            await setCrossfeed(
              profile.crossfeedEnabled!,
              delayUs: profile.crossfeedDelayUs,
              feedDb: profile.crossfeedFeedDb,
            );
          } else {
            await setCrossfeed(false);
          }
          await setHrtfBinaural(false);
          bool okHp = true;
          if (profile.headphoneProfileId != null) {
            final repo = _headphoneProfilesRepo;
            await repo.loadProfiles();
            final hpProfile = repo.getProfileById(profile.headphoneProfileId!);
            okHp = await applyHeadphoneProfile(hpProfile);
          } else {
            okHp = await applyHeadphoneProfile(null);
          }
          if (!okEq || !okPreset || !okHp) {
            throw Exception('One or more DSP stages failed to apply');
          }
        }
        // When DSP is blocked (profile keeps bit-perfect/AAudio/DoP active) the
        // stages above are intentionally skipped in full — a consistent "all
        // bypassed" result, not a partial apply.
        return true;
      } catch (e, st) {
        ErrorLogger.log('Failed to apply settings profile — rolling back',
            error: e, stackTrace: st, category: 'PlayerDspController');
        await _rollbackProfile(snapshot, prevCrossfade, prevBitPerfect);
        return false;
      }
    });
  }

  /// Single rollback for [applyProfile]: re-pushes the pre-apply [snapshot] DSP
  /// chain and transport settings to the engine, then restores the UI/Dart DSP
  /// slice in one emit. Each engine step is isolated so a failure restoring one
  /// stage cannot abort the rest of the rollback.
  Future<void> _rollbackProfile(
    PlayerState snapshot,
    double crossfadeSeconds,
    bool bitPerfectOutput,
  ) async {
    final dsp = snapshot.dsp;
    Future<void> step(String label, Future<void> Function() op) async {
      try {
        await op();
      } catch (e, st) {
        ErrorLogger.log('Profile rollback step failed: $label',
            error: e, stackTrace: st, category: 'PlayerDspController');
      }
    }

    final settings = _settingsCubit;
    // Table-driven: every DspSlice field that owns an engine setter is pushed
    // back, so a profile failure cannot leave one stage at the failed profile's
    // value while the UI claims the pre-apply snapshot is live. Each entry is
    // isolated by [step]; one dead stage never aborts the rest.
    final steps = <(String, Future<void> Function())>[
      if (settings != null) ...[
        (
          'bitPerfectOutput',
          () => settings.setBitPerfectOutput(bitPerfectOutput)
        ),
        ('crossfade', () => settings.setCrossfade(crossfadeSeconds)),
      ],
      (
        'equalizerEnabled',
        () => _audioHandler.setEqualizerEnabled(dsp.isEqEnabled)
      ),
      ('eqPreset', () => _audioHandler.applyPreset(dsp.eqPreset)),
      ('preamp', () => _audioHandler.setPreamp(dsp.preampDb)),
      (
        'volumeBoost',
        () => _audioHandler.setVolumeBoost(dsp.effectiveVolumeBoost)
      ),
      ('bassBoost', () => _audioHandler.setBassBoost(dsp.effectiveBassBoost)),
      (
        'saturation',
        () => _audioHandler.setSaturation(
              dsp.isSaturationEnabled,
              drive: dsp.saturationDrive,
              mix: dsp.saturationMix,
              tilt: dsp.saturationTilt,
              multiband: dsp.saturationMultiband,
            )
      ),
      (
        'stereoWidth',
        () => _audioHandler.setStereoWidth(
              dsp.isStereoWidthEnabled,
              width: dsp.stereoWidth,
              multiband: dsp.stereoWidthMultiband,
              lowWidth: dsp.stereoWidthLow,
              midWidth: dsp.stereoWidthMid,
              highWidth: dsp.stereoWidthHigh,
              lowCrossoverHz: dsp.stereoWidthLowCrossoverHz,
              highCrossoverHz: dsp.stereoWidthHighCrossoverHz,
            )
      ),
      (
        'loudnessContour',
        () => _audioHandler.setLoudnessContour(
              dsp.isLoudnessContourEnabled,
              intensity: dsp.loudnessContourIntensity,
            )
      ),
      (
        'subCrossover',
        () => _audioHandler.setSubCrossover(
              dsp.isSubCrossoverEnabled,
              cornerHz: dsp.subCrossoverCornerHz,
              slopeDbPerOct: dsp.subCrossoverSlopeDbPerOct,
              gain: dsp.subCrossoverGain,
              bassMono: dsp.subCrossoverBassMono,
              antiPop: dsp.subCrossoverAntiPop,
            )
      ),
      ('dynamicEq', () => _audioHandler.setDynamicEq(dsp.isDynamicEqEnabled)),
      for (var i = 0; i < dsp.dynamicEqBands.length; i++)
        (
          'dynamicEqBand$i',
          () => _audioHandler.setDynamicEqBand(i, dsp.dynamicEqBands[i])
        ),
      (
        'spatializer',
        () => _audioHandler.setSpatializerEnabled(dsp.isSpatializerEnabled)
      ),
      (
        'virtualizer',
        () async {
          await _audioHandler.setVirtualizerEnabled(dsp.isVirtualizerEnabled);
          if (dsp.isVirtualizerEnabled) {
            await _audioHandler.setVirtualizerStrength(dsp.virtualizerStrength);
          }
        }
      ),
      (
        'dynamics',
        () => _audioHandler.setDynamicsPreset(
              dsp.dynamicsPreset,
              enabled: dsp.isDynamicsEnabled,
            )
      ),
      (
        'limiter',
        () => _audioHandler.setLookaheadLimiter(
              dsp.isLimiterEnabled,
              thresholdDb: dsp.limiterThresholdDb,
              releaseMs: dsp.limiterReleaseMs,
            )
      ),
      (
        'reverb',
        () => _audioHandler.setReverb(
              dsp.isReverbEnabled,
              preset: dsp.reverbPreset,
              wetDry: dsp.reverbWetDry,
            )
      ),
      (
        'crossfeed',
        () => _audioHandler.setCrossfeed(dsp.isCrossfeedEnabled,
            delayUs: dsp.crossfeedDelayUs,
            feedDb: dsp.crossfeedFeedDb,
            mode: dsp.crossfeedMode)
      ),
      (
        'hrtfBinaural',
        () => _audioHandler.setHrtfBinaural(
              dsp.isHrtfEnabled,
              azimuth: dsp.hrtfAzimuth,
              elevation: dsp.hrtfElevation,
              sofaPath: dsp.hrtfSofaPath,
            )
      ),
      (
        'stereoBalance',
        () => _audioHandler.setStereoBalance(dsp.stereoBalance)
      ),
      ('monoMix', () => _audioHandler.setMonoMix(dsp.monoMix)),
      (
        'sincResampler',
        () => _audioHandler.setSincResampler(dsp.isSincResamplerEnabled)
      ),
      (
        'dither',
        () => _audioHandler.setDither(
              dsp.isDitherEnabled,
              targetBitDepth: dsp.ditherTargetBitDepth,
            )
      ),
      (
        'dynamicBass',
        () => _audioHandler.setDynamicBass(
              enabled: dsp.isDynamicBassEnabled,
              strength: dsp.dynamicBassStrength,
              preset: dsp.dynamicBassPreset,
            )
      ),
      (
        'viperDdc',
        () => _audioHandler.setViperDdc(
              dsp.isViperDdcEnabled,
              profileName: dsp.viperDdcProfileName,
            )
      ),
      (
        'arbitraryEq',
        () => _audioHandler.setArbitraryEq(
              dsp.isArbitraryEqEnabled,
              eqString: dsp.arbitraryEqString,
              linearPhase: dsp.arbitraryEqLinearPhase,
            )
      ),
      (
        'liveProg',
        () => _audioHandler.setLiveProg(
              dsp.isLiveProgEnabled,
              code: dsp.liveProgCode,
            )
      ),
      // The multiband compressor lives on the manager (not the DspSlice-only
      // handler surface), so it is restored through it, bands and crossovers
      // included.
      (
        'multibandCompressor',
        () async {
          await _audioHandler.equalizerManager.setMultibandCompressor(
            dsp.isMultibandCompressorEnabled,
            bands: dsp.multibandCompressorBands,
            f0: dsp.multibandCompressorF0,
            f1: dsp.multibandCompressorF1,
            f2: dsp.multibandCompressorF2,
          );
        }
      ),
      (
        'headphoneProfile',
        () => _audioHandler.applyHeadphoneProfile(dsp.selectedHeadphoneProfile)
      ),
    ];

    for (final (label, op) in steps) {
      await step(label, op);
    }

    if (_isClosed()) return;
    final s = _getState();
    _emit(s.copyWith(
      dsp: dsp,
      playback: s.playback.copyWith(
        error:
            uiError('Failed to apply profile — reverted to previous settings'),
      ),
    ));
  }

  /// Re-pushes the route-gated crossfeed value to the engine on a route change
  /// WITHOUT touching the stored user preference (fix #1). The preference lives
  /// in state.isCrossfeedEnabled; only the engine value is gated so crossfeed
  /// auto-bypasses on speaker/car/HDMI and restores on headphones/BT.
  Future<void> reevaluateCrossfeedForRoute(AudioOutputInfo? device) async {
    if (_isClosed()) return;
    final s = _getState();
    if (s.isQuranModeEnabled) return; // Quran owns its own chain
    if (dspBlockedReason() != null) return; // bit-perfect owns the chain
    final effective =
        s.isCrossfeedEnabled && PlayerDspController.routeWantsCrossfeed(device);
    // AUDIT-FIX (P1-10): compare desired effective state against the handler's
    // explicit crossfeedEffectiveEnabled engine state (verified in
    // audio_handler_dsp_bridge.dart / equalizer_effect_ops.dart), rather than
    // ambiguous isCrossfeedEnabled when mocks or restore states diverge from pref.
    var effectiveEngine = false;
    try {
      effectiveEngine = _audioHandler.crossfeedEffectiveEnabled;
    } catch (_) {
      effectiveEngine = _audioHandler.isCrossfeedEnabled;
    }
    if (effective == effectiveEngine) return;
    try {
      await _audioHandler.setCrossfeed(effective,
          delayUs: s.crossfeedDelayUs,
          feedDb: s.crossfeedFeedDb,
          mode: s.crossfeedMode,
          preferenceEnabled: s.isCrossfeedEnabled);
    } catch (e, st) {
      ErrorLogger.log('Crossfeed route re-evaluation failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
    }
  }

  /// Route/codec-aware DSP for NORMAL music (fix #2). Mirrors the earbud
  /// adaptation Quran Mode already uses: for lossy Bluetooth (SBC/AAC) it
  /// overlays a gentle HF/presence lift and trims active reverb; for
  /// LDAC/aptX-HD/aptX-Adaptive (ultra-high-quality) and all wired/USB routes
  /// it applies nothing (and reverses anything previously applied). The overlay
  /// is merged on top of the user's current EQ/reverb (never replacing it) and
  /// is fully reversible via the _appliedMusicEqComp / _appliedMusicReverbScale
  /// trackers, so it never fights explicit user EQ or double-applies.
  ///
  /// device-validate: codec identity comes from the platform A2DP report; only
  /// the merge/subtract math is unit-tested here.
  Future<void> applyCodecAwareMusicCompensation() async {
    if (_isClosed()) return;
    // AUDIT-FIX (P0-6): guard capability probe & downstream applies so
    // fire-and-forget callers never leak unhandled async zone errors.
    try {
      final state = _getState();
      // Quran Mode owns its own codec adaptation (player_playback_options_quran).
      if (state.isQuranModeEnabled) return;
      // While a bit-perfect bypass owns the chain the engine ignores DSP writes;
      // drop tracking so a later unblocked pass recomputes from the true base.
      if (dspBlockedReason() != null) {
        _appliedMusicEqComp = null;
        _appliedMusicReverbScale = 1.0;
        _musicForcedEqEnabled = false;
        return;
      }

      final smart = _smartAudioService;
      final smartEnabled = smart != null && await smart.isEnabled();
      if (_isClosed()) return;
      final caps = _earbudService.detect(currentOutputInfo());
      // Never auto-enable EQ or alter gains behind the user's back unless
      // Smart Audio mode was explicitly enabled.
      final wantComp = smartEnabled &&
          caps.isLossyBluetooth &&
          !caps.codec.isUltraHighQuality;

      await _applyMusicEqCompensation(caps, wantComp);
      if (_isClosed()) return;
      await _applyMusicReverbTrim(caps, wantComp);
    } catch (e, st) {
      ErrorLogger.log('Codec-aware music compensation failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
    }
  }

  Future<void> _applyMusicEqCompensation(
      EarbudCapabilities caps, bool wantComp) async {
    final state = _getState();
    final gains = List<double>.from(state.eqPreset.gains);
    final bandCount = EqPreset.centerFrequencies.length;
    // The compensation vector is defined on the standard 10-band graphic EQ;
    // skip (and reverse) in 32-band mode where band indices map to other freqs.
    final mappable = gains.length == bandCount;
    final oldComp = _appliedMusicEqComp;

    if (!mappable) {
      // Switching 10 -> 32/64 bands interpolates the active curve (including
      // any compensation folded into it) onto the new layout. The old 10-band
      // vector can no longer be subtracted band-for-band; doing so corrupted
      // unrelated bands. Drop the bookkeeping and let the next route/track pass
      // start from the new base instead.
      _appliedMusicEqComp = null;
      return;
    }

    final newComp = (wantComp && mappable)
        ? _earbudService.eqCompensation(caps)
        : List<double>.filled(bandCount, 0.0);
    final newIsZero = newComp.every((g) => g == 0.0);
    if (oldComp == null && newIsZero) return; // already clean, nothing to do

    final n = gains.length;
    // Recover the user's base by removing the comp folded in last time, then
    // add the new comp. Any user edits since last pass survive as the new base.
    final effective = List<double>.generate(n, (i) {
      final old = (oldComp != null && i < oldComp.length) ? oldComp[i] : 0.0;
      final add = i < newComp.length ? newComp[i] : 0.0;
      return (gains[i] - old + add).clamp(-15.0, 15.0).toDouble();
    });

    final activating = !newIsZero;
    final wasEqEnabled = state.isEqEnabled;
    bool eqEnabledAfter = wasEqEnabled;
    final changedIndices = <int>[];
    var forcedEnable = false;
    try {
      if (activating && !wasEqEnabled && !_musicForcedEqEnabled) {
        // Enable EQ so the overlay is audible; remember WE forced it so the
        // reverse path can restore the user's "EQ off" state.
        await _audioHandler.setEqualizerEnabled(true);
        _musicForcedEqEnabled = true;
        forcedEnable = true;
      }

      for (var i = 0; i < n; i++) {
        if ((effective[i] - gains[i]).abs() > 1e-6) {
          await _audioHandler.setBandGain(i, effective[i]);
          changedIndices.add(i);
        }
      }

      if (activating) {
        eqEnabledAfter = true;
      } else if (_musicForcedEqEnabled) {
        await _audioHandler.setEqualizerEnabled(false);
        _musicForcedEqEnabled = false;
        eqEnabledAfter = false;
      }

      // Bookkeeping must mirror what the engine actually received even when
      // the controller closed mid-flight; skip only the state emission.
      _appliedMusicEqComp = newIsZero ? null : List<double>.from(newComp);
      if (_isClosed()) return;
      final cur = _getState();
      _emit(cur.copyWith(
        dsp: cur.dsp.copyWith(
          isEqEnabled: eqEnabledAfter,
          eqPreset: cur.eqPreset.copyWith(gains: effective),
        ),
      ));
    } catch (e, st) {
      // Roll the partially-applied overlay back so the next pass computes the
      // new base against the gains that are actually live in the engine.
      for (final i in changedIndices) {
        try {
          await _audioHandler.setBandGain(i, gains[i]);
        } catch (rollbackError, rollbackSt) {
          ErrorLogger.log(
            'Failed to rollback EQ band $i gain during codec compensation error',
            error: rollbackError,
            stackTrace: rollbackSt,
            category: 'PlayerDspController',
          );
        }
      }
      if (forcedEnable) {
        try {
          await _audioHandler.setEqualizerEnabled(wasEqEnabled);
          _musicForcedEqEnabled = false;
        } catch (rollbackError, rollbackSt) {
          ErrorLogger.log(
            'Failed to rollback equalizer enabled state during codec compensation error',
            error: rollbackError,
            stackTrace: rollbackSt,
            category: 'PlayerDspController',
          );
        }
      }
      ErrorLogger.log('Codec-aware music EQ compensation failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
    }
  }

  Future<void> _applyMusicReverbTrim(
      EarbudCapabilities caps, bool wantComp) async {
    final state = _getState();
    // Only trim reverb that is actually running; a user who has no reverb is
    // left untouched. reverbScale is 1.0 (no change) off a lossy-BT route.
    final newScale = wantComp ? caps.reverbScale.clamp(0.1, 1.0) : 1.0;
    if (!state.isReverbEnabled) {
      _appliedMusicReverbScale = 1.0;
      return;
    }
    if ((newScale - _appliedMusicReverbScale).abs() < 1e-6) return;
    final currentWet = state.reverbWetDry;
    final baseWet = _appliedMusicReverbScale > 0
        ? currentWet / _appliedMusicReverbScale
        : currentWet;
    final targetWet = (baseWet * newScale).clamp(0.0, 1.0).toDouble();
    try {
      await _audioHandler.setReverb(true,
          preset: state.reverbPreset, wetDry: targetWet);
      if (_isClosed()) return;
      _appliedMusicReverbScale = newScale;
      final cur = _getState();
      _emit(cur.copyWith(dsp: cur.dsp.copyWith(reverbWetDry: targetWet)));
    } catch (e, st) {
      ErrorLogger.log('Codec-aware music reverb trim failed',
          error: e, stackTrace: st, category: 'PlayerDspController');
    }
  }

  void _showAutoSwitchToast(String message) {
    try {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        PulsrToast.show(ctx, message: message, isSuccess: true);
      }
    } catch (_) {
      // Headless unit tests or unmounted navigator — ignore safely.
    }
  }
}
