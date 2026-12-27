// lib/data/audio/equalizer_presets_and_effects_part.dart
part of 'equalizer_manager.dart';

/// Private persistence, state sanitization, and parametric profile helpers
/// extracted from [EqualizerManager] to keep the core file concise.
extension _EqualizerPersistenceOps on EqualizerManager {
  /// Prefs are untrusted input (older builds, manual edits, corrupt writes).
  /// Only the setters clamped before; restore pushed raw values to native.
  void _sanitizeRestoredState() {
    preampDb = DspParamRanges.preampDb.clamp(preampDb);
    final sanitizedGains = currentPreset.gains
        .map((g) => DspParamRanges.eqBandGainDb.clamp(g))
        .toList(growable: false);
    final sanitizedBassBoost =
        EqualizerManager._finiteClamp(currentPreset.bassBoost, 0.0, 1.0, 0.0);
    currentPreset = currentPreset.copyWith(
      gains: sanitizedGains,
      bassBoost: sanitizedBassBoost,
    );
    comparisonSlots[ComparisonSlot.slotA] = currentPreset;
    volumeBoost = DspParamRanges.volumeBoost
        .clampRaw(volumeBoost.isFinite ? volumeBoost : 0.0);
    virtualizerStrength =
        EqualizerManager._finiteClamp(virtualizerStrength, 0.0, 1.0, 0.0);
    crossfeedDelayUs =
        EqualizerManager._finiteClamp(crossfeedDelayUs, 200.0, 700.0, 350.0);
    crossfeedFeedDb =
        EqualizerManager._finiteClamp(crossfeedFeedDb, -15.0, -6.0, -9.0);
    crossfeedFcut =
        EqualizerManager._finiteClamp(crossfeedFcut, 200.0, 2000.0, 650.0);
    crossfeedMode =
        crossfeedMode < 0 ? 0 : (crossfeedMode > 3 ? 3 : crossfeedMode);
    hrtfAzimuth = EqualizerManager._finiteClamp(hrtfAzimuth, -90.0, 90.0, 30.0);
    hrtfElevation =
        EqualizerManager._finiteClamp(hrtfElevation, -45.0, 45.0, 0.0);
    limiterThresholdDb =
        DspParamRanges.limiterThresholdDb.clamp(limiterThresholdDb);
    limiterReleaseMs = DspParamRanges.limiterReleaseMs.clamp(limiterReleaseMs);
    limiterLookaheadMs =
        DspParamRanges.limiterLookaheadMs.clamp(limiterLookaheadMs);
    compressorRatio = DspParamRanges.compressorRatio.clamp(compressorRatio);
    compressorAttackMs =
        DspParamRanges.compressorAttackMs.clamp(compressorAttackMs);
    compressorMakeupGainDb =
        DspParamRanges.compressorMakeupGainDb.clamp(compressorMakeupGainDb);
    reverbWetDry = EqualizerManager._finiteClamp(reverbWetDry, 0.0, 1.0, 0.20);
    reverbPredelayMs =
        EqualizerManager._finiteClamp(reverbPredelayMs, 0.0, 150.0, 0.0);
    reverbDamping = EqualizerManager._finiteClamp(reverbDamping, 0.0, 1.0, 0.5);
    reverbCrossChannel =
        DspParamRanges.reverbCrossChannel.clamp(reverbCrossChannel);
    stereoBalance =
        EqualizerManager._finiteClamp(stereoBalance, -1.0, 1.0, 0.0);
    stereoWidth = EqualizerManager._finiteClamp(stereoWidth, 0.0, 2.0, 1.0);
    stereoWidthLow =
        EqualizerManager._finiteClamp(stereoWidthLow, 0.0, 2.0, 1.0);
    stereoWidthMid =
        EqualizerManager._finiteClamp(stereoWidthMid, 0.0, 2.0, 1.0);
    stereoWidthHigh =
        EqualizerManager._finiteClamp(stereoWidthHigh, 0.0, 2.0, 1.0);
    stereoWidthLowCrossoverHz = DspParamRanges.stereoWidthLowCrossoverHz
        .clamp(stereoWidthLowCrossoverHz);
    stereoWidthHighCrossoverHz = DspParamRanges.stereoWidthHighCrossoverHz
        .clamp(stereoWidthHighCrossoverHz);
    if (stereoWidthHighCrossoverHz <= stereoWidthLowCrossoverHz) {
      stereoWidthLowCrossoverHz = 160.0;
      stereoWidthHighCrossoverHz = 2500.0;
    }
    saturationDrive = DspParamRanges.saturationDrive
        .clampRaw(saturationDrive.isFinite ? saturationDrive : 0.3);
    saturationMix = DspParamRanges.saturationMix
        .clampRaw(saturationMix.isFinite ? saturationMix : 0.5);
    saturationTilt = DspParamRanges.saturationTilt
        .clampRaw(saturationTilt.isFinite ? saturationTilt : 0.3);
    saturationMode = DspParamRanges.saturationMode.clamp(saturationMode);
    loudnessContourIntensity = DspParamRanges.loudnessContourIntensity.clampRaw(
        loudnessContourIntensity.isFinite ? loudnessContourIntensity : 0.0);
    subCrossoverCornerHz = DspParamRanges.subCrossoverCornerHz
        .clampRaw(subCrossoverCornerHz.isFinite ? subCrossoverCornerHz : 80.0);
    subCrossoverGain = DspParamRanges.subCrossoverGain
        .clampRaw(subCrossoverGain.isFinite ? subCrossoverGain : 0.8);
    subCrossoverSlopeDbPerOct =
        !subCrossoverSlopeDbPerOct.isFinite || subCrossoverSlopeDbPerOct < 18.0
            ? 12.0
            : 24.0;
    lfeCrossoverHz = DspParamRanges.lfeCrossoverHz.clamp(lfeCrossoverHz);
    lfeLowPassHz = DspParamRanges.lfeLowPassHz.clamp(lfeLowPassHz);
    lfeSlopeDbPerOct =
        !lfeSlopeDbPerOct.isFinite || lfeSlopeDbPerOct < 18.0 ? 12.0 : 24.0;
    lfeGainDb = DspParamRanges.lfeGainDb.clamp(lfeGainDb);
    for (int ch = 0; ch < 8; ++ch) {
      channelManagerTrimDb[ch] =
          DspParamRanges.channelManagerTrimDb.clamp(channelManagerTrimDb[ch]);
      channelManagerDelayMs[ch] =
          DspParamRanges.channelManagerDelayMs.clamp(channelManagerDelayMs[ch]);
    }
    dynamicEqBands =
        dynamicEqBands.map((b) => b.sanitized()).toList(growable: false);
    multibandCompressorBands = multibandCompressorBands
        .map((b) => MultibandCompressorBandConfig(
              thresholdDb:
                  DspParamRanges.multibandThresholdDb.clamp(b.thresholdDb),
              ratio: DspParamRanges.multibandRatio.clamp(b.ratio),
              attackMs: DspParamRanges.multibandAttackMs.clamp(b.attackMs),
              releaseMs: DspParamRanges.multibandReleaseMs.clamp(b.releaseMs),
              kneeDb: DspParamRanges.multibandKneeDb.clamp(b.kneeDb),
              makeupGainDb:
                  DspParamRanges.multibandMakeupGainDb.clamp(b.makeupGainDb),
              enabled: b.enabled,
            ))
        .toList(growable: false);
    dynamicBassStrength = DspParamRanges.dynamicBassStrength
        .clampRaw(dynamicBassStrength.isFinite ? dynamicBassStrength : 1.0);
    dynamicBassPreset =
        DspParamRanges.dynamicBassPreset.clamp(dynamicBassPreset);
    dynamicBassXLow = DspParamRanges.dynamicBassXLow.clamp(dynamicBassXLow);
    dynamicBassXHigh = DspParamRanges.dynamicBassXHigh.clamp(dynamicBassXHigh);
    dynamicBassYLow = DspParamRanges.dynamicBassYLow.clamp(dynamicBassYLow);
    dynamicBassYHigh = DspParamRanges.dynamicBassYHigh.clamp(dynamicBassYHigh);
    if (dynamicBassXHigh <= dynamicBassXLow) {
      dynamicBassXHigh = (dynamicBassXLow + 100).clamp(20, 12000);
    }
    if (dynamicBassYHigh <= dynamicBassYLow) {
      dynamicBassYHigh = (dynamicBassYLow + 10).clamp(20, 300);
    }
    dynamicBassSideGainLow = DspParamRanges.dynamicBassSideGainLow.clampRaw(
        dynamicBassSideGainLow.isFinite ? dynamicBassSideGainLow : 0.10);
    dynamicBassSideGainHigh = DspParamRanges.dynamicBassSideGainHigh.clampRaw(
        dynamicBassSideGainHigh.isFinite ? dynamicBassSideGainHigh : 0.50);
    // Crossovers must stay strictly ordered; reset to defaults if a stored
    // set is inverted/non-finite (setMultibandCompressor enforces this too).
    if (!multibandCompressorF0.isFinite ||
        !multibandCompressorF1.isFinite ||
        !multibandCompressorF2.isFinite ||
        multibandCompressorF1 <= multibandCompressorF0 ||
        multibandCompressorF2 <= multibandCompressorF1) {
      multibandCompressorF0 = 160.0;
      multibandCompressorF1 = 1000.0;
      multibandCompressorF2 = 5000.0;
    }
  }

