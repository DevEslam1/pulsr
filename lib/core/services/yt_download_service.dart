// lib/core/services/yt_download_service.dart
import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pulsr/domain/models/ytm_audio_quality.dart';
import 'package:pulsr/domain/models/ytm_track.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drift/drift.dart' show Value;
import '../../data/audio/adaptive_buffer_engine.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/lyrics_repository.dart';
import '../../data/scanner/media_scanner_service.dart';
import '../../data/services/download_service.dart';
import '../../domain/repositories/music_repository_interface.dart';
import '../constants/channels.dart';
import '../di/injection.dart';
import '../errors/failures.dart';
import '../errors/ytm_error_classifier.dart';
import '../utils/error_logger.dart';
import '../utils/ytm_rate_limiter.dart';
import '../widgets/cached_artwork.dart';
import 'yt_download_artifact_store.dart';
import 'yt_download_file_naming.dart';
import 'yt_download_foreground_controller.dart';
import 'yt_download_http_support.dart';
import 'yt_download_metadata.dart';
import 'yt_download_pause_registry.dart';
import 'yt_download_quality_policy.dart';
import 'yt_download_transfer_math.dart';
import 'yt_download_transfer_policy.dart';
import 'ytm_service.dart';
import 'ytm_url_cache.dart';

part 'yt_download_service_types.dart';
part 'yt_download_service_sequential.dart';
part 'yt_download_service_execution.dart';
part 'yt_download_service_transfer.dart';
part 'yt_download_service_parallel.dart';

/// Hardened YouTube Download Service.
///
/// Features:
/// - Max 3 concurrent downloads with FIFO queue
/// - Pre-download PoToken attestation verification
/// - Transparent 403 re-resolution & Range header resume
/// - Multi-threaded chunked parallel downloading
/// - User-friendly bot block handling and cancellation tokens
@lazySingleton
class YtDownloadService {
  static const _downloadChannel = MethodChannel(PulsrChannels.ytDownload);
  int _maxConcurrentDownloads = 3;

  /// Completed-download paths by video id. Bounded: nothing ever removed an
  /// entry, so it grew for the whole process lifetime.
  final Map<String, String> _downloadedFilePaths = {};
  final Map<String, String> _downloadedContentUris = {};
  static const int _maxDownloadedPaths = 128;

  String? getDownloadedPath(String videoId) => _downloadedFilePaths[videoId];

  /// MediaStore URI captured when [videoId] was saved, used to delete the row
  /// by URI instead of resolving it by path later.
  String? getDownloadedContentUri(String videoId) =>
      _downloadedContentUris[videoId];

  /// Drops the cached path for [videoId] after its file/row was removed, so a
  /// later completion cannot resurrect a stale path.
  void forgetDownloadedPath(String videoId) {
    _downloadedFilePaths.remove(videoId);
    _downloadedContentUris.remove(videoId);
  }

  void _rememberDownloadedPath(String videoId, String path,
      {String? contentUri}) {
    _downloadedFilePaths.remove(videoId);
    _downloadedFilePaths[videoId] = path;
    _downloadedContentUris.remove(videoId);
    if (contentUri != null && contentUri.isNotEmpty) {
      _downloadedContentUris[videoId] = contentUri;
    }
    while (_downloadedFilePaths.length > _maxDownloadedPaths) {
      final evicted = _downloadedFilePaths.keys.first;
      _downloadedFilePaths.remove(evicted);
      _downloadedContentUris.remove(evicted);
    }
  }

  /// Kept in step with [DownloadSettings.maxConcurrent] by
  /// [DownloadRepositoryImpl]; the class used to hard-code 3 independently of
  /// the user's setting, so raising the preference changed nothing.
  void setMaxConcurrentDownloads(int value) {
    _maxConcurrentDownloads = value.clamp(1, 5);
  }

  final HttpClient _http;
  final YtmService _ytmService;
  // ignore: unused_field - kept for future single-file rescan without full library scan (dedup fix)
  final MediaScannerService _scanner;
  final IMusicRepository _repository;

