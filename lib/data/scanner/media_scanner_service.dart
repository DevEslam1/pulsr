// lib/data/scanner/media_scanner_service.dart
import 'dart:async';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/audio_formats.dart';
import '../../core/constants/channels.dart';
import '../../core/constants/prefs_keys.dart';
import '../../core/di/injection.dart';
import '../../core/services/playlist_suggestions_service.dart';
import '../../core/utils/error_logger.dart';
import '../../domain/repositories/music_repository_interface.dart';
import '../audio/mp4_box_parser.dart';
import '../db/app_database.dart';
import '../repositories/music_repository.dart';

class ScanError {
  final String path;
  final String message;
  final Object? error;

  const ScanError({
    required this.path,
    required this.message,
    this.error,
  });
}

class ScanProgressUpdate {
  final double progress; // 0.0 to 1.0
  final String? currentFile;
  final int scannedCount;
  final int totalCount;
  final bool isIncremental;

  const ScanProgressUpdate({
    required this.progress,
    this.currentFile,
    this.scannedCount = 0,
    this.totalCount = 0,
    this.isIncremental = false,
  });

  @override
  String toString() =>
      'ScanProgressUpdate(progress: ${(progress * 100).toStringAsFixed(1)}%, file: $currentFile, count: $scannedCount/$totalCount, incremental: $isIncremental)';
}

@singleton
class MediaScannerService {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final IMusicRepository _repository;
  final StreamController<double> _progressController =
      StreamController<double>.broadcast();
  final StreamController<ScanProgressUpdate> _detailedProgressController =
      StreamController<ScanProgressUpdate>.broadcast();
  final StreamController<ScanError> _errorController =
      StreamController<ScanError>.broadcast();

  Stream<double> get scanProgress => _progressController.stream;
  Stream<ScanProgressUpdate> get detailedProgress =>
      _detailedProgressController.stream;
  Stream<ScanError> get scanErrors => _errorController.stream;

  void _emitProgress(
    double progress, {
    String? currentFile,
    int scannedCount = 0,
    int totalCount = 0,
    bool isIncremental = false,
  }) {
    if (!_progressController.isClosed) _progressController.add(progress);
    if (!_detailedProgressController.isClosed) {
      _detailedProgressController.add(ScanProgressUpdate(
        progress: progress,
        currentFile: currentFile,
        scannedCount: scannedCount,
        totalCount: totalCount,
        isIncremental: isIncremental,
      ));
    }
  }

  DateTime? _lastScanAt;
  int? _lastScanEpochSec;
  DateTime? _lastOrphanPruneAt;
  static const Duration defaultOrphanPruningInterval = Duration(days: 1);

  DateTime? get lastScanAt => _lastScanAt;
  int? get lastScanEpochSec => _lastScanEpochSec;
  DateTime? get lastOrphanPruneAt => _lastOrphanPruneAt;
  bool _isEnrichingQuality = false;
  bool _isScanning = false;
  bool _cancelScanRequested = false;

  /// Cancels an in-flight scan safely. What has already been processed will be committed.
  void cancelScan() {
    if (_isScanning) {
      _cancelScanRequested = true;
    }
  }

  /// True when a resume-triggered delta scan is worthwhile (default: 15 min
  /// since last successful scan). Used by app-resume hooks to avoid a full
  /// MediaStore query on every foreground.
  bool shouldRescanOnResume(
      {Duration threshold = const Duration(minutes: 15)}) {
    final last = _lastScanAt;
    if (last == null) return true;
    return DateTime.now().difference(last) >= threshold;
  }