  Map<String, dynamic> _buildSavePreferencesMap() {
    final isQuranPreset =
        QuranModeProfile.isQuranPresetName(currentPreset.name);
    return <String, dynamic>{
      if (!isQuranPreset) ...{
        PrefsKeys.eqEnabled: isEnabled,
        PrefsKeys.eqPresetName: currentPreset.name,
        PrefsKeys.eqGains: json.encode(currentPreset.gains),
      },
      PrefsKeys.eq32BandMode: is32BandMode,
      PrefsKeys.eqBandCount: eqBandCount,
      PrefsKeys.eqCustomFrequencies: json.encode(customFrequencies),
      PrefsKeys.eqCustom32Frequencies: json.encode(custom32Frequencies),
      PrefsKeys.eqCustom64Frequencies: json.encode(custom64Frequencies),
      PrefsKeys.eqBassBoost: currentPreset.bassBoost,
      if (!isQuranPreset) ...{
        PrefsKeys.eqPreamp: preampDb,
        PrefsKeys.eqAutoPreampEnabled: autoPreampEnabled,
        PrefsKeys.eqDynamicsPreset: dynamicsPreset.name,
        PrefsKeys.eqDynamicsEnabled: isDynamicsEnabled,
      },
      PrefsKeys.eqVolumeBoost: volumeBoost,
      PrefsKeys.eqVirtualizerEnabled: isVirtualizerEnabled,
      PrefsKeys.eqVirtualizerStrength: virtualizerStrength,
      PrefsKeys.eqDynamicsBypassed: _isDynamicsBypassed,
      PrefsKeys.eqSpatializerEnabled: isSpatializerEnabled,
      PrefsKeys.crossfeedEnabled: crossfeedUserEnabled,
      PrefsKeys.crossfeedDelayUs: crossfeedDelayUs,
      PrefsKeys.crossfeedFeedDb: crossfeedFeedDb,
      PrefsKeys.crossfeedFcut: crossfeedFcut,
      PrefsKeys.crossfeedMode: crossfeedMode,
      PrefsKeys.hrtfBinauralEnabled: isHrtfEnabled,
      PrefsKeys.hrtfAzimuth: hrtfAzimuth,
      PrefsKeys.hrtfElevation: hrtfElevation,
      if (hrtfSofaPath != null) PrefsKeys.hrtfSofaPath: hrtfSofaPath!,
      PrefsKeys.lookaheadLimiterEnabled: isLimiterEnabled,
      PrefsKeys.lookaheadLimiterThresholdDb: limiterThresholdDb,
      PrefsKeys.lookaheadLimiterReleaseMs: limiterReleaseMs,
      PrefsKeys.lookaheadLimiterLookaheadMs: limiterLookaheadMs,
      // Only written once the user edits the compressor, so a fresh install
      // never has these keys and keeps the native brickwall defaults.
      if (_hasStoredCompressorParams) ...{
        PrefsKeys.compressorRatio: compressorRatio,
        PrefsKeys.compressorAttackMs: compressorAttackMs,
        PrefsKeys.compressorMakeupGainDb: compressorMakeupGainDb,
      },
      if (!isQuranPreset) ...{
        PrefsKeys.convolutionReverbEnabled: isReverbEnabled,
        PrefsKeys.convolutionReverbPreset: reverbPreset,
        PrefsKeys.convolutionReverbWetDry: reverbWetDry,
        PrefsKeys.convolutionReverbPredelayMs: reverbPredelayMs,
        PrefsKeys.convolutionReverbDamping: reverbDamping,
      },
      PrefsKeys.stereoBalance: stereoBalance,
      PrefsKeys.monoMix: monoMix,
      PrefsKeys.sincResamplerEnabled: isSincResamplerEnabled,
      if (!isQuranPreset) ...{
        PrefsKeys.saturationEnabled: isSaturationEnabled,
        PrefsKeys.saturationDrive: saturationDrive,
        PrefsKeys.saturationMix: saturationMix,
        PrefsKeys.saturationTilt: saturationTilt,
        PrefsKeys.saturationMode: saturationMode,
        PrefsKeys.saturationMultiband: saturationMultiband,
      },
      PrefsKeys.stereoWidthEnabled: isStereoWidthEnabled,
      PrefsKeys.stereoWidth: stereoWidth,
      PrefsKeys.stereoWidthMultiband: stereoWidthMultiband,
      PrefsKeys.stereoWidthLow: stereoWidthLow,
      PrefsKeys.stereoWidthMid: stereoWidthMid,
      PrefsKeys.stereoWidthHigh: stereoWidthHigh,
      PrefsKeys.stereoWidthLowCrossoverHz: stereoWidthLowCrossoverHz,
      PrefsKeys.stereoWidthHighCrossoverHz: stereoWidthHighCrossoverHz,
      PrefsKeys.loudnessContourEnabled: isLoudnessContourEnabled,
      PrefsKeys.loudnessContourIntensity: loudnessContourIntensity,
      PrefsKeys.subCrossoverEnabled: isSubCrossoverEnabled,
      PrefsKeys.subCrossoverCornerHz: subCrossoverCornerHz,
      PrefsKeys.subCrossoverSlopeDbPerOct: subCrossoverSlopeDbPerOct,
      PrefsKeys.subCrossoverGain: subCrossoverGain,
      PrefsKeys.subCrossoverBassMono: subCrossoverBassMono,
      PrefsKeys.subCrossoverAntiPop: subCrossoverAntiPop,
      PrefsKeys.channelManagerEnabled: isChannelManagerEnabled,
      PrefsKeys.channelManagerChannelCount: channelManagerChannelCount,
      PrefsKeys.channelManagerTrims: json.encode(channelManagerTrimDb),
      PrefsKeys.channelManagerDelays: json.encode(channelManagerDelayMs),
      PrefsKeys.lfeCrossoverEnabled: isLfeCrossoverEnabled,
      PrefsKeys.lfeCrossoverHz: lfeCrossoverHz,
      PrefsKeys.lfeLowPassHz: lfeLowPassHz,
      PrefsKeys.lfeSlopeDbPerOct: lfeSlopeDbPerOct,
      PrefsKeys.lfeGainDb: lfeGainDb,
      PrefsKeys.lfeChannelIndex: lfeChannelIndex,
      PrefsKeys.lfeRedirectBass: lfeRedirectBass,
      PrefsKeys.lowPowerRouteEnabled: isLowPowerRouteEnabled,
      PrefsKeys.dynamicEqEnabled: isDynamicEqEnabled,
      PrefsKeys.dynamicEqBands: json.encode(
        dynamicEqBands.map((b) => b.toJson()).toList(),
      ),
      PrefsKeys.reverbCrossChannel: reverbCrossChannel,
      PrefsKeys.multibandCompressorEnabled: isMultibandCompressorEnabled,
      PrefsKeys.multibandCompressorF0: multibandCompressorF0,
      PrefsKeys.multibandCompressorF1: multibandCompressorF1,
      PrefsKeys.multibandCompressorF2: multibandCompressorF2,
      PrefsKeys.multibandCompressorBands: json.encode(
        multibandCompressorBands.map((b) => b.toJson()).toList(),
      ),
      PrefsKeys.dynamicBassEnabled: isDynamicBassEnabled,
      PrefsKeys.dynamicBassStrength: dynamicBassStrength,
      PrefsKeys.dynamicBassXLow: dynamicBassXLow,
      PrefsKeys.dynamicBassXHigh: dynamicBassXHigh,
      PrefsKeys.dynamicBassYLow: dynamicBassYLow,
      PrefsKeys.dynamicBassYHigh: dynamicBassYHigh,
      PrefsKeys.dynamicBassSideGainLow: dynamicBassSideGainLow,
      PrefsKeys.dynamicBassSideGainHigh: dynamicBassSideGainHigh,
      PrefsKeys.dynamicBassPreset: dynamicBassPreset,
      PrefsKeys.viperDdcEnabled: isViperDdcEnabled,
      PrefsKeys.viperDdcProfileName: viperDdcProfileName,
      PrefsKeys.viperDdcContent: viperDdcContent,
      PrefsKeys.arbitraryEqEnabled: isArbitraryEqEnabled,
      PrefsKeys.arbitraryEqString: arbitraryEqString,
      PrefsKeys.arbitraryEqLinearPhase: arbitraryEqLinearPhase,
      PrefsKeys.liveProgEnabled: isLiveProgEnabled,
      PrefsKeys.liveProgCode: liveProgCode,
      PrefsKeys.liveProgSliders: encodeLiveProgSliders(liveProgSliders),
      PrefsKeys.dspPreference: dspPreference,
      PrefsKeys.ditherEnabled: isDitherEnabled,
      PrefsKeys.ditherTargetBitDepth: ditherTargetBitDepth,
      PrefsKeys.eqHeadphoneCorrectionMode: autoEqCorrectionMode.name,
    };
  }

