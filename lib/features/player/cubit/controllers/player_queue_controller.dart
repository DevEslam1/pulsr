// lib/features/player/cubit/controllers/player_queue_controller.dart
// FIX-A1: Focused PlayerQueueController extracted from PlayerCubit
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mutex/mutex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/prefs_keys.dart';
import '../../../../core/network/network_access_guard.dart';
import '../../../../core/services/radio_station_store.dart';
import '../../../../core/services/ytm_service.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/connectivity_guard.dart';
import '../../../../core/telemetry/playback_latency_tracker.dart';
import '../../../../core/utils/async_guard.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../data/audio/audio_handler.dart';
import '../../../../data/db/app_database.dart';
import '../../../../domain/models/lyrics_line.dart';
import '../../../../domain/models/radio_station.dart';
import '../../../../domain/repositories/music_repository_interface.dart';
import '../../../../data/scanner/media_scanner_service.dart';
import '../player_state.dart';
import '../queue_slot_codec.dart';
import 'queue_slot_data.dart';

import '../../../../core/errors/app_error.dart';
part 'player_queue_playback.dart';
part 'player_queue_slots.dart';
part 'player_queue_warming.dart';
part 'player_queue_radio.dart';

/// Controls playback queue management, slot switching, and reordering.
class PlayerQueueController {
  static const int maxQueueSize = 500;

  /// Normalized title for deduplication comparison (matching BitChord's QueueBuilder.normalizeTitle).
  static String normalizeTitle(String title) {
    return title
        .toLowerCase()
        .replaceAll(
            RegExp(r'[\(\[\{].*?[\)\]\}]'), '') // remove parenthesized content
        .replaceAll(RegExp(r'[\p{P}\p{S}\s]+', unicode: true),
            '') // strip punctuation, symbols & whitespace
        .trim();
  }

