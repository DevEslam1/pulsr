part of 'audio_handler.dart';

/// Loudness-normalisation boost applied when the user has no custom boost.
const double _kNormalizationBoost = 0.35;
bool _isNear(double a, double b) => (a - b).abs() < 0.001;

/// Thrown when a local media row points at a file that no longer exists.
///
/// Distinct from YouTube/network failures so the playback path can mark the
/// row missing and skip the track instead of treating it as a fatal stream
/// error (which previously parked the player and hung the UI).
class MissingLocalMediaException implements Exception {
  final String title;
  final String path;

  const MissingLocalMediaException(this.title, this.path);

  String get userMessage => 'File not found for "$title". Skipping.';

  @override
  String toString() => 'MissingLocalMediaException($path)';
}

/// True when Bit-Perfect output and its native DSP bypass are both persisted.
/// Silence skipping edits the sample stream, so it must stay off on this path
/// even across restarts (where the settings UI guard is bypassed).
Future<bool> _isBitPerfectBypassActivePrefs(SharedPreferences? cached) async {
  try {
    final prefs = cached ?? await SharedPreferences.getInstance();
    return (prefs.getBool(PrefsKeys.strictBitPerfect) ?? false) ||
        ((prefs.getBool(PrefsKeys.bitPerfectOutput) ?? false) &&
            (prefs.getBool(PrefsKeys.bypassDspOnBitPerfect) ?? true));
  } catch (_) {
    return false;
  }
}