  Future<void> _performSavePreferences() async {
    if (_isDisposed) return;
    try {
      final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
      final batch = _buildSavePreferencesMap();

      final changedEntries = batch.entries
          .where((e) =>
              !_lastPersisted.containsKey(e.key) ||
              _lastPersisted[e.key] != e.value)
          .toList(growable: false);
      await Future.wait(changedEntries.map((entry) {
        if (entry.value is bool) {
          return prefs.setBool(entry.key, entry.value as bool);
        } else if (entry.value is double) {
          return prefs.setDouble(entry.key, entry.value as double);
        } else if (entry.value is int) {
          return prefs.setInt(entry.key, entry.value as int);
        } else if (entry.value is String) {
          return prefs.setString(entry.key, entry.value as String);
        }
        return Future.value(true);
      }));
      for (final e in changedEntries) {
        _lastPersisted[e.key] = e.value;
      }
      // Single atomic pass — batch loop above already persisted everything.
      if (selectedHeadphoneProfile != null) {
        await prefs.setString(
          PrefsKeys.eqHeadphoneProfileId,
          selectedHeadphoneProfile!.id,
        );
      } else {
        await prefs.remove(PrefsKeys.eqHeadphoneProfileId);
      }
    } catch (e, st) {
      if (!_isDisposed) {
        ErrorLogger.log(
          'Failed to save equalizer preferences',
          error: e,
          stackTrace: st,
          category: 'EqualizerManager',
        );
      }
    }
  }

