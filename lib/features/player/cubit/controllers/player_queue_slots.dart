// lib/features/player/cubit/controllers/player_queue_slots.dart
part of 'player_queue_controller.dart';

/// Caches [songs] for slot hydration, marking each as the most recently written
/// entry (LRU-ish) and evicting the oldest beyond [_maxSlotLookupCacheEntries].
void _cacheSlotSongs(
  Map<int, SongsTableData> cache,
  List<SongsTableData> songs, {
  Set<int> pinnedSongIds = const <int>{},
}) =>
    cacheSlotSongs(cache, songs, pinnedSongIds: pinnedSongIds);

extension PlayerQueueSlotsExtension on PlayerQueueController {
  void debouncedPersistQueueSlots() {
    _persistQueueDebounce?.cancel();
    _persistQueueDebounce = Timer(const Duration(seconds: 2), () {
      unawaited(persistQueueSlotsNow());
    });
  }

  Future<void> persistQueueSlotsNow() async {
    _persistQueueDebounce?.cancel();
    _persistQueueDebounce = null;
    if (_isClosed()) return;
    try {
      // The active slot is written on load/track changes, but seeks and speed
      // changes do not go through setQueueSlot. Refresh it here so a
      // background/process-death save restores the live position.
      final liveState = _getState();
      final activeSlot = _queueSlots[liveState.activeQueueSlot];
      if (activeSlot != null && liveState.queue.isNotEmpty) {
        _queueSlots[liveState.activeQueueSlot] = QueueSlotData(
          songIds: activeSlot.songIds,
          currentIndex: liveState.currentIndex,
          position: liveState.position,
          speed: liveState.playbackSpeed,
          trackTiers: liveState.trackTiers,
        );
      }
      final prefs = await SharedPreferences.getInstance();
      final data = QueueSlotCodec.encodeDocument(
        {
          for (final entry in _queueSlots.entries)
            entry.key: (
              songs: entry.value.songsFrom(_slotLookupCache),
              currentIndex: entry.value.currentIndex,
              position: entry.value.position,
              speed: entry.value.speed,
              trackTiers: entry.value.trackTiers,
            ),
        },
        _getState().activeQueueSlot,
      );
      final encoded = jsonEncode(data);
      await prefs.setString(PrefsKeys.queueSlots, encoded);
    } catch (e, st) {
      ErrorLogger.log('Failed to persist queue slots',
          error: e, stackTrace: st, category: 'PlayerQueueController');
    }
  }

  Future<void> restoreQueueSlots() =>
      _queueMutex.protect(_restoreQueueSlotsLocked);

