part of 'player_queue_controller.dart';

extension PlayerQueueRadio on PlayerQueueController {
  /// Whether the active track is a live radio stream. Derived from the current
  /// song's source so it self-clears when a regular track starts.
  /// A net-library file ([SongSource.remote]) is a finite, seekable stream and
  /// must NOT count as live: it would lose its position on pause.
  bool get isLiveRadio => SongSource.isLive(_getState().currentSong?.source);

  /// Pause for a live stream acts as stop: the buffered stream is retained but
  /// playback is halted and the stale position is dropped so a later resume
  /// cannot continue behind the live edge.
  Future<void> pauseLiveRadio() async {
    final s = _getState();
    _emit(s.copyWith(
      playback: s.playback.copyWith(
        isPlaying: false,
        isBuffering: false,
        position: Duration.zero,
      ),
    ));
    try {
      await _audioHandler.pause();
    } catch (e, st) {
      ErrorLogger.log('Failed to pause live radio',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        final s = _getState();
        _emit(s.copyWith(
          playback:
              s.playback.copyWith(error: uiError('Failed to pause radio')),
        ));
      }
    }
  }

  /// Resume for a live stream re-seeks to the live edge (position zero on a
  /// live just_audio source) before playing, instead of resuming the stale
  /// buffer.
  Future<void> resumeLiveRadio() async {
    final s = _getState();
    _emit(s.copyWith(
      playback: s.playback.copyWith(
        isPlaying: true,
        isBuffering: false,
        position: Duration.zero,
      ),
    ));
    try {
      await _audioHandler.seek(Duration.zero);
      await _audioHandler.play();
    } catch (e, st) {
      ErrorLogger.log('Failed to resume live radio',
          error: e, stackTrace: st, category: 'PlayerQueueController');
      if (!_isClosed()) {
        final s = _getState();
        _emit(s.copyWith(
          playback: s.playback.copyWith(
            isPlaying: false,
            error: uiError('Failed to start radio'),
          ),
        ));
      }
    }
  }

  void setQueueSlot(
    int slot, {
    required List<SongsTableData> songs,
    required int currentIndex,
    required Duration position,
    required double speed,
    Map<int, QueueTier>? trackTiers,
  }) {
    final pinned = <int>{
      for (final entry in _queueSlots.entries)
        if (entry.key != slot) ...entry.value.songIds,
    };
    _cacheSlotSongs(_slotLookupCache, songs, pinnedSongIds: pinned);
    _queueSlots[slot] = QueueSlotData(
      songIds: songs.map((s) => s.id).toList(),
      currentIndex: currentIndex,
      position: position,
      speed: speed,
      trackTiers: trackTiers ?? _getState().trackTiers,
    );
  }

  Future<void> playRadioStation(RadioStation station) async {
    final uri = Uri.tryParse(station.url);
    if (!RadioStation.isHttpUrl(station.url) ||
        uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      final s = _getState();
      _emit(s.copyWith(
          playback: s.playback.copyWith(
              error: uiError('Invalid stream URL (must be HTTP/HTTPS)'))));
      return;
    }
    final artwork =
        (station.artworkUrl != null && station.artworkUrl!.isNotEmpty)
            ? station.artworkUrl
            : RadioStationStore.resolveArtworkForStation(
                id: station.id,
                name: station.name,
                url: station.url,
              );
    final song = SongsTableData(
      id: station.songId,
      title: station.name,
      artist: (station.genre != null && station.genre!.isNotEmpty)
          ? station.genre!
          : station.name,
      album: '',
      durationMs: 0,
      path: station.url,
      source: SongSource.radio,
      remoteArtworkUrl: artwork,
      bitrateKbps: station.bitrate,
      isFavorite: false,
      isMissing: false,
      isDownloaded: false,
      playCount: 0,
      lastPositionMs: 0,
    );
    unawaited(RadioStationStore().markPlayed(
      station.id,
      DateTime.now().millisecondsSinceEpoch,
    ));
    await playSong(song);
  }

