part of 'audio_handler.dart';

mixin PulsrAudioPlaybackExtras on BaseAudioHandler {
  // ── F1–F11 public API ──────────────────────────────────────────────
  // F1: AB loop
  void setAbPointA(Duration pos) =>
      abLoopManager.setA(pos, songId: currentSong?.id);

  void setAbPointB(Duration pos) =>
      abLoopManager.setB(pos, songId: currentSong?.id);

  void toggleAbLoop() => abLoopManager.toggle();

  void clearAbLoop() => abLoopManager.clear();

  /// Re-restores the persisted AB loop for the current song. Used by the
  /// PlayerCubit to sync loop UI after a track change completes. Clears a
  /// stale loop scoped to the previous track first, so its points never leak
  /// into the new track's UI state.
  Future<void> restoreAbLoopForCurrentSong({int? songId}) async {
    final id = songId ?? currentSong?.id;
    if (id == null) return;
    abLoopManager.onSongChanged(id);
    await abLoopManager.restoreForSong(id);
  }

  // F2: per-track delay
  String? get _currentTrackKey {
    final s = currentSong;
    if (s == null) return null;
    return TrackDelayManager.keyFor(
        songId: s.id, remoteId: s.remoteId, path: s.path);
  }

  int get currentTrackDelayMs => _currentTrackKey == null
      ? 0
      : trackDelayManager.getDelayMs(_currentTrackKey!);

  Duration get delayCompensatedPosition {
    final key = _currentTrackKey;
    return trackDelayManager.compensatedPosition(key, _activePlayer.position);
  }

  Future<void> setCurrentTrackDelay(int ms) async {
    final key = _currentTrackKey;
    if (key == null) return;
    trackDelayManager.setDelay(key, ms);
    await trackDelayManager.persist();
  }

  Future<void> setTrackDelayFor(String key, int ms) async {
    trackDelayManager.setDelay(key, ms);
    await trackDelayManager.persist();
  }

  // F3: hedged resolution toggle
  Future<void> setHedgedResolutionEnabled(bool v) async {
    hedgedResolutionEnabled = v;
    final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
    await prefs.setBool(PrefsKeys.hedgedResolutionEnabled, v);
  }

  // F4: adaptive quality
  Future<void> setAdaptiveQualityEnabled(bool v) async {
    adaptiveQualityManager.enabled = v;
    final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
    await prefs.setBool(PrefsKeys.adaptiveQualityEnabled, v);
  }

  Future<void> _maybeAdaptiveStepDown() async {
    if (!adaptiveQualityManager.enabled) return;
    final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
    final ceiling = prefs.getString(PrefsKeys.streamingQuality) ?? 'high';
    if (qualityRank(adaptiveQualityManager.currentQuality) >
        qualityRank(ceiling)) {
      adaptiveQualityManager.setQuality(ceiling);
    }
    final next = await adaptiveQualityManager.reportUnderrun();
    if (next != null) await _applyAdaptiveQuality(next);
  }

  Future<void> _maybeAdaptiveStepUp() async {
    if (!adaptiveQualityManager.enabled) return;
    final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
    final ceiling = prefs.getString(PrefsKeys.streamingQuality) ?? 'high';
    if (qualityRank(adaptiveQualityManager.currentQuality) >
        qualityRank(ceiling)) {
      adaptiveQualityManager.setQuality(ceiling);
    }
    final next = await adaptiveQualityManager.reportHealthy();
    if (next != null && qualityRank(next) <= qualityRank(ceiling)) {
      await _applyAdaptiveQuality(next);
    }
  }

  Future<void> _applyAdaptiveQuality(String newQuality) async {
    // A quality step-down landing mid-crossfade or during gapless playback
    // must not clobber the player or destroy the ConcatenatingAudioSource.
    if (_crossfadeManager.isCrossfading) return;
    if (_gaplessMode && _gaplessLoaded) return;
    final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
    final previousQuality = prefs.getString('adaptive_runtime_quality') ??
        prefs.getString('setting_streaming_quality') ??
        'high';
    try {
      await prefs.setString('adaptive_runtime_quality', newQuality);
      if (!_errorSubject.isClosed) {
        _errorSubject.add(
            'Quality adjusted to ${newQuality.toUpperCase()} for smooth playback');
      }
      final song = currentSong;
      if (song != null &&
          song.source == SongSource.youtube &&
          (song.remoteId?.isNotEmpty ?? false)) {
        _streamResolutionPipeline.invalidateCache(song.remoteId!);
        // Hot-swap mid-track: re-resolve at new quality, keep position.
        final pos = _activePlayer.position;
        final wasPlaying = _activePlayer.playing;
        // Capture, don't bump: incrementing the shared generation here used to
        // cancel any playSongAt/gapless load the user started in the meantime
        // (their post-await generation check failed, so nothing played).
        final generation = _playGeneration;
        try {
          final resolved = await _resolveStreamUrl(song, forceRefresh: true);
          // Bail if the track/queue changed while we re-resolved or if in gapless mode.
          if (generation != _playGeneration ||
              currentSong?.id != song.id ||
              _crossfadeManager.isCrossfading ||
              (_gaplessMode && _gaplessLoaded)) {
            return;
          }
          final tag = PulsrAudioHandler._songToMediaItem(song);
          final src = _buildResolvingYoutubeSource(
            song: song,
            tag: tag,
            initialResolved: resolved,
          );
          await _activePlayer.setAudioSource(src, initialPosition: pos);
          if (wasPlaying) unawaited(_activePlayer.play());
        } catch (_) {
          await prefs.setString('adaptive_runtime_quality', previousQuality);
          // Keep the manager's idea of the current tier in sync with what is
          // actually playing, or later step-up/step-down math is off by a tier.
          adaptiveQualityManager.setQuality(previousQuality);
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to apply adaptive quality',
          error: e, stackTrace: st, category: 'AudioHandler');
      try {
        await prefs.setString('adaptive_runtime_quality', previousQuality);
        adaptiveQualityManager.setQuality(previousQuality);
      } catch (e2, st2) {
        ErrorLogger.log('Failed to roll back runtime quality pref',
            error: e2, stackTrace: st2, category: 'AudioHandler');
      }
    }
  }

  // F6: gapless trim lookup for a song.
  GaplessTrim gaplessTrimFor(SongsTableData song) =>
      GaplessTrimHandler.trimFor(path: song.path, codec: song.codec);

  // F7: ducking control
  Future<void> setDuckingMode(String modeName) async {
    duckingController.setMode(DuckingController.parseMode(modeName));
    await duckingController.persist();
  }

  Future<void> setDuckingLevel(double level) async {
    duckingController.setLevel(level);
    await duckingController.persist();
  }

  // F8: multi-output routing
  Future<bool> setMultiOutputMode(MultiOutputMode mode) =>
      multiOutputRouter.setMode(mode);

  // F9: DSP snapshots
  Future<void> saveDspSnapshotForCurrent() async {
    final s = currentSong;
    if (s == null) return;
    // 'Unknown Album' / empty tags would share one key across unrelated tracks.
    if (!DspSnapshotStore.isUsableScope(s.album) ||
        !DspSnapshotStore.isUsableScope(s.artist)) {
      return;
    }
    dspSnapshotStore.save(
      DspSnapshotStore.albumKey(s.album, s.artist),
      DspSnapshot(
        presetName: _equalizerManager.currentPreset.name,
        gains: List<double>.from(_equalizerManager.currentPreset.gains),
        volumeBoost: _equalizerManager.volumeBoost,
        bassBoost: _equalizerManager.currentPreset.bassBoost,
        // Full effect chain (all JamesDSP / Phase-1 stages), not just the EQ
        // curve, so recall restores saturation/width/reverb/dynamics/etc.
        effects: _equalizerManager.captureEffectsState(),
        savedAt: DateTime.now(),
      ),
    );
    await dspSnapshotStore.persist();
  }

  Future<bool> recallDspSnapshotFor(SongsTableData song) async {
    final snap = dspSnapshotStore.recallFor(
        album: song.album, artist: song.artist, genre: song.genre);
    if (snap == null) return false;
    try {
      final effects = snap.effects;
      if (effects != null) {
        // Full-snapshot path: restore every captured DSP stage.
        await _equalizerManager.applyEffectsState(effects);
      } else {
        // Legacy v1 snapshot — only the graphic-EQ curve was captured.
        await _equalizerManager
            .applyPreset(EqPreset(name: snap.presetName, gains: snap.gains));
      }
      return true;
    } catch (e, st) {
      ErrorLogger.log('Failed to recall DSP snapshot',
          error: e, stackTrace: st, category: 'AudioHandler');
      return false;
    }
  }

  Future<void> setDspSnapshotEnabled(bool v) async {
    dspSnapshotStore.enabled = v;
    await dspSnapshotStore.persist();
  }

  // F10: silence-skip sensitivity. Native ExoPlayer stage is boolean-only,
  // so sensitivity is persisted and exposed via thresholdDb/minSilenceDuration
  // for UI truthfulness and future native thresholds; enabling still toggles
  // the native boolean stage.
  Future<void> setSilenceSkipSensitivity(int v) async {
    silenceSkipController.setSensitivity(v);
    final enabled =
        silenceSkipController.enabled && !await playbackRateMustRemainUnity();
    try {
      await _playerA.setSkipSilenceEnabled(enabled);
      await _playerB.setSkipSilenceEnabled(enabled);
    } catch (e, st) {
      ErrorLogger.logSwallowed(
          'PulsrAudioPlaybackExtras.setSilenceSkipSensitivity', e, st);
    }
    await silenceSkipController.persist();
  }

  // F11: bookmarks
  PlaybackBookmark? recallBookmarkFor(SongsTableData song) {
    final key = PlaybackBookmarkStore.keyFor(
        songId: song.id, remoteId: song.remoteId, path: song.path);
    return bookmarkStore.recall(key);
  }

  Future<void> clearBookmarkFor(SongsTableData song) async {
    final key = PlaybackBookmarkStore.keyFor(
        songId: song.id, remoteId: song.remoteId, path: song.path);
    bookmarkStore.remove(key);
    await bookmarkStore.persist();
  }

  Future<void> persistBookmarks() => bookmarkStore.persist();

  // Abstract contract supplied by the composing PulsrAudioHandler (same
  // library). Declaring these here keeps the mixin stateless and lets the
  // analyser type-check each mixin against the host's private members.
  AudioPlayer get _activePlayer;

  SharedPreferences? get _cachedPrefs;
  Future<bool> playbackRateMustRemainUnity();

  CrossfadeManager get _crossfadeManager;

  EqualizerManager get _equalizerManager;

  int get _playGeneration;

  AudioPlayer get _playerA;

  AudioPlayer get _playerB;

  Future<({String url, String? userAgent, String? cookies, String quality})>
      _resolveStreamUrl(SongsTableData song, {bool forceRefresh = false});

  YtmResolvingSource _buildResolvingYoutubeSource({
    required SongsTableData song,
    required MediaItem tag,
    ({
      String url,
      String? userAgent,
      String? cookies,
      String quality
    })? initialResolved,
  });

  StreamResolutionPipeline get _streamResolutionPipeline;

  AbLoopManager get abLoopManager;

  AdaptiveQualityManager get adaptiveQualityManager;

  PlaybackBookmarkStore get bookmarkStore;

  SongsTableData? get currentSong;

  DspSnapshotStore get dspSnapshotStore;

  DuckingController get duckingController;

  bool get hedgedResolutionEnabled;
  set hedgedResolutionEnabled(bool value);

  MultiOutputRouter get multiOutputRouter;

  SilenceSkipController get silenceSkipController;

  TrackDelayManager get trackDelayManager;

  bool get _gaplessMode;
  bool get _gaplessLoaded;
  StreamController<String> get _errorSubject;
}
