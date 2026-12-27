part of 'settings_cubit.dart';

/// Output-route synchronization split out of [SettingsAudioActions] to keep
/// that mixin under its decomposition ratchet.
///
/// These methods share the mixin's private state (`_refreshOutputSeq`,
/// `_lastTapSrcTargetRate`, `_hiResAudioService`) because they are part of the
/// same library; the extension only moves the code.
extension SettingsAudioOutputSync on SettingsAudioActions {
  Future<void> refreshOutputDevice() async {
    final seq = ++_refreshOutputSeq;
    // FIX-C02: Guard against native crash or unhandled exception during device/DOP refresh
    try {
      var info = await _hiResAudioService.getAudioOutputInfo();
      final caps = await DsdDecoderHelper.probeDopCapabilities();
      if (isClosed || seq != _refreshOutputSeq) return;
      if (_bitPerfectViaDirectStream &&
          _lastDirectUsbFailure != null &&
          !info.isBitPerfectActive) {
        info = info.copyWith(bitPerfectFailureReason: _lastDirectUsbFailure);
      }
      safeEmit(
        state.copyWith(
          currentOutputDevice: info,
          dsdDopSupported: caps.canUseDop,
        ),
      );
      await _syncTapSrcRate(info);
      if (isClosed || seq != _refreshOutputSeq) return;
      await _syncDynamicOutputBuffer(info);
    } catch (e, st) {
      ErrorLogger.log('Failed to refresh output device or probe DoP',
          error: e, stackTrace: st, category: 'Settings');
      return;
    }
  }