  final Queue<_QueuedDownload> _queue = Queue<_QueuedDownload>();
  final Map<String, _QueuedDownload> _activeDownloads = {};
  final Map<int, Set<HttpClientRequest>> _activeRequestsByRun = {};
  final Map<String, int> _cancelEpoch = {};
  final Map<String, int> _activeRunGeneration = {};
  DateTime _lastTransferPolicyCheck = DateTime.fromMillisecondsSinceEpoch(0);

  void _trackRequest(int runId, HttpClientRequest request) {
    (_activeRequestsByRun[runId] ??= <HttpClientRequest>{}).add(request);
  }

  void _untrackRequest(int runId, HttpClientRequest request) {
    final set = _activeRequestsByRun[runId];
    if (set != null) {
      set.remove(request);
      if (set.isEmpty) _activeRequestsByRun.remove(runId);
    }
  }

  void _abortRequestsForRun(int runId) {
    final requests = _activeRequestsByRun.remove(runId);
    if (requests != null) {
      for (final req in requests) {
        try {
          req.abort();
        } catch (e, st) {
          ErrorLogger.log('Failed aborting active download request',
              error: e, stackTrace: st, category: 'download');
        }
      }
    }
  }

  /// Per-download quality overrides requested from the search row's picker.
  final YtDownloadQualityPolicy _qualityPolicy = YtDownloadQualityPolicy();

  /// Records the quality the user picked for the next download of [videoId].
  void setPendingDownloadQuality(String videoId, YtmAudioQuality quality) {
    _qualityPolicy.setPending(videoId, quality);
  }

  /// Foreground-service lifecycle: start timing, coalesced progress publishes,
  /// job removal and deferred idle stops.
  late final YtDownloadForegroundController _foreground =
      YtDownloadForegroundController(
          onDeferredIdle: _stopForegroundServiceIfIdle);

  /// True while the repository still has work: bridges the gap where the
  /// native job map empties at 100% before the next transfer starts, a moment
  /// when Android 12+ can refuse a background FGS start.
  bool _keepForegroundAlive = false;

  void setKeepForegroundAlive(bool keepAlive) {
    if (_keepForegroundAlive == keepAlive) return;
    _keepForegroundAlive = keepAlive;
    if (!keepAlive) _stopForegroundServiceIfIdle();
  }

  bool _processing =
      false; // FIX-A03: Guard against re-entrant calls in _processQueue
  /// FIX-A05/C05: track resolved stream duration.
  /// F12: bounded — it used to hold one entry per video id for the whole
  /// process lifetime, and nothing ever removed one.
  static const int _maxResolvedStreams = 128;
  final Map<String, YtmStream> _resolvedStreams = {};

  /// Video ids the user paused. While any entry is present the download
  /// foreground service is deliberately kept alive so the notification — and
  /// with it the Resume action — survives a pause (C-7).
  late final YtDownloadPauseRegistry _pauses =
      YtDownloadPauseRegistry(onIdle: _stopForegroundServiceIfIdle);

  /// Marks [videoId] as paused so the foreground service is not stopped while
  /// it is waiting to be resumed.
  void markPaused(String videoId) => _pauses.mark(videoId);

  /// Clears the paused marker and stops the foreground service if that leaves
  /// nothing running or waiting.
  void clearPaused(String videoId) {
    _pauses.clear(videoId);
    _stopForegroundServiceIfIdle();
  }

  /// Returns last resolved YtmStream for videoId if available
  YtmStream? getResolvedStream(String videoId) => _resolvedStreams[videoId];

  YtDownloadService(
      this._http, this._ytmService, this._scanner, this._repository);

  static const Duration _stallTimeout = YtDownloadTransferMath.stallTimeout;

  /// Bytes [stream] is expected to occupy on disk, from its own metadata.
  static int estimateBytes(YtmStream stream) =>
      YtDownloadTransferMath.estimateBytes(stream);