  Future<void> markScanComplete({int? epochSec}) async {
    _lastScanAt = DateTime.now();
    final epoch = epochSec ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _lastScanEpochSec = epoch;
    _lastOrphanPruneAt ??= _lastScanAt;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(PrefsKeys.lastScanEpochSec, epoch);
    } catch (e, st) {
      ErrorLogger.log('Failed to persist last scan epoch',
          error: e, stackTrace: st, category: 'scanner');
    }
  }

  MediaScannerService(this._repository);

  void dispose() {
    if (!_progressController.isClosed) _progressController.close();
    if (!_detailedProgressController.isClosed) {
      _detailedProgressController.close();
    }
    if (!_errorController.isClosed) _errorController.close();
  }

  Future<bool> checkPermission() async {
    if (kIsWeb) return true;
    try {
      if (Platform.isAndroid) {
        final audio = await Permission.audio.status;
        if (audio.isGranted || audio.isLimited) return true;
        final storage = await Permission.storage.status;
        return storage.isGranted || storage.isLimited;
      } else if (Platform.isIOS) {
        final status = await Permission.mediaLibrary.status;
        return status.isGranted || status.isLimited;
      }
      return true;
    } catch (e, st) {
      ErrorLogger.log('Failed to check media permissions',
          error: e, stackTrace: st, category: 'scanner');
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return true;
    try {
      if (Platform.isAndroid) {
        final audioStatus = await Permission.audio.request();
        if (audioStatus.isGranted || audioStatus.isLimited) return true;
        // On Android 13+ Permission.storage (READ_EXTERNAL_STORAGE, maxSdk 32)
        // is always denied — requesting it after audio denial only produces a
        // second instant-deny dialog. Only touch it when it can still succeed:
        // pre-13 devices on first run, or upgrades where it was already granted.
        final storageCurrent = await Permission.storage.status;
        if (storageCurrent.isGranted || storageCurrent.isLimited) return true;
        if (storageCurrent.isPermanentlyDenied) return false;
        if (audioStatus.isPermanentlyDenied) return false;
        final storageStatus = await Permission.storage.request();
        return storageStatus.isGranted || storageStatus.isLimited;
      } else if (Platform.isIOS) {
        final status = await Permission.mediaLibrary.request();
        return status.isGranted || status.isLimited;
      }
      return true;
    } catch (e, st) {
      ErrorLogger.log('Failed to request media permissions',
          error: e, stackTrace: st, category: 'scanner');
      return false;
    }
  }

  static const List<String> systemIgnoredPathPatterns = [
    // WhatsApp
    '/whatsapp/media/whatsapp voice notes/',
    '/whatsapp/media/whatsapp audio/',
    '/android/media/com.whatsapp/',
    '/com.whatsapp.w4b/',
    // Telegram
    '/telegram/telegram audio/',
    '/telegram/telegram voice/',
    '/android/media/org.telegram.messenger/',
    '/android/media/org.telegram.plus/',
    // Call & Voice recordings
    '/recordings/',
    '/callrecordings/',
    '/call_recordings/',
    '/voicerecorder/',
    '/voice_recorder/',
    '/soundrecorder/',
    '/sound_recorder/',
    '/audiorecorder/',
    '/audio_recorder/',
    '/miui/sound_recorder/',
    '/samsung/voicerecorder/',
    // System tones & cache
    '/ringtones/',
    '/notifications/',
    '/alarms/',
    '/.thumbnails/',
    '/.trash/',
    '/.cache/',
  ];

  static bool isSystemIgnoredPath(String filePath) {
    final lower = filePath.toLowerCase().replaceAll('\\', '/');
    final segments = lower.split('/');
    for (final pattern in systemIgnoredPathPatterns) {
      final patternSegments =
          pattern.toLowerCase().split('/').where((s) => s.isNotEmpty).toList();
      if (patternSegments.isNotEmpty) {
        for (var i = 0; i <= segments.length - patternSegments.length; i++) {
          var match = true;
          for (var j = 0; j < patternSegments.length; j++) {
            if (segments[i + j] != patternSegments[j]) {
              match = false;
              break;
            }
          }
          if (match) return true;
        }
      }
    }
    final fileName = segments.lastOrNull ?? '';
    if (fileName.startsWith('ptt-') ||
        (fileName.startsWith('aud-') && fileName.length > 20)) {
      if (segments.any((s) => s.contains('whatsapp') || s.contains('opus'))) {
        return true;
      }
    }
    // Ignore only known system dot folders — user dot folders like .my_collection are now allowed
    const knownSystemDotFolders = {'.thumbnails', '.trash', '.cache'};
    if (segments.any((p) => knownSystemDotFolders.contains(p))) {
      return true;
    }
    return false;
  }

  /// Returns true when any parent directory of [filePath] contains a
  /// `.nomedia` marker. Results are cached per directory; call
  /// [clearNomediaCache] after the user edits exclusions.
  static final Map<String, bool> _nomediaDirCache = {};
  static const int _nomediaCacheMax = 2000;

  static bool isInNomediaDirectory(String filePath) {
    // Web has no filesystem — never treat anything as nomedia there.
    if (kIsWeb) return false;
    try {
      final normalized = filePath.replaceAll('\\', '/');
      final idx = normalized.lastIndexOf('/');
      if (idx <= 0) return false;
      var dir = normalized.substring(0, idx);
      // Walk up a bounded number of levels (covers nested albums).
      for (var depth = 0; depth < 12; depth++) {
        final cached = _nomediaDirCache[dir];
        if (cached != null) {
          _nomediaDirCache.remove(dir);
          _nomediaDirCache[dir] = cached;
          if (cached) return true;
        } else {
          var hasMarker = false;
          try {
            // dart:io is available here (scanner is Android-only path);
            // guard with File.existsSync inside try for isolate safety.
            // ignore: avoid_dynamic_calls
            hasMarker = _nomediaMarkerExists(dir);
          } catch (_) {
            hasMarker = false;
          }
          if (_nomediaDirCache.length >= _nomediaCacheMax) {
            final toRemove = (_nomediaCacheMax * 0.25).toInt();
            final keys = _nomediaDirCache.keys.take(toRemove).toList();
            for (final k in keys) {
              _nomediaDirCache.remove(k);
            }
          }
          _nomediaDirCache[dir] = hasMarker;
          if (hasMarker) return true;
        }
        final parent = dir.lastIndexOf('/');
        if (parent <= 0) break;
        dir = dir.substring(0, parent);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed checking .nomedia marker during scan',
          error: e, stackTrace: st, category: 'MediaScanner');
    }
    return false;
  }

  static bool _nomediaMarkerExists(String dir) {
    try {
      // Local import to keep web builds compiling (dart:io unavailable).
      // ignore: avoid_dynamic_calls
      final file = File('$dir/.nomedia');
      return file.existsSync();
    } catch (_) {
      return false;
    }
  }

  static void clearNomediaCache() => _nomediaDirCache.clear();

  Future<int> scanDeviceLibrary({
    bool ignoreShortFiles = true,
    int minDurationSec = 30,
    int minSizeKb = 0,
    bool autoHideSystemMedia = true,
    bool incremental = false,
    Duration wallClockBudget = const Duration(minutes: 5),
    Duration orphanPruningInterval = defaultOrphanPruningInterval,
  }) async {
    if (_isScanning) {
      ErrorLogger.log('scanDeviceLibrary ignored: a scan is already running',
          category: 'scanner');
      return 0;
    }
    _isScanning = true;
    _cancelScanRequested = false;
    final stopwatch = Stopwatch()..start();
    // Persist the scan-START epoch: a file modified between the MediaStore
    // query and completion has modSec >= this value, so the next incremental
    // scan re-examines it instead of skipping it forever.
    final scanStartEpochSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // A budget/cancel cut leaves part of MediaStore unprocessed. Such a pass
    // must not prune unseen rows or advance the delta epoch, otherwise the
    // skipped files are never revisited by an incremental scan.
    var truncated = false;
    _emitProgress(0.0,
        currentFile: 'Initializing scanner...', isIncremental: incremental);
    try {
      final hasPermission = await checkPermission();
      if (!hasPermission) {
        final granted = await requestPermission();
        if (!granted) return 0;
      }

      _emitProgress(0.1,
          currentFile: 'Checking library exclusions...',
          isIncremental: incremental);
      final excludedRes = await _repository.getExcludedFolderPaths();
      final excludedFolders = excludedRes.fold((l) => <String>[], (r) => r);

      // Query songs using on_audio_query
      List<SongModel> songs = [];
      try {
        songs = await _audioQuery.querySongs(
          sortType: SongSortType.DATE_ADDED,
          orderType: OrderType.DESC_OR_GREATER,
          uriType: UriType.EXTERNAL,
          ignoreCase: true,
        );
      } catch (e, stack) {
        ErrorLogger.log('on_audio_query querySongs failed',
            error: e, stackTrace: stack, category: 'scanner');
        return 0;
      }

      // Filter songs for incremental scan if enabled
      List<SongModel> songsToProcess = songs;
      if (_lastScanEpochSec == null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          _lastScanEpochSec = prefs.getInt(PrefsKeys.lastScanEpochSec);
          if (_lastScanEpochSec != null && _lastScanAt == null) {
            _lastScanAt =
                DateTime.fromMillisecondsSinceEpoch(_lastScanEpochSec! * 1000);
          }
        } catch (e, st) {
          ErrorLogger.log('Failed to read last scan epoch',
              error: e, stackTrace: st, category: 'scanner');
        }
      }
      final lastEpoch = _lastScanEpochSec;
      if (incremental && lastEpoch != null && lastEpoch > 0) {
        songsToProcess = songs.where((s) {
          final modSec = (s.dateModified != null && s.dateModified! > 0)
              ? s.dateModified!
              : (s.dateAdded ?? 0);
          return modSec >= lastEpoch;
        }).toList();
      }

      _emitProgress(0.2,
          currentFile: 'Mapping genre metadata...',
          scannedCount: 0,
          totalCount: songsToProcess.length,
          isIncremental: incremental);

      // Query genres mapping from MediaStore to populate genre names.
      // Android 11+ exposes the genre string inline on each song, so only the
      // songs without it need the legacy per-genre `queryAudiosFrom` fallback
      // (which was N+1 queries over the whole genre table).
      final Map<int, String> songGenres = {};
      final Set<int> missingGenreIds = <int>{};
      for (final s in songsToProcess) {
        final rawInline = s.getMap['genre'];
        final inline = rawInline is String ? rawInline.trim() : null;
        if (inline != null &&
            inline.isNotEmpty &&
            inline.toLowerCase() != '<unknown>') {
          songGenres[s.id] = inline;
        } else {
          missingGenreIds.add(s.id);
        }
      }

      if (missingGenreIds.isNotEmpty) {
        try {
          final genres = await _audioQuery.queryGenres();
          for (final g in genres) {
            if (_cancelScanRequested || stopwatch.elapsed >= wallClockBudget) {
              truncated = true;
              break;
            }
            final genreName = g.genre.trim();
            if (genreName.isEmpty || genreName.toLowerCase() == '<unknown>') {
              continue;
            }
            try {
              final audios = await _audioQuery.queryAudiosFrom(
                AudiosFromType.GENRE_ID,
                g.id,
              );
              for (final a in audios) {
                if (missingGenreIds.contains(a.id)) {
                  songGenres[a.id] = genreName;
                }
              }
            } catch (e, st) {
              ErrorLogger.log('queryAudiosFrom genre ${g.id} failed',
                  error: e, stackTrace: st, category: 'scanner');
            }
          }
        } catch (e, st) {
          ErrorLogger.log('queryGenres failed',
              error: e, stackTrace: st, category: 'scanner');
        }
      }

      final minDurationMs = ignoreShortFiles ? minDurationSec * 1000 : 0;
      ErrorLogger.addBreadcrumb(
          'Scanner started with ${songsToProcess.length} raw MediaStore songs (incremental: $incremental)',
          category: 'scanner');

      // Stream progress preview with sample filenames. Yielding periodically
      // lets the UI paint the intermediate ticks instead of only the last one
      // before the opaque isolate parse starts.
      for (int i = 0; i < songsToProcess.length; i += 30) {
        if (_cancelScanRequested || stopwatch.elapsed >= wallClockBudget) {
          // Bounded scan / cancelled: truncate remaining songsToProcess to what we have previewed so far
          truncated = true;
          songsToProcess = songsToProcess.take(i > 0 ? i : 30).toList();
          break;
        }
        final song = songsToProcess[i];
        final frac = 0.25 +
            (i / (songsToProcess.isEmpty ? 1 : songsToProcess.length)) * 0.45;
        _emitProgress(
          frac,
          currentFile: song.displayNameWOExt.isNotEmpty
              ? song.displayNameWOExt
              : song.title,
          scannedCount: i,
          totalCount: songsToProcess.length,
          isIncremental: incremental,
        );
        if (i % 300 == 0) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      // The isolate parse is one opaque phase; label it explicitly so the UI
      // shows "parsing" rather than appearing stuck on the last preview tick.
      _emitProgress(
        0.7,
        currentFile: 'Parsing metadata for ${songsToProcess.length} tracks...',
        scannedCount: songsToProcess.length,
        totalCount: songsToProcess.length,
        isIncremental: incremental,
      );

      // Offload CPU-heavy metadata parsing and aggregation to background isolate
      final parseInput = _ScanMediaInput(
        rawSongs: songsToProcess
            .map((s) => Map<String, dynamic>.from(s.getMap))
            .toList(),
        songGenres: songGenres,
        excludedFolders: excludedFolders,
        minDurationMs: minDurationMs,
        minSizeBytes: minSizeKb * 1024,
        autoHideSystemMedia: autoHideSystemMedia,
        pathSeparator: Platform.pathSeparator,
        // Only needed for a truncated pass, and only six fields are read by
        // the count aggregation: send compact rows instead of a second full
        // library of MediaStore maps across the isolate boundary.
        allRawSongsForCounts: songsToProcess.length != songs.length
            ? songs.map((s) {
                final raw = s.getMap;
                return <String, dynamic>{
                  '_id': raw['_id'] ?? raw['id'],
                  'duration': raw['duration'],
                  '_size': raw['_size'] ?? raw['size'],
                  '_data': raw['_data'] ?? raw['data'],
                  'album_id': raw['album_id'] ?? raw['albumId'],
                  'artist_id': raw['artist_id'] ?? raw['artistId'],
                  'year': raw['year'],
                };
              }).toList()
            : null,
      );

      final parseResult =
          await compute(_parseScannedMediaInIsolate, parseInput);
      _emitProgress(0.75,
          currentFile:
              'Syncing catalog (${parseResult.songs.length} tracks)...',
          scannedCount: parseResult.songs.length,
          totalCount: songsToProcess.length,
          isIncremental: incremental);

      if (parseResult.songs.isNotEmpty || !incremental) {
        final syncResult = await _repository.syncScannedMusic(
          songs: parseResult.songs,
          albums: parseResult.albums,
          artists: parseResult.artists,
        );
        syncResult.fold(
          (failure) => throw StateError('Library sync failed: $failure'),
          (_) {},
        );
      }

      _emitProgress(0.9,
          currentFile: 'Pruning orphaned catalog entries...',
          isIncremental: incremental);

      // A truncated pass has not seen the whole library, so pruning against
      // its partial valid-id set would mark/delete valid tracks. Skip both
      // destructive post-passes and leave the next scan to complete them.
      bool shouldPruneOrphans = !incremental || songsToProcess.isEmpty;
      if (incremental && !shouldPruneOrphans) {
        final lastPrune = _lastOrphanPruneAt;
        if (lastPrune == null ||
            DateTime.now().difference(lastPrune) >= orphanPruningInterval) {
          shouldPruneOrphans = true;
        }
      }

      if (!truncated && shouldPruneOrphans) {
        final validIdsForCleanup = parseResult.validSongIds;
        final cleanupResult = await _repository.cleanupOrphanedSongs(
          validIdsForCleanup,
          excludedFolderPrefixes: excludedFolders,
        );
        cleanupResult.fold(
          (failure) => ErrorLogger.log('Orphan cleanup failed: $failure',
              category: 'scanner'),
          (_) {},
        );
        _lastOrphanPruneAt = DateTime.now();
      }

      // Expand sibling CUE sheets into virtual per-track rows.
      if (!truncated) {
        final cueResult = await _repository.expandCueSheets();
        cueResult.fold(
          (failure) => ErrorLogger.log('CUE expansion failed: $failure',
              category: 'scanner'),
          (_) {},
        );
      }
      _emitProgress(1.0,
          currentFile: 'Scan complete',
          scannedCount: parseResult.songs.length,
          totalCount: songsToProcess.length,
          isIncremental: incremental);

      // Invalidate playlist suggestions cache on library update
      try {
        if (getIt.isRegistered<PlaylistSuggestionsService>()) {
          getIt<PlaylistSuggestionsService>().invalidateCache();
        }
      } catch (e, st) {
        ErrorLogger.log('Failed to invalidate playlist suggestions',
            error: e, stackTrace: st, category: 'scanner');
      }

      ErrorLogger.addBreadcrumb(
          'Scanner completed: ${parseResult.songs.length} valid songs indexed'
          '${parseResult.nativeDecoderRequiredCount > 0 ? ', ${parseResult.nativeDecoderRequiredCount} file(s) need a native decoder (not indexed)' : ''}',
          category: 'scanner');

      if (!truncated) {
        await markScanComplete(epochSec: scanStartEpochSec);
        scheduleAudioQualityEnrichment();
      } else {
        ErrorLogger.log(
          'Scan truncated after ${parseResult.songs.length} tracks; '
          'keeping the previous delta epoch so the remainder is rescanned',
          category: 'scanner',
        );
      }
      return parseResult.songs.length;
    } catch (e, st) {
      ErrorLogger.log('Media scanner failed',
          error: e, stackTrace: st, category: 'scanner');
      rethrow;
    } finally {
      _isScanning = false;
    }
  }

  Future<void> rescanSingleFile(String path) async {
    const channel = MethodChannel(PulsrChannels.tagEditor);
    try {
      final Map<dynamic, dynamic>? tags =
          await channel.invokeMapMethod<dynamic, dynamic>('readTags', {
        'path': path,
        'includeArtwork': false,
      });
      if (tags != null) {
        final title = (tags['title'] as String?)?.trim();
        final artist = (tags['artist'] as String?)?.trim();
        final album = (tags['album'] as String?)?.trim();
        final genre = (tags['genre'] as String?)?.trim();
        final yearStr = (tags['year'] as String?)?.trim();
        final trackStr = (tags['trackNumber'] as String?)?.trim();
        final discStr =
            ((tags['discNumber'] ?? tags['disc']) as String?)?.trim();

        final year = _parseTagYear(yearStr);
        int? trackNumber = _parseTagTrackOrDisc(trackStr);
        int? discNumber = _parseTagTrackOrDisc(discStr);
        if (trackNumber != null && trackNumber >= 1000 && discNumber == null) {
          discNumber = trackNumber ~/ 1000;
          trackNumber = trackNumber % 1000;
        }

        final repo = _repository;
        if (repo is MusicRepository) {
          await repo.updateSongTags(
            path: path,
            title: (title != null && title.isNotEmpty) ? title : 'Unknown Song',
            artist: (artist != null && artist.isNotEmpty)
                ? artist
                : 'Unknown Artist',
            album:
                (album != null && album.isNotEmpty) ? album : 'Unknown Album',
            genre: genre,
            year: year,
            trackNumber: trackNumber,
            discNumber: discNumber,
          );
        } else {
          await repo.updateSongTags(
            path: path,
            title: (title != null && title.isNotEmpty) ? title : 'Unknown Song',
            artist: (artist != null && artist.isNotEmpty)
                ? artist
                : 'Unknown Artist',
            album:
                (album != null && album.isNotEmpty) ? album : 'Unknown Album',
            genre: genre,
            year: year,
            trackNumber: trackNumber,
          );
        }
      }
    } catch (e, stack) {
      if (!_errorController.isClosed) {
        _errorController.add(ScanError(
          path: path,
          message: 'Failed to rescan single file metadata',
          error: e,
        ));
      }
      ErrorLogger.log(
        'Failed to rescan single file metadata: $path',
        error: e,
        stackTrace: stack,
        category: 'MediaScanner',
      );
    }
  }

  /// Reads the real audio-header fields for a local song via the tag channel
  /// and persists them, so the quality badge reflects actual metadata. Runs
  /// once per song: callers should skip songs that already have [codec] set.
  ///
  /// Must run on the main isolate (uses a platform channel); the bulk scan runs
  /// in a background isolate and therefore cannot do this inline.
  Future<void> enrichAudioQuality(int songId, String path) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (path.isEmpty ||
        path.startsWith('http') ||
        path.startsWith('ytmusic://')) {
      return;
    }
    const channel = MethodChannel(PulsrChannels.tagEditor);
    try {
      final Map<dynamic, dynamic>? tags =
          await channel.invokeMapMethod<dynamic, dynamic>('readTags', {
        'path': path,
        'includeArtwork': false,
      });
      if (tags == null) {
        ErrorLogger.log('No audio tags returned for $path',
            category: 'MediaScanner');
        return;
      }

      int? sampleRate = _asInt(tags['sampleRate']);
      int? bitDepth = _asInt(tags['bitsPerSample']);
      // Header bitRate is in kbps for lossy, bps-ish for some lossless; jaudiotagger reports kbps here.
      int? bitrateKbps = _asInt(tags['bitRate']);
      String? codec = (tags['format'] as String?)?.trim();
      final lraVal = (tags['loudnessRange'] as num?)?.toDouble();

      final pathLower = path.toLowerCase();
      final isOpus = pathLower.contains('.opus') ||
          pathLower.contains('.webm') ||
          pathLower.endsWith('.oga') ||
          (codec != null && codec.toUpperCase().contains('OPUS'));
      if (isOpus) {
        sampleRate ??= 48000;
        if (sampleRate <= 0) sampleRate = 48000;
        codec ??= 'OPUS';
      }

      final isMp4 = pathLower.endsWith('.m4a') ||
          pathLower.endsWith('.mp4') ||
          pathLower.endsWith('.m4b') ||
          pathLower.endsWith('.m4p') ||
          pathLower.endsWith('.alac');
      if (isMp4) {
        try {
          final mp4Probe = await Mp4BoxParser.probePath(path);
          if (mp4Probe.hasAudioTrack) {
            codec = mp4Probe.codec;
            if (mp4Probe.sampleRate != null && mp4Probe.sampleRate! > 0) {
              sampleRate = mp4Probe.sampleRate;
            }
            if (mp4Probe.bitDepth != null && mp4Probe.bitDepth! > 0) {
              bitDepth = mp4Probe.bitDepth;
            } else if (mp4Probe.isAac) {
              bitDepth = null;
            }
            if (mp4Probe.bitrateKbps != null && mp4Probe.bitrateKbps! > 0) {
              bitrateKbps = mp4Probe.bitrateKbps;
            }
          }
        } catch (e, st) {
          ErrorLogger.log('Mp4BoxParser failed for $path',
              error: e, stackTrace: st, category: 'MediaScanner');
        }
      }

      if ((codec == null || codec.isEmpty) &&
          (sampleRate == null || sampleRate <= 0)) {
        ErrorLogger.log(
          'Could not extract audio quality metadata for $path; skipping fallback write',
          category: 'MediaScanner',
        );
        return;
      }

      await _repository.updateAudioQuality(
        songId: songId,
        sampleRate: sampleRate != null && sampleRate > 0 ? sampleRate : 44100,
        bitDepth: bitDepth != null && bitDepth > 0 ? bitDepth : null,
        bitrateKbps:
            bitrateKbps != null && bitrateKbps > 0 ? bitrateKbps : null,
        codec: (codec != null && codec.isNotEmpty) ? codec : 'UNPROBED_FAILED',
        loudnessRange: lraVal,
      );
    } catch (e, stack) {
      if (!_errorController.isClosed) {
        _errorController.add(ScanError(
          path: path,
          message: 'Failed to enrich audio quality',
          error: e,
        ));
      }
      ErrorLogger.log(
        'Failed to enrich audio quality: $path',
        error: e,
        stackTrace: stack,
        category: 'MediaScanner',
      );
    }
  }

  /// Schedules a background pass to enrich audio quality metadata (sample rate,
  /// bit depth, bitrate, codec, loudness range) for local songs that do not
  /// yet have codec information. Batched and committed in single transactions (I6).
  @visibleForTesting
  void scheduleAudioQualityEnrichment() {
    if (kIsWeb || !Platform.isAndroid || _isEnrichingQuality) return;
    _isEnrichingQuality = true;
    unawaited(() async {
      const channel = MethodChannel(PulsrChannels.tagEditor);
      try {
        final res = await _repository.getAllSongs();
        final songs = res.fold((_) => <SongsTableData>[], (s) => s);
        final pendingSongs = songs.where((song) {
          if (song.path.isEmpty ||
              song.path.startsWith('http') ||
              song.path.startsWith('ytmusic://')) {
            return false;
          }
          final c = song.codec?.toUpperCase();
          if (c == 'UNPROBED_FAILED') return false;
          final isExtensionGuessed = c == null ||
              c.isEmpty ||
              c == 'M4A' ||
              c == 'MP4' ||
              c == 'M4B' ||
              c == 'M4P' ||
              c == 'UNKNOWN';
          if (isExtensionGuessed) return true;
          if (song.sampleRate == null || song.sampleRate! <= 0) return true;
          return false;
        }).toList();

        final updates = <({
          int songId,
          String path,
          int? sampleRate,
          int? bitDepth,
          int? bitrateKbps,
          String? codec,
          double? loudnessRange
        })>[];

        // Tag reads are platform-channel I/O, not CPU work: overlap a bounded
        // number of them so a large enrichment pass does not cost
        // songs × channel-latency sequentially. Batch/flush semantics are
        // unchanged.
        const maxConcurrentReads = 4;

        Future<void> flushUpdatesIfNeeded({bool force = false}) async {
          if (updates.isEmpty) return;
          if (!force && updates.length < 50) return;
          await _repository.updateAudioQualityBatch(List.of(updates));
          updates.clear();
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }

        Future<void> enrichOne(SongsTableData song) async {
          try {
            final Map<dynamic, dynamic>? tags =
                await channel.invokeMapMethod<dynamic, dynamic>('readTags', {
              'path': song.path,
              'includeArtwork': false,
            });
            if (tags != null) {
              int? sampleRate = _asInt(tags['sampleRate']);
              int? bitDepth = _asInt(tags['bitsPerSample']);
              int? bitrateKbps = _asInt(tags['bitRate']);
              String? codec = (tags['format'] as String?)?.trim();
              final lraVal = (tags['loudnessRange'] as num?)?.toDouble();

              final pathLower = song.path.toLowerCase();
              final isOpus = pathLower.contains('.opus') ||
                  pathLower.contains('.webm') ||
                  pathLower.endsWith('.oga') ||
                  (codec != null && codec.toUpperCase().contains('OPUS'));
              if (isOpus) {
                sampleRate ??= 48000;
                if (sampleRate <= 0) sampleRate = 48000;
                codec ??= 'OPUS';
              }

              final isMp4 = pathLower.endsWith('.m4a') ||
                  pathLower.endsWith('.mp4') ||
                  pathLower.endsWith('.m4b') ||
                  pathLower.endsWith('.m4p') ||
                  pathLower.endsWith('.alac');
              if (isMp4) {
                final mp4Probe = await Mp4BoxParser.probePath(song.path);
                if (mp4Probe.hasAudioTrack) {
                  codec = mp4Probe.codec;
                  if (mp4Probe.sampleRate != null && mp4Probe.sampleRate! > 0) {
                    sampleRate = mp4Probe.sampleRate;
                  }
                  if (mp4Probe.bitDepth != null && mp4Probe.bitDepth! > 0) {
                    bitDepth = mp4Probe.bitDepth;
                  } else if (mp4Probe.isAac) {
                    bitDepth = null;
                  }
                  if (mp4Probe.bitrateKbps != null &&
                      mp4Probe.bitrateKbps! > 0) {
                    bitrateKbps = mp4Probe.bitrateKbps;
                  }
                }
              }

              if ((codec != null && codec.isNotEmpty) ||
                  (sampleRate != null && sampleRate > 0)) {
                updates.add((
                  songId: song.id,
                  path: song.path,
                  sampleRate:
                      sampleRate != null && sampleRate > 0 ? sampleRate : 44100,
                  bitDepth: bitDepth != null && bitDepth > 0 ? bitDepth : null,
                  bitrateKbps: bitrateKbps != null && bitrateKbps > 0
                      ? bitrateKbps
                      : null,
                  codec: (codec != null && codec.isNotEmpty)
                      ? codec
                      : 'UNPROBED_FAILED',
                  loudnessRange: lraVal,
                ));
              } else {
                updates.add((
                  songId: song.id,
                  path: song.path,
                  sampleRate: song.sampleRate,
                  bitDepth: song.bitDepth,
                  bitrateKbps: song.bitrateKbps,
                  codec: 'UNPROBED_FAILED',
                  loudnessRange: song.loudnessRange,
                ));
              }
            } else {
              updates.add((
                songId: song.id,
                path: song.path,
                sampleRate: song.sampleRate,
                bitDepth: song.bitDepth,
                bitrateKbps: song.bitrateKbps,
                codec: 'UNPROBED_FAILED',
                loudnessRange: song.loudnessRange,
              ));
            }
          } catch (e, st) {
            updates.add((
              songId: song.id,
              path: song.path,
              sampleRate: song.sampleRate,
              bitDepth: song.bitDepth,
              bitrateKbps: song.bitrateKbps,
              codec: 'UNPROBED_FAILED',
              loudnessRange: song.loudnessRange,
            ));
            ErrorLogger.log('Failed to enrich audio quality for ${song.path}',
                error: e, stackTrace: st, category: 'MediaScanner');
          }
        }

        for (var i = 0; i < pendingSongs.length; i += maxConcurrentReads) {
          if (_progressController.isClosed) break;
          final end = (i + maxConcurrentReads < pendingSongs.length)
              ? i + maxConcurrentReads
              : pendingSongs.length;
          await Future.wait(pendingSongs.sublist(i, end).map(enrichOne));
          await flushUpdatesIfNeeded();
        }
        await flushUpdatesIfNeeded(force: true);
      } catch (e, st) {
        ErrorLogger.log('Background audio quality enrichment failed',
            error: e, stackTrace: st, category: 'MediaScanner');
      } finally {
        _isEnrichingQuality = false;
      }
    }());
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static int? _parseTagTrackOrDisc(String? raw) {
    if (raw == null) return null;
    final first = raw.split('/').first.trim();
    if (first.isEmpty) return null;
    return int.tryParse(first);
  }

  static int? _parseTagYear(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final direct = int.tryParse(trimmed);
    if (direct != null) return direct;
    final match = RegExp(r'^(\d{4})').firstMatch(trimmed);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }
}