  /// Runs a Bit-Perfect / DSP-bypass transition with playback parked on a
  /// buffer boundary, suppressing intermediate tap-SRC flips so the sink is
  /// rebuilt at most once before playback resumes.
  Future<void> runSinkTransitionMuted({
    required bool disarmTapSrc,
    required Future<void> Function() body,
    bool syncTapSrcAfter = false,
    bool seedVolumeAfterRebuild = false,
    bool expectedUsbRouteAfterRebuild = false,
  }) async {
    final handler = getIt.isRegistered<PulsrAudioHandler>()
        ? getIt<PulsrAudioHandler>()
        : null;
    var wasPlaying = false;
    if (handler != null) {
      try {
        wasPlaying = handler.playbackState.value.playing;
      } catch (e, st) {
        // A handler that cannot report its transport (early boot, test
        // doubles) is treated as paused: resuming on a guess would be worse
        // than the unmuted swap this envelope removes.
        ErrorLogger.log(
            'Failed to read playback transport state before output sync',
            error: e,
            stackTrace: st,
            category: 'SettingsAudioOutputSync');
      }
    }
    if (wasPlaying) {
      try {
        await handler!.pause();
      } catch (e, st) {
        // Keep applying the policy; a failed pause only costs the mute.
        ErrorLogger.log(
            'Failed to pause playback before applying output policy',
            error: e,
            stackTrace: st,
            category: 'SettingsAudioOutputSync');
      }
    }
    final prevSuppress = _suppressTapSrcSync;
    _suppressTapSrcSync = true;
    try {
      if (disarmTapSrc) await _disarmTapSrcRate();
      await body();
      if (syncTapSrcAfter) {
        // Push the final tap-SRC target ONCE before the single sink rebuild so
        // no secondary async requestModeChange races with play().
        _suppressTapSrcSync = false;
        await _syncTapSrcRate(state.currentOutputDevice);
        _suppressTapSrcSync = true;
      }
      // The bypass is latched by the sink's configure(), so a mid-track toggle
      // needs one rebuild to engage (or release) the integer path for THIS
      // track; without it the platform keeps reporting the mixer as inactive
      // until the next track. Still inside the pause, so the rebuild is silent.
      await handler?.reconfigurePlaybackSink();
      // A rebuilt sink starts at unity. Re-seed from the system level and
      // re-apply the user volume before resuming, or the first track after a
      // Bit-Perfect toggle plays at 100% while the device is lower.
      if (handler != null) {
        handler.seedVolumeOnNextRebuild = seedVolumeAfterRebuild;
        handler.expectedUsbRouteForVolumeSeed = expectedUsbRouteAfterRebuild;
        try {
          // Future.sync also covers a test double whose unstubbed method
          // returns null instead of a Future; a volume re-apply must never
          // abort the transport transition.
          await Future<void>.sync(
            () => handler.reapplyVolumeAfterSinkRebuild(),
          );
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to reapply volume after the sink rebuild',
            error: e,
            stackTrace: st,
            category: 'SettingsAudioOutputSync',
          );
        }
      }
    } finally {
      _suppressTapSrcSync = prevSuppress;
      if (wasPlaying) {
        try {
          await handler!.play();
        } catch (e, st) {
          // Resume is best-effort: the policy change itself already landed.
          ErrorLogger.log(
              'Failed to resume playback after applying output policy',
              error: e,
              stackTrace: st,
              category: 'SettingsAudioOutputSync');
        }
      }
    }
    // Re-read the device AFTER resume so the published mixer/bypass/rate truth
    // reflects the live rebuilt AudioTrack instead of a paused [0,0,0] snapshot.
    if (handler != null && !isClosed) await refreshOutputDevice();
  }

  /// Runs the Bit-Perfect policy with the transport parked on a buffer
  /// boundary.
  ///
  /// The exclusive-mode swap and the native bypass flip both land at an
  /// arbitrary sample when issued mid-buffer, which is audible as a click or
  /// pop. `pause()` stops on a buffer boundary, so neither change can be
  /// heard, and `play()` resumes from the same position. This is deliberately
  /// not `withSmoothDspTransition`: that mutes the native processor, and the
  /// integer bit-perfect bypass runs no processor at all, so there is nothing
  /// for it to mute.
  Future<void> applyBitPerfectPolicyMuted(
    bool enabled, {
    bool keepPreferenceWhenDisabling = false,
  }) async {
    // Idempotent fast-path: if Bit-Perfect is already active on Direct USB or
    // the platform exclusive mixer, do not tear down and reopen the live USB
    // stream (which detaches/reattaches snd-usb-audio and can trigger a route
    // oscillation loop).
    final usbStatus = UsbExclusiveService().lastStatus;
    if (enabled &&
        state.bitPerfectOutput &&
        ((_bitPerfectViaDirectStream && usbStatus.streamingActive) ||
            state.currentOutputDevice?.isBitPerfectActive == true)) {
      return;
    }
    if (!enabled &&
        !state.bitPerfectOutput &&
        !_bitPerfectViaDirectStream &&
        !usbStatus.streamingActive) {
      if (!keepPreferenceWhenDisabling && _bitPerfectPreferred) {
        _bitPerfectPreferred = false;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(PrefsKeys.bitPerfectOutput, false);
      }
      return;
    }
    return runSinkTransitionMuted(
      disarmTapSrc: enabled,
      syncTapSrcAfter: !enabled,
      // Entering a bypassed output needs the device level; leaving it must
      // re-apply the level already known, not read a route mid-restore.
      seedVolumeAfterRebuild: enabled,
      expectedUsbRouteAfterRebuild: enabled &&
          (state.currentOutputDevice?.isUsbDac == true ||
              _bitPerfectViaDirectStream),
      body: () => _applyBitPerfectPolicy(
        enabled,
        keepPreferenceWhenDisabling: keepPreferenceWhenDisabling,
      ),
    );
  }

  /// Runs the Strict Bit-Perfect policy through the same muted rebuild
  /// envelope so enabling/disabling Strict mid-track disarms tap-SRC, rebuilds
  /// the sink cleanly, and aligns the current track format.
  Future<void> applyStrictBitPerfectMuted(bool enabled) =>
      runSinkTransitionMuted(
        disarmTapSrc: enabled,
        syncTapSrcAfter: !enabled && !state.bitPerfectOutput,
        body: () => _applyStrictBitPerfectPolicy(enabled),
      );

  /// Runs a DSP-bypass-on-Bit-Perfect toggle through the muted rebuild
  /// envelope when Bit-Perfect is active, so the integer bypass engages or
  /// releases on the current track immediately.
  Future<void> applyBypassDspOnBitPerfectMuted(bool enabled) async {
    if (!state.bitPerfectOutput) {
      await _applyBypassDspOnBitPerfectPolicy(enabled);
      return;
    }
    await runSinkTransitionMuted(
      disarmTapSrc: enabled,
      body: () => _applyBypassDspOnBitPerfectPolicy(enabled),
    );
  }

  /// Body of `SettingsAudioActions.applyMaximumQualityPreset`, run while the
  /// mixin holds its audio-mode mutex: a concurrent user toggle can no longer
  /// interleave with the sequence. Every step uses the unlocked owner where one
  /// exists (awaiting a locked wrapper here would wait on a mutex this isolate
  /// already holds); `setFloatOutputEnabled`, `setCrossfade`,
  /// `setSilenceSkipSensitivity`, `setGapless` and `setReplayGainMode` take no
  /// lock at all. This lives here for the same reason as the rest of the file:
  /// the mixin is under a size ratchet.
  ///
  /// Depth first: with the float DSP path off Media3 inserts a 16-bit converter
  /// ahead of the native chain, so a 24/32-bit source would reach the DAC as
  /// 16-bit no matter what Bit-Perfect later reports. AAudio replaces the
  /// ExoPlayer sink the direct UAC2 tee lives in, so a USB DAC prefers the tee.
  /// Every step is conditional on the one before it actually applying: when the
  /// platform refuses exclusive output, silently bypassing the user's EQ and
  /// gain would leave a chain with no processing and no Bit-Perfect either.
  Future<void> runMaximumQualityPreset() async {
    if (!state.floatOutputEnabled) {
      await setFloatOutputEnabled(true);
    }
    if (state.aaudioOutputEnabled &&
        state.currentOutputDevice?.isUsbDac == true) {
      await _setAaudioOutputEnabled(false);
      if (state.aaudioOutputEnabled) return;
    }
    await _setBitPerfectOutput(true);
    if (!state.bitPerfectOutput) return;
    await _setBypassDspOnBitPerfect(true);
    if (!state.bypassDspOnBitPerfect) return;
    // These stages edit or overlap the stream; a bit-exact claim cannot coexist
    // with them. Order: crossfade before gapless (gapless refuses a non-zero
    // crossfade), silence skip before it is re-armed anywhere.
    await setCrossfade(0.0);
    if (state.silenceSkipSensitivity > 0) {
      await setSilenceSkipSensitivity(0);
    }
    await setGapless(true);
    await setReplayGainMode(ReplayGainMode.off);
  }

  /// Pushes an explicit "no resampling" target ahead of a Bit-Perfect enable.
  ///
  /// A resampler left armed by the previous route converts the source ahead of
  /// the native chain, and the route refresh cannot be trusted to clear it
  /// here: it decides from the platform echo, which reads false while paused
  /// or mid-swap. Never throws; the transport change that follows matters more.
  Future<void> _disarmTapSrcRate() async {
    if (!getIt.isRegistered<PulsrAudioHandler>()) return;
    try {
      await getIt<PulsrAudioHandler>().setTapSrcRate(0);
      _lastTapSrcTargetRate = 0;
    } catch (e, st) {
      ErrorLogger.log('Failed to disarm tap-side SRC for Bit-Perfect',
          error: e, stackTrace: st, category: 'SettingsAudioActions');
    }
  }

  /// Keeps the tap-side SRC target on the route's mixer rate.
  ///
  /// This is what stops AudioFlinger from resampling the *finished* DSP: with a
  /// target set, the PCM tap converts to the mixer rate at Ultra quality ahead
  /// of the chain, so the mixer becomes a 1:1 copy. A route whose rate cannot be
  /// verified keeps the historical platform path; this never throws.
  Future<void> _syncTapSrcRate(AudioOutputInfo? info,
      {bool force = false, int? trackSampleRate}) async {
    if (_suppressTapSrcSync) return;
    if (!getIt.isRegistered<PulsrAudioHandler>()) return;
    // PROPERTY_OUTPUT_SAMPLE_RATE (`nativeSampleRate`) describes the primary
    // built-in/wired mixer, NOT USB DACs (whose HAL negotiates per-track rates)
    // and NOT Bluetooth. The remaster target must use the *source* track rate:
    // `info.sampleRate` is this app's AudioTrack rate, which already carries the
    // previous oversampling factor and would compound 44.1 -> 176.4 -> 705.6
    // across syncs.
    final isPrimaryOutput = info != null && !info.isUsbDac && !info.isBluetooth;
    final mixerRate = isPrimaryOutput ? (info.nativeSampleRate ?? 0) : 0;
    final rate = decideTapSrcTargetRate(
      enabled: state.outputFormatNegotiationEnabled,
      nativeSampleRate: mixerRate,
      bitPerfectActive: state.bitPerfectOutput ||
          _bitPerfectViaDirectStream ||
          (info?.isBitPerfectActive ?? false),
      isBluetooth: info?.isBluetooth ?? false,
      isSpeaker: info?.isSpeaker ?? false,
      deviceSampleRates: info?.supportedSampleRates ?? const <int>[],
    );
    if (!force && rate == _lastTapSrcTargetRate) return;
    _lastTapSrcTargetRate = rate;
    try {
      await getIt<PulsrAudioHandler>().setTapSrcRate(rate);
    } catch (e, st) {
      _lastTapSrcTargetRate = null;
      ErrorLogger.log('Failed to sync tap-side SRC rate ($rate)',
          error: e, stackTrace: st, category: 'Settings');
    }
  }

  /// Explicitly re-synchronizes the tap-side SRC rate against the active output
  /// and remaster oversampling policy (§8.1). [force] re-applies an unchanged
  /// target so a new reconstruction kernel is picked up by the sink rebuild.
  Future<void> syncTapSrcRate({bool force = false, int? trackSampleRate}) =>
      _syncTapSrcRate(state.currentOutputDevice,
          force: force, trackSampleRate: trackSampleRate);

  /// Dynamically raises the sink target buffer duration when streaming over a
  /// high-bitrate Bluetooth codec (LDAC 990kbps / aptX Lossless / LHDC) so the
  /// OS A2DP queue does not underrun, while preserving the user's configured
  /// floor when higher.
  Future<void> _syncDynamicOutputBuffer(AudioOutputInfo? info) async {
    if (info == null || !getIt.isRegistered<PulsrAudioHandler>()) return;
    if (!info.isBt) {
      _lastDynamicBtBufferMs = null;
      return;
    }
    final rec = recommendedBluetoothBufferMs(
      codecName: info.btCodecName,
      bitrateKbps: info.btEstimatedBitrateKbps,
      sampleRateHz: info.btSampleRateHz ?? info.sampleRate,
      isLeAudio: info.isLeAudio,
    );
    final effectiveBuffer =
        rec > state.aaudioTargetBufferMs ? rec : state.aaudioTargetBufferMs;
    if (effectiveBuffer == state.aaudioTargetBufferMs ||
        effectiveBuffer == _lastDynamicBtBufferMs) {
      return;
    }
    _lastDynamicBtBufferMs = effectiveBuffer;
    try {
      await getIt<PulsrAudioHandler>().setAaudioOutputEnabled(
        state.aaudioOutputEnabled,
        preferExclusive: state.aaudioPreferExclusive,
        targetBufferMs: effectiveBuffer,
      );
    } catch (e, st) {
      _lastDynamicBtBufferMs = null;
      ErrorLogger.log(
          'Failed to apply dynamic BT buffer (${effectiveBuffer}ms)',
          error: e,
          stackTrace: st,
          category: 'Settings');
    }
  }
}