  /// Quality a transfer should request. An explicit per-download [override]
  /// wins; otherwise the persisted download-quality default, then the
  /// streaming-quality fallback, then `high`. The download setting is checked
  /// first so the separate Download Quality row actually governs downloads.
  @visibleForTesting
  static String resolveDownloadQuality({
    YtmAudioQuality? override,
    String? downloadQuality,
    String? streamingQuality,
  }) =>
      YtDownloadQualityPolicy.resolve(
        override: override,
        downloadQuality: downloadQuality,
        streamingQuality: streamingQuality,
      );

  /// Disk space this service insists on before starting a download of
  /// [stream], including the scratch the parallel path needs (F3).
  @visibleForTesting
  static int requiredPreflightBytes(YtmStream stream) =>
      YtDownloadTransferMath.requiredPreflightBytes(stream);

  /// Stamp value written beside a partial so a resume can tell whether those
  /// bytes belong to the body it is about to request (F6). Body identity, not
  /// the URL: see [YtDownloadTransferMath.resumeStampFor].
  @visibleForTesting
  static String resumeStampFor({
    required String container,
    int? expectedBytes,
    String? videoId,
    int? chunkCount,
  }) =>
      YtDownloadTransferMath.resumeStampFor(
          container: container,
          expectedBytes: expectedBytes,
          videoId: videoId,
          chunkCount: chunkCount);

  /// Whether a `.part` carrying [stampContents] may be resumed against
  /// [urlStamp].
  @visibleForTesting
  static bool resumeStampMatches(String? stampContents, String urlStamp) =>
      YtDownloadTransferMath.resumeStampMatches(stampContents, urlStamp);

  /// How much life a URL needs left for this download to finish on it.
  static Duration requiredLifetime(YtmStream stream) =>
      YtDownloadTransferMath.requiredLifetime(stream);

  /// Removes a job from the native notification without pretending the file
  /// finished. A failed transfer used to stay in the service's map at its last
  /// percentage for as long as another download kept the service alive, so the
  /// notification showed a dead job forever.
  void releaseForeground(String videoId) => _foreground.release(videoId);

  /// Cancels an active or queued download. A queued job is removed and its
  /// future completed immediately; only an active transfer needs the
  /// cancellation marker its loops poll.
  void cancel(String videoId) {
    _qualityPolicy.discardPending(videoId);
    _cancelEpoch[videoId] = (_cancelEpoch[videoId] ?? 0) + 1;

    final active = _activeDownloads[videoId];
    if (active != null) {
      _abortRequestsForRun(active.runId);
      active.isCanceled = true;
      active.onProgress
          ?.call(const YtDownloadProgress(YtDownloadStage.canceled));
      _foreground.release(videoId);
    }

    final queued = _queue
        .where((task) => task.song.remoteId == videoId)
        .toList(growable: false);
    for (final task in queued) {
      _queue.remove(task);
      task.isCanceled = true;
      _foreground.release(videoId);
      if (!task.completer.isCompleted) {
        task.completer
            .complete(const Left(DownloadFailure('Download canceled')));
      }
    }

    if (queued.isNotEmpty) _stopForegroundServiceIfIdle();
  }

