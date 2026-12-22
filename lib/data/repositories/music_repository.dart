// lib/data/repositories/music_repository.dart
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:rxdart/rxdart.dart';
import '../../core/constants/audio_formats.dart';
import '../../core/constants/channels.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/cue_parser.dart';
import '../../core/utils/error_logger.dart';
import '../../core/utils/local_delete_guard.dart';
import '../../core/utils/metadata_placeholders.dart';
import '../../domain/models/chapter_info.dart';
import '../../domain/models/genre_item.dart';
import '../../domain/models/year_item.dart';
import '../../domain/models/ytm_track.dart';
import '../../domain/repositories/music_repository_interface.dart';
import '../../core/utils/input_sanitizer.dart';
import '../db/app_database.dart';
import 'song_sort.dart';
import '../services/library_maintenance_service.dart';

part 'music_repository_tags_and_facets.dart';
part 'music_repository_playlists_and_online.dart';
part 'music_repository_scanner_sync.dart';

/// Emits an error value from a watched-result stream. `Stream.handleError`
/// discards its callback's return value, which silently swallowed every
/// database failure in these watch queries.
///
/// Implemented with a controller instead of `transform`: the upstream stream's
/// runtime type is `Stream<Right<...>>`, and Dart reifies `transform`'s type
/// argument, so an `Either` transformer is rejected at runtime even though the
/// widened static type accepts it.
extension ResultStreamRecovery<A, B> on Stream<Either<A, B>> {
  Stream<Either<A, B>> onResultError(
      Either<A, B> Function(Object error, StackTrace stackTrace) mapper) {
    late final StreamController<Either<A, B>> controller;
    StreamSubscription<Either<A, B>>? subscription;
    void start() {
      subscription = listen(
        controller.add,
        onError: (Object error, StackTrace stackTrace) =>
            controller.add(mapper(error, stackTrace)),
        onDone: controller.close,
        cancelOnError: false,
      );
    }

    Future<void> stop() async {
      await subscription?.cancel();
      subscription = null;
    }

    controller = isBroadcast
        ? StreamController<Either<A, B>>.broadcast(
            onListen: start,
            onCancel: stop,
          )
        : StreamController<Either<A, B>>(
            onListen: start,
            onPause: () => subscription?.pause(),
            onResume: () => subscription?.resume(),
            onCancel: stop,
          );
    return controller.stream;
  }
}