mixin PulsrAudioStreaming on BaseAudioHandler {
  int get _preloadCountForCurrentBucket {
    switch (_currentBucket) {
      case BufferBucket.minimal:
        return 1;
      case BufferBucket.standard:
        return 2;
      case BufferBucket.generous:
        return 3;
    }
  }

  AudioLoadConfiguration get currentAudioLoadConfiguration =>
      _currentAudioLoadConfiguration;

  void _onBufferBucketChanged(BufferBucket bucket) {
    if (bucket == _currentBucket) return;
    _currentBucket = bucket;
    _currentAudioLoadConfiguration =
        PulsrAudioHandler._loadConfigForBucket(bucket);
    debugPrint(
        '[AudioHandler] Buffer bucket transitioned to $bucket — applying load control');
    for (final p in [_activePlayer, _inactivePlayer, _prefetchPlayer]) {
      // Players can be mid-dispose; a rejected native call must not become an
      // unhandled async error.
      unawaited(p
          .setAudioLoadConfiguration(_currentAudioLoadConfiguration)
          .catchError((Object _) {}));
    }
  }

  bool _safeFileExists(String path) {
    if (path.isEmpty || path.startsWith('ytmusic://')) return false;
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Whether [path] is a physical filesystem path we can stat (as opposed to
  /// a remote URL, content:// URI or ytmusic pseudo-path).
  bool _isPhysicalAudioPath(String path) {
    if (path.isEmpty) return false;
    if (path.startsWith('content:') || path.startsWith('ytmusic://')) {
      return false;
    }
    final lower = path.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return false;
    }
    return true;
  }

  /// Non-blocking existence check; unreadable/missing both report false.
  Future<bool> _fileExistsAsync(String path) async {
    try {
      // Physical paths never carry a query/fragment, but strip them anyway so
      // a `?` in a stored path cannot produce a false "missing" verdict.
      final cleanPath = path.split('?').first.split('#').first;
      return await File(cleanPath).exists();
    } catch (_) {
      return false;
    }
  }

  /// True when [song] is expected to play from a local file that vanished.
  ///
  /// `content://` rows are trusted (MediaStore owns resolution) and online
  /// YouTube rows are never local misses unless their downloaded file is gone,
  /// in which case they fall back to streaming instead of failing.
  Future<bool> _isLocalSourceMissing(SongsTableData song) async {
    if (song.uri?.startsWith('content:') == true) return false;
    final path = song.path;
    if (song.source == SongSource.youtube) {
      if (song.isDownloaded != true) return false;
      if (!_isPhysicalAudioPath(path)) return false;
      // A downloaded row whose file vanished is streamable; callers that
      // require a local file (gapless concat) should check separately.
      return false;
    }
    if (!_isPhysicalAudioPath(path)) return false;
    return !await _fileExistsAsync(path);
  }

  /// Best-effort soft-delete of local rows whose backing files are gone.
  Future<void> _markSongsMissingLocally(Iterable<SongsTableData> songs) async {
    final ids = <int>[
      for (final s in songs)
        if (s.id > 0 && s.source != SongSource.youtube) s.id,
    ];
    if (ids.isEmpty) return;
    try {
      await _repository.markSongsMissing(ids);
    } catch (e, st) {
      ErrorLogger.log('Failed to mark missing songs ${ids.length}',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  /// Splits [songs] into playable rows and local rows whose file is gone.
  ///
  /// Returns the surviving list plus a remapped preferred index (nearest
  /// surviving entry at/after [preferredIndex], otherwise the last survivor).
  Future<
      ({
        List<SongsTableData> songs,
        int targetIndex,
        List<SongsTableData> missing,
      })> _pruneMissingLocalSongs(
    List<SongsTableData> songs,
    int preferredIndex,
  ) async {
    final keep = <SongsTableData>[];
    final missing = <SongsTableData>[];
    final oldToNew = <int, int>{};
    // 64-wide like the orphan sweep in MusicRepository: stat calls are cheap
    // and off-thread, and a 16-wide sweep over a 10k queue would stall the
    // first tap for seconds.
    const chunkSize = 64;
    for (var i = 0; i < songs.length; i += chunkSize) {
      final end = i + chunkSize < songs.length ? i + chunkSize : songs.length;
      final chunk = songs.sublist(i, end);
      final checks = await Future.wait(
        chunk.map((s) => _isLocalSourceMissing(s)),
      );
      for (var j = 0; j < chunk.length; j++) {
        final song = chunk[j];
        if (checks[j]) {
          missing.add(song);
        } else {
          oldToNew[i + j] = keep.length;
          keep.add(song);
        }
      }
    }
    if (missing.isNotEmpty) {
      await _markSongsMissingLocally(missing);
    }
    if (keep.isEmpty) {
      return (songs: keep, targetIndex: 0, missing: missing);
    }
    final pref = preferredIndex.clamp(0, songs.isEmpty ? 0 : songs.length - 1);
    int? mapped;
    for (var i = pref; i < songs.length; i++) {
      final candidate = oldToNew[i];
      if (candidate != null) {
        mapped = candidate;
        break;
      }
    }
    mapped ??= keep.length - 1;
    return (songs: keep, targetIndex: mapped, missing: missing);
  }

  UriAudioSource _createAudioSource(SongsTableData song, MediaItem tag) {
    _recordResolvedDsdTransport(song.id, isDop: false, isNativeDsd: false);
    if (PulsrAudioHandler._isStreamUrl(song.path)) {
      return AudioSource.uri(Uri.parse(song.path), tag: tag);
    }
    if (song.uri?.startsWith('content:') == true ||
        song.path.startsWith('content:')) {
      return AudioSource.uri(Uri.parse(song.uri ?? song.path), tag: tag);
    }
    return AudioSource.file(song.path, tag: tag);
  }

  void _handleStreamResolutionError(SongsTableData song, Object error) {
    final info = YtmErrorClassifier.classify(error);
    final errorMessage = YtmErrorClassifier.displayMessage(error);
    ErrorLogger.log(
      'Gapless stream resolution error on "${song.title}": $errorMessage ($error)',
      category: 'AudioHandler',
    );

    // Feed the resolve-failure ledger: a bot/IP verdict surfaced mid-stream
    // (the URL starts 403ing the moment the egress gets challenged) is the
    // same egress verdict a failed resolve produces, and it must engage the
    // cooldown so the queue's following resolves fail fast instead of burning
    // native chains against a blocked IP. Runs for background pre-fetches too
    // — before the isCurrentTrack guard on purpose: the egress is shared.
    _ytmService.notePlaybackFailure(song.remoteId ?? '', error);

    // Invalidate poToken only on a verdict that a fresh attestation can fix.
    // `contains('403')` matched the digits anywhere in the message — including
    // inside a video id, an itag or a byte count — and bare `bot` matched
    // "bottleneck", so ordinary failures kept throwing away a working token and
    // paying for a new BotGuard round on the next track.
    final signal = info.signal;
    if (signal == YtmBlockSignal.botChallenge ||
        signal == YtmBlockSignal.poTokenInvalid) {
      // Invalidate AND re-mint off the critical path: leaving the token null
      // makes the next native chain pay the BotGuard mint inline (~2-4s), and
      // an immediate user retry would run against no token at all.
      unawaited(() async {
        try {
          await _ytmService.invalidatePoToken();
          await _ytmService.ensurePoTokenReady();
        } catch (e, st) {
          ErrorLogger.log('poToken invalidation failed',
              error: e, stackTrace: st, category: 'AudioHandler');
        }
      }());
    }
    // CRITICAL GUARD: If the error occurred on a pre-fetched background track or queued item
    // that is not currently playing, NEVER pause playback, skip, or increment failures!
    final activeSong = currentSong;
    final isCurrentTrack = activeSong != null &&
        (activeSong.id == song.id ||
            (song.remoteId != null &&
                song.remoteId!.isNotEmpty &&
                activeSong.remoteId == song.remoteId));

    if (!isCurrentTrack) {
      debugPrint(
          '[AudioHandler] Background pre-fetch failed for "${song.title}", keeping active playback alive.');
      return;
    }

    // Only a failure on the track the user is actually on is worth surfacing.
    // Background pre-fetches (online carousels, lookahead, gapless preloads)
    // fail silently above; pushing them to `_errorSubject` spammed the app-level
    // toast with "No connection" even when nothing was playing.
    if (!_errorSubject.isClosed) _errorSubject.add(errorMessage);

    if (!_activePlayer.playing) {
      debugPrint(
          '[AudioHandler] Resolution failed while paused — stopping loop.');
      return;
    }
    if (info.recoveryAction == YtmRecoveryAction.skipToNextTrack ||
        info.recoveryAction == YtmRecoveryAction.showLoginPrompt) {
      // Already 2 rapid gaps means 3rd song in your loop → pause instead of skip
      if (_consecutiveFailures >= 2) {
        _consecutiveFailures = 0;
        _activePlayer.pause().ignore();
        _broadcastState(_activePlayer.playbackEvent);
        return;
      }
      debugPrint(
          '[AudioHandler] Track blocked/unavailable or requires login. Skipping to next.');
      // Count the skip. Previously this branch never incremented, so the
      // `>= 2` guard above could not trip and a queue of unavailable tracks
      // was skipped through indefinitely.
      _consecutiveFailures++;
      unawaited(skipToNext());
      return;
    }

    final isFatal = error is YtmException
        ? error.isFatal
        : (info.recoveryAction != YtmRecoveryAction.retryWithBackoff);

    if (isFatal) {
      _consecutiveFailures = 0;
      _activePlayer.pause().ignore();
      _broadcastState(_activePlayer.playbackEvent);
    } else {
      _consecutiveFailures++;
      if (PulsrAudioHandler.shouldHaltFailureCascade(
        consecutiveFailures: _consecutiveFailures,
        rapidGaplessChanges: 0,
        queueLength: _songs.length,
      )) {
        _consecutiveFailures = 0;
        _activePlayer.pause().ignore();
        _broadcastState(_activePlayer.playbackEvent);
      } else {
        unawaited(_retryCurrentOrSkip(song));
      }
    }
  }

  /// A transient (non-fatal) stream error used to skip the track at once, so a
  /// brief network drop cost the user the song. Re-prepare the current track
  /// up to twice with a growing delay and only skip if that fails too.
  Future<void> _retryCurrentOrSkip(SongsTableData song) async {
    if (_streamRetrySongId != song.id) {
      _streamRetrySongId = song.id;
      _streamRetryCount = 0;
    }
    if (_streamRetryCount < 2) {
      _streamRetryCount++;
      await Future<void>.delayed(
          Duration(milliseconds: 1500 * _streamRetryCount));
      // The user (or an auto-skip) moved on while we waited: nothing to retry.
      if (currentSong?.id != song.id) return;
      try {
        final wasPlaying = _activePlayer.playing;
        final pos = _activePlayer.position;
        await _activePlayer.load();
        if (pos > Duration.zero) await _activePlayer.seek(pos);
        if (wasPlaying) unawaited(_activePlayer.play());
        return;
      } catch (e, st) {
        ErrorLogger.log('Stream retry failed for "${song.title}"',
            error: e, stackTrace: st, category: 'AudioHandler');
      }
      if (currentSong?.id != song.id) return;
    }
    unawaited(skipToNext());
  }

  /// A local song plays straight off disk; a YouTube row needs a freshly
  /// resolved URL, because the last one expires within hours and is pinned to
  /// this device's IP. Used by the crossfade engine, which loads one track at a
  /// time. (The gapless engine instead uses [_buildGaplessChild], whose
  /// [YtmResolvingSource] both resolves lazily and caches fetched bytes so a
  /// backward seek does not re-hit an already-expired URL.)
  Future<AudioSource> _resolveAudioSource(
      SongsTableData song, MediaItem tag) async {
    // A pseudo-song whose path is a stream URL: no local match, no MQA/DSD
    // decode, no cache — just build a URI source.
    if (PulsrAudioHandler._isStreamUrl(song.path)) {
      return _createAudioSource(song, tag);
    }
    if (song.source != SongSource.youtube) {
      if (await _isLocalSourceMissing(song)) {
        await _markSongsMissingLocally([song]);
        throw MissingLocalMediaException(song.title, song.path);
      }
      final cleanPath = song.path.split('?').first;
      final dot = cleanPath.lastIndexOf('.');
      final ext = dot >= 0 ? cleanPath.substring(dot + 1).toLowerCase() : '';
      if (ext == 'dsf' || ext == 'dff') {
        // T4: honor the user's DSD output mode, but only after the native probe
        // confirms a DoP/Native-capable USB DAC. Default is PCM; DoP/Native is
        // never implied by the file format or by an absent/failed probe.
        final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
        final dsdMode = prefs.getString(PrefsKeys.dsdOutputMode) ?? 'dop';
        final bitPerfectActive =
            (prefs.getBool(PrefsKeys.strictBitPerfect) ?? false) ||
                ((prefs.getBool(PrefsKeys.bitPerfectOutput) ?? false) &&
                    (prefs.getBool(PrefsKeys.bypassDspOnBitPerfect) ?? true));
        // DSD transport decision lives in one pure resolver so the fallback
        // chain (native -> DoP -> PCM) is testable without a device. Both
        // wrapped transports need a bypassed pipeline: DSP/volume math would
        // corrupt the 0x05/0xFA DoP markers, and would also break raw DSD.
        final caps =
            (bitPerfectActive && (dsdMode == 'dop' || dsdMode == 'native'))
                ? await DsdDecoderHelper.probeDopCapabilities()
                : DsdDacCapabilities.none;
        final rateMultiple = await DsdHeaderProbe.probeMultiple(song.path);
        // Native capability is the *measured* raw-DSD flag only. A USB sink
        // that merely advertises a 768 kHz PCM carrier (dsd512) used to turn
        // nativeCapable on, and the handler then handed Android a 768 kHz PCM
        // stream as if the DAC decoded raw DSD. `canUseNativeDsd` now requires
        // nativeDsd, and the resolver is the only place that can select native.
        final plan = resolveDsdTransport(
          mode: dsdMode,
          bitPerfectActive: bitPerfectActive,
          dopCapable: caps.canUseDop,
          nativeCapable: caps.canUseNativeDsd,
          dsdRateMultiple: rateMultiple,
        );
        // Native is handled by NativeDsdSession before this resolver runs.
        // Reaching here with a native plan means the session could not open,
        // so use DoP (or PCM below) instead of pretending to play DSD.
        final wantDop = plan.isDop || plan.isNative;
        const wantNative = false;
        if (plan.isNative) {
          ErrorLogger.log(
            'Native DSD session unavailable for "${song.title}"; '
            'falling back to DoP/PCM',
            category: 'Audio',
          );
        }
        if (plan.isFallback && plan.transport != DsdTransport.pcm) {
          ErrorLogger.log(
            'DSD transport fallback for "${song.title}": $plan',
            category: 'Audio',
          );
        } else if (plan.isFallback) {
          ErrorLogger.log(
            'DSD transport unavailable, decoding to PCM: $plan',
            category: 'Audio',
          );
        }
        final containerBits = prefs.getInt(PrefsKeys.dopContainerBits) ?? 24;
        return DsdDecoderHelper.decodeDsdFile(
          song,
          tag,
          forceDop: wantDop,
          forceNativeDsd: wantNative,
          dopCapabilities: caps,
          dopContainerBits: containerBits == 32 ? 32 : 24,
          updateGlobalState: false,
          onTransportResolved: (isDop, isNativeDsd) {
            _recordResolvedDsdTransport(
              song.id,
              isDop: isDop,
              isNativeDsd: isNativeDsd,
            );
          },
        );
      }
      // Route lossless containers through the format-aware decoder so MQA files
      // are detected (and unfolded when the helper is enabled) instead of
      // silently playing as plain FLAC. content:// URIs are excluded: the
      // decoder builds a file URI and cannot read through a content resolver.
      if ((ext == 'flac' || ext == 'wav') &&
          !song.path.startsWith('content:') &&
          song.uri?.startsWith('content:') != true) {
        return _formatDecoder.decodeForFormat(
          song,
          tag,
          updateGlobalState: false,
          onTransportResolved: (isDop, isNativeDsd) {
            _recordResolvedDsdTransport(
              song.id,
              isDop: isDop,
              isNativeDsd: isNativeDsd,
            );
          },
        );
      }
      return _createAudioSource(song, tag);
    }

    // Direct fast path for downloaded songs with a physical file on disk or content URI.
    // A deleted download must fall through to streaming instead of handing
    // ExoPlayer a path that no longer exists (which left playback stuck).
    final hasContentUri = song.path.startsWith('content:') ||
        (song.uri != null && song.uri!.startsWith('content:'));
    final physicalPathOk = hasContentUri ||
        !_isPhysicalAudioPath(song.path) ||
        await _fileExistsAsync(song.path);
    if (!song.path.startsWith('ytmusic://') &&
        song.path.isNotEmpty &&
        physicalPathOk &&
        (song.isDownloaded == true ||
            hasContentUri ||
            await _fileExistsAsync(song.path))) {
      return _createAudioSource(song, tag);
    }

    try {
      final localMatch = await _repository.findMatchingLocalSong(
        remoteId: song.remoteId,
        title: song.title,
        artist: song.artist,
      );
      final localSong = localMatch.fold((_) => null, (s) => s);
      if (localSong != null &&
          (localSong.path.startsWith('content:') ||
              (localSong.uri != null &&
                  localSong.uri!.startsWith('content:')) ||
              localSong.isDownloaded == true ||
              _safeFileExists(localSong.path))) {
        return _createAudioSource(localSong, tag);
      }
    } catch (e, st) {
      // If local check fails, fall through to stream resolution
      ErrorLogger.log('Local song check failed before stream resolution',
          error: e, stackTrace: st, category: 'AudioHandlerStreaming');
    }

    // Fast-path: check if YouTube track is already cached in local disk stream cache
    if (song.remoteId != null && song.remoteId!.isNotEmpty) {
      final cachedFile = await YtmCacheManager().getCachedAudioFile(
          song.remoteId!,
          quality: _currentStreamingQuality());
      if (cachedFile != null) {
        _recordResolvedDsdTransport(song.id, isDop: false, isNativeDsd: false);
        return AudioSource.file(cachedFile.path, tag: tag);
      }
    }

    // Use lazy YtmResolvingSource: just_audio calls request() when it needs
    // bytes, which triggers the resolve chain. This lets the player accept
    // the source instantly (no blocking await on stream resolution) and start
    // buffering as soon as bytes arrive. If the background warm populated the
    // URL cache, the lazy resolve completes near-instantly.
    _recordResolvedDsdTransport(song.id, isDop: false, isNativeDsd: false);
    return _buildResolvingYoutubeSource(song: song, tag: tag);
  }

  final List<YtmResolvingSource> _activeResolvingSources = [];

  /// Immediately cancels all tracked [YtmResolvingSource] instances so any
  /// in-flight stream resolution or byte fetch aborts without waiting for
  /// network/VPN timeouts.
  void cancelActiveResolvingSources() {
    if (_activeResolvingSources.isEmpty) return;
    final snapshot = List<YtmResolvingSource>.from(_activeResolvingSources);
    _activeResolvingSources.clear();
    for (final src in snapshot) {
      src.cancel();
    }
  }

  YtmResolvingSource _buildResolvingYoutubeSource({
    required SongsTableData song,
    required MediaItem tag,
    ({
      String url,
      String? userAgent,
      String? cookies,
      String quality
    })? initialResolved,
  }) {
    var seedResolved = initialResolved;
    late final YtmResolvingSource source;
    source = YtmResolvingSource(
      videoId: song.remoteId ?? '',
      userAgent: initialResolved?.userAgent,
      cookies: initialResolved?.cookies,
      quality: initialResolved?.quality ?? _currentStreamingQuality(),
      resolve: ({bool forceRefresh = false}) async {
        final seeded = seedResolved;
        seedResolved = null;
        if (seeded != null && !forceRefresh) {
          source.userAgent = seeded.userAgent;
          source.cookies = seeded.cookies;
          source.quality = seeded.quality;
          return seeded.url;
        }
        final resolved =
            await _resolveStreamUrl(song, forceRefresh: forceRefresh);
        source.userAgent = resolved.userAgent;
        source.cookies = resolved.cookies;
        source.quality = resolved.quality;
        return resolved.url;
      },
      onError: (error) => _handleStreamResolutionError(song, error),
      tag: tag,
    );
    _activeResolvingSources.removeWhere((s) => s.isCancelled);
    _activeResolvingSources.add(source);
    return source;
  }

  void cancelPrefetches() {
    _prefetchGeneration++;
    _prefetching.clear();
  }

  /// Clears all IP-bound stream URL caches and DNS-era state.
  ///
  /// Call on VPN/network-path change: googlevideo URLs carry an IP-bound
  /// `expire`/`ip` signature and return 403 when the egress IP changes.
  void clearNetworkCaches() {
    // Stream URL state (the URL cache and any in-flight resolve) is dropped by
    // YtmService.handleNetworkChange on the same event; this method owns only
    // the playback-side caches.
    // DNS answers (and any warm edges) are pinned to the old route.
    PreconnectedSocketPool().clear();
    cancelPrefetches(); // also clears _prefetching
  }

  // --- SkipSilence + Normalization (InnerTune parity) ---
  bool get skipSilenceEnabled => _activePlayer.skipSilenceEnabled;

  Future<void> setSkipSilenceEnabled(bool enabled) async {
    try {
      // Silence skipping removes frames and would break the exact bitstream.
      if (enabled && await playbackRateMustRemainUnity()) {
        await _playerA.setSkipSilenceEnabled(false);
        await _playerB.setSkipSilenceEnabled(false);
        return; // Keep the saved user choice while policy forces bypass.
      }
      silenceSkipController.setEnabled(enabled);
      await _playerA.setSkipSilenceEnabled(enabled);
      await _playerB.setSkipSilenceEnabled(enabled);
      await silenceSkipController.persist();
    } catch (e, st) {
      ErrorLogger.log('Failed to set skipSilence',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  /// Pushes the opt-in 24/32-bit float DSP-path preference to every player
  /// (active, inactive and prefetch). Off by default; with `false` the native
  /// sink is built exactly as before. Never throws.
  Future<void> setFloatOutputEnabled(bool enabled) async {
    await pushFloatOutputToPlayers(
      enabled,
      [_playerA, _playerB, _prefetchPlayer],
    );
  }

  /// Pushes the tap-side SRC target rate (the output mixer's rate) to every
  /// player, so rate conversion happens in the PCM tap ahead of the native DSP
  /// chain instead of by AudioFlinger after it. 0 restores the platform path.
  /// Never throws.
  Future<void> setTapSrcRate(int rate) async {
    await pushTapSrcRateToPlayers(
      rate,
      [_playerA, _playerB, _prefetchPlayer],
    );
  }

  /// Restores optional native playback quality without blocking initialization.
  Future<void> setSincResamplerQuality(int quality) async {
    final effects = AudioEffectsChannel();
    if (!effects.isPlaybackSincResamplerSupported) return;
    try {
      await effects.setSincResamplerQuality(quality);
    } catch (e, st) {
      ErrorLogger.log('Failed to restore optional playback resampler quality',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  /// BPM-synced crossfade toggle on the shared crossfade manager.
  Future<void> setBpmSyncCrossfadeEnabled(bool enabled) async {
    _crossfadeManager.bpmSyncEnabled = enabled;
  }

  /// Automix / Smart Transitions toggle on the shared crossfade manager.
  Future<void> setAutomixEnabled(bool enabled) async {
    if (_crossfadeManager.automixEnabled == enabled) return;
    final wasGapless = _gaplessMode;
    _crossfadeManager.automixEnabled = enabled;
    final isGapless = _gaplessMode;
    if (wasGapless != isGapless) {
      _scheduleEngineSwitch(toGapless: isGapless);
    }
  }

  /// Seeds the crossfade BPM map for [song] from manual overrides.
  /// Keeps the map bounded: entries for tracks outside the queue are dropped.
  void _seedBpmOverride(SongsTableData song) {
    try {
      final trackId = song.id.toString();
      final bpm =
          bpmOverrideStore.getBpmForTrack(PulsrAudioHandler.trackKeyFor(song));
      final mgr = _crossfadeManager;
      if (bpm != null) {
        mgr.bpmOverrides[trackId] = bpm;
      } else {
        mgr.bpmOverrides.remove(trackId);
      }
      if (mgr.bpmOverrides.length > 500 && _songs.isNotEmpty) {
        final keep = _songs.map((s) => s.id.toString()).toSet();
        mgr.bpmOverrides.removeWhere((k, _) => !keep.contains(k));
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to prune stale BPM overrides',
          error: e, stackTrace: st, category: 'AudioHandlerStreaming');
    }
  }

  /// Sets (or clears with null) the manual BPM override for [song].
  /// Returns false when out of the 40–240 range.
  Future<bool> setTrackBpm(SongsTableData song, double? bpm) async {
    final ok = await bpmOverrideStore.setBpmForTrack(
        PulsrAudioHandler.trackKeyFor(song), bpm);
    if (ok) _seedBpmOverride(song);
    return ok;
  }

  /// Pushes the opt-in AAudio Direct output preference to every player
  /// (active, inactive and prefetch). Off by default; with `false` the sink
  /// stays the historical DefaultAudioSink path. Never throws.
  Future<bool> setAaudioOutputEnabled(bool enabled,
      {bool preferExclusive = true, int targetBufferMs = 150}) async {
    return pushAaudioOutputToPlayers(
      enabled,
      preferExclusive: preferExclusive,
      targetBufferMs: targetBufferMs,
      players: [_playerA, _playerB, _prefetchPlayer],
    );
  }

  Future<void> _restoreSkipSilence() async {
    try {
      await silenceSkipController.load();
      final enabled =
          silenceSkipController.enabled && !await playbackRateMustRemainUnity();
      if (enabled) {
        await _playerA.setSkipSilenceEnabled(true);
        await _playerB.setSkipSilenceEnabled(true);
      }
      final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
      final savedBoost = prefs.getDouble(PrefsKeys.eqVolumeBoost);
      // Clean up legacy hidden +3.5 dB LoudnessEnhancer boost previously
      // written by audioNormalizationEnabled so audio stays uncolored.
      if (savedBoost != null && _isNear(savedBoost, _kNormalizationBoost)) {
        final normEnabled =
            prefs.getBool(PrefsKeys.audioNormalizationEnabled) ?? false;
        if (normEnabled) {
          await _equalizerManager.setVolumeBoost(0.0);
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to apply fallback stream normalization boost',
          error: e, stackTrace: st, category: 'AudioHandlerStreaming');
    }
  }

  Future<void> setAudioNormalizationEnabled(bool enabled) async {
    try {
      final prefs = _cachedPrefs ?? await SharedPreferences.getInstance();
      await prefs.setBool(PrefsKeys.audioNormalizationEnabled, enabled);
      // Never hijack LoudnessEnhancer/volumeBoost for loudness normalization;
      // clear any legacy auto-applied normalization boost if present.
      if (_isNear(_equalizerManager.volumeBoost, _kNormalizationBoost)) {
        await _equalizerManager.setVolumeBoost(0.0);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to set normalization',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  bool get isAudioNormalizationEnabled {
    try {
      return _cachedPrefs?.getBool(PrefsKeys.audioNormalizationEnabled) ??
          false;
    } catch (_) {
      return false;
    }
  }

  bool _isConsecutiveAlbumPlayback() {
    if (_songs.isEmpty || _currentIndex < 0 || _currentIndex >= _songs.length) {
      return false;
    }
    final currentAlbum = _songs[_currentIndex].album;
    if (currentAlbum == 'Unknown Album' || currentAlbum.isEmpty) return false;
    if (_currentIndex > 0 && _songs[_currentIndex - 1].album == currentAlbum) {
      return true;
    }
    if (_currentIndex + 1 < _songs.length &&
        _songs[_currentIndex + 1].album == currentAlbum) {
      return true;
    }
    return false;
  }

  void _smartPrefetch() {
    if (_songs.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _songs.length ||
        _consecutiveFailures >= 3) {
      return;
    }
    if (_batteryAwarePlayback.currentLevel ==
        BatteryOptimizationLevel.critical) {
      return;
    }
    // Throttle: position ticks fire continuously in the last 30s of a track;
    // without this the same videoId is re-scheduled on every tick.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final song = _songs[_currentIndex];
    final stableId =
        (song.remoteId?.isNotEmpty ?? false) ? song.remoteId! : song.path;
    final key = '${_currentIndex}_$stableId';
    if (key == _lastSmartPrefetchKey && nowMs - _lastSmartPrefetchMs < 10000) {
      return;
    }
    _lastSmartPrefetchMs = nowMs;
    _lastSmartPrefetchKey = key;
    unawaited(_evaluateBufferBucket(song));
    _preloadScheduler.schedulePreloads(
      queue: _songs,
      currentIndex: _currentIndex,
      isShuffle: _activePlayer.shuffleModeEnabled,
      position: _activePlayer.position,
      duration: _activePlayer.duration ?? Duration.zero,
      // Thread the real gapless shuffle order so gapless shuffle preloads the
      // actual successor (item 7). Only in gapless mode: the crossfade engine
      // holds a single source on the active player.
      shuffleIndices: _gaplessMode ? _activePlayer.shuffleIndices : null,
      // Non-gapless shuffle: pin the pre-committed next pick so the scheduler
      // preloads exactly the track the next advance plays instead of its own
      // independent random guess.
      explicitNextSong: _nonGaplessShuffleNextSong(),
      preloadCount: _preloadCountForCurrentBucket,
    );
  }

  /// Feeds the network-derived bucket (measured throughput, jitter, Wi-Fi vs
  /// cellular, local vs stream) into [AdaptiveBufferEngine], which was never
  /// evaluated before — so slow/jittery links stayed on the "standard" buffer
  /// until stalls had already happened. Runs at most every 10s via the
  /// prefetch throttle; a battery/underrun force still takes precedence.
  Future<void> _evaluateBufferBucket(SongsTableData song) async {
    try {
      final isLocal = song.isDownloaded == true ||
          (song.source != SongSource.youtube &&
              !PulsrAudioHandler._isStreamUrl(song.path));
      final isWifi = isLocal ? true : await _ytmService.isWifiConnected();
      adaptiveBufferEngine.evaluateBucket(isWifi: isWifi, isLocal: isLocal);
    } catch (e, st) {
      ErrorLogger.log('Failed to evaluate buffer bucket',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  // Abstract contract supplied by the composing PulsrAudioHandler (same
  // library). Declaring these here keeps the mixin stateless and lets the
  // analyser type-check each mixin against the host's private members.
  AudioPlayer get _activePlayer;

  int? get _streamRetrySongId;
  set _streamRetrySongId(int? value);

  int get _streamRetryCount;
  set _streamRetryCount(int value);

  AdaptiveBufferEngine get adaptiveBufferEngine;

  BatteryAwarePlayback get _batteryAwarePlayback;

  void _broadcastState(PlaybackEvent event);

  SharedPreferences? get _cachedPrefs;
  Future<bool> playbackRateMustRemainUnity();

  int get _consecutiveFailures;
  set _consecutiveFailures(int value);

  CrossfadeManager get _crossfadeManager;

  AudioLoadConfiguration get _currentAudioLoadConfiguration;
  set _currentAudioLoadConfiguration(AudioLoadConfiguration value);

  BufferBucket get _currentBucket;
  set _currentBucket(BufferBucket value);

  int get _currentIndex;

  String _currentStreamingQuality();

  bool get _gaplessMode;

  void _scheduleEngineSwitch({required bool toGapless});

  /// Supplied by [PulsrAudioQueueEngine]: the pre-committed non-gapless shuffle
  /// successor to warm, or null (gapless / not shuffling / no next).
  SongsTableData? _nonGaplessShuffleNextSong();

  EqualizerManager get _equalizerManager;

  StreamController<String> get _errorSubject;

  FormatAwareDecoder get _formatDecoder;

  AudioPlayer get _inactivePlayer;

  String? get _lastSmartPrefetchKey;
  set _lastSmartPrefetchKey(String? value);

  int get _lastSmartPrefetchMs;
  set _lastSmartPrefetchMs(int value);

  AudioPlayer get _playerA;

  AudioPlayer get _playerB;

  int get _prefetchGeneration;
  set _prefetchGeneration(int value);

  AudioPlayer get _prefetchPlayer;

  Set<String> get _prefetching;

  SmartPreloadScheduler get _preloadScheduler;

  IMusicRepository get _repository;

  Future<({String url, String? userAgent, String? cookies, String quality})>
      _resolveStreamUrl(SongsTableData song, {bool forceRefresh = false});

  List<SongsTableData> get _songs;

  YtmService get _ytmService;

  AbLoopManager get abLoopManager;

  BpmOverrideStore get bpmOverrideStore;

  SongsTableData? get currentSong;

  DspSnapshotStore get dspSnapshotStore;

  Future<bool> recallDspSnapshotFor(SongsTableData song);

  SilenceSkipController get silenceSkipController;

  PerSongPlaybackStore get perSongPlaybackStore;
  Future<void> setPitch(double pitch);
  Future<void> restorePersistedSpeed();
  Future<void> restorePersistedPitch();
  void _recordResolvedDsdTransport(
    int songId, {
    required bool isDop,
    required bool isNativeDsd,
  });
}