  /// Downloads [song] (which must be a `source == youtube` row) and returns the
  /// surviving positive song id once it is a local library track.
  ///
  /// [quality] is the per-download picker override; when null the pending
  /// picker request for this video id (if any) is used, then the persisted
  /// `setting_download_quality`, then the streaming quality, then `high`.
  ///
  /// When [bypassInternalQueue] is true (used by [DownloadRepositoryImpl],
  /// which already schedules concurrency and queue order), the task skips
  /// [_queue] and starts immediately while still registering in
  /// [_activeDownloads] for deduplication, cancellation, and foreground-service
  /// lifecycle tracking.
  Future<Result<int>> download(
    SongsTableData song, {
    void Function(YtDownloadProgress)? onProgress,
    YtmAudioQuality? quality,
    bool bypassInternalQueue = false,
  }) async {
    if (song.source != SongSource.youtube) {
      return const Left(
          DownloadFailure('Only YouTube tracks can be downloaded'));
    }
    final videoId = song.remoteId;
    if (videoId == null || videoId.isEmpty) {
      return const Left(DownloadFailure('Track has no video id'));
    }

    final entryCancelEpoch = _cancelEpoch[videoId] ?? 0;

    // A canceled transfer can still be unwinding (resolver mid-call, sink
    // flushing); a second writer now would interleave bytes in the same
    // scratch files. Wait, then re-check for a fresh job to chain onto.
    var active = _activeDownloads[videoId];
    while (active != null && active.isCanceled) {
      try {
        await active.completer.future;
      } catch (e, st) {
        // The canceled job's failure is irrelevant to the new request.
        ErrorLogger.log('Canceled download completed with error',
            error: e, stackTrace: st, category: 'download');
      }
      active = _activeDownloads[videoId];
    }
    // A cancel that arrived while this call was waiting applies to this
    // request too: do not start the transfer the user just cancelled.
    if ((_cancelEpoch[videoId] ?? 0) != entryCancelEpoch) {
      return const Left(DownloadFailure('Download canceled'));
    }

    final completer = Completer<Result<int>>();
    // Chain onto an existing job for the same video rather than starting a
    // second one. The queue was not consulted, so two taps before the first
    // download started put two tasks in it; the second was only recognised as a
    // duplicate once it reached the front, and until then it held a slot and
    // reported its own progress over the first one's.
    final existing = active ??
        _queue.cast<_QueuedDownload?>().firstWhere(
              (t) => t?.song.remoteId == videoId && !(t?.isCanceled ?? true),
              orElse: () => null,
            );
    if (existing != null) {
      existing.completer.future
          .then(completer.complete, onError: completer.completeError);
      return completer.future;
    }

    // Consume the picker override only now that this call actually creates a
    // job. Taking it before the dedupe check swallowed the quality the user
    // picked whenever a double-tap chained onto the first tap's job, so the
    // eventual retry ran at the default quality.
    final requestedQuality = quality ?? _qualityPolicy.takePending(videoId);

    final task = _QueuedDownload(
      song: song,
      onProgress: onProgress,
      completer: completer,
      quality: requestedQuality,
    );

    if (bypassInternalQueue) {
      ErrorLogger.addBreadcrumb(
          'Download dispatched directly: ${task.song.remoteId}',
          category: 'download',
          data: {'videoId': task.song.remoteId ?? ''});
      _startTaskExecution(task);
      return completer.future;
    }

    _queue.add(task);
    onProgress?.call(const YtDownloadProgress(YtDownloadStage.queued));
    ErrorLogger.addBreadcrumb('Download queued: ${task.song.remoteId}',
        category: 'download', data: {'videoId': task.song.remoteId ?? ''});
    _processQueue();

    return completer.future;
  }

  /// Tears the notification down once, when nothing is left to download.
  void _stopForegroundServiceIfIdle() {
    if (_keepForegroundAlive) return;
    if (_activeDownloads.isNotEmpty || _queue.isNotEmpty) return;
    // A paused download is not idle: the notification must stay up so the user
    // can resume it (C-7).
    _pauses.prune();
    if (_pauses.isNotEmpty) return;
    _foreground.stopIfIdle();
  }