class _ScanMediaInput {
  final List<Map<String, dynamic>> rawSongs;
  final Map<int, String> songGenres;
  final List<String> excludedFolders;
  final int minDurationMs;
  final int minSizeBytes;
  final bool autoHideSystemMedia;
  final String pathSeparator;
  final List<Map<String, dynamic>>? allRawSongsForCounts;

  _ScanMediaInput({
    required this.rawSongs,
    this.songGenres = const {},
    required this.excludedFolders,
    required this.minDurationMs,
    this.minSizeBytes = 0,
    required this.autoHideSystemMedia,
    required this.pathSeparator,
    this.allRawSongsForCounts,
  });
}

class _ScanMediaResult {
  final List<SongsTableCompanion> songs;
  final List<AlbumsTableCompanion> albums;
  final List<ArtistsTableCompanion> artists;
  final Set<int> validSongIds;
  final int nativeDecoderRequiredCount;

  _ScanMediaResult({
    required this.songs,
    required this.albums,
    required this.artists,
    required this.validSongIds,
    this.nativeDecoderRequiredCount = 0,
  });
}

_ScanMediaResult _parseScannedMediaInIsolate(_ScanMediaInput input) {
  final List<SongsTableCompanion> songCompanions = [];
  final Map<int, AlbumsTableCompanion> albumMap = {};
  final Map<int, ArtistsTableCompanion> artistMap = {};
  final Map<int, int> albumSongCounts = {};
  final Map<int, int> albumYears = {};
  final Map<int, int> artistSongCounts = {};
  final Map<int, Set<int>> artistAlbumIds = {};
  final Set<int> validSongIds = {};
  int nativeDecoderRequiredCount = 0;

  int? parseInt(Object? val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '');
  }

  String? parseString(Object? val) {
    if (val == null) return null;
    final str = val.toString().trim();
    return str.isNotEmpty ? str : null;
  }

  for (final raw in input.rawSongs) {
    final id = parseInt(raw['_id']) ?? parseInt(raw['id']) ?? 0;
    if (id <= 0 || validSongIds.contains(id)) continue;

    final duration = parseInt(raw['duration']) ?? 0;
    if (duration < input.minDurationMs) continue;

    final fileSize = parseInt(raw['_size']) ?? parseInt(raw['size']) ?? 0;
    if (input.minSizeBytes > 0 && fileSize < input.minSizeBytes) continue;

    final path = parseString(raw['_data']) ?? parseString(raw['data']) ?? '';
    if (path.isEmpty) {
      continue;
    }
    if (!AudioFormats.isSupportedExtension(path)) {
      // Recognized native-tier formats are counted for an honest diagnostics
      // surface but never indexed as playable songs.
      if (AudioFormats.requiresNativeDecoder(path)) {
        nativeDecoderRequiredCount++;
      }
      continue;
    }

    // Auto-hide system media / messenger voice notes
    if (input.autoHideSystemMedia &&
        MediaScannerService.isSystemIgnoredPath(path)) {
      continue;
    }

    // Honor .nomedia markers: MediaStore usually excludes these, but
    // direct file scans and some OEM ROMs leak them through.
    if (MediaScannerService.isInNomediaDirectory(path)) {
      continue;
    }

    // Skip if within a user-excluded folder (case-insensitive, normalized)
    final normPath = path.replaceAll('\\', '/').toLowerCase();
    final sep = input.pathSeparator;
    if (input.excludedFolders.any((folder) {
      var normFolder = folder.replaceAll('\\', '/').toLowerCase().trim();
      while (normFolder.endsWith('/')) {
        normFolder = normFolder.substring(0, normFolder.length - 1);
      }
      if (normFolder.isEmpty) return false;
      final _ = sep;
      final prefix = '$normFolder/';
      return normPath.startsWith(prefix) || normPath == normFolder;
    })) {
      continue;
    }

    final rawTitle = parseString(raw['title']);
    final title =
        (rawTitle != null && rawTitle.isNotEmpty) ? rawTitle : 'Unknown Song';

    final rawArtist = parseString(raw['artist']);
    final artist =
        (rawArtist != null && rawArtist.isNotEmpty && rawArtist != '<unknown>')
            ? rawArtist
            : 'Unknown Artist';

    final rawAlbum = parseString(raw['album']);
    final album =
        (rawAlbum != null && rawAlbum.isNotEmpty && rawAlbum != '<unknown>')
            ? rawAlbum
            : 'Unknown Album';

    final rawGenre = input.songGenres[id] ?? parseString(raw['genre']);
    final genre =
        (rawGenre != null && rawGenre.isNotEmpty && rawGenre != '<unknown>')
            ? rawGenre
            : null;

    final int? year = parseInt(raw['year']);
    final artistId = parseInt(raw['artist_id']) ?? parseInt(raw['artistId']);
    final albumId = parseInt(raw['album_id']) ?? parseInt(raw['albumId']);
    final uri = parseString(raw['_uri']) ?? parseString(raw['uri']);
    final rawTrack = parseInt(raw['track']);
    int? discNumber =
        parseInt(raw['disc_number']) ?? parseInt(raw['discNumber']);
    int? track = rawTrack;
    if (rawTrack != null && rawTrack >= 1000) {
      discNumber ??= rawTrack ~/ 1000;
      track = rawTrack % 1000;
    }
    final dateAdded = parseInt(raw['date_added']) ?? parseInt(raw['dateAdded']);
    final size = parseInt(raw['_size']) ?? parseInt(raw['size']);

    validSongIds.add(id);

    songCompanions.add(
      SongsTableCompanion(
        id: Value(id),
        title: Value(title),
        artist: Value(artist),
        artistId: Value(artistId),
        album: Value(album),
        albumId: Value(albumId),
        durationMs: Value(duration),
        path: Value(path),
        uri: Value(uri),
        trackNumber: Value(track),
        discNumber: Value(discNumber),
        dateAdded: Value(dateAdded != null
            ? (dateAdded < 10000000000 ? dateAdded * 1000 : dateAdded)
            : null),
        fileSize: Value(size),
        genre: Value(genre),
        year: Value(year),
        codec: const Value.absent(),
      ),
    );

    // Aggregate Albums
    if (albumId != null) {
      albumSongCounts[albumId] = (albumSongCounts[albumId] ?? 0) + 1;
      if (year != null && year > 0 && !albumYears.containsKey(albumId)) {
        albumYears[albumId] = year;
      }
      if (artistId != null) {
        artistAlbumIds.putIfAbsent(artistId, () => <int>{}).add(albumId);
      }
      if (!albumMap.containsKey(albumId)) {
        albumMap[albumId] = AlbumsTableCompanion(
          id: Value(albumId),
          title: Value(album),
          artist: Value(artist),
          artistId: Value(artistId),
          year: year != null && year > 0 ? Value(year) : const Value.absent(),
        );
      } else if (year != null && year > 0 && !albumMap[albumId]!.year.present) {
        albumMap[albumId] = albumMap[albumId]!.copyWith(year: Value(year));
      }
    }

    // Aggregate Artists
    if (artistId != null) {
      artistSongCounts[artistId] = (artistSongCounts[artistId] ?? 0) + 1;
      if (!artistMap.containsKey(artistId)) {
        artistMap[artistId] = ArtistsTableCompanion(
          id: Value(artistId),
          name: Value(artist),
        );
      }
    }
  }

  if (input.allRawSongsForCounts != null) {
    albumSongCounts.clear();
    artistSongCounts.clear();
    final seenIds = <int>{};
    for (final raw in input.allRawSongsForCounts!) {
      final id = parseInt(raw['_id']) ?? parseInt(raw['id']) ?? 0;
      if (id <= 0 || !seenIds.add(id)) continue;
      final duration = parseInt(raw['duration']) ?? 0;
      if (duration < input.minDurationMs) continue;
      final fileSize = parseInt(raw['_size']) ?? parseInt(raw['size']) ?? 0;
      if (input.minSizeBytes > 0 && fileSize < input.minSizeBytes) continue;
      final path = parseString(raw['_data']) ?? parseString(raw['data']) ?? '';
      if (path.isEmpty || !AudioFormats.isSupportedExtension(path)) continue;
      if (input.autoHideSystemMedia &&
          MediaScannerService.isSystemIgnoredPath(path)) {
        continue;
      }
      if (MediaScannerService.isInNomediaDirectory(path)) continue;
      final normPath = path.replaceAll('\\', '/').toLowerCase();
      if (input.excludedFolders.any((folder) {
        var normFolder = folder.replaceAll('\\', '/').toLowerCase().trim();
        while (normFolder.endsWith('/')) {
          normFolder = normFolder.substring(0, normFolder.length - 1);
        }
        if (normFolder.isEmpty) return false;
        return normPath == normFolder || normPath.startsWith('$normFolder/');
      })) {
        continue;
      }
      validSongIds.add(id);
      final albumId = parseInt(raw['album_id']) ?? parseInt(raw['albumId']);
      final artistId = parseInt(raw['artist_id']) ?? parseInt(raw['artistId']);
      final year = parseInt(raw['year']);
      if (albumId != null) {
        albumSongCounts[albumId] = (albumSongCounts[albumId] ?? 0) + 1;
        if (year != null && year > 0 && !albumYears.containsKey(albumId)) {
          albumYears[albumId] = year;
        }
        if (artistId != null) {
          artistAlbumIds.putIfAbsent(artistId, () => <int>{}).add(albumId);
        }
      }
      if (artistId != null) {
        artistSongCounts[artistId] = (artistSongCounts[artistId] ?? 0) + 1;
      }
    }
  }
  final finalAlbums = albumMap.entries.map((e) {
    final yr = albumYears[e.key];
    return e.value.copyWith(
      songCount: Value(albumSongCounts[e.key] ?? 1),
      year: yr != null ? Value(yr) : e.value.year,
    );
  }).toList();

  final finalArtists = artistMap.entries.map((e) {
    return e.value.copyWith(
      songCount: Value(artistSongCounts[e.key] ?? 1),
      albumCount: Value(artistAlbumIds[e.key]?.length ?? 0),
    );
  }).toList();

  return _ScanMediaResult(
    songs: songCompanions,
    albums: finalAlbums,
    artists: finalArtists,
    validSongIds: validSongIds,
    nativeDecoderRequiredCount: nativeDecoderRequiredCount,
  );
}