  void _performSavePreferencesSync() {
    final prefs = _cachedPrefs;
    if (prefs == null || _isDegradedForPower) return;
    try {
      final batch = _buildSavePreferencesMap();
      for (final entry in batch.entries) {
        if (entry.value is bool) {
          unawaited(prefs.setBool(entry.key, entry.value as bool));
        } else if (entry.value is double) {
          unawaited(prefs.setDouble(entry.key, entry.value as double));
        } else if (entry.value is int) {
          unawaited(prefs.setInt(entry.key, entry.value as int));
        } else if (entry.value is String) {
          unawaited(prefs.setString(entry.key, entry.value as String));
        }
      }
      if (selectedHeadphoneProfile != null) {
        unawaited(prefs.setString(
          PrefsKeys.eqHeadphoneProfileId,
          selectedHeadphoneProfile!.id,
        ));
      } else {
        unawaited(prefs.remove(PrefsKeys.eqHeadphoneProfileId));
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to clear persisted headphone profile ID',
          error: e, stackTrace: st, category: 'EqualizerManager');
    }
  }

  Future<bool> _applyParametricProfile(HeadphoneProfile profile) async {
    if (!PlatformCapabilities.isAndroid) return false;
    final filters = profile.filters;
    if (filters.isEmpty) return false;
    if (filters.length > EqualizerManager.equalizerMaxNativeBands) {
      ErrorLogger.log(
        'Profile ${profile.id} has ${filters.length} filters, '
        'exceeding the native $EqualizerManager.equalizerMaxNativeBands-band limit',
        category: 'EqualizerManager',
      );
      return false;
    }
    final frequencies = <double>[];
    final gains = <double>[];
    final qs = <double>[];
    final types = <int>[];
    for (final f in filters) {
      if (!f.frequency.isFinite || f.frequency <= 0 || !f.gain.isFinite) {
        continue;
      }
      frequencies.add(DspParamRanges.eqFilterFrequencyHz.clampRaw(f.frequency));
      gains.add(DspParamRanges.eqFilterGainDb.clampRaw(f.gain));
      qs.add(f.q.isFinite && f.q > 0
          ? DspParamRanges.eqFilterQ.clampRaw(f.q)
          : DspParamRanges.eqFilterQ.defaultValue);
      types.add(f.filterType);
    }
    if (frequencies.isEmpty) return false;
    final ok = await _effectsChannel.setNativeEqBandsBulk(
      frequencies: frequencies,
      gains: gains,
      qs: qs,
      types: types,
    );
    return ok;
  }
}