  void _processQueue() {
    if (_processing) {
      return; // FIX-A03: Guard against re-entrant calls with a _processing bool flag
    }
    _processing = true; // FIX-A03: Mark processing active
    try {
      while (_activeDownloads.length < _maxConcurrentDownloads &&
          _queue.isNotEmpty) {
        final task = _queue.removeFirst();
        final videoId = task.song.remoteId!;

        if (task.isCanceled) {
          if (!task.completer.isCompleted) {
            task.completer
                .complete(const Left(DownloadFailure('Download canceled')));
          }
          continue;
        }

        if (_activeDownloads.containsKey(videoId)) {
          _activeDownloads[videoId]!.completer.future.then((res) {
            if (!task.completer.isCompleted) {
              task.completer.complete(res);
            }
          }, onError: (Object e, StackTrace st) {
            if (!task.completer.isCompleted) {
              task.completer.completeError(e, st);
            }
          });
          continue;
        }

        _startTaskExecution(task);
      }
      _stopForegroundServiceIfIdle();
    } finally {
      _processing =
          false; // FIX-A03: Reset flag when queue processing turn completes
    }
  }

  void _startTaskExecution(_QueuedDownload task) {
    final videoId = task.song.remoteId!;
    _activeDownloads[videoId] = task;
    _activeRunGeneration[videoId] = task.runId;
    _foreground.start(videoId, task.song.title);
    _executeDownload(task).then((result) {
      if (result.isLeft()) {
        _foreground.release(videoId);
      }
      if (!task.completer.isCompleted) {
        task.completer.complete(result);
      }
    }).catchError((e) {
      _foreground.release(videoId);
      if (!task.completer.isCompleted) {
        task.completer.complete(Left(DownloadFailure('Download error: $e')));
      }
    }).whenComplete(() {
      if (identical(_activeDownloads[videoId], task)) {
        _activeDownloads.remove(videoId);
      }
      _activeRequestsByRun.remove(task.runId);
      if (_queue.isNotEmpty) {
        Future.microtask(_processQueue);
      } else {
        _stopForegroundServiceIfIdle();
      }
    });
  }

  /// Returns a failure when the current network policy forbids downloading, or
  /// null when the transfer may proceed.
  ///
  /// Shared by the pre-queue gate in [DownloadRepositoryImpl] and the
  /// execution-time check in [_executeDownload], so the decision is made from a
  /// single place. Previously the repository admitted tasks and this service
  /// only rejected them once a slot had been consumed.
  Future<AppFailure?> downloadPolicyBlock() async {
    final prefs = await SharedPreferences.getInstance();
    final offlineOnly = prefs.getBool('setting_offline_only_mode') ?? false;
    if (offlineOnly) {
      return const DownloadFailure('Offline Only Mode is active in Settings');
    }
    final wifiOnly = prefs.getBool('setting_wifi_only_mode') ?? false;
    if (wifiOnly) {
      final isWifi = await _ytmService.isWifiConnected();
      if (!isWifi) {
        return const DownloadFailure(
            'Wi-Fi Only Mode is active. Connect to Wi-Fi to download.');
      }
    }
    return null;
  }

  /// Re-evaluates the Wi-Fi/offline policy while bytes are flowing.
  ///
  /// The start/retry checks alone let a transfer that began on Wi-Fi continue
  /// over cellular after a handover, because the failure — and the policy
  /// re-check in the repository — only happens once the request errors.
  Future<void> _assertTransferPolicy() async {
    final now = DateTime.now();
    if (now.difference(_lastTransferPolicyCheck) < const Duration(seconds: 2)) {
      return;
    }
    _lastTransferPolicyCheck = now;
    final block = await downloadPolicyBlock();
    if (block != null) throw block;
  }


  Future<YtmStream> resolveDownloadStream(String videoId,
      [String quality = 'high',
      bool forceRefresh = false,
      String? title,
      String? artist]) async {
    if (forceRefresh && getIt.isRegistered<YtmUrlCache>()) {
      // Nothing used to evict the entry, so the "transparent re-resolution"
      // after a 403 read the same dead URL straight back out of the cache and
      // retried it until the attempts ran out.
      getIt<YtmUrlCache>().invalidate(videoId);
    }

    // Remote backend decommissioned: native resolution only.
    // Prefer M4A (AAC) for downloads: universally supported by all music players & car stereos,
    // enables metadata/cover-art embedding, and avoids Android MediaStore .webm.oga mangling.
    final native = await _ytmService.resolveStream(videoId,
        quality: quality,
        forceRefresh: forceRefresh,
        preferM4a: true,
        title: title,
        artist: artist);
    final resolved = native.withResolvedExpiry();
    _resolvedStreams[videoId] =
        resolved; // FIX-A05/C05: Store resolved stream for duration lookup
    if (_resolvedStreams.length > _maxResolvedStreams) {
      // F12: drop the oldest ids rather than growing for the process lifetime.
      for (final id in _resolvedStreams.keys
          .take(_resolvedStreams.length - _maxResolvedStreams)
          .toList()) {
        _resolvedStreams.remove(id);
      }
    }
    return resolved;
  }