  Future<void> _restoreQueueSlotsLocked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(PrefsKeys.queueSlots);
      if (raw == null) return;
      final data = QueueSlotCodec.decodeDocument(jsonDecode(raw));
      if (data == null) return;
      for (final key in data.keys) {
        final slotIndex = QueueSlotCodec.slotIndexForKey(key);
        if (slotIndex == null) continue;
        final rawSlot = data[key];
        if (rawSlot is! Map) continue;
        final decoded = QueueSlotCodec.decodeSlot(
            Map<String, dynamic>.from(rawSlot),
            PlayerQueueController.maxQueueSize);
        if (decoded == null) continue;
        try {
          final songsResult = await _repository.getSongsByIds(decoded.songIds);
          final songsMap = {
            for (final s
                in songsResult.fold((_) => <SongsTableData>[], (r) => r))
              s.id: s
          };
          final songs = QueueSlotCodec.mergeInPersistedOrder(
              decoded.songIds, songsMap, decoded.onlineSongsById);
          if (songs.isEmpty) continue;
          // AUDIT-FIX (P2-17): Rehydrate per-instance Expando flag from the
          // persisted slot trackTiers without a global id set.
          for (final s in songs) {
            if (decoded.trackTiers[s.id] == QueueTier.autoplay) {
              s.isAutoplay = true;
            }
          }
          // Cold-start race guard: if playback already began during this async
          // restore window, do not overwrite the live active slot (the other,
          // inactive slots are still restored).
          final current = _getState();
          if (slotIndex == current.activeQueueSlot &&
              current.queue.isNotEmpty) {
            continue;
          }
          // Re-anchor currentIndex by identity: mergeInPersistedOrder drops ids
          // that no longer resolve, shifting positions, so a raw clamp of the
          // persisted index would point at the wrong track.
          final decodedIndex = decoded.currentIndex;
          final anchorId =
              (decodedIndex >= 0 && decodedIndex < decoded.songIds.length)
                  ? decoded.songIds[decodedIndex]
                  : null;
          var restoredIndex =
              anchorId != null ? songs.indexWhere((s) => s.id == anchorId) : -1;
          if (restoredIndex == -1) {
            restoredIndex = QueueSlotCodec.clampCurrentIndex(
                decoded.currentIndex, songs.length);
          }
          setQueueSlot(
            slotIndex,
            songs: songs,
            currentIndex: restoredIndex,
            position: QueueSlotCodec.clampPosition(decoded.positionMs),
            speed: QueueSlotCodec.clampSpeed(decoded.speed),
            trackTiers: decoded.trackTiers,
          );
        } catch (e, st) {
          ErrorLogger.log('Failed to restore queue slot $slotIndex',
              error: e, stackTrace: st, category: 'PlayerQueueController');
        }
      }
      if (!_isClosed()) {
        final restoredSlot = QueueSlotCodec.activeSlotFrom(data['activeSlot']);
        // Don't flip the active slot if a session already started during the
        // restore window (cold-start race): that would swap the live queue out
        // for stale restored data.
        if (restoredSlot != null && _getState().queue.isEmpty) {
          final slotData = _queueSlots[restoredSlot];
          if (slotData != null) {
            final targetSongs = slotData.songsFrom(_slotLookupCache);
            final targetOriginalSong = (slotData.currentIndex >= 0 &&
                    slotData.currentIndex < targetSongs.length)
                ? targetSongs[slotData.currentIndex]
                : null;
            final validSongs = targetSongs.where((s) => !s.isMissing).toList();
            for (final s in validSongs) {
              final isAuto = slotData.trackTiers[s.id] == QueueTier.autoplay;
              if (s.isAutoplay != isAuto) {
                s.isAutoplay = isAuto;
              }
            }
            if (validSongs.isNotEmpty) {
              int safeIdx = -1;
              if (targetOriginalSong != null) {
                safeIdx = validSongs
                    .indexWhere((s) => _isSameTrack(s, targetOriginalSong));
              }
              if (safeIdx == -1) {
                safeIdx = slotData.currentIndex.clamp(0, validSongs.length - 1);
              }
              final song = validSongs[safeIdx];
              final s = _getState();
              _emit(s.copyWith(
                queueSlice: s.queueSlice.copyWith(
                  activeQueueSlot: restoredSlot,
                  queue: List<SongsTableData>.unmodifiable(validSongs),
                  currentIndex: safeIdx,
                  trackTiers: slotData.trackTiers,
                ),
                playback: s.playback.copyWith(
                  currentSong: song,
                  duration: Duration(milliseconds: song.durationMs),
                  position: slotData.position,
                  playbackSpeed: slotData.speed,
                  isPlaying: false,
                ),
              ));
              if (_audioHandler.queue.valueOrNull?.isEmpty ?? true) {
                _invalidateQueueSyncResolution();
                try {
                  await _audioHandler.setSpeed(slotData.speed);
                  await _audioHandler.loadQueue(
                    validSongs,
                    initialIndex: safeIdx,
                    initialPosition: slotData.position,
                    autoPlay: false,
                  );
                  _invalidateQueueSyncResolution();
                  if (!_isClosed()) {
                    if (_onTrackChangedSideEffects != null) {
                      _onTrackChangedSideEffects!(song);
                    } else {
                      _loadLyrics(song);
                    }
                  }
                } catch (e, st) {
                  _invalidateQueueSyncResolution();
                  ErrorLogger.log(
                      'Failed to load restored queue into audioHandler',
                      error: e,
                      stackTrace: st,
                      category: 'PlayerQueueController');
                }
              } else if (!_isClosed()) {
                if (_onTrackChangedSideEffects != null) {
                  _onTrackChangedSideEffects!(song);
                } else {
                  _loadLyrics(song);
                }
              }
            } else {
              final s = _getState();
              _emit(s.copyWith(
                queueSlice:
                    s.queueSlice.copyWith(activeQueueSlot: restoredSlot),
              ));
            }
          } else {
            final s = _getState();
            _emit(s.copyWith(
              queueSlice: s.queueSlice.copyWith(activeQueueSlot: restoredSlot),
            ));
          }
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to restore queue slots',
          error: e, stackTrace: st, category: 'PlayerQueueController');
    }
  }

  Future<void> clearQueue() => _queueMutex.protect(_clearQueueLocked);

  Future<void> _clearQueueLocked() async {
    final state = _getState();
    final current = state.currentSong;
    if (current == null) {
      _onResetTrackChangeSideEffects?.call(null);
    }
    final retained = current != null ? [current] : <SongsTableData>[];
    _undoTrackTiers = Map<int, QueueTier>.from(state.trackTiers);
    final retainedTiers = <int, QueueTier>{
      if (current != null && state.trackTiers.containsKey(current.id))
        current.id: state.trackTiers[current.id]!,
    };
    setQueueSlot(
      state.activeQueueSlot,
      songs: List.from(retained),
      currentIndex: 0,
      position: state.position,
      speed: state.playbackSpeed,
      trackTiers: retainedTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(state.copyWith(
      queueSlice: state.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(retained),
        currentIndex: 0,
        trackTiers: retainedTiers,
      ),
    ));
    _invalidateQueueSyncResolution();
    try {
      await _audioHandler.clearQueue();
    } catch (e, st) {
      ErrorLogger.log('Failed to clear queue in audio handler',
          error: e, stackTrace: st, category: 'PlayerQueueController');
    } finally {
      _invalidateQueueSyncResolution();
    }
  }

  Future<void> restoreQueue(
          List<SongsTableData> previousQueue, int previousIndex,
          {Duration? initialPosition,
          Map<int, QueueTier>? previousTrackTiers}) =>
      _queueMutex.protect(() => _restoreQueueLocked(
          previousQueue, previousIndex,
          initialPosition: initialPosition,
          previousTrackTiers: previousTrackTiers));

  Future<void> _restoreQueueLocked(
      List<SongsTableData> previousQueue, int previousIndex,
      {Duration? initialPosition,
      Map<int, QueueTier>? previousTrackTiers}) async {
    // Empty queue is a safe no-op: `clamp(0, previousQueue.length - 1)` would
    // be clamp(0, -1) and throw ArgumentError.
    if (previousQueue.isEmpty) return;
    final state = _getState();
    final validIndex = previousIndex.clamp(0, previousQueue.length - 1);
    final restorePosition = initialPosition ?? state.position;
    final targetSong = previousQueue[validIndex];
    final preCallQueueSlice = state.queueSlice;
    final preCallPlayback = state.playback;
    final preSlot = _queueSlots[state.activeQueueSlot];
    final targetIds = previousQueue.map((s) => s.id).toSet();
    final tierSource =
        previousTrackTiers ?? _undoTrackTiers ?? state.trackTiers;
    final restoredTiers = <int, QueueTier>{
      for (final entry in tierSource.entries)
        if (targetIds.contains(entry.key)) entry.key: entry.value,
    };
    _undoTrackTiers = null;

    setQueueSlot(
      state.activeQueueSlot,
      songs: List.from(previousQueue),
      currentIndex: validIndex,
      position: restorePosition,
      speed: state.playbackSpeed,
      trackTiers: restoredTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(state.copyWith(
      queueSlice: state.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(previousQueue),
        currentIndex: validIndex,
        trackTiers: restoredTiers,
      ),
      playback: state.playback.copyWith(position: restorePosition),
    ));
    _invalidateQueueSyncResolution();

    try {
      var syncedInPlace = false;
      if (state.currentSong != null &&
          _isSameTrack(state.currentSong, targetSong)) {
        try {
          syncedInPlace = await _audioHandler.syncQueuePreservingPlayback(
            previousQueue,
            validIndex,
          );
        } catch (_) {
          syncedInPlace = false;
        }
      }
      if (!syncedInPlace) {
        await _audioHandler.loadQueue(
          previousQueue,
          initialIndex: validIndex,
          initialPosition: restorePosition,
          autoPlay: state.isPlaying,
        );
      }
      _invalidateQueueSyncResolution();
      if (_isClosed()) return;
    } catch (e, st) {
      _invalidateQueueSyncResolution();
      ErrorLogger.log('Failed to restore queue in audio handler',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        final current = _getState();
        final currentSong = current.currentSong;
        final superseded =
            currentSong != null && !_isSameTrack(currentSong, targetSong);
        if (!superseded) {
          if (preSlot != null) {
            _queueSlots[state.activeQueueSlot] = preSlot;
          } else {
            _queueSlots.remove(state.activeQueueSlot);
          }
          debouncedPersistQueueSlots();
          _bumpQueueVersion();
          _emit(current.copyWith(
            queueSlice: preCallQueueSlice,
            playback: preCallPlayback.copyWith(
              error: uiError('Failed to restore queue: $e'),
            ),
          ));
        } else {
          _emit(current.copyWith(
            playback: current.playback.copyWith(
              error: uiError('Failed to restore queue: $e'),
            ),
          ));
        }
      }
    }
  }

  /// Reorder the queue using **post-removal** target index semantics (`0..queue.length - 1`),
  /// matching Flutter 3.41 `onReorderItem` and `PulsrAudioHandler.reorderQueue`.
  ///
  /// Do NOT pass classic `ReorderableListView.onReorder` pre-removal indices (`newIndex > oldIndex`
  /// shifted by +1, or `newIndex == queue.length`); out-of-range indices are rejected without
  /// coercion.
  Future<void> reorderQueue(int oldIndex, int newIndex) =>
      _queueMutex.protect(() => _reorderQueueLocked(oldIndex, newIndex));

  Future<void> _reorderQueueLocked(int oldIndex, int newIndex) async {
    final state = _getState();
    // AUDIT-FIX (P1-11): Reject out-of-range indices (including classic
    // ReorderableListView.onReorder's `newIndex == queue.length` sentinel)
    // instead of coercing them; all callers use post-removal `0..length - 1`.
    if (oldIndex < 0 ||
        oldIndex >= state.queue.length ||
        newIndex < 0 ||
        newIndex >= state.queue.length) {
      if (newIndex == state.queue.length && state.queue.isNotEmpty) {
        ErrorLogger.log(
          'reorderQueue rejected newIndex == queue.length ($newIndex); '
          'callers must use post-removal 0..queue.length - 1 indices',
          category: 'PlayerQueueController',
        );
      }
      return;
    }
    final targetIndex = newIndex;
    if (oldIndex == targetIndex) return;

    final updatedQueue = List<SongsTableData>.from(state.queue);
    final song = updatedQueue.removeAt(oldIndex);
    updatedQueue.insert(targetIndex, song);

    final int newCurrentIndex =
        calculateReorderedIndex(oldIndex, targetIndex, state.currentIndex);

    setQueueSlot(
      state.activeQueueSlot,
      songs: updatedQueue,
      currentIndex: newCurrentIndex,
      position: state.position,
      speed: state.playbackSpeed,
      trackTiers: state.trackTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(state.copyWith(
      queueSlice: state.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(updatedQueue),
        currentIndex: newCurrentIndex,
      ),
    ));
    _invalidateQueueSyncResolution();

    try {
      await _audioHandler.reorderQueue(oldIndex, targetIndex);
      _invalidateQueueSyncResolution();
    } catch (e, st) {
      // H-08: Roll back queue and slot state if audio handler reorder throws
      ErrorLogger.log('Failed to reorder queue in audio handler',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      final current = _getState();
      setQueueSlot(
        state.activeQueueSlot,
        songs: state.queue,
        currentIndex: state.currentIndex,
        position: state.position,
        speed: state.playbackSpeed,
        trackTiers: state.trackTiers,
      );
      debouncedPersistQueueSlots();
      _bumpQueueVersion();
      _emit(current.copyWith(
        queueSlice: current.queueSlice.copyWith(
          queue: List<SongsTableData>.unmodifiable(state.queue),
          currentIndex: state.currentIndex,
        ),
        playback: current.playback.copyWith(
          error: uiError('Failed to reorder queue'),
        ),
      ));
      _invalidateQueueSyncResolution();
    }
  }

  Future<void> removeQueueItem(int index) =>
      _queueMutex.protect(() => _removeQueueItemLocked(index));

  Future<void> _removeQueueItemLocked(int index) async {
    final state = _getState();
    if (index < 0 || index >= state.queue.length) return;
    if (state.queue.length <= 1) {
      _undoTrackTiers = Map<int, QueueTier>.from(state.trackTiers);
      _onResetTrackChangeSideEffects?.call(null);
      setQueueSlot(
        state.activeQueueSlot,
        songs: const [],
        currentIndex: 0,
        position: Duration.zero,
        speed: state.playbackSpeed,
        trackTiers: const {},
      );
      debouncedPersistQueueSlots();
      _bumpQueueVersion();
      _emit(state.copyWith(
        queueSlice: state.queueSlice.copyWith(
          queue: const [],
          currentIndex: 0,
          trackTiers: const {},
        ),
        playback: state.playback.copyWith(
          currentSong: null,
          isPlaying: false,
          position: Duration.zero,
          duration: Duration.zero,
        ),
      ));
      _invalidateQueueSyncResolution();
      try {
        // AUDIT-FIX: removing the last queue item must also drop it from the
        // engine. clearQueue() keeps the current track loaded and playing (its
        // documented contract), which left playback running with an empty UI
        // queue. removeQueueItemAt empties the engine queue and stops it.
        await _audioHandler.removeQueueItemAt(index);
      } catch (e, st) {
        ErrorLogger.log('Failed to remove queue item in audio handler',
            error: e, stackTrace: st, category: 'PlayerQueueController');
      } finally {
        _invalidateQueueSyncResolution();
      }
      return;
    }

    final removingCurrent = index == state.currentIndex;
    final removedSong = state.queue[index];
    _undoTrackTiers = Map<int, QueueTier>.from(state.trackTiers);
    final updatedQueue = List<SongsTableData>.from(state.queue)
      ..removeAt(index);
    final updatedTiers = Map<int, QueueTier>.from(state.trackTiers)
      ..remove(removedSong.id);
    int newIndex = state.currentIndex;
    if (index < state.currentIndex) {
      newIndex = state.currentIndex - 1;
    } else if (removingCurrent) {
      newIndex = index.clamp(0, updatedQueue.length - 1);
    }

    final nextSong = (removingCurrent && updatedQueue.isNotEmpty)
        ? updatedQueue[newIndex]
        : state.currentSong;

    setQueueSlot(
      state.activeQueueSlot,
      songs: updatedQueue,
      currentIndex: newIndex,
      position: removingCurrent ? Duration.zero : state.position,
      speed: state.playbackSpeed,
      trackTiers: updatedTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    final playback = removingCurrent
        ? state.playback.copyWith(
            currentSong: nextSong,
            position: Duration.zero,
            duration: nextSong != null
                ? Duration(milliseconds: nextSong.durationMs)
                : Duration.zero,
          )
        : state.playback;
    _emit(state.copyWith(
      queueSlice: state.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(updatedQueue),
        currentIndex: newIndex,
        trackTiers: updatedTiers,
      ),
      playback: playback,
      lyricsSlice: removingCurrent
          ? state.lyricsSlice.copyWith(
              lyrics: const [],
              lyricsSource: LyricsSource.none,
              isLoadingLyrics: nextSong != null,
            )
          : state.lyricsSlice,
    ));
    _invalidateQueueSyncResolution();

    try {
      await _audioHandler.removeQueueItemAt(index);
      _invalidateQueueSyncResolution();
      if (removingCurrent && nextSong != null && !_isClosed()) {
        if (_onTrackChangedSideEffects != null) {
          _onTrackChangedSideEffects!(nextSong);
        } else {
          _loadLyrics(nextSong);
        }
      }
    } catch (e, st) {
      _invalidateQueueSyncResolution();
      ErrorLogger.log('Failed to remove queue item in audio handler',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        // Merge only the failed mutation's slice into the fresh state: a track
        // change that landed during the await must not be rolled back to the
        // stale pre-await playback snapshot.
        final s = _getState();
        final stillOnOptimisticNext =
            removingCurrent && s.currentSong?.id == nextSong?.id;
        if (stillOnOptimisticNext) {
          _onResetTrackChangeSideEffects?.call(state.currentSong);
        }
        _emit(s.copyWith(
          queueSlice: s.queueSlice.copyWith(
            queue: List<SongsTableData>.unmodifiable(state.queue),
            currentIndex: state.currentIndex,
            trackTiers: state.trackTiers,
          ),
          playback: stillOnOptimisticNext ? state.playback : s.playback,
          lyricsSlice:
              stillOnOptimisticNext ? state.lyricsSlice : s.lyricsSlice,
        ));
      }
    }
  }

  Future<void> switchQueueSlot(int slot) =>
      _queueMutex.protect(() => _switchQueueSlotLocked(slot));

  Future<void> _switchQueueSlotLocked(int slot) async {
    if (_isSwitchingSlot || _isClosed()) return;
    _isSwitchingSlot = true;
    try {
      final state = _getState();
      if (slot == state.activeQueueSlot) return;
      _cancelPendingSeek();
      final wasPlaying = state.isPlaying;

      setQueueSlot(
        state.activeQueueSlot,
        songs: List.from(state.queue),
        currentIndex: state.currentIndex,
        position: state.position,
        speed: state.playbackSpeed,
        trackTiers: state.trackTiers,
      );
      final targetSlot = _queueSlots[slot] ??
          const QueueSlotData(
              songIds: [],
              currentIndex: 0,
              position: Duration.zero,
              speed: 1.0,
              trackTiers: {});
      final targetSongs = targetSlot.songsFrom(_slotLookupCache);
      final targetOriginalSong = (targetSlot.currentIndex >= 0 &&
              targetSlot.currentIndex < targetSongs.length)
          ? targetSongs[targetSlot.currentIndex]
          : null;
      final validSongs = targetSongs.where((s) => !s.isMissing).toList();
      for (final s in validSongs) {
        final isAuto = targetSlot.trackTiers[s.id] == QueueTier.autoplay;
        if (s.isAutoplay != isAuto) {
          s.isAutoplay = isAuto;
        }
      }

      debouncedPersistQueueSlots();

      if (validSongs.isEmpty) {
        _emit(state.copyWith(
          playback:
              state.playback.copyWith(error: uiError('Queue slot is empty')),
        ));
        return;
      }

      _bumpQueueVersion();
      int safeIdx = -1;
      if (targetOriginalSong != null) {
        safeIdx =
            validSongs.indexWhere((s) => _isSameTrack(s, targetOriginalSong));
      }
      if (safeIdx == -1) {
        safeIdx = targetSlot.currentIndex.clamp(0, validSongs.length - 1);
      }
      final song = validSongs[safeIdx];
      final isSameSong = _isSameTrack(state.currentSong, song);
      _emit(state.copyWith(
        queueSlice: state.queueSlice.copyWith(
          activeQueueSlot: slot,
          queue: List<SongsTableData>.unmodifiable(validSongs),
          currentIndex: safeIdx,
          trackTiers: targetSlot.trackTiers,
        ),
        playback: state.playback.copyWith(
          currentSong: song,
          duration: Duration(milliseconds: song.durationMs),
          position: targetSlot.position,
          playbackSpeed: targetSlot.speed,
        ),
        lyricsSlice: state.lyricsSlice.copyWith(
          lyrics: isSameSong ? state.lyrics : const [],
          lyricsSource: isSameSong ? state.lyricsSource : LyricsSource.none,
          isLoadingLyrics: isSameSong ? state.isLoadingLyrics : true,
        ),
      ));
      _invalidateQueueSyncResolution();
      try {
        await _audioHandler.setSpeed(targetSlot.speed);
        await _audioHandler.loadQueue(
          validSongs,
          initialIndex: safeIdx,
          initialPosition: targetSlot.position,
          autoPlay: wasPlaying,
        );
        _invalidateQueueSyncResolution();
        if (!_isClosed()) {
          if (_onTrackChangedSideEffects != null) {
            _onTrackChangedSideEffects!(song);
          } else {
            _loadLyrics(song);
          }
          _updateWidgetThrottled(force: true);
        }
      } catch (e, st) {
        ErrorLogger.log('Failed to switch queue slot $slot',
            error: e, stackTrace: st, category: 'PlayerQueueController');
        if (!_isClosed()) {
          _onResetTrackChangeSideEffects?.call(state.currentSong);
          _bumpQueueVersion();
          final s = _getState();
          _emit(s.copyWith(
            queueSlice: state.queueSlice,
            playback: s.playback.copyWith(
              currentSong: state.currentSong,
              duration: state.duration,
              position: state.position,
              playbackSpeed: state.playbackSpeed,
              error: uiError('Failed to switch queue slot'),
            ),
            lyricsSlice: state.lyricsSlice,
          ));
          _invalidateQueueSyncResolution();
          try {
            await _audioHandler.setSpeed(state.playbackSpeed);
          } catch (e, st) {
            ErrorLogger.logSwallowed(
                'PlayerQueueSlotsExtension.setSpeed', e, st);
          }
        }
      }
    } finally {
      _isSwitchingSlot = false;
    }
  }

  Future<void> swapReconciledSong(
      Object? oldSongOrId, Object? newSongOrId) async {
    final int? oldId = oldSongOrId is SongsTableData
        ? oldSongOrId.id
        : (oldSongOrId is int ? oldSongOrId : null);
    if (oldId == null) return;
    SongsTableData? newSong;
    if (newSongOrId is SongsTableData) {
      newSong = newSongOrId;
    } else if (newSongOrId is int) {
      final res = await _repository.getSongById(newSongOrId);
      newSong = res.fold((_) => null, (s) => s);
    }
    final safeNewSong = newSong;
    if (safeNewSong == null || oldId == safeNewSong.id) return;

    var shouldProceed = true;
    await _queueMutex.protect(() async {
      final state = _getState();
      if (state.queue.any((s) => s.id == safeNewSong.id)) {
        shouldProceed = false;
        return;
      }
      final pinned = <int>{
        for (final entry in _queueSlots.entries) ...entry.value.songIds,
      };
      _cacheSlotSongs(_slotLookupCache, [safeNewSong], pinnedSongIds: pinned);
      _slotLookupCache.remove(oldId);
      _queueSlots.updateAll((slot, data) {
        if (!data.songIds.contains(oldId)) return data;
        final slotTiers = Map<int, QueueTier>.from(data.trackTiers);
        final existingTier = slotTiers.remove(oldId);
        if (existingTier != null) {
          slotTiers[safeNewSong.id] = existingTier;
        }
        return QueueSlotData(
          songIds: data.songIds
              .map((id) => id == oldId ? safeNewSong.id : id)
              .toList(),
          currentIndex: data.currentIndex,
          position: data.position,
          speed: data.speed,
          trackTiers: Map<int, QueueTier>.unmodifiable(slotTiers),
        );
      });
      if (state.queue.any((s) => s.id == oldId)) {
        final oldSong = state.queue.firstWhere((s) => s.id == oldId);
        final oldTier = state.trackTiers[oldId];
        if (oldSong.isAutoplay || oldTier == QueueTier.autoplay) {
          safeNewSong.isAutoplay = true;
        }
        final updatedTiers = Map<int, QueueTier>.from(state.trackTiers);
        if (oldTier != null) {
          updatedTiers.remove(oldId);
          updatedTiers[safeNewSong.id] = oldTier;
        }
        _bumpQueueVersion();
        _emit(state.copyWith(
          queueSlice: state.queueSlice.copyWith(
            queue: state.queue
                .map((s) => s.id == oldId ? safeNewSong : s)
                .toList(),
            trackTiers: updatedTiers,
          ),
          playback: state.playback.copyWith(
            currentSong: state.currentSong?.id == oldId
                ? safeNewSong
                : state.currentSong,
          ),
        ));
        _updateWidgetThrottled(force: true);
      }
    });
    if (!shouldProceed) return;
    debouncedPersistQueueSlots();

    try {
      _audioHandler.swapReconciledSong(oldId, safeNewSong);
    } catch (e, st) {
      ErrorLogger.log('Failed to swap reconciled song in audio handler',
          error: e, stackTrace: st, category: 'PlayerQueueController');
    }
  }

  void _promoteSongToUserQueue(int songId) {
    final s = _getState();
    if (s.trackTiers[songId] == QueueTier.userQueue) return;
    final updatedTiers = Map<int, QueueTier>.from(s.trackTiers)
      ..[songId] = QueueTier.userQueue;
    setQueueSlot(
      s.activeQueueSlot,
      songs: s.queue,
      currentIndex: s.currentIndex,
      position: s.position,
      speed: s.playbackSpeed,
      trackTiers: updatedTiers,
    );
    debouncedPersistQueueSlots();
    _emit(s.copyWith(
      queueSlice: s.queueSlice.copyWith(trackTiers: updatedTiers),
    ));
  }

  Future<void> addToQueue(SongsTableData song) =>
      _queueMutex.protect(() => _addToQueueLocked(song));

  Future<void> _addToQueueLocked(SongsTableData song) async {
    final state = _getState();
    if (state.queue.isNotEmpty && _isSameTrack(state.queue.last, song)) {
      _promoteSongToUserQueue(song.id);
      return;
    }

    int existingIdx = -1;
    for (int i = 0; i < state.queue.length; i++) {
      if (i != state.currentIndex && _isSameTrack(state.queue[i], song)) {
        existingIdx = i;
        break;
      }
    }

    if (existingIdx != -1) {
      // Reordering an already-present non-current song to the end doesn't grow the queue
      await _reorderQueueLocked(existingIdx, state.queue.length - 1);
      _promoteSongToUserQueue(song.id);
      return;
    }

    final isCurrent =
        (state.currentSong != null && _isSameTrack(state.currentSong, song)) ||
            (state.currentIndex >= 0 &&
                state.currentIndex < state.queue.length &&
                _isSameTrack(state.queue[state.currentIndex], song));
    if (isCurrent) {
      return;
    }
    if (state.queue.length >= PlayerQueueController.maxQueueSize) {
      _emit(state.copyWith(
        playback: state.playback.copyWith(
            error: uiError(
                'Queue full (${PlayerQueueController.maxQueueSize}) — cannot add more')),
      ));
      return;
    }

    try {
      await _audioHandler.addToQueueEnd(song);
    } catch (e, st) {
      ErrorLogger.log('Failed to add to queue',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        final s = _getState();
        _emit(s.copyWith(
          playback: s.playback
              .copyWith(error: uiError('Failed to add ${song.title}')),
        ));
      }
      return;
    }
    // Re-fetch state after the await: a concurrent mutation is impossible under
    // the mutex, but playback may have advanced, so never append to the stale
    // queue snapshot captured before `addToQueueEnd`.
    final s = _getState();
    final updatedQueue = [...s.queue, song];
    final updatedTiers = Map<int, QueueTier>.from(s.trackTiers);
    updatedTiers[song.id] = QueueTier.userQueue;
    setQueueSlot(
      s.activeQueueSlot,
      songs: updatedQueue,
      currentIndex: s.currentIndex,
      position: s.position,
      speed: s.playbackSpeed,
      trackTiers: updatedTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(s.copyWith(
      queueSlice: s.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(updatedQueue),
        trackTiers: updatedTiers,
      ),
    ));
    _invalidateQueueSyncResolution();
    _updateWidgetThrottled();
  }

  Future<void> playNext(SongsTableData song) =>
      _queueMutex.protect(() => _playNextLocked(song));

  Future<void> _playNextLocked(SongsTableData song) async {
    final state = _getState();
    if (state.queue.isEmpty) {
      await _addToQueueLocked(song);
      return;
    }
    final targetSlot = (state.currentIndex + 1).clamp(0, state.queue.length);
    if (targetSlot < state.queue.length &&
        _isSameTrack(state.queue[targetSlot], song)) {
      _promoteSongToUserQueue(song.id);
      return;
    }

    int existingIdx = -1;
    for (int i = 0; i < state.queue.length; i++) {
      if (i != state.currentIndex && _isSameTrack(state.queue[i], song)) {
        existingIdx = i;
        break;
      }
    }

    if (existingIdx != -1) {
      final adjustedTarget =
          targetSlot > existingIdx ? targetSlot - 1 : targetSlot;
      await _reorderQueueLocked(existingIdx, adjustedTarget);
      _promoteSongToUserQueue(song.id);
      return;
    }
    if (state.queue.length >= PlayerQueueController.maxQueueSize) {
      _emit(state.copyWith(
        playback: state.playback.copyWith(
            error: uiError(
                'Queue full (${PlayerQueueController.maxQueueSize}) — cannot add more')),
      ));
      return;
    }

    try {
      await _audioHandler.insertNextInQueue(song);
    } catch (e, st) {
      ErrorLogger.log('Failed to insert next in queue',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        final s = _getState();
        _emit(s.copyWith(
          playback: s.playback
              .copyWith(error: uiError('Failed to add ${song.title}')),
        ));
      }
      return;
    }
    // Re-fetch state after the await so the insert lands on the fresh playback
    // snapshot (and after the current track) instead of the stale queue.
    final s = _getState();
    final insertAt = (s.currentIndex + 1).clamp(0, s.queue.length);
    final updatedQueue = List<SongsTableData>.from(s.queue);
    updatedQueue.insert(insertAt, song);
    final updatedTiers = Map<int, QueueTier>.from(s.trackTiers);
    updatedTiers[song.id] = QueueTier.userQueue;
    setQueueSlot(
      s.activeQueueSlot,
      songs: updatedQueue,
      currentIndex: s.currentIndex,
      position: s.position,
      speed: s.playbackSpeed,
      trackTiers: updatedTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(s.copyWith(
      queueSlice: s.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(updatedQueue),
        trackTiers: updatedTiers,
      ),
    ));
    _invalidateQueueSyncResolution();
  }

  Future<void> addAllToQueue(List<SongsTableData> songs) =>
      _queueMutex.protect(() => _addAllToQueueLocked(songs));

  Future<void> _addAllToQueueLocked(List<SongsTableData> songs) async {
    final state = _getState();
    if (songs.isEmpty || _isClosed()) return;
    final room = PlayerQueueController.maxQueueSize - state.queue.length;
    if (room <= 0) {
      _emit(state.copyWith(
        playback: state.playback.copyWith(
            error: uiError(
                'Queue full (${PlayerQueueController.maxQueueSize}) — cannot add more')),
      ));
      return;
    }
    // Dedupe with the same identity as single add (id/remoteId/path), not id
    // alone: a batch entry whose remoteId or path matches an existing queue
    // song would otherwise slip in as a duplicate.
    final seen = <SongsTableData>[...state.queue];
    final toAdd = <SongsTableData>[];
    for (final s in songs) {
      if (seen.any((q) => _isSameTrack(q, s))) continue;
      seen.add(s);
      toAdd.add(s);
      if (toAdd.length == room) break;
    }
    if (toAdd.isEmpty) {
      if (state.queue.length >= PlayerQueueController.maxQueueSize) {
        _emit(state.copyWith(
          playback: state.playback.copyWith(
              error: uiError(
                  'Queue full (${PlayerQueueController.maxQueueSize}) — cannot add more')),
        ));
      }
      return;
    }
    final added = <SongsTableData>[];
    for (final song in toAdd) {
      try {
        await _audioHandler.addToQueueEnd(song);
        added.add(song);
      } catch (e, st) {
        ErrorLogger.log('Failed to add batch song ${song.title}',
            error: e, stackTrace: st, category: 'PlayerQueueController');
        break;
      }
    }
    if (added.isEmpty || _isClosed()) {
      if (toAdd.isNotEmpty && !_isClosed()) {
        final s = _getState();
        _emit(s.copyWith(
          playback: s.playback
              .copyWith(error: uiError('Failed to add songs to queue')),
        ));
      }
      return;
    }
    // Re-fetch state after the awaits so the batch lands on the fresh queue.
    final s = _getState();
    final updatedQueue = [...s.queue, ...added];
    final updatedTiers = Map<int, QueueTier>.from(s.trackTiers);
    for (final song in added) {
      updatedTiers[song.id] = QueueTier.userQueue;
    }
    setQueueSlot(
      s.activeQueueSlot,
      songs: updatedQueue,
      currentIndex: s.currentIndex,
      position: s.position,
      speed: s.playbackSpeed,
      trackTiers: updatedTiers,
    );
    debouncedPersistQueueSlots();
    _bumpQueueVersion();
    _emit(s.copyWith(
      queueSlice: s.queueSlice.copyWith(
        queue: List<SongsTableData>.unmodifiable(updatedQueue),
        trackTiers: updatedTiers,
      ),
      playback: s.playback.copyWith(
        error: added.length < toAdd.length
            ? uiError('Added ${added.length} of ${toAdd.length} songs')
            : null,
      ),
    ));
    _invalidateQueueSyncResolution();
  }

  void _findNextLocalMatch(
    SongsTableData currentSong,
    List<SongsTableData> queue,
    int currentIndex,
    int capturedSwapGen,
    int capturedResolutionGen,
  ) {
    if (currentIndex + 1 >= queue.length) return;
    final nextTrack = queue[currentIndex + 1];
    if (nextTrack.source != SongSource.youtube) return;

    _repository
        .findMatchingLocalSong(
      remoteId: nextTrack.remoteId,
      title: nextTrack.title,
      artist: nextTrack.artist,
    )
        .then((res) async {
      final match = res.fold((_) => null, (s) => s);
      if (match != null &&
          _localMatchSwapGuard.isValid(capturedSwapGen) &&
          _mediaItemResolutionGuard.isValid(capturedResolutionGen) &&
          !_isClosed()) {
        await swapReconciledSong(nextTrack.id, match);
      }
    }).catchError((Object e, StackTrace st) {
      // AUDIT-FIX: Guard catchError against controller disposal
      if (_isClosed()) return;
      ErrorLogger.log('Find next local match failed',
          error: e, stackTrace: st, category: 'PlayerQueueController');
    });
  }
}