/// Phase-1 DSP stage setters (saturation, ViPER-DDC, loudness contour,
/// sub crossover, dynamic EQ, multiband compressor, dynamic bass,
/// bit-perfect bypass, DSP preference, and dither) mixed into
/// [EqualizerManager] so they remain virtually dispatched and mockable.
mixin _EqualizerEffectsMixin {
  AudioEffectsChannel get _effectsChannel;
  bool get _isDegradedForPower;
  int get ditherTargetBitDepth;
  set ditherTargetBitDepth(int value);
  String get dspPreference;
  set dspPreference(String value);
  int get dynamicBassPreset;
  set dynamicBassPreset(int value);
  double get dynamicBassSideGainHigh;
  set dynamicBassSideGainHigh(double value);
  double get dynamicBassSideGainLow;
  set dynamicBassSideGainLow(double value);
  double get dynamicBassStrength;
  set dynamicBassStrength(double value);
  int get dynamicBassXHigh;
  set dynamicBassXHigh(int value);
  int get dynamicBassXLow;
  set dynamicBassXLow(int value);
  int get dynamicBassYHigh;
  set dynamicBassYHigh(int value);
  int get dynamicBassYLow;
  set dynamicBassYLow(int value);
  List<DynamicEqBandConfig> get dynamicEqBands;
  set dynamicEqBands(List<DynamicEqBandConfig> value);
  bool get isBitPerfectBypass;
  set isBitPerfectBypass(bool value);
  bool get isBluetoothDitherEnabled;
  set isBluetoothDitherEnabled(bool value);
  bool get isBluetoothRoute;
  bool get isDitherEnabled;
  set isDitherEnabled(bool value);
  bool get isDynamicBassEnabled;
  set isDynamicBassEnabled(bool value);
  bool get isDynamicEqEnabled;
  set isDynamicEqEnabled(bool value);
  bool get isLoudnessContourEnabled;
  set isLoudnessContourEnabled(bool value);
  bool get isLowPowerRouteEnabled;
  set isLowPowerRouteEnabled(bool value);
  bool get isMultibandCompressorEnabled;
  set isMultibandCompressorEnabled(bool value);
  bool get isSaturationEnabled;
  set isSaturationEnabled(bool value);
  bool get isSubCrossoverEnabled;
  set isSubCrossoverEnabled(bool value);
  bool get isViperDdcEnabled;
  set isViperDdcEnabled(bool value);
  double get loudnessContourIntensity;
  set loudnessContourIntensity(double value);
  double get loudnessVolumeLinear;
  set loudnessVolumeLinear(double value);
  List<MultibandCompressorBandConfig> get multibandCompressorBands;
  set multibandCompressorBands(List<MultibandCompressorBandConfig> value);
  double get multibandCompressorF0;
  set multibandCompressorF0(double value);
  double get multibandCompressorF1;
  set multibandCompressorF1(double value);
  double get multibandCompressorF2;
  set multibandCompressorF2(double value);
  double get saturationDrive;
  set saturationDrive(double value);
  double get saturationMix;
  set saturationMix(double value);
  int get saturationMode;
  set saturationMode(int value);
  bool get saturationMultiband;
  set saturationMultiband(bool value);
  double get saturationTilt;
  set saturationTilt(double value);
  bool get subCrossoverAntiPop;
  set subCrossoverAntiPop(bool value);
  bool get subCrossoverBassMono;
  set subCrossoverBassMono(bool value);
  double get subCrossoverCornerHz;
  set subCrossoverCornerHz(double value);
  double get subCrossoverGain;
  set subCrossoverGain(double value);
  double get subCrossoverSlopeDbPerOct;
  set subCrossoverSlopeDbPerOct(double value);
  String get viperDdcContent;
  set viperDdcContent(String value);
  String get viperDdcProfileName;
  set viperDdcProfileName(String value);
  void _debouncedSavePreferences();
  void _syncPipeline();

  // --- PHASE 1 DSP EXPANSION STAGES ---

  Future<void> setSaturation(
    bool enabled, {
    double? drive,
    double? mix,
    double? tilt,
    int? mode,
    bool? multiband,
  }) async {
    final prevDrive = saturationDrive;
    final prevMix = saturationMix;
    final prevTilt = saturationTilt;
    final prevMode = saturationMode;
    final prevMultiband = saturationMultiband;
    final prevEnabled = isSaturationEnabled;

    final targetDrive =
        drive != null ? DspParamRanges.saturationDrive.clamp(drive) : prevDrive;
    final targetMix =
        mix != null ? DspParamRanges.saturationMix.clamp(mix) : prevMix;
    final targetTilt =
        tilt != null ? DspParamRanges.saturationTilt.clamp(tilt) : prevTilt;
    final targetMode =
        mode != null ? DspParamRanges.saturationMode.clamp(mode) : prevMode;
    final targetMultiband = multiband ?? prevMultiband;

    try {
      if (PlatformCapabilities.isAndroid) {
        await _effectsChannel.setSaturationParams(
          targetDrive,
          targetMix,
          targetTilt,
          mode: targetMode,
          multiband: targetMultiband,
        );
        if (enabled != prevEnabled) {
          await _effectsChannel.setSaturationEnabled(enabled);
        }
      }
      saturationDrive = targetDrive;
      saturationMix = targetMix;
      saturationTilt = targetTilt;
      saturationMode = targetMode;
      saturationMultiband = targetMultiband;
      isSaturationEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      saturationDrive = prevDrive;
      saturationMix = prevMix;
      saturationTilt = prevTilt;
      saturationMode = prevMode;
      saturationMultiband = prevMultiband;
      isSaturationEnabled = prevEnabled;
      ErrorLogger.log('Failed to set saturation',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  Future<void> setSaturationMultiband(bool multiband) async {
    final prevMultiband = saturationMultiband;
    try {
      if (PlatformCapabilities.isAndroid) {
        await _effectsChannel.setSaturationMultiband(multiband);
      }
      saturationMultiband = multiband;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      saturationMultiband = prevMultiband;
      ErrorLogger.log('Failed to set saturation multiband',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  // --- JAMESDSP FEATURE PARITY STAGES ---

  Future<void> setViperDdc(
    bool enabled, {
    String? profileName,
    List<double>? coeffs,
    String? ddcContent,
  }) async {
    final prevDdcContent = viperDdcContent;
    final prevDdcName = viperDdcProfileName;
    final prevEnabled = isViperDdcEnabled;

    final targetDdcName = profileName ?? prevDdcName;
    final resolvedContent = ddcContent ??
        (coeffs != null && coeffs.isNotEmpty ? coeffs.join(' ') : null);
    final targetDdcContent =
        (resolvedContent != null && resolvedContent.isNotEmpty)
            ? resolvedContent
            : prevDdcContent;

    try {
      if (PlatformCapabilities.isAndroid) {
        if (targetDdcContent.isNotEmpty && enabled) {
          final loaded = await _effectsChannel.loadViperDdc(
            ddcContent: targetDdcContent,
            profileName: targetDdcName,
          );
          if (!loaded) {
            throw StateError('ViPER-DDC profile was rejected');
          }
        } else if (resolvedContent != null && resolvedContent.isNotEmpty) {
          final loaded = await _effectsChannel.loadViperDdc(
            ddcContent: resolvedContent,
            profileName: targetDdcName,
          );
          if (!loaded) {
            throw StateError('ViPER-DDC profile was rejected');
          }
        }
        await _effectsChannel.setViperDdcEnabled(enabled);
      }
      viperDdcContent = targetDdcContent;
      viperDdcProfileName = targetDdcName;
      isViperDdcEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      viperDdcContent = prevDdcContent;
      viperDdcProfileName = prevDdcName;
      isViperDdcEnabled = prevEnabled;
      ErrorLogger.log('Failed to set ViPER-DDC',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  /// Sets the loudness contour. The contour lift is computed against
  /// [loudnessVolumeLinear], which is kept in sync with the playback volume
  /// stage via [updateLoudnessVolume].
  ///
  /// On a genuine OFF->ON transition the driving volume is seeded from the
  /// ANDROID system STREAM_MUSIC volume so the equal-loudness lift engages
  /// against the hardware level, not the in-app software slider (which
  /// defaults to 100% and left the contour inert). The audio handler keeps it
  /// in sync afterwards from the onSystemVolumeChanged stream.
  Future<void> setLoudnessContour(bool enabled, {double? intensity}) async {
    final wasEnabled = isLoudnessContourEnabled;
    final prevIntensity = loudnessContourIntensity;
    final prevVolumeLinear = loudnessVolumeLinear;

    final targetIntensity = intensity != null
        ? DspParamRanges.loudnessContourIntensity.clamp(intensity)
        : prevIntensity;
    var targetVolumeLinear = prevVolumeLinear;

    if (enabled && !wasEnabled && PlatformCapabilities.isAndroid) {
      // Query once on enable. getSystemMusicVolume returns -1.0 when
      // unavailable; that fails the range check below so the previous
      // software-fed [loudnessVolumeLinear] is kept as the fallback.
      try {
        final sysRatio = await _effectsChannel.getSystemMusicVolume();
        if (sysRatio.isFinite && sysRatio >= 0.0) {
          targetVolumeLinear = DspParamRanges.volumeLinear.clampRaw(sysRatio);
        }
      } catch (e, st) {
        ErrorLogger.log(
          'Failed to seed loudness contour from system volume',
          error: e,
          stackTrace: st,
          category: 'EqualizerManager',
        );
      }
    }
    try {
      if (PlatformCapabilities.isAndroid) {
        await _effectsChannel.setLoudnessContourParams(
          targetIntensity,
          targetVolumeLinear,
        );
        await _effectsChannel.setLoudnessContourEnabled(enabled);
      }
      loudnessContourIntensity = targetIntensity;
      loudnessVolumeLinear = targetVolumeLinear;
      isLoudnessContourEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      loudnessContourIntensity = prevIntensity;
      loudnessVolumeLinear = prevVolumeLinear;
      isLoudnessContourEnabled = wasEnabled;
      ErrorLogger.log('Failed to set loudness contour',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  // Default OFF so the first-launch chain is strictly neutral at EVERY volume —
  // nothing auto-applies a tonal change without the user opting in. The loudness
  // contour is a manual toggle (and, when enabled, is system-volume-driven); set
  // this true only if auto equal-loudness-at-low-volume is explicitly wanted.
  bool autoLoudnessContour = false;
  bool _autoLoudnessEngaged = false;
  double autoLoudnessLowThreshold = 0.3;
  double autoLoudnessHighThreshold = 0.5;

  /// Pushes the current volume-stage value to the engine so the loudness
  /// contour follows the listening level. Automatically toggles loudness contour
  /// on when volume drops below 0.3 and off when it rises above 0.5.
  Future<void> updateLoudnessVolume(double volumeLinear) async {
    loudnessVolumeLinear = DspParamRanges.volumeLinear.clamp(volumeLinear);
    if (autoLoudnessContour && !_isDegradedForPower && !isBitPerfectBypass) {
      if (loudnessVolumeLinear <= autoLoudnessLowThreshold &&
          !isLoudnessContourEnabled) {
        _autoLoudnessEngaged = true;
        await setLoudnessContour(true, intensity: 0.6);
      } else if (loudnessVolumeLinear >= autoLoudnessHighThreshold &&
          _autoLoudnessEngaged) {
        _autoLoudnessEngaged = false;
        await setLoudnessContour(false);
      }
    }
    if (PlatformCapabilities.isAndroid && isLoudnessContourEnabled) {
      await _effectsChannel.setLoudnessContourParams(
        loudnessContourIntensity,
        loudnessVolumeLinear,
      );
    }
  }

  Future<void> setSubCrossover(
    bool enabled, {
    double? cornerHz,
    double? slopeDbPerOct,
    double? gain,
    bool? bassMono,
    bool? antiPop,
  }) async {
    final prevCornerHz = subCrossoverCornerHz;
    final prevSlope = subCrossoverSlopeDbPerOct;
    final prevGain = subCrossoverGain;
    final prevBassMono = subCrossoverBassMono;
    final prevAntiPop = subCrossoverAntiPop;
    final prevEnabled = isSubCrossoverEnabled;

    final targetCornerHz = cornerHz != null
        ? DspParamRanges.subCrossoverCornerHz.clamp(cornerHz)
        : prevCornerHz;
    final targetSlope = slopeDbPerOct != null
        ? DspParamRanges.normalizeSubCrossoverSlope(slopeDbPerOct)
        : prevSlope;
    final targetGain =
        gain != null ? DspParamRanges.subCrossoverGain.clamp(gain) : prevGain;
    final targetBassMono = bassMono ?? prevBassMono;
    final targetAntiPop = antiPop ?? prevAntiPop;

    try {
      if (PlatformCapabilities.isAndroid) {
        await _effectsChannel.setSubCrossoverParams(
          targetCornerHz,
          targetSlope,
          targetGain,
          bassMono: targetBassMono,
          antiPop: targetAntiPop,
        );
        await _effectsChannel.setSubCrossoverEnabled(enabled);
      }
      subCrossoverCornerHz = targetCornerHz;
      subCrossoverSlopeDbPerOct = targetSlope;
      subCrossoverGain = targetGain;
      subCrossoverBassMono = targetBassMono;
      subCrossoverAntiPop = targetAntiPop;
      isSubCrossoverEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      subCrossoverCornerHz = prevCornerHz;
      subCrossoverSlopeDbPerOct = prevSlope;
      subCrossoverGain = prevGain;
      subCrossoverBassMono = prevBassMono;
      subCrossoverAntiPop = prevAntiPop;
      isSubCrossoverEnabled = prevEnabled;
      ErrorLogger.log('Failed to set sub crossover',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  // --- MULTICHANNEL CHANNEL MANAGER ---

  // --- LOW-POWER ROUTE ---

  Future<void> setLowPowerRoute(bool enabled) async {
    isLowPowerRouteEnabled = enabled;
    if (PlatformCapabilities.isAndroid) {
      await _effectsChannel.setLowPowerRoute(enabled);
    }
    _debouncedSavePreferences();
  }

  Future<void> setDynamicEq(bool enabled) async {
    final prevEnabled = isDynamicEqEnabled;
    try {
      if (PlatformCapabilities.isAndroid) {
        await _pushDynamicEqConfig();
        await _effectsChannel.setDynamicEqEnabled(enabled);
      }
      isDynamicEqEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      isDynamicEqEnabled = prevEnabled;
      ErrorLogger.log('Failed to set dynamic EQ',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  Future<void> setDynamicEqBand(int index, DynamicEqBandConfig band) async {
    if (index < 0 || index >= dynamicEqBands.length) {
      ErrorLogger.log(
        'Rejected DynamicEQ band index $index (0..${dynamicEqBands.length - 1})',
        category: 'EqualizerManager',
      );
      return;
    }
    // Sanitize to the ranges the native DynamicEQ stage honors (see
    // DynamicEQ::setBand) so the stored Dart state never diverges from what
    // the DSP actually applies.
    final sanitized = band.sanitized();
    final bands = List<DynamicEqBandConfig>.from(dynamicEqBands);
    bands[index] = sanitized;
    dynamicEqBands = bands;
    if (PlatformCapabilities.isAndroid && isDynamicEqEnabled) {
      await _effectsChannel.setDynamicEqBand(
        index,
        frequency: sanitized.frequency,
        q: sanitized.q,
        thresholdDb: sanitized.thresholdDb,
        ratio: sanitized.ratio,
        attackMs: sanitized.attackMs,
        releaseMs: sanitized.releaseMs,
        maxCutDb: sanitized.maxCutDb,
        maxBoostDb: sanitized.maxBoostDb,
        mode: sanitized.mode,
        filterType: sanitized.filterType,
        enabled: sanitized.enabled,
      );
    }
    _debouncedSavePreferences();
  }

  Future<void> addDynamicEqBand() async {
    if (dynamicEqBands.length >= 8) return;
    final bands = List<DynamicEqBandConfig>.from(dynamicEqBands);
    bands.add(const DynamicEqBandConfig());
    dynamicEqBands = bands;
    if (PlatformCapabilities.isAndroid && isDynamicEqEnabled) {
      await _pushDynamicEqConfig();
    }
    _debouncedSavePreferences();
  }

  Future<void> removeDynamicEqBand(int index) async {
    if (index < 0 || index >= dynamicEqBands.length) {
      ErrorLogger.log(
        'Rejected DynamicEQ band removal at index $index',
        category: 'EqualizerManager',
      );
      return;
    }
    final bands = List<DynamicEqBandConfig>.from(dynamicEqBands);
    bands.removeAt(index);
    dynamicEqBands = bands;
    if (PlatformCapabilities.isAndroid && isDynamicEqEnabled) {
      await _pushDynamicEqConfig();
    }
    _debouncedSavePreferences();
  }

  /// Pushes band count + every band (bulk) so the native DynamicEQ stage
  /// matches the Dart-side band list atomically.
  Future<void> _pushDynamicEqConfig() async {
    if (!PlatformCapabilities.isAndroid) return;
    await _effectsChannel.setDynamicEqBandCount(dynamicEqBands.length);
    for (int i = 0; i < dynamicEqBands.length; i++) {
      final band = dynamicEqBands[i];
      await _effectsChannel.setDynamicEqBand(
        i,
        frequency: band.frequency,
        q: band.q,
        thresholdDb: band.thresholdDb,
        ratio: band.ratio,
        attackMs: band.attackMs,
        releaseMs: band.releaseMs,
        maxCutDb: band.maxCutDb,
        maxBoostDb: band.maxBoostDb,
        mode: band.mode,
        filterType: band.filterType,
        enabled: band.enabled,
      );
    }
  }

  Future<void> setMultibandCompressor(
    bool enabled, {
    List<MultibandCompressorBandConfig>? bands,
    double? f0,
    double? f1,
    double? f2,
  }) async {
    if (bands != null) multibandCompressorBands = List.from(bands);
    if (f0 != null) {
      multibandCompressorF0 = DspParamRanges.multibandCompressorF0.clamp(f0);
    }
    if (f1 != null) {
      multibandCompressorF1 = DspParamRanges.multibandCompressorF1.clamp(f1);
    }
    if (f2 != null) {
      multibandCompressorF2 = DspParamRanges.multibandCompressorF2.clamp(f2);
    }
    // Crossovers must stay strictly ordered (f0 < f1 < f2); individual
    // clamps alone allow inversions such as f0=500 > f1=200.
    if (multibandCompressorF1 <= multibandCompressorF0) {
      multibandCompressorF1 = DspParamRanges.multibandCompressorF1
          .clampRaw(multibandCompressorF0 + 50.0);
    }
    if (multibandCompressorF2 <= multibandCompressorF1) {
      multibandCompressorF2 = DspParamRanges.multibandCompressorF2
          .clampRaw(multibandCompressorF1 + 500.0);
    }
    // Second pass: the clamps above can themselves collapse the ordering at
    // the range edges, so pull the lower crossover down instead.
    if (multibandCompressorF1 <= multibandCompressorF0) {
      multibandCompressorF0 = DspParamRanges.multibandCompressorF0
          .clampRaw(multibandCompressorF1 - 50.0);
    }
    if (multibandCompressorF2 <= multibandCompressorF1) {
      multibandCompressorF1 = DspParamRanges.multibandCompressorF1
          .clampRaw(multibandCompressorF2 - 500.0);
    }
    if (PlatformCapabilities.isAndroid) {
      await _pushMultibandCompressorConfig();
      await _effectsChannel.setMultibandCompressorEnabled(enabled);
    }
    isMultibandCompressorEnabled = enabled;
    _debouncedSavePreferences();
    _syncPipeline();
  }

  Future<void> setMultibandCompressorBand(
    int index,
    MultibandCompressorBandConfig band,
  ) async {
    if (index < 0 || index >= multibandCompressorBands.length) {
      ErrorLogger.log(
        'Rejected multiband compressor band index $index',
        category: 'EqualizerManager',
      );
      return;
    }
    final bands =
        List<MultibandCompressorBandConfig>.from(multibandCompressorBands);
    bands[index] = band;
    multibandCompressorBands = bands;
    if (PlatformCapabilities.isAndroid && isMultibandCompressorEnabled) {
      await _effectsChannel.setMultibandCompressorBand(
        index,
        thresholdDb: band.thresholdDb,
        ratio: band.ratio,
        attackMs: band.attackMs,
        releaseMs: band.releaseMs,
        kneeDb: band.kneeDb,
        makeupGainDb: band.makeupGainDb,
        enabled: band.enabled,
      );
    }
    _debouncedSavePreferences();
  }

  Future<void> _pushMultibandCompressorConfig() async {
    if (!PlatformCapabilities.isAndroid) return;
    await _effectsChannel.setMultibandCompressorCrossovers(
      f0: multibandCompressorF0,
      f1: multibandCompressorF1,
      f2: multibandCompressorF2,
    );
    for (int i = 0; i < multibandCompressorBands.length; i++) {
      final band = multibandCompressorBands[i];
      await _effectsChannel.setMultibandCompressorBand(
        i,
        thresholdDb: band.thresholdDb,
        ratio: band.ratio,
        attackMs: band.attackMs,
        releaseMs: band.releaseMs,
        kneeDb: band.kneeDb,
        makeupGainDb: band.makeupGainDb,
        enabled: band.enabled,
      );
    }
  }

  // --- NATIVE C++ DYNAMIC BASS (DYNAMIC SYSTEM) ---

  Future<void> setDynamicBass({
    required bool enabled,
    double? strength,
    int? xLow,
    int? xHigh,
    int? yLow,
    int? yHigh,
    double? sideGainLow,
    double? sideGainHigh,
    int? preset,
  }) async {
    final prevStrength = dynamicBassStrength;
    final prevPreset = dynamicBassPreset;
    final prevXLow = dynamicBassXLow;
    final prevXHigh = dynamicBassXHigh;
    final prevYLow = dynamicBassYLow;
    final prevYHigh = dynamicBassYHigh;
    final prevSideGainLow = dynamicBassSideGainLow;
    final prevSideGainHigh = dynamicBassSideGainHigh;
    final prevEnabled = isDynamicBassEnabled;

    final targetStrength = strength != null
        ? DspParamRanges.dynamicBassStrength.clamp(strength)
        : prevStrength;
    final targetPreset = preset != null
        ? DspParamRanges.dynamicBassPreset.clamp(preset)
        : prevPreset;

    int targetXLow = prevXLow;
    int targetXHigh = prevXHigh;
    int targetYLow = prevYLow;
    int targetYHigh = prevYHigh;
    double targetSideGainLow = prevSideGainLow;
    double targetSideGainHigh = prevSideGainHigh;

    if (targetPreset > 0) {
      if (xLow != null ||
          xHigh != null ||
          yLow != null ||
          yHigh != null ||
          sideGainLow != null ||
          sideGainHigh != null) {
        ErrorLogger.log(
          'Custom DynamicBass values ignored while preset $targetPreset is active',
          category: 'EqualizerManager',
        );
      }
      final p = DynamicBassConfig.builtinPresets.firstWhere(
        (it) => it.id == targetPreset,
        orElse: () => DynamicBassConfig.builtinPresets.first,
      );
      targetXLow = p.xLow;
      targetXHigh = p.xHigh;
      targetYLow = p.yLow;
      targetYHigh = p.yHigh;
      targetSideGainLow = p.sideGainLow;
      targetSideGainHigh = p.sideGainHigh;
    } else {
      if (xLow != null) {
        targetXLow = DspParamRanges.dynamicBassXLow.clamp(xLow);
      }
      if (xHigh != null) {
        targetXHigh = DspParamRanges.dynamicBassXHigh.clamp(xHigh);
      }
      if (yLow != null) {
        targetYLow = DspParamRanges.dynamicBassYLow.clamp(yLow);
      }
      if (yHigh != null) {
        targetYHigh = DspParamRanges.dynamicBassYHigh.clamp(yHigh);
      }
      if (sideGainLow != null) {
        targetSideGainLow =
            DspParamRanges.dynamicBassSideGainLow.clamp(sideGainLow);
      }
      if (sideGainHigh != null) {
        targetSideGainHigh =
            DspParamRanges.dynamicBassSideGainHigh.clamp(sideGainHigh);
      }
      // The native filters require xLow < xHigh and yLow < yHigh. Independent
      // per-field clamps could leave an inverted (effectively silent) mid band.
      if (targetXHigh <= targetXLow) {
        targetXHigh = (targetXLow + 100).clamp(20, 12000);
      }
      if (targetYHigh <= targetYLow) {
        targetYHigh = (targetYLow + 10).clamp(20, 300);
      }
    }

    try {
      if (PlatformCapabilities.isAndroid) {
        await _effectsChannel.setDynamicBassParams(
          enabled: enabled,
          strength: targetStrength,
          xLow: targetXLow,
          xHigh: targetXHigh,
          yLow: targetYLow,
          yHigh: targetYHigh,
          sideGainLow: targetSideGainLow,
          sideGainHigh: targetSideGainHigh,
          devicePreset: targetPreset,
        );
      }
      dynamicBassStrength = targetStrength;
      dynamicBassPreset = targetPreset;
      dynamicBassXLow = targetXLow;
      dynamicBassXHigh = targetXHigh;
      dynamicBassYLow = targetYLow;
      dynamicBassYHigh = targetYHigh;
      dynamicBassSideGainLow = targetSideGainLow;
      dynamicBassSideGainHigh = targetSideGainHigh;
      isDynamicBassEnabled = enabled;
      _debouncedSavePreferences();
      _syncPipeline();
    } catch (e, st) {
      dynamicBassStrength = prevStrength;
      dynamicBassPreset = prevPreset;
      dynamicBassXLow = prevXLow;
      dynamicBassXHigh = prevXHigh;
      dynamicBassYLow = prevYLow;
      dynamicBassYHigh = prevYHigh;
      dynamicBassSideGainLow = prevSideGainLow;
      dynamicBassSideGainHigh = prevSideGainHigh;
      isDynamicBassEnabled = prevEnabled;
      ErrorLogger.log('Failed to set dynamic bass',
          error: e, stackTrace: st, category: 'EqualizerManager');
      rethrow;
    }
  }

  /// Owned bypass: stores state, pushes to native (with DoP mirror), and
  /// syncs the pipeline mirror so reattach/route resync restores it.
  Future<void> setBypassDspForBitPerfect(bool bypass, {bool? isDop}) async {
    if (PlatformCapabilities.isAndroid) {
      await _effectsChannel.setBypassDspForBitPerfect(bypass, isDop: isDop);
    }
    isBitPerfectBypass = bypass;
    _syncPipeline();
  }

  /// Level-Matched A/B Bypass: instant level-matched A/B comparison without volume drop.
  Future<void> setBypassCompare({
    required bool bypass,
    double gainCompensationDb = 0.0,
  }) async {
    if (PlatformCapabilities.isAndroid) {
      await _effectsChannel.setBypassCompare(
        bypass: bypass,
        gainCompensationDb: gainCompensationDb,
      );
    }
  }

  /// Owned DSP-preference routing. Persisted to the same key SettingsCubit
  /// uses, so both writers converge instead of diverging.
  Future<void> setDspPreference(String preference) async {
    final p = preference.toLowerCase();
    dspPreference = (p == 'oem' || p == 'auto') ? p : 'native';
    if (PlatformCapabilities.isAndroid) {
      await _effectsChannel.setDspPreference(dspPreference);
    }
    _debouncedSavePreferences();
    _syncPipeline();
  }

  /// TPDF dither toggle (native stage; auto-skipped on BT routes unless
  /// [allowBluetoothDither] is set by the Bluetooth Hi-Res opt-in).
  Future<void> setDither(bool enabled,
      {int? targetBitDepth, bool? allowBluetoothDither}) async {
    isDitherEnabled = enabled;
    if (targetBitDepth != null &&
        (targetBitDepth == 16 ||
            targetBitDepth == 24 ||
            targetBitDepth == 32)) {
      ditherTargetBitDepth = targetBitDepth;
    }
    if (allowBluetoothDither != null) {
      isBluetoothDitherEnabled = allowBluetoothDither;
    }
    if (PlatformCapabilities.isAndroid) {
      await _effectsChannel.setDitherParams(
        enabled: isDitherEnabled,
        targetBitDepth: ditherTargetBitDepth,
        isBluetooth: isBluetoothRoute,
        allowBluetoothDither: isBluetoothDitherEnabled,
      );
    }
    _debouncedSavePreferences();
    _syncPipeline();
  }
}