  Future<YtmStream> _resolveDownloadStream(String videoId, String quality,
          {bool forceRefresh = false, String? title, String? artist}) =>
      resolveDownloadStream(videoId, quality, forceRefresh, title, artist);




  /// Sweeps stale download scratch files while preserving active, queued, paused
  /// and explicitly protected ids.
  Future<void> cleanOrphanPartFiles({
    Set<String>? activePartNames,
    Set<String>? protectedVideoIds,
  }) {
    return _sweepOrphanDownloadParts(
      busyVideoIds: {
        ..._activeDownloads.keys,
        ..._queue.map((t) => t.song.remoteId).whereType<String>(),
        ..._pauses.ids,
        ...?protectedVideoIds,
      },
      activePartNames: activePartNames,
    );
  }

  @disposeMethod
  void dispose() {
    for (final videoId in _activeDownloads.keys.toList()) {
      cancel(videoId);
    }
    for (final reqSet in _activeRequestsByRun.values) {
      for (final req in reqSet) {
        try {
          req.abort();
        } catch (e, st) {
          ErrorLogger.log('Failed aborting download request on dispose',
              error: e, stackTrace: st, category: 'download');
        }
      }
    }
    _activeRequestsByRun.clear();
    _pauses.dispose();
    try {
      _http.close(force: true);
    } catch (e, st) {
      ErrorLogger.log('Failed closing download HTTP client',
          error: e, stackTrace: st, category: 'download');
    }
  }

  /// Removes every scratch file for [videoId].
  Future<void> deleteArtifactsFor(String videoId) async {
    if (videoId.isEmpty) return;
    // A live download owns its partial; deleting under it would leave the writer
    // appending to an unlinked handle and commit a truncated file.
    if (_activeDownloads.containsKey(videoId)) return;
    await _deleteDownloadArtifacts(videoId);
  }

  Future<bool> _tag(String path, SongsTableData song,
      {String? artworkPath, String? lyrics}) {
    return _writeDownloadedSongTags(path, song,
        artworkPath: artworkPath, lyrics: lyrics);
  }

  /// F11: [ext] arrives from the resolver and from byte sniffing and is then
  /// interpolated straight into a file name, so it has to be a bare container
  /// extension and nothing that could carry a path separator or a traversal
  /// segment.
  static String safeExtension(String? ext) =>
      YtDownloadFileNaming.safeExtension(ext);

  static String sanitizeFilename(String artist, String title, String ext) =>
      YtDownloadFileNaming.sanitizeFilename(artist, title, ext);

  /// The container the bytes on disk actually are, or null for a header nothing
  /// recognises. The URL is not a trustworthy source; the bytes are.
  @visibleForTesting
  static ({String ext, String mime})? sniffContainerBytes(List<int> header) =>
      YtDownloadFileNaming.sniffContainerBytes(header);

  static Future<({String ext, String mime})?> _sniffContainer(File file) =>
      YtDownloadFileNaming.sniffContainer(file);

  void _sampleThroughput(int bytes, Duration elapsed) {
    try {
      if (getIt.isRegistered<AdaptiveBufferEngine>()) {
        getIt<AdaptiveBufferEngine>().sampleThroughput(bytes, elapsed);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed sampling download throughput',
          error: e, stackTrace: st, category: 'download');
    }
  }
}