@Singleton(as: IMusicRepository)
class MusicRepository
    with
        _MusicRepositoryTagsAndFacets,
        _MusicRepositoryPlaylistsAndOnline,
        _MusicRepositoryScannerSync
    implements IMusicRepository {
  @override
  final AppDatabase _db;

  MusicRepository(this._db);

  /// Escapes LIKE metacharacters (%, _, \) so user input and folder paths
  /// match literally. Use with `escapeChar: r'\'`.
  static String _likeEscape(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  /// Central hidden-folder predicate used by every discovery query (recently
  /// played/added, top played, genres, years, stats and duplicate scans).
  ///
  /// A folder path is prefix-matched with a trailing separator so excluding
  /// `/music/A` never also hides `/music/AB`. The predicate is a no-op when no
  /// folders are excluded.
  @override
  Expression<bool> _notInExcludedFolders(List<String> excludedFolders) {
    Expression<bool> predicate = const Constant(true);
    for (final raw in excludedFolders) {
      final base = raw.replaceAll(RegExp(r'[\\/]+$'), '').trim();
      if (base.isEmpty) continue;
      // Paths on Android use '/', while desktop libraries may use '\'. Apply
      // both prefixes so exclusions behave identically in tests and on device.
      final slashPrefix = _likeEscape('$base/');
      final backslashPrefix = _likeEscape('$base\\');
      predicate = predicate &
          _db.songsTable.path.like('$slashPrefix%', escapeChar: r'\').not() &
          _db.songsTable.path.like('$backslashPrefix%', escapeChar: r'\').not();
    }
    return predicate;
  }

  @override
  void _applyExcludedFolders(
    SimpleSelectStatement<$SongsTableTable, SongsTableData> query,
    List<String> excludedFolders,
  ) {
    if (excludedFolders.isEmpty) return;
    query.where((_) => _notInExcludedFolders(excludedFolders));
  }

  // --- SONGS ---
  @override
  Stream<Result<List<SongsTableData>>> watchAllSongs({
    String sortBy = 'title',
    bool ascending = true,
    int? limit,
    int? offset,
    String? searchQuery,
    List<String> excludedFolders = const [],
  }) {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()));

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final trimmed = searchQuery.trim();
        final useTrigram = shouldUseTrigram(trimmed);
        final ftsQuery =
            useTrigram ? toTrigramFtsQuery(trimmed) : _toFtsQuery(trimmed);

        if (ftsQuery != null && !AppDatabase.ftsRebuildFailed) {
          return _watchSongsFts(
            ftsQuery: ftsQuery,
            sortBy: sortBy,
            ascending: ascending,
            limit: limit ?? 200,
            offset: offset,
            excludedFolders: excludedFolders,
            useTrigram: useTrigram,
          );
        }

        // Fallback when FTS tokenization yields no tokens or FTS failed:
        // Bound the scan (limit to 200 max unless caller provided explicit bound).
        final escaped = _likeEscape(trimmed);
        if (trimmed.length >= 3) {
          final prefixPattern = '$escaped%';
          final containsPattern = '%$escaped%';
          // Prefer prefix search on title (index-friendly idx_songs_title), falling back to contains
          query.where((t) =>
              t.title.like(prefixPattern, escapeChar: r'\') |
              t.title.like(containsPattern, escapeChar: r'\') |
              t.artist.like(containsPattern, escapeChar: r'\') |
              t.album.like(containsPattern, escapeChar: r'\'));
        } else {
          final containsPattern = '%$escaped%';
          query.where((t) =>
              t.title.like(containsPattern, escapeChar: r'\') |
              t.artist.like(containsPattern, escapeChar: r'\') |
              t.album.like(containsPattern, escapeChar: r'\'));
        }
      }

      if (excludedFolders.isNotEmpty) {
        _applyExcludedFolders(query, excludedFolders);
      }

      applySongSort(query, sortBy, ascending);

      final effectiveLimit = limit ??
          (searchQuery != null && searchQuery.trim().isNotEmpty ? 200 : null);
      if (effectiveLimit != null) {
        query.limit(effectiveLimit, offset: offset);
      }

      return query
          .watch()
          .map<Either<AppFailure, List<SongsTableData>>>(
              (songs) => Right<AppFailure, List<SongsTableData>>(songs))
          // Stream.handleError DISCARDS the callback's return value; use the
          // RxDart operator that actually emits the mapped error value.
          .onErrorReturnWith((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch songs', e)));
    } catch (e) {
      return Stream.value(Left(DatabaseFailure('Failed to watch songs', e)));
    }
  }

  /// Sanitizes user input into a safe FTS5 prefix query. Returns null when
  /// the input has no usable token (caller falls back to LIKE).
  // FIX-D01: Sanitize SQLite FTS5 special characters (*, ", ^, -) and escape double quotes
  // P1-1: Unicode-aware tokenization supporting CJK, Cyrillic, Hebrew, Arabic, Latin, etc.
  @visibleForTesting
  static String? toFtsQuery(String input) {
    final cleanInput = input.replaceAll(RegExp(r'["*^\-]'), ' ');
    final tokens = cleanInput
        .toLowerCase()
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((t) => t.isNotEmpty)
        .take(8)
        .map((t) => '"${t.replaceAll('"', '""')}"*')
        .toList();
    if (tokens.isEmpty) return null;
    return tokens.join(' ');
  }

  String? _toFtsQuery(String input) => toFtsQuery(input);

  /// Detects if a query contains CJK characters or is a short substring query
  /// that benefits from the trigram index rather than unicode61 prefix matching.
  static bool shouldUseTrigram(String query) {
    if (!AppDatabase.ftsTrigramSupported) return false;
    final trimmed = query.trim();
    if (trimmed.isEmpty) return false;
    // FTS5 trigram MATCH cannot resolve a query shorter than one trigram;
    // those must fall back to the unicode61 prefix query (or LIKE).
    if (trimmed.length < 3) return false;
    // Check for CJK Ideographs / Hiragana / Katakana / Hangul
    final hasCjk =
        RegExp(r'[\u4E00-\u9FFF\u3040-\u309F\u30A0-\u30FF\uAC00-\uD7AF]')
            .hasMatch(trimmed);
    if (hasCjk) return true;
    return trimmed.length == 3;
  }

  /// Formats query for FTS5 trigram virtual table.
  static String? toTrigramFtsQuery(String input) {
    final clean = input.replaceAll('"', '""').trim();
    if (clean.isEmpty) return null;
    return '"$clean"';
  }

  static String _articleInsensitiveSql(String col) => '(CASE '
      "WHEN SUBSTR($col, 1, 1) IN ('\"', '''', '(', '[', '{', '\u201c', '\u2018') "
      "AND LOWER(SUBSTR($col, 2, 4)) = 'the ' THEN SUBSTR($col, 6) "
      "WHEN SUBSTR($col, 1, 1) IN ('\"', '''', '(', '[', '{', '\u201c', '\u2018') "
      "AND LOWER(SUBSTR($col, 2, 3)) = 'an ' THEN SUBSTR($col, 5) "
      "WHEN SUBSTR($col, 1, 1) IN ('\"', '''', '(', '[', '{', '\u201c', '\u2018') "
      "AND LOWER(SUBSTR($col, 2, 2)) = 'a ' THEN SUBSTR($col, 4) "
      "WHEN LOWER(SUBSTR($col, 1, 4)) = 'the ' THEN SUBSTR($col, 5) "
      "WHEN LOWER(SUBSTR($col, 1, 3)) = 'an ' THEN SUBSTR($col, 4) "
      "WHEN LOWER(SUBSTR($col, 1, 2)) = 'a ' THEN SUBSTR($col, 3) "
      'ELSE $col END) COLLATE NOCASE';

  Stream<Result<List<SongsTableData>>> _watchSongsFts({
    required String ftsQuery,
    required String sortBy,
    required bool ascending,
    required int limit,
    int? offset,
    List<String> excludedFolders = const [],
    bool useTrigram = false,
  }) {
    try {
      final ftsTable = (useTrigram && AppDatabase.ftsTrigramSupported)
          ? 'songs_fts_trigram'
          : 'songs_fts';
      final dir = ascending ? 'ASC' : 'DESC';
      // Mirror applySongSort: article-insensitive + NOCASE on text keys so FTS
      // ordering matches the main songs stream across case and articles.
      final orderExpr = switch (sortBy) {
        'artist' =>
          '${_articleInsensitiveSql('s.artist')} $dir, ${_articleInsensitiveSql('s.title')} $dir, s.id ASC',
        'dateAdded' => 's.date_added $dir, s.id ASC',
        'duration' => 's.duration_ms $dir, s.id ASC',
        'album' =>
          '${_articleInsensitiveSql('s.album')} $dir, ${_articleInsensitiveSql('s.title')} $dir, s.id ASC',
        'playCount' => 's.play_count $dir, s.id ASC',
        'lastPlayed' => 's.last_played $dir, s.id ASC',
        'fileSize' => 's.file_size $dir, s.id ASC',
        'sampleRate' => 's.sample_rate $dir, s.id ASC',
        'year' => 's.year $dir, s.id ASC',
        'title' => '${_articleInsensitiveSql('s.title')} $dir, s.id ASC',
        _ => 's.title COLLATE NOCASE $dir, s.id ASC',
      };
      final buffer = StringBuffer(
        'SELECT s.* FROM songs s '
        'JOIN $ftsTable f ON s.id = f.rowid '
        'WHERE $ftsTable MATCH ? AND s.is_missing = 0 '
        'AND s.source = ? '
        "AND s.path NOT LIKE 'ytmusic://%' "
        'AND (s.cue_file IS NULL OR s.cue_start_ms IS NOT NULL) ',
      );
      final vars = <Variable>[
        Variable.withString(ftsQuery),
        Variable.withString(SongSource.local),
      ];
      for (final raw in excludedFolders) {
        final base = raw.replaceAll(RegExp(r'[\\/]+$'), '').trim();
        if (base.isEmpty) continue;
        final slashPrefix = _likeEscape('$base/');
        final backslashPrefix = _likeEscape('$base\\');
        buffer.write(
          r"AND s.path NOT LIKE ? ESCAPE '\' "
          r"AND s.path NOT LIKE ? ESCAPE '\' ",
        );
        vars.add(Variable.withString('$slashPrefix%'));
        vars.add(Variable.withString('$backslashPrefix%'));
      }
      buffer.write('ORDER BY $orderExpr LIMIT ? ');
      vars.add(Variable.withInt(limit));
      if (offset != null) {
        buffer.write('OFFSET ?');
        vars.add(Variable.withInt(offset));
      }
      return _db
          .customSelect(buffer.toString(),
              variables: vars, readsFrom: {_db.songsTable})
          .watch()
          .asyncMap<Either<AppFailure, List<SongsTableData>>>((rows) async {
            final songs = await Future.wait(
                rows.map((r) => _db.songsTable.mapFromRow(r)));
            return Right<AppFailure, List<SongsTableData>>(songs);
          })
          .onErrorReturnWith((e, st) {
            // Missing/corrupt FTS (failed migration rebuild or a damaged
            // index): attempt a bounded repair, then report. The next watch
            // re-subscribes onto the rebuilt index. repairFtsIndex caps its
            // own attempts per session, so this cannot loop.
            AppDatabase.ftsRebuildFailed = true;
            unawaited(_db.repairFtsIndex());
            return Left<AppFailure, List<SongsTableData>>(
                DatabaseFailure('Failed to watch songs (FTS)', e));
          });
    } catch (e) {
      return Stream.value(Left(DatabaseFailure('Failed to watch songs', e)));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getAllSongs({
    String sortBy = 'title',
    bool ascending = true,
    int? limit,
    int? offset,
    List<String> excludedFolders = const [],
  }) async {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()));
      _applyExcludedFolders(query, excludedFolders);
      applySongSort(query, sortBy, ascending);
      if (limit != null) {
        query.limit(limit, offset: offset);
      }
      final songs = await query.get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch songs from database', e));
    }
  }

  @override
  Future<Result<List<FolderSongEntry>>> getLocalSongEntries() async {
    try {
      final query = _db.selectOnly(_db.songsTable)
        ..addColumns([
          _db.songsTable.id,
          _db.songsTable.albumId,
          _db.songsTable.path,
          _db.songsTable.artworkUri,
          _db.songsTable.remoteArtworkUrl,
        ])
        ..where(_db.songsTable.isMissing.equals(false) &
            _db.songsTable.source.equals(SongSource.local) &
            _db.songsTable.path.like('ytmusic://%').not() &
            (_db.songsTable.cueFile.isNull() |
                _db.songsTable.cueStartMs.isNotNull()));
      final rows = await query.get();
      final entries = rows
          .map((r) {
            final path = r.read(_db.songsTable.path);
            final id = r.read(_db.songsTable.id);
            if (path == null || id == null) return null;
            return FolderSongEntry(
              path: path,
              id: id,
              albumId: r.read(_db.songsTable.albumId),
              artworkUri: r.read(_db.songsTable.artworkUri),
              remoteArtworkUrl: r.read(_db.songsTable.remoteArtworkUrl),
            );
          })
          .whereType<FolderSongEntry>()
          .toList();
      return Right(entries);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch folder song entries', e));
    }
  }

  @override
  Future<Result<List<String>>> getLocalSongPaths() async {
    try {
      // CUE virtual tracks share their container's path — excluding them
      // here dedupes the path list (callers diff by file, not by chapter).
      final query = _db.selectOnly(_db.songsTable)
        ..addColumns([_db.songsTable.path])
        ..where(_db.songsTable.isMissing.equals(false) &
            _db.songsTable.source.equals(SongSource.local) &
            _db.songsTable.path.like('ytmusic://%').not() &
            _db.songsTable.cueStartMs.isNull());
      final rows = await query.get();
      final paths = rows
          .map((r) => r.read(_db.songsTable.path))
          .whereType<String>()
          .toList();
      return Right(paths);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch song paths', e));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchSongsInFolder(String folderPath) {
    try {
      final target = _normalizeDirPath(folderPath);
      // Push the prefix into SQL so the watch doesn't re-emit the whole
      // library on every change; the Dart parent-dir check below stays as
      // the exact tiebreak (separator/case normalization). LIKE is
      // case-insensitive (PRAGMA case_sensitive_like=OFF); match both
      // separator styles and escape metacharacters.
      final slashPrefix = target.endsWith('/') ? target : '$target/';
      final backPrefix = slashPrefix.replaceAll('/', r'\');
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.path.like('${_likeEscape(slashPrefix)}%', escapeChar: r'\') |
                t.path.like('${_likeEscape(backPrefix)}%', escapeChar: r'\') |
                t.path.like('${_likeEscape(target)}%', escapeChar: r'\')) &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        ..orderBy([
          (t) => OrderingTerm(expression: articleInsensitive(t.title)),
          (t) => OrderingTerm.asc(t.id),
        ]);
      return query.watch().map((songs) {
        final filtered = songs
            .where((s) => _normalizeDirPath(_parentDirPath(s.path)) == target)
            .toList();
        return Right<AppFailure, List<SongsTableData>>(filtered);
      }).onResultError((error, stackTrace) =>
          Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch folder songs', error)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch folder songs', e)));
    }
  }

  @override
  Future<Result<SongsTableData?>> getSongById(int id) async {
    try {
      final song = await (_db.select(_db.songsTable)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      return Right(song);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch song by id', e));
    }
  }

  @override
  Future<Result<SongsTableData?>> getSongByPath(String path) async {
    try {
      final song = await (_db.select(_db.songsTable)
            ..where((t) => t.path.lower().equals(path.toLowerCase()))
            ..orderBy([
              (t) => OrderingTerm(
                  expression: t.cueStartMs, nulls: NullsOrder.first)
            ])
            ..limit(1))
          .getSingleOrNull();
      return Right(song);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch song by path', e));
    }
  }

  @override
  Future<Result<SongsTableData?>> getSongByUri(String uri) async {
    try {
      final song = await (_db.select(_db.songsTable)
            ..where((t) => t.uri.equals(uri) | t.path.equals(uri))
            ..orderBy([
              (t) => OrderingTerm(
                  expression: t.cueStartMs, nulls: NullsOrder.first)
            ])
            ..limit(1))
          .getSingleOrNull();
      return Right(song);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch song by uri', e));
    }
  }

  @override
  Future<Result<SongsTableData?>> getSongByRemoteId(String remoteId) async {
    if (remoteId.isEmpty) return const Right(null);
    try {
      final song = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.remoteId.equals(remoteId) &
                t.source.equals(SongSource.local) &
                t.isMissing.equals(false))
            ..limit(1))
          .getSingleOrNull();
      return Right(song);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch song by remoteId', e));
    }
  }

  @override
  Future<Result<SongsTableData?>> findMatchingLocalSong(
      {String? remoteId, String? title, String? artist}) async {
    try {
      // 1. Try matching by remoteId first
      if (remoteId != null && remoteId.isNotEmpty) {
        final byRemoteId = await (_db.select(_db.songsTable)
              ..where((t) =>
                  t.remoteId.equals(remoteId) &
                  (t.source.equals(SongSource.local) |
                      t.isDownloaded.equals(true)) &
                  t.path.equals('').not() &
                  t.path.like('ytmusic://%').not() &
                  t.isMissing.equals(false))
              ..limit(1))
            .getSingleOrNull();
        if (byRemoteId != null) return Right(byRemoteId);
      }

      // 2. Try matching by title & artist on local rows
      if (title != null &&
          title.trim().isNotEmpty &&
          artist != null &&
          artist.trim().isNotEmpty) {
        final byMeta = await (_db.select(_db.songsTable)
              ..where((t) =>
                  (t.source.equals(SongSource.local) |
                      t.isDownloaded.equals(true)) &
                  t.path.equals('').not() &
                  t.path.like('ytmusic://%').not() &
                  t.isMissing.equals(false) &
                  t.title.lower().equals(title.trim().toLowerCase()) &
                  t.artist.lower().equals(artist.trim().toLowerCase()))
              ..limit(1))
            .getSingleOrNull();
        if (byMeta != null) return Right(byMeta);
      }

      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to find matching local song', e));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getSongsByIds(List<int> ids) async {
    if (ids.isEmpty) return const Right([]);
    try {
      const chunkSize = 500;
      final uniqueIds = ids.toSet().toList(growable: false);
      final byId = <int, SongsTableData>{};
      for (var i = 0; i < uniqueIds.length; i += chunkSize) {
        final chunk =
            uniqueIds.sublist(i, min(i + chunkSize, uniqueIds.length));
        final rows = await (_db.select(_db.songsTable)
              ..where((t) => t.id.isIn(chunk)))
            .get();
        for (final row in rows) {
          byId[row.id] = row;
        }
      }
      final ordered = <SongsTableData>[
        for (final id in ids)
          if (byId.containsKey(id)) byId[id]!,
      ];
      return Right(ordered);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch songs by ids', e));
    }
  }

  /// All downloaded rows, independent of the paginated 500-row library window.
  ///
  /// Candidates are rows flagged [SongsTable.isDownloaded] or legacy local
  /// rows that kept a YouTube [SongsTable.remoteId]. The caller still applies
  /// the shared `isDownloadedOnlineTrack` classifier, so the two definitions
  /// cannot drift.
  @override
  Stream<Result<List<SongsTableData>>> watchDownloadedSongs({
    List<String> excludedFolders = const [],
  }) {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.path.equals('').not() &
            t.path.like('ytmusic://%').not() &
            (t.isDownloaded.equals(true) |
                (t.source.equals(SongSource.local) &
                    t.remoteId.isNotNull() &
                    t.remoteId.equals('').not())))
        ..orderBy([
          (t) => OrderingTerm(expression: t.title),
          (t) => OrderingTerm(expression: t.id),
        ]);
      _applyExcludedFolders(query, excludedFolders);
      return query
          .watch()
          .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch downloaded songs', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch downloaded songs', e)));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchFavorites() {
    try {
      return (_db.select(_db.songsTable)
            ..where((t) =>
                t.isFavorite.equals(true) &
                (t.cueFile.isNull() | t.cueStartMs.isNotNull()) &
                (t.isMissing.equals(false) |
                    t.source.equals(SongSource.youtube) |
                    t.remoteId.isNotNull()))
            ..orderBy([(t) => OrderingTerm(expression: t.title)]))
          .watch()
          .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch favorites', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch favorites', e)));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getFavorites() async {
    try {
      final songs = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.isFavorite.equals(true) &
                (t.cueFile.isNull() | t.cueStartMs.isNotNull()) &
                (t.isMissing.equals(false) |
                    t.source.equals(SongSource.youtube) |
                    t.remoteId.isNotNull()))
            ..orderBy([(t) => OrderingTerm(expression: t.title)]))
          .get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch favorites', e));
    }
  }

  @override
  Future<Result<int>> importOnlineTracksAsFavorites(
      List<YtmTrack> tracks) async {
    if (tracks.isEmpty) return const Right(0);
    try {
      // Single transaction: atomic import (no partial state on failure) and
      // batched SELECT / UPDATE / INSERT statements instead of 2N round-trips.
      final count = await _db.transaction(() async {
        const chunkSize = 400;
        final existingByRemoteId = <String, int>{};
        final videoIds = tracks
            .map((t) => t.videoId)
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList(growable: false);
        for (var i = 0; i < videoIds.length; i += chunkSize) {
          final chunk =
              videoIds.sublist(i, (i + chunkSize).clamp(0, videoIds.length));
          final rows = await (_db.select(_db.songsTable)
                ..where((t) => t.remoteId.isIn(chunk)))
              .get();
          for (final row in rows) {
            final rId = row.remoteId;
            if (rId != null) {
              existingByRemoteId.putIfAbsent(rId, () => row.id);
            }
          }
        }

        final takenIds = <int>{...existingByRemoteId.values};
        final songDataList =
            tracks.map((t) => t.toSongData()).toList(growable: false);
        final preferredIds =
            songDataList.map((s) => s.id).toSet().toList(growable: false);
        for (var i = 0; i < preferredIds.length; i += chunkSize) {
          final chunk = preferredIds.sublist(
              i, (i + chunkSize).clamp(0, preferredIds.length));
          final rows = await (_db.selectOnly(_db.songsTable)
                ..addColumns([_db.songsTable.id])
                ..where(_db.songsTable.id.isIn(chunk)))
              .get();
          for (final row in rows) {
            final id = row.read(_db.songsTable.id);
            if (id != null) takenIds.add(id);
          }
        }

        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final idsToMarkFavorite = <int>{};
        final toInsert = <SongsTableCompanion>[];
        var n = 0;

        for (var i = 0; i < tracks.length; i++) {
          final track = tracks[i];
          final songData = songDataList[i];
          final existingId = existingByRemoteId[track.videoId];

          if (existingId != null) {
            idsToMarkFavorite.add(existingId);
            n++;
          } else {
            // The deterministic negative id is only 62 bits of the video hash,
            // so a collision with an unrelated row (a local file, a CUE virtual
            // track, or another video) is possible. Never clobber it: allocate
            // the next free id in the online id space instead.
            final int id;
            if (!takenIds.contains(songData.id)) {
              id = songData.id;
              takenIds.add(id);
            } else {
              id = await _resolveFreeSongId(songData.id, takenIds: takenIds);
              takenIds.add(id);
            }
            existingByRemoteId[track.videoId] = id;
            toInsert.add(
              SongsTableCompanion(
                id: Value(id),
                title: Value(songData.title),
                artist: Value(songData.artist),
                album: Value(songData.album),
                durationMs: Value(songData.durationMs),
                path: Value(songData.path),
                source: const Value(SongSource.youtube),
                remoteId: Value(track.videoId),
                remoteArtworkUrl: Value(track.artworkUrl),
                isFavorite: const Value(true),
                isMissing: const Value(false),
                dateAdded: Value(nowMs),
              ),
            );
            n++;
          }
        }

        if (idsToMarkFavorite.isNotEmpty) {
          final favList = idsToMarkFavorite.toList(growable: false);
          for (var i = 0; i < favList.length; i += chunkSize) {
            final chunk =
                favList.sublist(i, (i + chunkSize).clamp(0, favList.length));
            await (_db.update(_db.songsTable)..where((t) => t.id.isIn(chunk)))
                .write(const SongsTableCompanion(
              isFavorite: Value(true),
              isMissing: Value(false),
            ));
          }
        }

        if (toInsert.isNotEmpty) {
          await _db.batch((b) {
            b.insertAll(
              _db.songsTable,
              toInsert,
              mode: InsertMode.insertOrReplace,
            );
          });
        }

        return n;
      });
      return Right(count);
    } catch (e) {
      return Left(
          DatabaseFailure('Failed to import online tracks as favorites', e));
    }
  }

  /// Returns [preferred] when no row owns that id, otherwise walks the online
  /// (negative) id space in batched blocks until a free slot is found. Keeps
  /// the deterministic id for the common case while guaranteeing an insert
  /// never overwrites an unrelated song on a hash collision. Must be called
  /// inside the import transaction so earlier inserts in the same batch are
  /// visible.
  Future<int> _resolveFreeSongId(int preferred, {Set<int>? takenIds}) async {
    const blockSize = 64;
    final step = preferred < 0 ? -1 : 1;
    final base = preferred;
    for (var offset = 0; offset < 4096; offset += blockSize) {
      final candidates = <int>[];
      for (var j = 0; j < blockSize && (offset + j) < 4096; j++) {
        final c = base + (offset + j) * step;
        if (takenIds == null || !takenIds.contains(c)) {
          candidates.add(c);
        }
      }
      if (candidates.isEmpty) continue;
      final rows = await (_db.selectOnly(_db.songsTable)
            ..addColumns([_db.songsTable.id])
            ..where(_db.songsTable.id.isIn(candidates)))
          .get();
      final dbTaken = <int>{
        for (final r in rows)
          if (r.read(_db.songsTable.id) != null) r.read(_db.songsTable.id)!,
      };
      if (takenIds != null) takenIds.addAll(dbTaken);
      for (final c in candidates) {
        if (!dbTaken.contains(c)) return c;
      }
    }
    // Pathological fallback: a time-derived magnitude cannot equal a
    // video-hash id in practice, and still lives in the negative id space.
    var fallback =
        -(DateTime.now().microsecondsSinceEpoch & 0x3FFFFFFFFFFFFFFF);
    while (takenIds != null && takenIds.contains(fallback)) {
      fallback -= 1;
    }
    return fallback;
  }

  @override
  Future<Result<int>> ensureSongPersisted(SongsTableData song) async {
    try {
      final resolvedId = await _db.transaction<int?>(() async {
        final byId = await (_db.select(_db.songsTable)
              ..where((t) => t.id.equals(song.id))
              ..limit(1))
            .getSingleOrNull();
        if (byId != null) return byId.id;

        // A downloaded track keeps its remote id on the scanned local row, so
        // prefer that over inserting a second sentinel row for the same video.
        final remoteId = song.remoteId;
        if (remoteId != null && remoteId.isNotEmpty) {
          final byRemoteId = await (_db.select(_db.songsTable)
                ..where((t) =>
                    t.remoteId.equals(remoteId) & t.isMissing.equals(false))
                ..orderBy([
                  (t) => OrderingTerm(
                      expression: t.dateAdded, mode: OrderingMode.desc)
                ])
                ..limit(1))
              .getSingleOrNull();
          if (byRemoteId != null) return byRemoteId.id;
        }

        final isOnline = song.source == SongSource.youtube ||
            song.path.startsWith('ytmusic://');
        if (!isOnline) {
          // Stale local object (e.g. a rescan replaced its row): find the
          // current row instead of failing the playlist write.
          if (song.path.isNotEmpty) {
            final byPath = await (_db.select(_db.songsTable)
                  ..where((t) =>
                      t.path.lower().equals(song.path.toLowerCase()) &
                      (song.cueStartMs == null
                          ? t.cueStartMs.isNull()
                          : t.cueStartMs.equals(song.cueStartMs!)))
                  ..limit(1))
                .getSingleOrNull();
            if (byPath != null) return byPath.id;
          }
          return null;
        }

        // YouTube search results exist only in memory until something (favorite,
        // download, playlist) persists them. playlist_entries.song_id is an FK,
        // so the row must exist before the membership insert.
        final id = await _resolveFreeSongId(song.id);
        await _db.into(_db.songsTable).insert(
              SongsTableCompanion(
                id: Value(id),
                title: Value(song.title),
                artist: Value(song.artist),
                album: Value(song.album),
                durationMs: Value(song.durationMs),
                path: Value(song.path),
                source: const Value(SongSource.youtube),
                remoteId: Value(remoteId),
                remoteArtworkUrl: Value(song.remoteArtworkUrl),
                isFavorite: const Value(false),
                isMissing: const Value(false),
                dateAdded: Value(DateTime.now().millisecondsSinceEpoch),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        return id;
      });
      if (resolvedId == null) {
        return const Left(
            DatabaseFailure('This song is no longer in your library'));
      }
      return Right(resolvedId);
    } catch (e) {
      return Left(DatabaseFailure('Failed to add song to playlist', e));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchRecentlyPlayed({
    int limit = 20,
    List<String> excludedFolders = const [],
  }) {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.lastPlayed.isNotNull() &
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        ..orderBy([
          (t) =>
              OrderingTerm(expression: t.lastPlayed, mode: OrderingMode.desc),
          // Deterministic tie-breaker so the stream and the one-shot
          // [getRecentlyPlayed] snapshot agree on the order.
          (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
        ])
        ..limit(limit);
      _applyExcludedFolders(query, excludedFolders);
      return query
          .watch()
          .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch recently played', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch recently played', e)));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getRecentlyPlayed({
    int limit = 20,
    List<String> excludedFolders = const [],
  }) async {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.lastPlayed.isNotNull() &
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        ..orderBy([
          (t) =>
              OrderingTerm(expression: t.lastPlayed, mode: OrderingMode.desc),
          // Must stay in sync with [watchRecentlyPlayed] so a queue built
          // from this one-shot snapshot matches the displayed order.
          (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
        ])
        ..limit(limit);
      _applyExcludedFolders(query, excludedFolders);
      final songs = await query.get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch recently played songs', e));
    }
  }

  @override
  Future<Result<void>> clearRecentlyPlayed() async {
    try {
      await (_db.update(_db.songsTable)..where((t) => t.lastPlayed.isNotNull()))
          .write(const SongsTableCompanion(lastPlayed: Value(null)));
      return const Right(null);
    } catch (e) {
      return Left(
          DatabaseFailure('Failed to clear recently played history', e));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchRecentlyAdded({
    int? limit = 20,
    List<String> excludedFolders = const [],
  }) {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        // `dateAdded` collides for bulk-scanned files (same second), so `id`
        // breaks ties deterministically and keeps the stream and the one-shot
        // [getRecentlyAdded] in the same order.
        ..orderBy([
          (t) => OrderingTerm(expression: t.dateAdded, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
        ]);
      if (limit != null) {
        query.limit(limit);
      }
      _applyExcludedFolders(query, excludedFolders);
      return query
          .watch()
          .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch recently added', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch recently added', e)));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getRecentlyAdded({
    int? limit = 20,
    List<String> excludedFolders = const [],
  }) async {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        // Must stay in sync with [watchRecentlyAdded] so a queue built from
        // this one-shot snapshot matches the displayed section order.
        ..orderBy([
          (t) => OrderingTerm(expression: t.dateAdded, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
        ]);
      if (limit != null) {
        query.limit(limit);
      }
      _applyExcludedFolders(query, excludedFolders);
      final songs = await query.get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch recently added songs', e));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchTopPlayed({
    int limit = 30,
    List<String> excludedFolders = const [],
  }) {
    try {
      final query = _db.select(_db.songsTable)
        ..where((t) =>
            t.playCount.isBiggerThanValue(0) &
            t.isMissing.equals(false) &
            t.source.equals(SongSource.local) &
            t.path.like('ytmusic://%').not() &
            (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
        ..orderBy([
          (t) => OrderingTerm(expression: t.playCount, mode: OrderingMode.desc)
        ])
        ..limit(limit);
      _applyExcludedFolders(query, excludedFolders);
      return query
          .watch()
          .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch top played', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch top played', e)));
    }
  }

  int? _lastRecordedSongId;
  DateTime? _lastRecordedTime;

  @override
  Future<Result<bool>> toggleFavorite(int songId) async {
    try {
      final updatedVal = await _db.transaction(() async {
        final song = await (_db.select(_db.songsTable)
              ..where((t) => t.id.equals(songId)))
            .getSingleOrNull();
        if (song == null) return null;
        final nextVal = !song.isFavorite;
        await (_db.update(_db.songsTable)..where((t) => t.id.equals(songId)))
            .write(SongsTableCompanion(isFavorite: Value(nextVal)));
        return nextVal;
      });
      if (updatedVal != null) {
        return Right(updatedVal);
      }
      return const Left(DatabaseFailure('Song not found'));
    } catch (e) {
      return Left(DatabaseFailure('Failed to toggle favorite', e));
    }
  }

  @override
  Future<Result<void>> recordPlayHistory(int songId,
      {bool completed = false}) async {
    if (songId == 0) {
      return const Right(null);
    }
    try {
      final now = DateTime.now();
      if (_lastRecordedSongId == songId &&
          _lastRecordedTime != null &&
          now.difference(_lastRecordedTime!).inMilliseconds < 1500) {
        return const Right(null);
      }
      _lastRecordedSongId = songId;
      _lastRecordedTime = now;
      final nowMs = now.millisecondsSinceEpoch;
      await _db.transaction(() async {
        final song = await (_db.select(_db.songsTable)
              ..where((t) => t.id.equals(songId)))
            .getSingleOrNull();
        if (song != null) {
          // Atomic increment: the old read-modify-write lost increments when
          // two tracks advanced close together.
          await _db.customStatement(
            'UPDATE songs SET play_count = play_count + 1, last_played = ? WHERE id = ?;',
            [nowMs, songId],
          );
          await _db.into(_db.playHistoryTable).insert(
                PlayHistoryTableCompanion.insert(
                  songId: songId,
                  completed: Value(completed),
                ),
              );
          await _db.customStatement(
            'DELETE FROM play_history WHERE id NOT IN ('
            'SELECT id FROM play_history ORDER BY played_at DESC LIMIT 500'
            ');',
          );
        }
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to record play history', e));
    }
  }

  @override
  Future<Result<void>> updateLastPosition(int songId, int positionMs) async {
    try {
      await (_db.update(_db.songsTable)..where((t) => t.id.equals(songId)))
          .write(
        SongsTableCompanion(lastPositionMs: Value(positionMs)),
      );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to update last position', e));
    }
  }

  // --- ALBUMS ---
  @override
  Stream<Result<List<AlbumsTableData>>> watchAlbums() {
    try {
      return _db.select(_db.excludedFoldersTable).watch().switchMap((rows) {
        final excluded = rows.map((r) => r.folderPath).toList(growable: false);
        if (excluded.isEmpty) {
          return (_db.select(_db.albumsTable)
                ..where((t) => t.songCount.isBiggerThanValue(0))
                ..orderBy(albumSortOrder()))
              .watch()
              .map((albums) => Right<AppFailure, List<AlbumsTableData>>(albums))
              .onResultError((e, st) => Left<AppFailure, List<AlbumsTableData>>(
                  DatabaseFailure('Failed to watch albums', e)));
        }
        final nonExcludedAlbumIds = _db.selectOnly(_db.songsTable)
          ..addColumns([_db.songsTable.albumId])
          ..where(_db.songsTable.albumId.isNotNull() &
              _db.songsTable.isMissing.equals(false) &
              _db.songsTable.source.equals(SongSource.local) &
              _db.songsTable.path.like('ytmusic://%').not() &
              (_db.songsTable.cueFile.isNull() |
                  _db.songsTable.cueStartMs.isNotNull()) &
              _notInExcludedFolders(excluded));
        return (_db.select(_db.albumsTable)
              ..where((t) =>
                  t.songCount.isBiggerThanValue(0) &
                  t.id.isInQuery(nonExcludedAlbumIds))
              ..orderBy(albumSortOrder()))
            .watch()
            .map((albums) => Right<AppFailure, List<AlbumsTableData>>(albums))
            .onResultError((e, st) => Left<AppFailure, List<AlbumsTableData>>(
                DatabaseFailure('Failed to watch albums', e)));
      }).onResultError((e, st) => Left<AppFailure, List<AlbumsTableData>>(
          DatabaseFailure('Failed to watch albums', e)));
    } catch (e) {
      return Stream.value(Left(DatabaseFailure('Failed to watch albums', e)));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchAlbumSongs(int albumId) {
    try {
      return _db.select(_db.excludedFoldersTable).watch().switchMap((rows) {
        final excluded = rows.map((r) => r.folderPath).toList(growable: false);
        final query = _db.select(_db.songsTable)
          ..where((t) =>
              t.albumId.equals(albumId) &
              t.isMissing.equals(false) &
              t.source.equals(SongSource.local) &
              t.path.like('ytmusic://%').not() &
              (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.discNumber, mode: OrderingMode.asc),
            (t) =>
                OrderingTerm(expression: t.trackNumber, mode: OrderingMode.asc),
            (t) => OrderingTerm(expression: articleInsensitive(t.title)),
            (t) => OrderingTerm.asc(t.id),
          ]);
        _applyExcludedFolders(query, excluded);
        return query
            .watch()
            .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
            .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
                DatabaseFailure('Failed to watch album songs', e)));
      }).onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
          DatabaseFailure('Failed to watch album songs', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch album songs', e)));
    }
  }

  @override
  Future<Result<List<AlbumsTableData>>> getAlbums() async {
    try {
      final albums = await (_db.select(_db.albumsTable)
            ..where((t) => t.songCount.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm(expression: t.title)]))
          .get();
      return Right(albums);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch albums', e));
    }
  }

  @override
  Future<Result<AlbumsTableData?>> getAlbumById(int albumId) async {
    try {
      final album = await (_db.select(_db.albumsTable)
            ..where((t) => t.id.equals(albumId)))
          .getSingleOrNull();
      return Right(album);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch album by id', e));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getAlbumSongs(int albumId) async {
    try {
      final songs = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.albumId.equals(albumId) &
                t.isMissing.equals(false) &
                t.source.equals(SongSource.local) &
                t.path.like('ytmusic://%').not() &
                (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
            ..orderBy([
              (t) => OrderingTerm(
                  expression: t.discNumber, mode: OrderingMode.asc),
              (t) => OrderingTerm(
                  expression: t.trackNumber, mode: OrderingMode.asc),
            ]))
          .get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch album songs', e));
    }
  }

  @override
  Future<Result<void>> updateAlbumArtwork(
      int albumId, String artworkUrl) async {
    try {
      await (_db.update(_db.albumsTable)..where((t) => t.id.equals(albumId)))
          .write(AlbumsTableCompanion(artworkUri: Value(artworkUrl)));
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to update album artwork', e));
    }
  }

  // --- ARTISTS ---
  @override
  Stream<Result<List<ArtistsTableData>>> watchArtists() {
    try {
      return (_db.select(_db.artistsTable)
            ..where((t) => t.songCount.isBiggerThanValue(0))
            ..orderBy(artistSortOrder()))
          .watch()
          .map((artists) => Right<AppFailure, List<ArtistsTableData>>(artists))
          .onResultError((e, st) => Left<AppFailure, List<ArtistsTableData>>(
              DatabaseFailure('Failed to watch artists', e)));
    } catch (e) {
      return Stream.value(Left(DatabaseFailure('Failed to watch artists', e)));
    }
  }

  @override
  Stream<Result<List<SongsTableData>>> watchArtistSongs(int artistId) {
    try {
      return _db.select(_db.excludedFoldersTable).watch().switchMap((rows) {
        final excluded = rows.map((r) => r.folderPath).toList(growable: false);
        final query = _db.select(_db.songsTable)
          ..where((t) =>
              t.artistId.equals(artistId) &
              t.isMissing.equals(false) &
              t.source.equals(SongSource.local) &
              t.path.like('ytmusic://%').not() &
              (t.cueFile.isNull() | t.cueStartMs.isNotNull()))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.playCount, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.title.collate(Collate.noCase)),
            (t) => OrderingTerm.asc(t.id),
          ]);
        _applyExcludedFolders(query, excluded);
        return query
            .watch()
            .map((songs) => Right<AppFailure, List<SongsTableData>>(songs))
            .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
                DatabaseFailure('Failed to watch artist songs', e)));
      }).onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
          DatabaseFailure('Failed to watch artist songs', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch artist songs', e)));
    }
  }

  @override
  Future<Result<List<ArtistsTableData>>> getArtists() async {
    try {
      final artists = await (_db.select(_db.artistsTable)
            ..where((t) => t.songCount.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm(expression: t.name)]))
          .get();
      return Right(artists);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch artists', e));
    }
  }

  @override
  Future<Result<ArtistsTableData?>> getArtistById(int artistId) async {
    try {
      final artist = await (_db.select(_db.artistsTable)
            ..where((t) => t.id.equals(artistId)))
          .getSingleOrNull();
      return Right(artist);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch artist by id', e));
    }
  }

  @override
  Future<Result<List<SongsTableData>>> getArtistSongs(int artistId) async {
    try {
      final songs = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.artistId.equals(artistId) &
                t.isMissing.equals(false) &
                t.source.equals(SongSource.local) &
                t.path.like('ytmusic://%').not() &
                (t.cueFile.isNull() | t.cueStartMs.isNotNull())))
          .get();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch artist songs', e));
    }
  }

  @override
  Stream<Result<List<AlbumsTableData>>> watchArtistAlbums(int artistId) {
    try {
      return (_db.select(_db.albumsTable)
            ..where((t) =>
                t.artistId.equals(artistId) & t.songCount.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm(expression: t.title)]))
          .watch()
          .map((albums) => Right<AppFailure, List<AlbumsTableData>>(albums))
          .onResultError((e, st) => Left<AppFailure, List<AlbumsTableData>>(
              DatabaseFailure('Failed to watch artist albums', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch artist albums', e)));
    }
  }

  // --- CUE VIRTUAL IDS & EXPANSION (STATIC API) ---
  static int cueVirtualSongId(String path, int trackIndex) {
    var hash = 0xcbf29ce484222325; // FNV-1a 64-bit offset basis
    for (final unit in '${path.toLowerCase()}#$trackIndex'.codeUnits) {
      hash ^= unit;
      hash *= 0x100000001b3; // Dart wraps on overflow
    }
    final magnitude = hash & 0x3FFFFFFFFFFFFFFF;
    return -(magnitude == 0 ? 1 : magnitude);
  }

  static String _siblingCuePath(String audioPath) {
    final lastDot = audioPath.lastIndexOf('.');
    if (lastDot <= 0) return '';
    return '${audioPath.substring(0, lastDot)}.cue';
  }

  /// Paths already probed for an embedded CUE sheet with nothing found.
  /// Negative-only and process-lifetime: every rescan must not re-open every
  /// FLAC/WAV just to rediscover there is no embedded sheet. A file that gains
  /// an embedded cue mid-process is picked up on the next app start.
  static final Set<String> _embeddedCueMisses = {};
  static const int _embeddedCueMissCacheMax = 20000;

  /// Test seam: number of embedded-cue probes actually attempted.
  @visibleForTesting
  static int embeddedCueProbeCount = 0;

  /// Cache of container path -> cue content hash to skip re-parsing unchanged cue sheets.
  static final Map<String, int> _cueContentHashCache = {};
  static const int _cueContentHashCacheMax = 20000;

  /// Bounded write-through for [_cueContentHashCache]. Without the trim this
  /// static map lives for the whole process and grows with every CUE-backed
  /// container ever seen.
  static void _rememberCueContentHash(String path, int hash) {
    if (!_cueContentHashCache.containsKey(path) &&
        _cueContentHashCache.length >= _cueContentHashCacheMax) {
      final toRemove = (_cueContentHashCacheMax * 0.25).toInt();
      for (final key in _cueContentHashCache.keys.take(toRemove).toList()) {
        _cueContentHashCache.remove(key);
      }
    }
    _cueContentHashCache[path] = hash;
  }

  @visibleForTesting
  static void resetEmbeddedCueProbeState() {
    _embeddedCueMisses.clear();
    _cueContentHashCache.clear();
    embeddedCueProbeCount = 0;
  }

  static void _rememberEmbeddedCueMiss(String path) {
    if (_embeddedCueMisses.length >= _embeddedCueMissCacheMax) {
      final toRemove = (_embeddedCueMissCacheMax * 0.25).toInt();
      for (final key in _embeddedCueMisses.take(toRemove).toList()) {
        _embeddedCueMisses.remove(key);
      }
    }
    _embeddedCueMisses.add(path);
  }

  /// Pure mapping: one container row + its parsed [chapters] -> virtual song
  /// companions. Carries the real file's codec/rate/depth/duration so the UI
  /// position (which is absolute inside the file) always fits the reported
  /// duration; the sub-track window lives in `cueStartMs`/`cueEndMs`. Play
  /// stats stay absent so an upsert never clobbers them.
  @visibleForTesting
  static List<SongsTableCompanion> buildCueExpansion({
    required SongsTableData container,
    required List<ChapterInfo> chapters,
    required String cuePath,
  }) {
    final companions = <SongsTableCompanion>[];
    final totalMs = container.durationMs;
    for (final chapter in chapters) {
      final startMs = chapter.start.inMilliseconds;
      // A window that reaches the end of the file is left open so natural
      // file completion advances the queue; forcing a boundary at/after EOF
      // would race the gapless completed handler into a double skip.
      final chapterEndMs = chapter.end?.inMilliseconds;
      final int? cueEndMs = (chapterEndMs != null &&
              chapterEndMs > startMs &&
              (totalMs <= 0 || chapterEndMs < totalMs))
          ? chapterEndMs
          : null;
      final id = cueVirtualSongId(container.path, chapter.index);
      companions.add(SongsTableCompanion(
        id: Value(id),
        title: Value(chapter.title),
        artist: Value(container.artist),
        artistId: Value(container.artistId),
        album: Value(container.album),
        albumId: Value(container.albumId),
        durationMs: Value(totalMs),
        path: Value(container.path),
        trackNumber: Value(chapter.index),
        discNumber: Value(container.discNumber),
        year: Value(container.year),
        dateAdded: Value(container.dateAdded),
        genre: Value(container.genre),
        fileSize: Value(container.fileSize),
        artworkUri: Value(container.artworkUri),
        sampleRate: Value(container.sampleRate),
        bitDepth: Value(container.bitDepth),
        bitrateKbps: Value(container.bitrateKbps),
        codec: Value(container.codec),
        source: const Value(SongSource.local),
        cueStartMs: Value(startMs),
        cueEndMs: Value(cueEndMs),
        cueFile: Value(cuePath),
      ));
    }
    return companions;
  }

}

String _normalizeDirPath(String path) {
  var normalized = path.replaceAll('\\', '/').trim();
  if (normalized.length > 1) {
    normalized = normalized.replaceAll(RegExp(r'/+$'), '');
  }
  return normalized.toLowerCase();
}

String _parentDirPath(String path) {
  final slash = path.lastIndexOf('/');
  final backslash = path.lastIndexOf('\\');
  final i = slash > backslash ? slash : backslash;
  return i <= 0 ? path : path.substring(0, i);
}