  /// Tests if two tracks represent the same recording using normalized title and artists.
  static bool isSameRecording(
      String titleA, String artistA, String titleB, String artistB) {
    final normA = normalizeTitle(titleA);
    final normB = normalizeTitle(titleB);
    if (normA.isNotEmpty && normA == normB) {
      final artSetA = artistA
          .toLowerCase()
          .split(RegExp(r'[,&/\\]'))
          .map((e) => e.trim())
          .toSet();
      final artSetB = artistB
          .toLowerCase()
          .split(RegExp(r'[,&/\\]'))
          .map((e) => e.trim())
          .toSet();
      if (artSetA.intersection(artSetB).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  final PulsrAudioHandler _audioHandler;
  final IMusicRepository _repository;
  final PlayerState Function() _getState;
  final void Function(PlayerState state) _emit;
  final bool Function() _isClosed;
  final Mutex _queueMutex;
  final Map<int, SongsTableData> _slotLookupCache;
  final Map<int, QueueSlotData> _queueSlots;
  final void Function({bool force}) _updateWidgetThrottled;
  final void Function(SongsTableData song) _loadLyrics;
  final void Function() _debouncedPersistQueueSlots;
  final void Function() _bumpQueueVersion;
  final bool Function(SongsTableData? a, SongsTableData? b) _isSameTrack;
  final PlaybackLatencyTracker? _latencyTracker;
  final MediaScannerService? _mediaScannerService;
  final YtmService? _ytmService;

  /// Ceiling for one autoplay fetch; injectable so a test can use milliseconds.
  final Duration _autoplayFetchTimeout;

  /// A-01: Invoked when a track is resumed (initialPosition provided) so the
  /// per-song speed/pitch/volume/EQ memory can be re-applied.
  final void Function(SongsTableData song)? _onResumePerSongMemory;

  /// Invalidates any in-flight restored-queue resolver on the owning cubit so a
  /// slow DB lookup for an older engine-queue snapshot cannot clobber a
  /// just-applied programmatic queue mutation. No-op when not wired.
  final void Function() _invalidateQueueSyncResolution;

  /// Drops any coalesced trailing seek on the transport so a track change
  /// cannot land a pending seek from the previous track. No-op when not wired.
  final void Function() _cancelPendingSeek;

  /// BUG-01: Invoked when a programmatic queue mutation transitions to a new
  /// track so track-change side effects run even when `state.currentSong` was
  /// pre-emitted optimistically before the engine emitted `onTrackChanged` /
  /// `mediaItem`.
  final void Function(SongsTableData song)? _onTrackChangedSideEffects;

  /// BUG-01: Resets the cubit's track-change side-effect deduplication trackers
  /// when a load fails and rolls back or when the queue is cleared/emptied.
  final void Function([SongsTableData? fallbackTrack])?
      _onResetTrackChangeSideEffects;

  Timer? _persistQueueDebounce;
  Map<int, QueueTier>? _undoTrackTiers;

  // Async guards for coordination
  final AsyncGuard _mediaItemResolutionGuard = AsyncGuard();
  final AsyncGuard _localMatchSwapGuard = AsyncGuard();
  int _playRequestToken = 0;
  Completer<void>? _activeLoadCancel;

  AsyncGuard get mediaItemResolutionGuard => _mediaItemResolutionGuard;
  AsyncGuard get localMatchSwapGuard => _localMatchSwapGuard;

  bool _isSwitchingSlot = false;

  /// Single-flight latch for the autoplay radio fetch. Two overlapping
  /// triggers (track change + settings toggle) used to fetch and append the
  /// same recommendations twice.
  bool _autoplayFetchInFlight = false;

  /// Whether an autoplay recommendation fetch is running right now.
  ///
  /// Exposed so a test (and the settings surface, later) can see that a wedged
  /// request timed out instead of blocking every later trigger forever.
  bool get isAutoplayFetchInFlight => _autoplayFetchInFlight;

  /// Default ceiling for one autoplay recommendation fetch.
  static const Duration defaultAutoplayFetchTimeout = Duration(seconds: 20);

  PlayerQueueController({
    required PulsrAudioHandler audioHandler,
    required IMusicRepository repository,
    required PlayerState Function() getState,
    required void Function(PlayerState state) emit,
    required bool Function() isClosed,
    required Mutex queueMutex,
    required Map<int, SongsTableData> slotLookupCache,
    required Map<int, QueueSlotData> queueSlots,
    required void Function({bool force}) updateWidgetThrottled,
    required void Function(SongsTableData song) loadLyrics,
    void Function()? debouncedPersistQueueSlots,
    required void Function() bumpQueueVersion,
    required bool Function(SongsTableData? a, SongsTableData? b) isSameTrack,
    PlaybackLatencyTracker? latencyTracker,
    MediaScannerService? mediaScannerService,
    YtmService? ytmService,
    Duration autoplayFetchTimeout = defaultAutoplayFetchTimeout,
    void Function(SongsTableData song)? onResumePerSongMemory,
    void Function()? invalidateQueueSyncResolution,
    void Function()? cancelPendingSeek,
    void Function(SongsTableData song)? onTrackChangedSideEffects,
    void Function([SongsTableData? fallbackTrack])?
        onResetTrackChangeSideEffects,
  })  : _audioHandler = audioHandler,
        _repository = repository,
        _getState = getState,
        _emit = emit,
        _isClosed = isClosed,
        _queueMutex = queueMutex,
        _slotLookupCache = slotLookupCache,
        _queueSlots = queueSlots,
        _updateWidgetThrottled = updateWidgetThrottled,
        _loadLyrics = loadLyrics,
        _debouncedPersistQueueSlots = debouncedPersistQueueSlots ?? (() {}),
        _bumpQueueVersion = bumpQueueVersion,
        _isSameTrack = isSameTrack,
        _latencyTracker = latencyTracker,
        _mediaScannerService = mediaScannerService,
        _ytmService = ytmService,
        _autoplayFetchTimeout = autoplayFetchTimeout,
        _onResumePerSongMemory = onResumePerSongMemory,
        _invalidateQueueSyncResolution =
            invalidateQueueSyncResolution ?? (() {}),
        _cancelPendingSeek = cancelPendingSeek ?? (() {}),
        _onTrackChangedSideEffects = onTrackChangedSideEffects,
        _onResetTrackChangeSideEffects = onResetTrackChangeSideEffects;

  void dispose() {
    if (_persistQueueDebounce != null) {
      _persistQueueDebounce?.cancel();
      _persistQueueDebounce = null;
      persistQueueSlotsNow();
    }
    _mediaItemResolutionGuard.invalidate();
    _localMatchSwapGuard.invalidate();
    if (_activeLoadCancel != null && !_activeLoadCancel!.isCompleted) {
      _activeLoadCancel!.complete();
    }
    _activeLoadCancel = null;
  }
}
