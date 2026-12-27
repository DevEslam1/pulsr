part of 'audio_handler.dart';

mixin PulsrAudioTransport on BaseAudioHandler {
  @override
  Future<void> play() async {
    if (playNativeDsdIfActive()) return;
    _resumePositionSaving();
    // A user/system-initiated play clears the becoming-noisy auto-resume
    // arming so only a becoming-noisy pause keeps it armed (item 2).
    _pausedForNoisy = false;
    unawaited(() async {
      try {
        final s = await AudioSession.instance;
        await s.setActive(true);
      } catch (e, st) {
        ErrorLogger.log('Failed to activate audio session on play',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }());
    ErrorLogger.addBreadcrumb('Playback started', category: 'player');
    // A restored YouTube session in the crossfade engine is left with no source
    // loaded (see restoreLastPlaybackSession); resolve and start it on the first
    // play. The gapless engine instead sets a non-preloaded concat at restore,
    // so play() below prepares and starts it lazily with no special-casing.
    final pending = _pendingLazyPosition;
    if (pending != null && currentSong != null) {
      _pendingLazyPosition = null;
      if (!_gaplessMode) {
        return playSongAt(_currentIndex, initialPosition: pending);
      } else if (!_gaplessLoaded) {
        return _loadGaplessQueue(initialPosition: pending, preload: true);
      }
    }
    final volumeSync = _syncOutputVolumeBeforeLoad();
    if (volumeSync != null || _shouldForwardSystemVolumeToOutput()) {
      final startGen = _playGeneration;
      _pendingPlaybackStart = true;
      if (volumeSync != null) await volumeSync;
      if (startGen != _playGeneration || !_pendingPlaybackStart) return;
      await _reapplyActiveVolume();
      if (startGen != _playGeneration || !_pendingPlaybackStart) return;
      _pendingPlaybackStart = false;
    }
    final player = _activePlayer;
    try {
      player.dspClearGainCurve().catchError((_) => false);
    } catch (e, st) {
      ErrorLogger.log('Failed to clear gain curve on player',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    // A finished track is parked in `completed` at its end; play() alone will
    // not restart it (which is why skipToNext/skipToPrevious seek to zero before
    // playing at end-of-queue). Seek to the head first so an explicit play — the
    // resume tap on the finished song, togglePlayPause, or the notification /
    // widget play button — replays it instead of no-opping in `completed`.
    // A merely paused (ready) track is untouched, so it still resumes in place.
    if (player.processingState == ProcessingState.completed) {
      if (!_gaplessMode || !_gaplessLoaded) {
        return playSongAt(0, initialPosition: Duration.zero);
      }
      try {
        if (_songs.isNotEmpty) {
          await player.seek(Duration.zero, index: 0);
          _lastGaplessIndex = 0;
          _currentIndex = 0;
          _savedQueueIndex = 0;
          final song = _songs[0];
          final fastArtUri =
              song.artworkUri != null ? Uri.tryParse(song.artworkUri!) : null;
          mediaItem.add(PulsrAudioHandler._songToMediaItem(song, fastArtUri));
          _notifyTrackChanged(song);
        } else {
          await player.seek(Duration.zero);
        }
      } catch (e, st) {
        ErrorLogger.log('Failed to seek completed player to start',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
      final f = player.play();
      _broadcastState(player.playbackEvent);
      await f;
      return;
    }
    final playFuture = player.play();
    _broadcastState(player.playbackEvent);
    await playFuture;
  }

  @override
  Future<void> pause() async {
    if (pauseNativeDsdIfActive()) return;
    if (_pendingPlaybackStart) _playGeneration++;
    _pendingPlaybackStart = false;
    // A deliberate pause invalidates any pending interruption snapshot so a
    // later call can still pause us (B-1); the previous code only cleared the
    // "was playing" half, leaving the active flag set.
    _interruption.onUserPause();
    // A user pause clears the becoming-noisy auto-resume arming; the
    // becoming-noisy handler re-arms it AFTER calling pause() (item 2).
    _pausedForNoisy = false;
    ErrorLogger.addBreadcrumb('Playback paused', category: 'player');
    final pauseFuture = _activePlayer.pause();
    await Future.wait([
      pauseFuture,
      _crossfadeManager.cancel(_inactivePlayer, _activePlayer,
          restoreVolume: _preCrossfadeVolume ?? _volume),
    ]);
    _saveCurrentPosition();
    unawaited(saveCurrentPositionImmediate());
    // If an online source is still being fetched/loaded (the track is not
    // playable yet), invalidate the in-flight load cycle so a late resolve — or
    // the play() at the end of playSongAt — cannot start playback after the
    // user paused. The position is remembered so a later play() re-runs the
    // cycle (re-fetches) instead of silently doing nothing.
    final playerState = _activePlayer.processingState;
    final stillLoading = playerState == ProcessingState.loading ||
        (playerState == ProcessingState.buffering &&
            _activePlayer.duration == null) ||
        playerState == ProcessingState.idle;
    if (stillLoading) {
      _playGeneration++;
      cancelPrefetches();
      final pos = _activePlayer.position;
      if (pos > Duration.zero || _pendingLazyPosition == null) {
        _pendingLazyPosition = pos;
      }
    }
    await _activePlayer.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    ErrorLogger.addBreadcrumb('Playback seek to ${position.inSeconds}s',
        category: 'player');
    try {
      unawaited(PulsrHaptics.selectionClick());
    } catch (e, st) {
      // Haptics are best-effort across platforms
      ErrorLogger.log('Failed to trigger selectionClick haptic feedback',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    // BUG-1 FIX: The cubit-layer PlayerSeekThrottle is the canonical throttle
    // (coalesces drag floods at 100ms and routes discrete taps to seekDirect).
    // A second 60ms debounce here stacked both windows (up to 160ms total lag)
    // and caused seekDirect to still hit a 100ms window check first.
    // This method is now a thin pass-through: clamp, optimistic broadcast, seek.
    if (position < Duration.zero) position = Duration.zero;
    _emitPosition(position);
    await _performSeek(position);
  }

  /// Direct seek without debounce, for discrete user intents (tap-to-seek,
  /// skip-to-previous-restart). The cubit already throttles scrub floods, so
  /// routing discrete seeks here avoids the double 100ms window stacking.
  Future<void> seekDirect(Duration position) async {
    ErrorLogger.addBreadcrumb('Playback seekDirect to ${position.inSeconds}s',
        category: 'player');
    _emitPosition(position);
    await _performSeek(position);
  }

  Future<void> _performSeek(Duration position) async {
    if (seekNativeDsdIfActive(position)) return;
    // Mid-fade seek: cancel() writes restoreVolume straight into the player,
    // so the raw user volume would drop the track's replay-gain normalisation
    // until the next load. Prefer the gain captured when the fade opened.
    await _crossfadeManager.cancel(_inactivePlayer, _activePlayer,
        restoreVolume: _preCrossfadeVolume ?? _volume);
    try {
      await _activePlayer.seek(position);
    } catch (_) {
      // Roll back to the last known good position on failure.
      _emitPosition(_activePlayer.position);
      rethrow;
    }
    _emitPosition(position);
    _saveCurrentPosition();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _songs.length) return;
    // A track that naturally reached its end reports playing == false with
    // processingState == completed. The user was listening to it, so selecting
    // or swiping to another queue item must auto-play rather than load paused.
    // Mirrors the same guard in skipToNext/skipToPrevious; without it the
    // mini-player carousel swipe after a track ends parks the new song paused.
    // Same intent window as skipToNext: the track being loaded is not paused,
    // so a carousel swipe during preparation must keep playing.
    final wasPlaying = _activePlayer.playing ||
        _pendingPlaybackStart ||
        _activePlayer.processingState == ProcessingState.completed;
    await loadQueue(_songs, initialIndex: index, autoPlay: wasPlaying);
  }

  @override
  Future<void> skipToNext() async {
    if (nativeDsdActive) await prepareNativeDsdSkip();
    ErrorLogger.addBreadcrumb('Playback skipToNext', category: 'player');
    try {
      unawaited(PulsrHaptics.lightImpact());
    } catch (e, st) {
      // Haptics are best-effort across platforms
      ErrorLogger.log('Failed to trigger lightImpact haptic feedback',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    // Invalidate stale prefetch completions; the manual playSongAt path below
    // captures its own _playGeneration token (no double-bump here).
    cancelPrefetches();
    _isManualSkip = true;
    // A headset/double-press storm must never queue overlapping skips: each
    // skip bumps the generation so a slow YouTube resolve from the previous
    // skip bails instead of clobbering the new track.
    // A track that naturally completed has playing == false and
    // processingState == completed. The user was listening to it, so the
    // next track must auto-play instead of loading paused.
    //
    // _pendingPlaybackStart covers the other "not playing yet" window: while
    // playSongAt() prepares the next source (pause/stop teardown, a YouTube
    // resolve, setAudioSource) the transport reports playing == false even
    // though playback is still wanted. Reading `playing` alone in that window
    // took the _loadSongPaused() branch, which also CLEARS the pending-start
    // intent, so the successor sat at 0:00 paused and nothing could start it.
    final wasPlaying = _activePlayer.playing ||
        _pendingPlaybackStart ||
        _activePlayer.processingState == ProcessingState.completed;

    try {
      // Unconditional: cancel() is a cheap no-op when idle, and it also stops
      // a plain fadeVolume() (e.g. a pause fade) that isCrossfading misses.
      await _crossfadeManager.cancel(_inactivePlayer, _activePlayer,
          restoreVolume: _preCrossfadeVolume ?? _volume);
      if (_gaplessMode && _gaplessLoaded) {
        // Native advance: invalidate any in-flight manual playSongAt resolve so
        // a slow YouTube URL fetch cannot clobber the new current item.
        _playGeneration++;
        // unawaited: just_audio's play() future only completes on the next
        // pause/stop (and never if audio-session activation fails), so a skip
        // must not park on it. Start order is unchanged.
        if (_activePlayer.hasNext && _songs.isNotEmpty) {
          await _activePlayer.seekToNext();
          if (wasPlaying) {
            unawaited(_activePlayer.play());
          }
        } else if (_activePlayer.loopMode == LoopMode.all &&
            _songs.isNotEmpty) {
          await _activePlayer.seek(Duration.zero, index: 0);
          if (wasPlaying) {
            unawaited(_activePlayer.play());
          }
        } else {
          // Native concat says "no next" — but it can desync from _songs
          // after queue edits. Fall back to the Dart queue before giving up,
          // otherwise Next on a valid queue pauses + dismisses the
          // notification ("no action").
          final fallbackIdx = _getNextIndex();
          if (fallbackIdx != null) {
            if (wasPlaying) {
              await playSongAt(fallbackIdx);
            } else {
              await _loadSongPaused(fallbackIdx,
                  initialPosition: Duration.zero);
            }
          } else {
            // True end-of-queue with repeat off: stay on the final track and
            // pause, matching crossfade mode. Repeat-all still wraps to track 0.
            if (_songs.isNotEmpty) {
              if (wasPlaying && _activePlayer.loopMode != LoopMode.off) {
                await _activePlayer.seek(Duration.zero, index: 0);
                _lastGaplessIndex = 0;
                _currentIndex = 0;
                _savedQueueIndex = 0;
                final song = _songs[0];
                final fastArtUri = song.artworkUri != null
                    ? Uri.tryParse(song.artworkUri!)
                    : null;
                mediaItem
                    .add(PulsrAudioHandler._songToMediaItem(song, fastArtUri));
                _notifyTrackChanged(song);
                unawaited(_activePlayer.play());
              } else {
                await _activePlayer.pause();
              }
            } else {
              await _activePlayer.seek(Duration.zero);
            }
            _broadcastState(_activePlayer.playbackEvent);
          }
        }
        return;
      }

      final nextIdx = _getNextIndex();
      if (nextIdx != null) {
        if (wasPlaying) {
          await playSongAt(nextIdx);
        } else {
          await _loadSongPaused(nextIdx, initialPosition: Duration.zero);
        }
      } else {
        // True end of queue with repeat off: stay on the final track instead of
        // silently loading track 1 and pausing. Repeat-all still wraps.
        if (_songs.isNotEmpty) {
          if (wasPlaying && _activePlayer.loopMode != LoopMode.off) {
            await playSongAt(0);
          } else {
            await _activePlayer.pause();
            _broadcastState(_activePlayer.playbackEvent);
          }
        } else {
          await _activePlayer.seek(Duration.zero);
          _broadcastState(_activePlayer.playbackEvent);
        }
      }
    } catch (e, st) {
      // Never let a skip kill the service silently: log, keep the queue
      // position, and re-broadcast so the notification stays alive.
      ErrorLogger.log('skipToNext failed',
          error: e, stackTrace: st, category: 'AudioHandler');
      try {
        _broadcastState(_activePlayer.playbackEvent);
      } catch (e, st) {
        ErrorLogger.log('Failed to broadcast playback state',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }
  }

  @override
  Future<void> skipToPrevious() async {
    try {
      await _skipToPreviousImpl();
    } catch (e, st) {
      // Mirror skipToNext: never let a failed skip kill the service silently.
      ErrorLogger.log('skipToPrevious failed',
          error: e, stackTrace: st, category: 'AudioHandler');
      try {
        _broadcastState(_activePlayer.playbackEvent);
      } catch (e, st) {
        ErrorLogger.log('Failed to broadcast playback state',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }
  }

  Future<void> _skipToPreviousImpl() async {
    if (nativeDsdActive) await prepareNativeDsdSkip();
    ErrorLogger.addBreadcrumb('Playback skipToPrevious', category: 'player');
    try {
      unawaited(PulsrHaptics.lightImpact());
    } catch (e, st) {
      // Haptics are best-effort across platforms
      ErrorLogger.log('Failed to trigger lightImpact haptic feedback',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    cancelPrefetches();
    _isManualSkip = true;

    final now = DateTime.now();
    final isDoubleTap = _lastPreviousTapTime != null &&
        now.difference(_lastPreviousTapTime!).inMilliseconds < 2500;
    _lastPreviousTapTime = now;
    // A track that reached the end sits in `completed` with `playing == false`
    // and its position pinned at the duration. Pressing previous on it should
    // replay it, not leave it parked as "finished & paused": the restart-current
    // branches below only call play() when this is true, and seek(0) alone does
    // not clear the `completed` state. Treating a finished track as "was playing"
    // makes previous resume it (and clear completed). This is intentionally
    // scoped to the user-driven skipToPrevious — the auto-advance skipToNext must
    // stay paused at end-of-queue so it doesn't loop the last track forever.
    // Same intent window as skipToNext: a load in flight is not a pause.
    final wasPlaying = _activePlayer.playing ||
        _pendingPlaybackStart ||
        _activePlayer.processingState == ProcessingState.completed;

    await _crossfadeManager.cancel(_inactivePlayer, _activePlayer,
        restoreVolume: _preCrossfadeVolume ?? _volume);
    if (_gaplessMode && _gaplessLoaded) {
      _playGeneration++;
      if (!isDoubleTap && _activePlayer.position > const Duration(seconds: 3)) {
        await _activePlayer.seek(Duration.zero);
        if (wasPlaying) {
          unawaited(_activePlayer.play());
        }
        _saveCurrentPosition();
        return;
      }
      if (_activePlayer.hasPrevious) {
        await _activePlayer.seekToPrevious();
        if (wasPlaying) {
          unawaited(_activePlayer.play());
        }
      } else if (_activePlayer.loopMode == LoopMode.all && _songs.isNotEmpty) {
        await _activePlayer.seek(Duration.zero, index: _songs.length - 1);
        if (wasPlaying) {
          unawaited(_activePlayer.play());
        }
      } else {
        await _activePlayer.seek(Duration.zero);
        if (wasPlaying) {
          unawaited(_activePlayer.play());
        }
        _saveCurrentPosition();
      }
      return;
    }
    if (!isDoubleTap && _activePlayer.position > const Duration(seconds: 3)) {
      await _activePlayer.seek(Duration.zero);
      if (wasPlaying) {
        unawaited(_activePlayer.play());
      }
      _saveCurrentPosition();
      return;
    }
    final prevIdx = getPreviousIndex(forcePrevious: isDoubleTap);
    if (prevIdx != null) {
      if (wasPlaying) {
        await playSongAt(prevIdx);
      } else {
        await _loadSongPaused(prevIdx, initialPosition: Duration.zero);
      }
    } else {
      await _activePlayer.seek(Duration.zero);
      if (wasPlaying) {
        unawaited(_activePlayer.play());
      }
      _saveCurrentPosition();
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enable = shuffleMode != AudioServiceShuffleMode.none;
    await Future.wait([
      _playerA.setShuffleModeEnabled(enable),
      _playerB.setShuffleModeEnabled(enable),
    ]);
    // In gapless mode the concat's shuffle order drives playback; reshuffle so
    // enabling shuffle actually reorders upcoming tracks (current stays put).
    if (enable && _gaplessMode && _gaplessLoaded) {
      await _activePlayer.shuffle();
    }
    // The crossfade engine draws its own random order from _getNextIndex, so no
    // native reshuffle is needed there.
    playbackState.add(playbackState.value.copyWith(shuffleMode: shuffleMode));
    // Rebuild custom controls so the notification's shuffle icon flips now
    // rather than on the next unrelated playback-state broadcast.
    _broadcastState(_activePlayer.playbackEvent);
    final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
    await prefs.setBool(PrefsKeys.playbackShuffle, enable);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final LoopMode loopMode = switch (repeatMode) {
      AudioServiceRepeatMode.none => LoopMode.off,
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all ||
      AudioServiceRepeatMode.group =>
        LoopMode.all,
    };

    await Future.wait([
      _playerA.setLoopMode(loopMode),
      _playerB.setLoopMode(loopMode),
    ]);

    playbackState.add(playbackState.value.copyWith(repeatMode: repeatMode));
    // See setShuffleMode: refresh the notification's repeat icon immediately.
    _broadcastState(_activePlayer.playbackEvent);
    final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
    final persistMode = switch (repeatMode) {
      AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => 'all',
      AudioServiceRepeatMode.one => 'one',
      _ => 'none',
    };
    await prefs.setString(PrefsKeys.playbackRepeatMode, persistMode);
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    // Dedicated next/previous buttons (Bluetooth/AVRCP, car kits) act
    // immediately; only the generic media button uses click-count mapping.
    if (button == MediaButton.next) {
      await skipToNext();
      return;
    }
    if (button == MediaButton.previous) {
      await skipToPrevious();
      return;
    }
    _headsetClickCount++;
    _headsetClickTimer?.cancel();

    int windowMs = 350;
    try {
      final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
      windowMs =
          (prefs.getInt(PrefsKeys.headsetClickWindowMs) ?? 350).clamp(150, 800);
    } catch (e, st) {
      ErrorLogger.log('Failed to read headsetClickWindowMs preference',
          error: e, stackTrace: st, category: 'AudioHandler');
    }

    if (_headsetClickCount >= 3) {
      final count = _headsetClickCount;
      _headsetClickCount = 0;
      await _performHeadsetAction(count);
      return;
    }

    _headsetClickTimer = Timer(Duration(milliseconds: windowMs), () async {
      final count = _headsetClickCount;
      _headsetClickCount = 0;
      try {
        await _performHeadsetAction(count);
      } catch (e, st) {
        // An async Timer callback has no caller: log instead of going uncaught.
        ErrorLogger.log('Headset action failed',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    });
  }

  Future<void> _performHeadsetAction(int count) async {
    final config = cachedHeadsetConfig ?? HeadsetControlConfig.defaults;
    final action = config.actionForCount(count);
    final seekSecs = config.seekSeconds;
    switch (action) {
      case HeadsetClickAction.playPause:
        if (_isEffectivelyPlaying) {
          await pause();
        } else {
          await play();
        }
        break;
      case HeadsetClickAction.next:
        await skipToNext();
        break;
      case HeadsetClickAction.previous:
        await skipToPrevious();
        break;
      case HeadsetClickAction.stop:
        await pause();
        try {
          final session = await AudioSession.instance;
          await session.setActive(false);
        } catch (e, st) {
          ErrorLogger.log('Failed to deactivate audio session',
              error: e, stackTrace: st, category: 'AudioHandler');
        }
        break;
      case HeadsetClickAction.seekForward:
        await seekRelative(Duration(seconds: seekSecs));
        break;
      case HeadsetClickAction.seekBackward:
        await seekRelative(Duration(seconds: -seekSecs));
        break;
      case HeadsetClickAction.none:
        break;
    }
  }

  /// Relative seek clamped to [0, duration]. Used by headset seek mapping
  /// and the `seekRelative` custom action (notification/widget long-press).
  Future<void> seekRelative(Duration offset) async {
    try {
      final pos = nativeDsdActive
          ? (_nativeDsdSession?.position ?? Duration.zero)
          : _activePlayer.position;
      final dur = nativeDsdActive
          ? _nativeDsdSession?.duration
          : _activePlayer.duration;
      var target = pos + offset;
      if (target < Duration.zero) target = Duration.zero;
      if (dur != null && target > dur) target = dur;
      await seek(target);
    } catch (e, st) {
      ErrorLogger.log('Error in seekRelative',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  @override
  Future<void> rewind() async {
    await seekRelative(const Duration(seconds: -10));
  }

  @override
  Future<void> fastForward() async {
    await seekRelative(const Duration(seconds: 10));
  }

  @override
  Future<void> seekBackward(bool begin) async {
    if (begin) await seekRelative(const Duration(seconds: -10));
  }

  @override
  Future<void> seekForward(bool begin) async {
    if (begin) await seekRelative(const Duration(seconds: 10));
  }

  double get minPlaybackSpeed => _advancedSpeedEnabled
      ? PulsrAudioHandler._minAdvancedPlaybackSpeed
      : PulsrAudioHandler._minPlaybackSpeed;

  double get maxPlaybackSpeed => _advancedSpeedEnabled
      ? PulsrAudioHandler._maxAdvancedPlaybackSpeed
      : PulsrAudioHandler._maxPlaybackSpeed;

  /// Enables the extended 0.1–8.0 speed range for power users.
  /// When disabled the stable 0.25–4.0 range is enforced.
  Future<void> setAdvancedSpeedEnabled(bool enabled) async {
    _advancedSpeedEnabled = enabled;
    final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
    await prefs.setBool(PrefsKeys.advancedPlaybackSpeed, enabled);
    // Re-clamp the current speed into the newly selected range so both
    // players stay in sync after the range changes.
    final current = playbackState.value.speed;
    final clamped = current.clamp(minPlaybackSpeed, maxPlaybackSpeed);
    if (clamped != current) {
      await setSpeed(clamped);
    }
  }

  double get pitch => _pitch;

  double get userBaseSpeed => _userBaseSpeed;

  Future<bool> playbackRateMustRemainUnity() async =>
      DsdDecoderHelper.dsdDopActive ||
      (_bitPerfectTransportBypass ??
          await _isBitPerfectBypassActivePrefs(_cachedPrefs));

  Future<void> _applyPlaybackSpeed(double speed) async {
    _userBaseSpeed = speed;
    await Future.wait([_playerA.setSpeed(speed), _playerB.setSpeed(speed)]);
    playbackState.add(playbackState.value.copyWith(speed: speed));
  }

  Future<void> _applyPlaybackPitch(double pitch) async {
    await Future.wait([_playerA.setPitch(pitch), _playerB.setPitch(pitch)]);
    _pitch = pitch;
  }

  Future<void> restorePersistedSpeed() async {
    try {
      final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
      _advancedSpeedEnabled =
          prefs.getBool(PrefsKeys.advancedPlaybackSpeed) ?? false;
      final locked = await playbackRateMustRemainUnity();
      final saved = prefs.getDouble(PrefsKeys.playbackSpeed) ?? 1.0;
      await _applyPlaybackSpeed(locked || !saved.isFinite
          ? 1.0
          : saved.clamp(minPlaybackSpeed, maxPlaybackSpeed));
      await restorePersistedPitch();
    } catch (e, st) {
      ErrorLogger.log('Failed to restore persisted pitch',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  Future<void> restorePersistedPitch() async {
    try {
      final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
      final savedPitch = prefs.getDouble(PrefsKeys.playbackPitch) ?? 1.0;
      await _applyPlaybackPitch(
          await playbackRateMustRemainUnity() || !savedPitch.isFinite
              ? 1.0
              : savedPitch.clamp(0.5, 2.0));
    } catch (e, st) {
      ErrorLogger.log('Failed to apply clamped persisted pitch',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  @override
  Future<void> setSpeed(double speed) =>
      _setSpeedInternal(speed, persist: true);

  Future<void> setSpeedWithoutPersisting(double speed) =>
      _setSpeedInternal(speed, persist: false);

  Future<void> _setSpeedInternal(double speed, {required bool persist}) async {
    if (!speed.isFinite) return;
    if (await playbackRateMustRemainUnity()) {
      await _applyPlaybackSpeed(1.0);
      return; // Forced unity is effective policy, never a saved user preference.
    }
    final clamped = speed.clamp(minPlaybackSpeed, maxPlaybackSpeed);
    await _applyPlaybackSpeed(clamped);
    if (persist) {
      try {
        final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
        await prefs.setDouble(PrefsKeys.playbackSpeed, clamped);
      } catch (e, st) {
        ErrorLogger.log('Failed to persist playback speed preference',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }
  }

  Future<void> setPitch(double pitch) async {
    if (!pitch.isFinite) return;
    if (await playbackRateMustRemainUnity()) {
      await _applyPlaybackPitch(1.0);
      return;
    }
    final clamped = pitch.clamp(0.5, 2.0);
    await _applyPlaybackPitch(clamped);
    try {
      final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
      await prefs.setDouble(PrefsKeys.playbackPitch, clamped);
    } catch (e, st) {
      ErrorLogger.log('Failed to persist playback pitch preference',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  Future<void> validatePlayerState() async {
    final player = _activePlayer;
    if (player.processingState == ProcessingState.idle && _songs.isNotEmpty) {
      ErrorLogger.log('Player in idle state with non-empty queue, recovering',
          category: 'AudioHandler');
      await playSongAt(_currentIndex);
    }
  }

  /// Builds the native concat child for [song] through the exact same pipeline
  /// [_loadGaplessQueue] uses (lazy YouTube resolve, local-match, cached-file,
  /// format/DSD/MQA decoder). Runtime queue edits must mirror that pipeline or
  /// the appended/inserted track is missing from the ExoPlayer playlist and
  /// playback stops at the previous end of queue.
  Future<AudioSource> _buildGaplessChildAsync(SongsTableData song) {
    final art = song.artworkUri != null ? Uri.tryParse(song.artworkUri!) : null;
    return _resolveAudioSource(
        song, PulsrAudioHandler._songToMediaItem(song, art));
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    if (_songs.length >= PulsrAudioHandler.maxQueueSize) {
      ErrorLogger.log(
          'Queue size limit reached (${PulsrAudioHandler.maxQueueSize})',
          category: 'AudioHandler');
      return;
    }
    final songId = int.tryParse(mediaItem.id);
    if (songId != null) {
      final existingIdx = _songs.indexWhere((s) => s.id == songId);
      if (existingIdx != -1) return;
      final songRes = await _repository.getSongById(songId);
      final song = songRes.fold((l) => null, (r) => r);
      if (song != null) {
        // State may have changed during the await (rapid double-add, cap hit).
        if (_songs.length >= PulsrAudioHandler.maxQueueSize ||
            _songs.any((s) => s.id == song.id)) {
          return;
        }
        // Resolve the native source BEFORE mutating state: a resolve failure
        // must leave the queue (Dart model + native playlist) untouched rather
        // than desync them.
        AudioSource? nativeSource;
        if (_gaplessMode && _gaplessLoaded) {
          try {
            nativeSource = await _buildGaplessChildAsync(song);
          } catch (e, st) {
            ErrorLogger.log('Failed to build gapless child in addQueueItem',
                error: e, stackTrace: st, category: 'AudioHandler');
          }
        }
        _songs.add(song);
        _streamPreResolver.onTrackEnqueuedOrTapped(song);
        _queueDirty = true;
        if (_gaplessMode && _gaplessLoaded) {
          if (nativeSource != null) {
            try {
              await _activePlayer.addAudioSource(nativeSource);
            } catch (e, st) {
              ErrorLogger.log(
                  'Failed to addAudioSource in addQueueItem; reloading gapless queue',
                  error: e,
                  stackTrace: st,
                  category: 'AudioHandler');
              await _loadGaplessQueue(
                initialPosition: _activePlayer.position,
                preload: _activePlayer.playing,
              );
            }
          } else {
            await _loadGaplessQueue(
              initialPosition: _activePlayer.position,
              preload: _activePlayer.playing,
            );
          }
        }
        queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
        _saveCurrentPosition();
      }
    }
  }

  Future<void> insertNextInQueue(SongsTableData song) async {
    final existingIdx = _songs.indexWhere((s) => s.id == song.id);
    if (existingIdx != -1) {
      if (existingIdx == _currentIndex) {
        return;
      }
      final targetSlot = (_currentIndex + 1).clamp(0, _songs.length - 1);
      if (existingIdx == targetSlot) {
        return;
      }
      await reorderQueue(
          existingIdx, targetSlot > existingIdx ? targetSlot - 1 : targetSlot);
      return;
    }

    if (_songs.length >= PulsrAudioHandler.maxQueueSize) {
      ErrorLogger.log(
          'Queue size limit reached (${PulsrAudioHandler.maxQueueSize})',
          category: 'AudioHandler');
      return;
    }
    // Resolve before mutating so a resolve failure leaves the queue untouched.
    AudioSource? nativeSource;
    if (_gaplessMode && _gaplessLoaded) {
      try {
        nativeSource = await _buildGaplessChildAsync(song);
      } catch (e, st) {
        ErrorLogger.log('Failed to build gapless child in insertNextInQueue',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }
    final insertIdx =
        _songs.isEmpty ? 0 : (_currentIndex + 1).clamp(0, _songs.length);
    // Route through the state machine so _shuffleHistory is reindexed. The
    // insert sits after the current track, so the playing index never shifts.
    _queueStateMachine.insertSong(insertIdx, song);
    _streamPreResolver.onTrackEnqueuedOrTapped(song);
    _queueDirty = true;
    if (_gaplessMode && _gaplessLoaded) {
      if (nativeSource != null) {
        try {
          // Mirror the insert into the ExoPlayer concat at the same slot.
          await _activePlayer.insertAudioSource(insertIdx, nativeSource);
        } catch (e, st) {
          ErrorLogger.log(
              'Failed to insertAudioSource in insertNextInQueue; reloading gapless queue',
              error: e,
              stackTrace: st,
              category: 'AudioHandler');
          await _loadGaplessQueue(
            initialPosition: _activePlayer.position,
            preload: _activePlayer.playing,
          );
        }
      } else {
        await _loadGaplessQueue(
          initialPosition: _activePlayer.position,
          preload: _activePlayer.playing,
        );
      }
    }
    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
  }

  Future<void> addToQueueEnd(SongsTableData song) async {
    final existingIdx = _songs.indexWhere((s) => s.id == song.id);
    if (existingIdx != -1) {
      if (existingIdx == _currentIndex) {
        return;
      }
      if (existingIdx == _songs.length - 1) {
        return;
      }
      await reorderQueue(existingIdx, _songs.length - 1);
      return;
    }

    if (_songs.length >= PulsrAudioHandler.maxQueueSize) {
      ErrorLogger.log(
          'Queue size limit reached (${PulsrAudioHandler.maxQueueSize})',
          category: 'AudioHandler');
      return;
    }
    // Resolve before mutating so a resolve failure leaves the queue untouched.
    AudioSource? nativeSource;
    if (_gaplessMode && _gaplessLoaded) {
      try {
        nativeSource = await _buildGaplessChildAsync(song);
      } catch (e, st) {
        ErrorLogger.log('Failed to build gapless child in addToQueueEnd',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
    }
    _songs.add(song);
    _streamPreResolver.onTrackEnqueuedOrTapped(song);
    _queueDirty = true;
    if (_gaplessMode && _gaplessLoaded) {
      if (nativeSource != null) {
        try {
          await _activePlayer.addAudioSource(nativeSource);
        } catch (e, st) {
          ErrorLogger.log(
              'Failed to addAudioSource in addToQueueEnd; reloading gapless queue',
              error: e,
              stackTrace: st,
              category: 'AudioHandler');
          await _loadGaplessQueue(
            initialPosition: _activePlayer.position,
            preload: _activePlayer.playing,
          );
        }
      } else {
        await _loadGaplessQueue(
          initialPosition: _activePlayer.position,
          preload: _activePlayer.playing,
        );
      }
    }
    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
  }

  Future<void> clearQueue() async {
    if (_songs.isEmpty) return;
    final wasPlaying = _activePlayer.playing;
    if (_currentIndex >= 0 && _currentIndex < _songs.length) {
      // BUG-6 FIX: removed the early return for a single-song queue. When only
      // the current track remains, the queue stream still needs to be broadcast
      // so listeners (notification, widget) reflect the single-song state.
      // Remove every other track back-to-front through the state machine so
      // _shuffleHistory and _currentIndex stay consistent (assigning a new
      // list left stale shuffle history -> wrong/out-of-range "Previous").
      for (var i = _songs.length - 1; i >= 0; i--) {
        if (i != _currentIndex) _queueStateMachine.removeSongAt(i);
      }
      _currentIndex = 0;
      if (_gaplessMode && _gaplessLoaded) {
        await _loadGaplessQueue(
          initialPosition: _activePlayer.position,
          preload: wasPlaying,
        );
      }
    } else {
      _songs.clear();
      _currentIndex = 0;
      _gaplessLoaded = false;
      // BUG-6 FIX: removed the redundant queue.add([]) here. The single
      // queue.add at the end of the method is the sole broadcast for both
      // branches, preventing the double-emit that left listeners out of sync.
      mediaItem.add(null);
      await stop();
    }
    _queueDirty = true;
    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
  }

  /// Syncs the queue back to [targetQueue] around the already-playing track at
  /// [targetIndex] without calling `loadQueue` / restarting playback. Returns
  /// false if the playing track differs or gapless source rebuilding fails.
  Future<bool> syncQueuePreservingPlayback(
    List<SongsTableData> targetQueue,
    int targetIndex,
  ) async {
    if (targetQueue.isEmpty ||
        targetIndex < 0 ||
        targetIndex >= targetQueue.length) {
      return false;
    }
    if (_songs.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _songs.length ||
        _songs[_currentIndex].id != targetQueue[targetIndex].id) {
      return false;
    }
    final oldCurrentIndex = _currentIndex;
    if (_gaplessMode && _gaplessLoaded) {
      final beforeSources = <AudioSource>[];
      final afterSources = <AudioSource>[];
      try {
        for (int i = 0; i < targetQueue.length; i++) {
          if (i == targetIndex) continue;
          final src = await _buildGaplessChildAsync(targetQueue[i]);
          if (i < targetIndex) {
            beforeSources.add(src);
          } else {
            afterSources.add(src);
          }
        }
      } catch (e, st) {
        ErrorLogger.log(
            'syncQueuePreservingPlayback source build failed; falling back to loadQueue',
            error: e,
            stackTrace: st,
            category: 'AudioHandler');
        return false;
      }
      _queueStateMachine.setQueuePreservingPlayback(
        targetQueue,
        currentIndex: targetIndex,
      );
      _queueDirty = true;
      _lastGaplessIndex = targetIndex;
      try {
        final sources = _activePlayer.audioSources;
        if (oldCurrentIndex < sources.length) {
          for (int i = sources.length - 1; i >= 0; i--) {
            if (i != oldCurrentIndex) {
              await _activePlayer.removeAudioSourceAt(i);
            }
          }
          for (int i = 0; i < beforeSources.length; i++) {
            await _activePlayer.insertAudioSource(i, beforeSources[i]);
          }
          for (int i = 0; i < afterSources.length; i++) {
            await _activePlayer.insertAudioSource(
              targetIndex + 1 + i,
              afterSources[i],
            );
          }
        } else {
          return false;
        }
      } catch (e, st) {
        ErrorLogger.log(
            'syncQueuePreservingPlayback playlist sync failed; reloading',
            error: e,
            stackTrace: st,
            category: 'AudioHandler');
        return false;
      }
    } else {
      _queueStateMachine.setQueuePreservingPlayback(
        targetQueue,
        currentIndex: targetIndex,
      );
      _queueDirty = true;
    }
    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
    return true;
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < 0 || index >= _songs.length) return;

    final wasPlayingCurrent = index == _currentIndex;
    final wasGaplessLoaded = _gaplessLoaded;
    final wasPlaying = _activePlayer.playing;

    // Route through the state machine so _shuffleHistory is reindexed and
    // _currentIndex is adjusted consistently (fixes a stale "Previous" after a
    // queue edit under shuffle). It decrements the current index when a track
    // before it is removed and clamps it into range, so no hand-adjustment is
    // needed below.
    _queueStateMachine.removeSongAt(index);
    _queueDirty = true;

    if (_songs.isEmpty) {
      _currentIndex = 0;
      _gaplessLoaded = false;
      queue.add([]);
      mediaItem.add(null);
      await stop();
      return;
    }

    if (_gaplessMode) {
      if (wasPlayingCurrent) {
        // Removing the playing track changes the current song (the state
        // machine already clamped _currentIndex). Rebuild the playlist at that
        // index so the new current starts cleanly, rather than leaning on
        // ExoPlayer's silent same-index auto-advance (which would leave the
        // notification and play history stale).
        if (wasGaplessLoaded && _activePlayer.audioSources.isNotEmpty) {
          await _loadGaplessQueue(preload: wasPlaying);
        } else {
          final nextSong = _songs[_currentIndex];
          final fastArtUri = nextSong.artworkUri != null
              ? Uri.tryParse(nextSong.artworkUri!)
              : null;
          mediaItem
              .add(PulsrAudioHandler._songToMediaItem(nextSong, fastArtUri));
        }
      } else {
        // _currentIndex was already decremented by removeSongAt when the
        // removed track preceded it. Pre-set so the shift emit from
        // currentIndexStream is a no-op.
        _lastGaplessIndex = _currentIndex;
        if (wasGaplessLoaded && index < _activePlayer.audioSources.length) {
          try {
            await _activePlayer.removeAudioSourceAt(index);
          } catch (e, st) {
            ErrorLogger.log(
                'Failed to remove audio source at index $index; resyncing gapless queue',
                error: e,
                stackTrace: st,
                category: 'AudioHandler');
            if (wasGaplessLoaded && _activePlayer.audioSources.isNotEmpty) {
              await _loadGaplessQueue(preload: wasPlaying);
            }
          }
        }
      }
    } else {
      if (wasPlayingCurrent) {
        // The current track was removed; the state machine clamped
        // _currentIndex to the new occupant of that slot. Load it. (A removal
        // before the current index was already handled by removeSongAt's
        // decrement — nothing else to do.)
        if (wasPlaying) {
          await playSongAt(_currentIndex);
        } else {
          await _loadSongPaused(_currentIndex);
        }
      }
    }
    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
  }

  @override
  Future<void> removeQueueItem(MediaItem mediaItem) async {
    final index = _songs.indexWhere((s) => s.id.toString() == mediaItem.id);
    if (index != -1) {
      await removeQueueItemAt(index);
    }
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= _songs.length ||
        newIndex < 0 ||
        newIndex >= _songs.length) {
      return;
    }
    if (oldIndex == newIndex) return;

    // Route through the state machine so the list move, _currentIndex
    // adjustment and _shuffleHistory remap all stay consistent (fixes a stale
    // "Previous" after a reorder under shuffle).
    _queueStateMachine.reorder(oldIndex, newIndex);
    _queueDirty = true;

    // moveAudioSource() replays remove(oldIndex)+insert(newIndex) on the playlist's
    // layout, reaching the same order as _songs. Pre-set _lastGaplessIndex so a
    // shift emit for the (unchanged) current song is swallowed.
    if (_gaplessMode && _gaplessLoaded) {
      _lastGaplessIndex = _currentIndex;
      try {
        await _activePlayer.moveAudioSource(oldIndex, newIndex);
      } catch (e, st) {
        ErrorLogger.log(
            'Failed to move audio source $oldIndex -> $newIndex; resyncing gapless queue',
            error: e,
            stackTrace: st,
            category: 'AudioHandler');
        if (_activePlayer.audioSources.isNotEmpty) {
          await _loadGaplessQueue(preload: _activePlayer.playing);
        }
      }
    }

    queue.add(_songs.map(PulsrAudioHandler._songToMediaItem).toList());
    _saveCurrentPosition();
  }

  // Abstract contract supplied by the composing PulsrAudioHandler (same
  // library). Declaring these here keeps the mixin stateless and lets the
  // analyser type-check each mixin against the host's private members.
  AudioPlayer get _activePlayer;
  bool? get _bitPerfectTransportBypass;

  bool get _advancedSpeedEnabled;
  set _advancedSpeedEnabled(bool value);

  void _broadcastState(PlaybackEvent event);

  SharedPreferences? get _cachedPrefs;
  set _cachedPrefs(SharedPreferences? value);

  CrossfadeManager get _crossfadeManager;

  int get _currentIndex;
  set _currentIndex(int value);

  bool get _gaplessLoaded;
  set _gaplessLoaded(bool value);

  bool get _gaplessMode;

  int? _getNextIndex({bool peek = false});

  int? getPreviousIndex({bool forcePrevious = false});

  int get _headsetClickCount;
  set _headsetClickCount(int value);

  Timer? get _headsetClickTimer;
  set _headsetClickTimer(Timer? value);

  AudioPlayer get _inactivePlayer;

  InterruptionStateMachine get _interruption;

  PlaybackQueueStateMachine get _queueStateMachine;

  set _isManualSkip(bool value);

  DateTime? get _lastPreviousTapTime;
  set _lastPreviousTapTime(DateTime? value);

  Future<void> _loadGaplessQueue(
      {Duration? initialPosition, bool preload = true});

  Future<void>? _syncOutputVolumeBeforeLoad();

  bool _shouldForwardSystemVolumeToOutput();

  Future<void> _reapplyActiveVolume();

  Future<AudioSource> _resolveAudioSource(SongsTableData song, MediaItem tag);

  Future<void> _loadSongPaused(int index, {Duration? initialPosition});
  bool get _pendingPlaybackStart;
  set _pendingPlaybackStart(bool value);

  Duration? get _pendingLazyPosition;
  set _pendingLazyPosition(Duration? value);

  double get _pitch;
  set _pitch(double value);

  double get _userBaseSpeed;
  set _userBaseSpeed(double value);

  int get _playGeneration;
  set _playGeneration(int value);

  bool get nativeDsdActive;
  NativeDsdSession? get _nativeDsdSession;
  bool get _isEffectivelyPlaying;
  bool playNativeDsdIfActive();
  bool pauseNativeDsdIfActive();
  bool seekNativeDsdIfActive(Duration position);
  Future<void> prepareNativeDsdSkip();

  AudioPlayer get _playerA;

  AudioPlayer get _playerB;

  void _emitPosition(Duration position);

  void _resumePositionSaving();

  double? get _preCrossfadeVolume;

  IMusicRepository get _repository;

  void _saveCurrentPosition();

  Future<void> saveCurrentPositionImmediate();

  List<SongsTableData> get _songs;

  StreamPreResolver get _streamPreResolver;
  double get _volume;

  void cancelPrefetches();

  SongsTableData? get currentSong;

  Future<void> loadQueue(List<SongsTableData> songs,
      {int initialIndex = 0, Duration? initialPosition, bool autoPlay = true});

  Future<void> playSongAt(int index, {Duration? initialPosition});

  set _queueDirty(bool value);

  set _lastGaplessIndex(int value);

  HeadsetControlConfig? get cachedHeadsetConfig;
  set cachedHeadsetConfig(HeadsetControlConfig? value);

  set _pausedForNoisy(bool value);

  set _savedQueueIndex(int value);

  void _notifyTrackChanged(SongsTableData song);
}