  /// Sets whether endless autoplay is enabled.
  Future<void> setAutoplayEnabled(bool enabled) async {
    final s = _getState();
    _emit(s.copyWith(
      queueSlice: s.queueSlice.copyWith(isAutoplayEnabled: enabled),
    ));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(PrefsKeys.autoplayEnabled, enabled);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist autoplay enabled preference',
        error: e,
        stackTrace: st,
        category: 'PlayerQueueRadio',
      );
    }
    if (enabled) {
      unawaited(checkAndTriggerAutoplay());
    }
  }

  /// Evaluates whether the queue is approaching its end and fetches recommendations if enabled.
  Future<void> checkAndTriggerAutoplay() async {
    final s = _getState();
    if (!s.isAutoplayEnabled || _isClosed()) return;
    if (s.queue.isEmpty) return;
    if (isLiveRadio) return;

    // Respect Offline Only Mode and Wi-Fi Only Mode before triggering online autoplay.
    if (await NetworkAccessGuard.isBlocked(category: 'PlayerQueueRadio')) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final wifiOnly = prefs.getBool(PrefsKeys.wifiOnlyMode) ?? false;
      if (wifiOnly) {
        final ytm = _ytmService ??
            (getIt.isRegistered<YtmService>() ? getIt<YtmService>() : null);
        if (ytm == null || !await ytm.isWifiConnected()) return;
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to verify Wi-Fi-only mode before autoplay; skipping',
        error: e,
        stackTrace: st,
        category: 'PlayerQueueRadio',
      );
      return;
    }

    // Only skip purely local queues; downloaded YTM tracks still have a remoteId and can seed radio when online.
    final isLocalQueue = s.queue.every((track) =>
        track.source == SongSource.local &&
        (track.remoteId == null || track.remoteId!.isEmpty));
    if (isLocalQueue) return;

    final remaining = s.queue.length - 1 - s.currentIndex;
    if (remaining > 2) return;

    // Use current song or last song in queue as seed
    final seedSong = s.currentSong ?? s.queue.last;
    final videoId = seedSong.remoteId;
    if (videoId == null || videoId.isEmpty) return;

    if (!await ConnectivityGuard.hasConnection()) return;
    await fetchAndEnqueueAutoplay(videoId, seedArtist: seedSong.artist);
  }

  /// Fetches radio tracks via YtmService and appends them to the queue as QueueTier.autoplay.
  ///
  /// The network call runs outside [_queueMutex] (it can take seconds), but
  /// every read-modify-write of the queue runs inside it. Without the lock a
  /// recommendation batch that landed during a user remove/reorder emitted a
  /// pre-await queue snapshot, so the removed track reappeared in state while
  /// the engine held both versions.
  Future<void> fetchAndEnqueueAutoplay(String seedVideoId,
      {String? seedArtist}) async {
    if (_autoplayFetchInFlight || _isClosed()) return;
    final ytmService = _ytmService ??
        (getIt.isRegistered<YtmService>() ? getIt<YtmService>() : null);
    if (ytmService == null) return;

    _autoplayFetchInFlight = true;
    try {
      // Bounded so a wedged InnerTube request (no response, no error) cannot
      // leave the in-flight flag set forever and starve every later autoplay
      // trigger. The timeout throws into the catch below, which logs and lets
      // the finally clear the flag.
      final radioTracks = await ytmService
          .getRadioTracks(seedVideoId, limit: 15)
          .timeout(_autoplayFetchTimeout);
      if (radioTracks.isEmpty || _isClosed()) return;

      await _queueMutex.protect(() async {
        if (_isClosed()) return;
        final s = _getState();
        final playedAndQueuedIds = <String>{};
        for (final song in s.queue) {
          if (song.remoteId != null) playedAndQueuedIds.add(song.remoteId!);
        }
        for (final song in s.queueHistory) {
          if (song.remoteId != null) playedAndQueuedIds.add(song.remoteId!);
        }

        final artistCounts = <String, int>{};
        final normalizedSeedArtist = (seedArtist ?? '').trim().toLowerCase();

        final eligible = <SongsTableData>[];
        for (final track in radioTracks) {
          if (playedAndQueuedIds.contains(track.videoId)) continue;

          // Duplicate recording check
          final hasDup = s.queue.any((q) =>
                  PlayerQueueController.isSameRecording(
                      q.title, q.artist, track.title, track.artist)) ||
              s.queueHistory.any((h) => PlayerQueueController.isSameRecording(
                  h.title, h.artist, track.title, track.artist)) ||
              eligible.any((e) => PlayerQueueController.isSameRecording(
                  e.title, e.artist, track.title, track.artist));
          if (hasDup) continue;

          // Artist limits: max 4 for seed artist, max 2 for other artists (matching BitChord)
          final trackArtist = track.artist.trim().toLowerCase();
          final seedTokens = _artistTokens(normalizedSeedArtist);
          final trackTokens = _artistTokens(trackArtist);
          final isSeedArtist = seedTokens.isNotEmpty &&
              trackTokens.any((t) => seedTokens.contains(t));
          final limit = isSeedArtist ? 4 : 2;
          final currentCount = artistCounts[trackArtist] ?? 0;
          if (currentCount >= limit) continue;

          artistCounts[trackArtist] = currentCount + 1;
          playedAndQueuedIds.add(track.videoId);

          final songData = track.toSongData();
          songData.isAutoplay = true;
          eligible.add(songData);
          if (eligible.length >= 10) break;
        }

        if (eligible.isEmpty || _isClosed()) return;

        // Room is recomputed from the locked state: the pre-fetch snapshot could
        // be stale by up to 500 entries.
        final room = PlayerQueueController.maxQueueSize - s.queue.length;
        if (room <= 0) return;

        final toAppend = eligible.take(room).toList();
        // AUDIT-FIX: track only the songs the engine actually accepted — a
        // mid-loop failure must not append songs to the UI queue that were
        // never enqueued (mirrors the batch-add path in the queue controller).
        final added = <SongsTableData>[];
        for (final song in toAppend) {
          try {
            await _audioHandler.addToQueueEnd(song);
            added.add(song);
          } catch (e, st) {
            ErrorLogger.log('Failed to add autoplay song ${song.title}',
                error: e, stackTrace: st, category: 'PlayerQueueRadio');
            break;
          }
        }
        if (added.isEmpty || _isClosed()) return;

        final fresh = _getState();
        final updatedQueue = [...fresh.queue, ...added];
        final updatedTiers = Map<int, QueueTier>.from(fresh.trackTiers);
        for (final song in added) {
          updatedTiers[song.id] = QueueTier.autoplay;
        }

        setQueueSlot(
          fresh.activeQueueSlot,
          songs: updatedQueue,
          currentIndex: fresh.currentIndex,
          position: fresh.position,
          speed: fresh.playbackSpeed,
          trackTiers: updatedTiers,
        );
        debouncedPersistQueueSlots();
        _bumpQueueVersion();
        _emit(fresh.copyWith(
          queueSlice: fresh.queueSlice.copyWith(
            queue: List<SongsTableData>.unmodifiable(updatedQueue),
            trackTiers: updatedTiers,
          ),
        ));
        _invalidateQueueSyncResolution();
      });
    } catch (e, st) {
      ErrorLogger.log('fetchAndEnqueueAutoplay failed',
          error: e, stackTrace: st, category: 'PlayerQueueRadio');
    } finally {
      _autoplayFetchInFlight = false;
    }
  }

  /// Rotates list by 1 if a random shuffle happened to produce identical order.
  static void _avoidIdentityShuffle<T>(List<T> original, List<T> shuffled) {
    if (original.length < 2) return;
    var identical = true;
    for (var i = 0; i < original.length; i++) {
      if (original[i] != shuffled[i]) {
        identical = false;
        break;
      }
    }
    if (identical) {
      final first = shuffled.removeAt(0);
      shuffled.add(first);
    }
  }

  static final RegExp _artistSeparator =
      RegExp(r'\s*(?:,|&|\bfeat\.?|\bft\.?|\bx)\s*', caseSensitive: false);

  static Set<String> _artistTokens(String raw) {
    if (raw.isEmpty) return const <String>{};
    return raw
        .split(_artistSeparator)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet();
  }

  /// Tiered shuffle:
  /// - User-queued tracks stay pinned in order at the front of upcoming
  /// - Context tracks and autoplay tracks are shuffled in their respective partitions
  Future<void> tieredShuffle() => _queueMutex.protect(() async {
        if (_isClosed()) return;
        final state = _getState();
        if (state.queue.length <= 1) return;

        final currIdx = state.currentIndex;
        final currentSong = state.currentSong;
        if (currentSong == null) return;

        final past = state.queue.sublist(0, currIdx);
        final upcoming = state.queue.sublist(currIdx + 1);

        if (upcoming.isEmpty) return;

        final userQueued = <SongsTableData>[];
        final contextTracks = <SongsTableData>[];
        final autoplayTracks = <SongsTableData>[];

        for (final song in upcoming) {
          final tier = state.trackTiers[song.id] ??
              (song.isAutoplay ? QueueTier.autoplay : QueueTier.context);
          switch (tier) {
            case QueueTier.userQueue:
              userQueued.add(song);
              break;
            case QueueTier.autoplay:
              autoplayTracks.add(song);
              break;
            case QueueTier.context:
              contextTracks.add(song);
              break;
          }
        }

        final shuffledContext = List<SongsTableData>.from(contextTracks)
          ..shuffle();
        _avoidIdentityShuffle(contextTracks, shuffledContext);

        final shuffledAutoplay = List<SongsTableData>.from(autoplayTracks)
          ..shuffle();
        _avoidIdentityShuffle(autoplayTracks, shuffledAutoplay);

        final newUpcoming = [
          ...userQueued,
          ...shuffledContext,
          ...shuffledAutoplay,
        ];

        final newQueue = [
          ...past,
          currentSong,
          ...newUpcoming,
        ];

        await _playSongLocked(
          currentSong,
          queue: newQueue,
          queueIndex: currIdx,
          preservePlaybackState: true,
        );
      });
}
