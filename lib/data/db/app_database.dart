// lib/data/db/app_database.dart
import 'dart:async';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:injectable/injectable.dart';
import '../../core/utils/error_logger.dart';
import 'database_encryption.dart';
import 'tables.dart';

export 'tables.dart' show SongSource, OnlineLibraryKind;
export 'database_health_check.dart';

part 'app_database.g.dart';

@singleton
@DriftDatabase(tables: [
  SongsTable,
  AlbumsTable,
  ArtistsTable,
  PlaylistsTable,
  PlaylistEntriesTable,
  PlayHistoryTable,
  QueueItemsTable,
  ExcludedFoldersTable,
  OnlinePlaylistsTable,
  OnlinePlaylistEntriesTable,
])
class AppDatabase extends _$AppDatabase {
  /// Set true when the FTS rebuild during migration failed, so the
  /// search index may be incomplete and tracks can be unfindable.
  /// Surfaced instead of only printed (defect 08-04 / 05-01).
  /// The search path calls [repairFtsIndex] on FTS error.
  ///
  /// Kept process-global because [MusicRepository] and the health check read it
  /// statically; the per-instance repair budget below is tracked separately.
  static bool ftsRebuildFailed = false;

  /// Whether the runtime SQLite engine supports the FTS5 trigram tokenizer (SQLite >= 3.34).
  static bool ftsTrigramSupported = true;

  /// True when the v11 constraint migration failed and was rolled back.
  /// Deliberately distinct from [ftsRebuildFailed] so a constraint failure is
  /// not misreported as an FTS rebuild failure (defect 08-04 / 05-01).
  bool migrationFailed = false;

  /// Repair attempts made this session (per database instance). Bounded so a
  /// persistently broken index cannot loop forever; a manual `force` rebuild or
  /// a 5-minute cooldown resets the budget.
  int _ftsRepairAttempts = 0;
  final int _ftsRepairMaxAttempts = 3;
  DateTime? _lastFtsRepairTime;
  final Duration _ftsRepairCooldown = const Duration(minutes: 5);

  /// Best-effort FTS repair: recreates the index tables/triggers and rebuilds.
  /// Retries up to [_ftsRepairMaxAttempts] times with backoff, so a transient
  Completer<bool>? _ftsRepairInProgress;

  /// failure no longer leaves the index dead for the whole session. Returns
  /// true on success. Pass [force] for the manual Settings action. Synchronized
  /// with a Completer gate so concurrent callers share the active repair (M-10).
  Future<bool> repairFtsIndex({bool force = false}) async {
    if (_ftsRepairInProgress != null) {
      return _ftsRepairInProgress!.future;
    }
    final completer = Completer<bool>();
    _ftsRepairInProgress = completer;
    try {
      final result = await _executeRepairFtsIndex(force: force);
      if (!completer.isCompleted) completer.complete(result);
      return result;
    } catch (e, st) {
      ErrorLogger.log('FTS repair failed',
          error: e, stackTrace: st, category: 'Database');
      if (!completer.isCompleted) completer.complete(false);
      return false;
    } finally {
      _ftsRepairInProgress = null;
    }
  }

  Future<bool> _executeRepairFtsIndex({bool force = false}) async {
    final now = DateTime.now();
    if (force ||
        (_lastFtsRepairTime != null &&
            now.difference(_lastFtsRepairTime!) > _ftsRepairCooldown)) {
      _ftsRepairAttempts = 0;
    }
    _lastFtsRepairTime = now;
    if (_ftsRepairAttempts >= _ftsRepairMaxAttempts) {
      return !ftsRebuildFailed;
    }
    for (var attempt = _ftsRepairAttempts;
        attempt < _ftsRepairMaxAttempts;
        attempt++) {
      _ftsRepairAttempts++;
      try {
        await _createFtsTable(customStatement);
        await customStatement(
            "INSERT INTO songs_fts(songs_fts) VALUES('rebuild');");
        if (ftsTrigramSupported) {
          try {
            await customStatement(
                "INSERT INTO songs_fts_trigram(songs_fts_trigram) VALUES('rebuild');");
          } catch (_) {
            ftsTrigramSupported = false;
          }
        }
        ftsRebuildFailed = false;
        _ftsRepairAttempts = 0;
        // The rebuild bypasses drift's update tracking, so active watchers
        // (e.g. an FTS search stream that errored) would stay stale until the
        // next songs write. Announce a songs update to re-run them.
        notifyUpdates(
            {TableUpdate.onTable(songsTable, kind: UpdateKind.update)});
        return true;
      } catch (e, st) {
        ErrorLogger.log(
          'FTS repair attempt $_ftsRepairAttempts/$_ftsRepairMaxAttempts failed',
          error: e,
          stackTrace: st,
          category: 'Database',
        );
        if (attempt + 1 < _ftsRepairMaxAttempts) {
          await Future<void>.delayed(
              Duration(milliseconds: 200 * (attempt + 1)));
        }
      }
    }
    ftsRebuildFailed = true;
    return false;
  }

  @factoryMethod
  AppDatabase() : super(_openDefaultDatabase());

  /// Opens an explicit database file. Used by encryption tests to exercise the
  /// real drift setup path (including the `PRAGMA key` before any statement).
  @visibleForTesting
  AppDatabase.openAt(File file) : super(_openDatabaseAt(file));

  AppDatabase.forTesting(super.e);

  static QueryExecutor _openDefaultDatabase() => _openDatabaseAt(null);

  static QueryExecutor _openDatabaseAt(File? file) {
    // Captured locally: drift sends the setup closure to its database
    // isolate(s), so a static lookup would read null there.
    final keyHex = DatabaseEncryptionBootstrap.activeKeyHex;
    return driftDatabase(
      name: DatabaseEncryptionBootstrap.databaseName,
      native: DriftNativeOptions(
        databasePath: file == null ? null : () async => file.path,
        tempDirectoryPath:
            file == null ? null : () async => Directory.systemTemp.path,
        setup: (raw) => DatabaseEncryptionBootstrap.applyKey(raw, keyHex),
      ),
    );
  }

  @override
  int get schemaVersion => 13;

  static Future<void> _createFtsTable(
      Future<void> Function(String) executeSql) async {
    await executeSql(
        "CREATE VIRTUAL TABLE IF NOT EXISTS songs_fts USING fts5(title, artist, album, content='songs', content_rowid='id', tokenize='unicode61 remove_diacritics 1');");
    await executeSql(
        "CREATE TRIGGER IF NOT EXISTS songs_fts_insert AFTER INSERT ON songs BEGIN INSERT INTO songs_fts(rowid, title, artist, album) VALUES (new.id, new.title, new.artist, new.album); END;");
    await executeSql(
        "CREATE TRIGGER IF NOT EXISTS songs_fts_delete AFTER DELETE ON songs BEGIN INSERT INTO songs_fts(songs_fts, rowid, title, artist, album) VALUES('delete', old.id, old.title, old.artist, old.album); END;");
    await executeSql(
        "CREATE TRIGGER IF NOT EXISTS songs_fts_update AFTER UPDATE ON songs BEGIN INSERT INTO songs_fts(songs_fts, rowid, title, artist, album) VALUES('delete', old.id, old.title, old.artist, old.album); INSERT INTO songs_fts(rowid, title, artist, album) VALUES (new.id, new.title, new.artist, new.album); END;");

    await _createTrigramFtsTable(executeSql);
  }

  static Future<void> _createTrigramFtsTable(
      Future<void> Function(String) executeSql) async {
    try {
      await executeSql(
          "CREATE VIRTUAL TABLE IF NOT EXISTS songs_fts_trigram USING fts5(title, artist, album, content='songs', content_rowid='id', tokenize='trigram');");
      await executeSql(
          "CREATE TRIGGER IF NOT EXISTS songs_fts_trigram_insert AFTER INSERT ON songs BEGIN INSERT INTO songs_fts_trigram(rowid, title, artist, album) VALUES (new.id, new.title, new.artist, new.album); END;");
      await executeSql(
          "CREATE TRIGGER IF NOT EXISTS songs_fts_trigram_delete AFTER DELETE ON songs BEGIN INSERT INTO songs_fts_trigram(songs_fts_trigram, rowid, title, artist, album) VALUES('delete', old.id, old.title, old.artist, old.album); END;");
      await executeSql(
          "CREATE TRIGGER IF NOT EXISTS songs_fts_trigram_update AFTER UPDATE ON songs BEGIN INSERT INTO songs_fts_trigram(songs_fts_trigram, rowid, title, artist, album) VALUES('delete', old.id, old.title, old.artist, old.album); INSERT INTO songs_fts_trigram(rowid, title, artist, album) VALUES (new.id, new.title, new.artist, new.album); END;");
      ftsTrigramSupported = true;
    } catch (e) {
      ftsTrigramSupported = false;
    }
  }

  static Future<void> _createIndexes(
      Future<void> Function(String) executeSql) async {
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_title ON songs (title);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_artist ON songs (artist);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_album_id ON songs (album_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_artist_id ON songs (artist_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_path ON songs (path);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_genre ON songs (genre);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_year ON songs (year);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_is_favorite ON songs (is_favorite);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_is_missing ON songs (is_missing);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_is_downloaded ON songs (is_downloaded);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_last_played ON songs (last_played);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_date_added ON songs (date_added);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_play_count ON songs (play_count);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_playlist_entries_song_id ON playlist_entries (song_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_playlist_entries_playlist_id ON playlist_entries (playlist_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_play_history_song_id ON play_history (song_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_play_history_played_at ON play_history (played_at);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_queue_items_song_id ON queue_items (song_id);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_queue_items_order_index ON queue_items (order_index);');
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_online_playlist_entries_playlist_order '
        'ON online_playlist_entries (playlist_id, order_index);');
  }

  static Future<void> _createRemoteSourceIndexes(
      Future<void> Function(String) executeSql) async {
    await executeSql(
        'CREATE INDEX IF NOT EXISTS idx_songs_source ON songs (source);');
    await executeSql(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_songs_remote_id ON songs (remote_id) WHERE remote_id IS NOT NULL;',
    );
  }

  /// Integrity + hot-path indexes (v11). All IF NOT EXISTS so re-runs are
  /// free. UNIQUEs enforce at the DB level what was previously only an
  /// app-side read-then-insert race (dup paths, dup playlist members).
  /// Wrapped in a SAVEPOINT transaction for atomic migration safety (C-04).
  static Future<void> _createV11Constraints(
      Future<void> Function(String) executeSql,
      {AppDatabase? db}) async {
    // Add index on lower(path) first to make dedup queries orders of magnitude faster
    await executeSql(
      "CREATE INDEX IF NOT EXISTS idx_songs_lower_path ON songs (lower(path)) WHERE source = 'local' AND path != '';",
    );

    try {
      await executeSql('SAVEPOINT v11_migration;');

      // Collapse duplicate local rows for the exact (path, cue window) the
      // UNIQUE index below covers. Grouping by lower(path) also dedups
      // case-variant paths. Runs before the index so a legacy duplicate can
      // never abort the upgrade and leave the database unopenable. Re-point
      // child rows to the surviving id first so no membership/history is lost.
      await executeSql(
        "UPDATE playlist_entries SET song_id = (SELECT MIN(s2.id) FROM songs s2 "
        "WHERE s2.source = 'local' "
        "AND lower(s2.path) = lower((SELECT s.path FROM songs s WHERE s.id = playlist_entries.song_id)) "
        "AND ifnull(s2.cue_start_ms, -1) = ifnull((SELECT s.cue_start_ms FROM songs s WHERE s.id = playlist_entries.song_id), -1)) "
        "WHERE song_id IN (SELECT id FROM songs WHERE source = 'local') "
        "AND song_id NOT IN (SELECT MIN(id) FROM songs WHERE source = 'local' "
        "GROUP BY lower(path), ifnull(cue_start_ms, -1));",
      );
      await executeSql(
        "UPDATE queue_items SET song_id = (SELECT MIN(s2.id) FROM songs s2 "
        "WHERE s2.source = 'local' "
        "AND lower(s2.path) = lower((SELECT s.path FROM songs s WHERE s.id = queue_items.song_id)) "
        "AND ifnull(s2.cue_start_ms, -1) = ifnull((SELECT s.cue_start_ms FROM songs s WHERE s.id = queue_items.song_id), -1)) "
        "WHERE song_id IN (SELECT id FROM songs WHERE source = 'local') "
        "AND song_id NOT IN (SELECT MIN(id) FROM songs WHERE source = 'local' "
        "GROUP BY lower(path), ifnull(cue_start_ms, -1));",
      );
      await executeSql(
        "UPDATE play_history SET song_id = (SELECT MIN(s2.id) FROM songs s2 "
        "WHERE s2.source = 'local' "
        "AND lower(s2.path) = lower((SELECT s.path FROM songs s WHERE s.id = play_history.song_id)) "
        "AND ifnull(s2.cue_start_ms, -1) = ifnull((SELECT s.cue_start_ms FROM songs s WHERE s.id = play_history.song_id), -1)) "
        "WHERE song_id IN (SELECT id FROM songs WHERE source = 'local') "
        "AND song_id NOT IN (SELECT MIN(id) FROM songs WHERE source = 'local' "
        "GROUP BY lower(path), ifnull(cue_start_ms, -1));",
      );
      await executeSql(
        "DELETE FROM songs WHERE source = 'local' "
        "AND id NOT IN (SELECT MIN(id) FROM songs WHERE source = 'local' "
        "GROUP BY lower(path), ifnull(cue_start_ms, -1));",
      );
      // Duplicate memberships are the pre-v11 read-then-insert race; keep the
      // lowest id so the UNIQUE index can be created.
      await executeSql('DELETE FROM playlist_entries WHERE id NOT IN ('
          'SELECT MIN(id) FROM playlist_entries GROUP BY playlist_id, song_id);');
      await executeSql(
          'DELETE FROM playlist_entries WHERE song_id NOT IN (SELECT id FROM songs);');
      await executeSql(
          'DELETE FROM queue_items WHERE song_id NOT IN (SELECT id FROM songs);');
      await executeSql(
          'DELETE FROM play_history WHERE song_id NOT IN (SELECT id FROM songs);');

      // Local file rows: one row per (lowercased path, cue window). YouTube
      // sentinel rows (ytmusic://) are excluded — many share a path prefix.
      await executeSql(
        "CREATE UNIQUE INDEX IF NOT EXISTS idx_songs_path_cue ON songs (lower(path), ifnull(cue_start_ms, -1)) WHERE source = 'local';",
      );
      // One membership per (playlist, song); insertOrIgnore turns a race into
      // a no-op instead of a duplicate row.
      await executeSql(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_playlist_entries_unique ON playlist_entries (playlist_id, song_id);',
      );
      if (db == null ||
          await db
              .customSelect("PRAGMA table_info(songs);")
              .get()
              .then((rows) => rows.any((r) => r.data['name'] == 'uri'))) {
        await executeSql(
            'CREATE INDEX IF NOT EXISTS idx_songs_uri ON songs (uri);');
      }
      await executeSql(
          'CREATE INDEX IF NOT EXISTS idx_songs_cue ON songs (cue_file, cue_start_ms);');
      await executeSql(
          'CREATE INDEX IF NOT EXISTS idx_playlists_name ON playlists (name);');
      await executeSql(
          'CREATE INDEX IF NOT EXISTS idx_songs_title_nocase ON songs (title COLLATE NOCASE);');
      await executeSql(
          'CREATE INDEX IF NOT EXISTS idx_songs_artist_nocase ON songs (artist COLLATE NOCASE);');

      await executeSql('RELEASE SAVEPOINT v11_migration;');
    } catch (e, st) {
      try {
        await executeSql('ROLLBACK TO SAVEPOINT v11_migration;');
        await executeSql('RELEASE SAVEPOINT v11_migration;');
      } catch (rollbackError, rollbackStack) {
        ErrorLogger.log(
          'V11 constraint migration rollback failed',
          error: rollbackError,
          stackTrace: rollbackStack,
          category: 'Database',
        );
      }
      db?.migrationFailed = true;
      ErrorLogger.log(
        'V11 constraint migration failed and was rolled back',
        error: e,
        stackTrace: st,
        category: 'Database',
      );
      // Deliberately not rethrown: a legacy duplicate or constraint issue
      // must not make the database unopenable. The failed step is rolled back
      // and the open continues; `migrationFailed` surfaces the degradation.
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _createIndexes(customStatement);
          await _createRemoteSourceIndexes(customStatement);
          await _createV11Constraints(customStatement, db: this);
          await _createFtsTable(customStatement);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(excludedFoldersTable);
          }
          // v3 shipped no schema change; explicit step so a future v3
          // column is never silently skipped by the ladder below.
          if (from < 3) {
            // No-op: reserved.
          }
          if (from < 4) {
            await m.addColumn(songsTable, songsTable.isMissing);
          }
          if (from < 5) {
            await m.addColumn(songsTable, songsTable.source);
            await m.addColumn(songsTable, songsTable.remoteId);
            await m.addColumn(songsTable, songsTable.remoteArtworkUrl);
          }
          if (from < 6) {
            await m.addColumn(songsTable, songsTable.sampleRate);
            await m.addColumn(songsTable, songsTable.bitDepth);
            await m.addColumn(songsTable, songsTable.bitrateKbps);
            await m.addColumn(songsTable, songsTable.codec);
          }
          Future<bool> hasColumn(String table, String column) async {
            try {
              final rows =
                  await customSelect('PRAGMA table_info($table);').get();
              return rows.any((r) => r.data['name'] == column);
            } catch (_) {
              return false; // Table doesn't exist yet
            }
          }

          if (from < 7) {
            if (!await hasColumn('songs', 'replay_gain_track')) {
              await m.addColumn(songsTable, songsTable.replayGainTrack);
            }
            if (!await hasColumn('songs', 'replay_gain_album')) {
              await m.addColumn(songsTable, songsTable.replayGainAlbum);
            }
            if (!await hasColumn('songs', 'replay_gain_track_peak')) {
              await m.addColumn(songsTable, songsTable.replayGainTrackPeak);
            }
            if (!await hasColumn('songs', 'replay_gain_album_peak')) {
              await m.addColumn(songsTable, songsTable.replayGainAlbumPeak);
            }
            if (!await hasColumn('songs', 'is_downloaded')) {
              await m.addColumn(songsTable, songsTable.isDownloaded);
            }
            try {
              if (await hasColumn('songs', 'replay_gain')) {
                await customStatement(
                    'UPDATE songs SET replay_gain_track = replay_gain WHERE replay_gain IS NOT NULL;');
              }
            } catch (e, st) {
              ErrorLogger.log('Migration v7 replay_gain_track backfill failed',
                  error: e, stackTrace: st, category: 'AppDatabase');
            }
          }
          if (from < 8) {
            if (!await hasColumn('songs', 'loudness_range')) {
              await m.addColumn(songsTable, songsTable.loudnessRange);
            }
          }
          if (from < 9) {
            await _createFtsTable(customStatement);
            // Backfill existing rows
            try {
              await customStatement(
                  "INSERT INTO songs_fts(songs_fts) VALUES('rebuild');");
            } catch (e, st) {
              // Migration must not fail the open, but silence hides an
              // empty search index. Logged for diagnostics.
              ftsRebuildFailed = true;
              ErrorLogger.log(
                'songs_fts rebuild failed during migration; the search index '
                'may be incomplete',
                error: e,
                stackTrace: st,
                category: 'Database',
              );
            }
          }
          if (from < 10) {
            if (!await hasColumn('songs', 'cue_start_ms')) {
              await m.addColumn(songsTable, songsTable.cueStartMs);
            }
            if (!await hasColumn('songs', 'cue_end_ms')) {
              await m.addColumn(songsTable, songsTable.cueEndMs);
            }
            if (!await hasColumn('songs', 'cue_file')) {
              await m.addColumn(songsTable, songsTable.cueFile);
            }
          }
          if (from == 11) {
            // A v11 upgrade that rolled back its SAVEPOINT left the database at
            // v11 without the UNIQUE/index guarantees. Every statement is
            // idempotent, so retry the whole block once on the next open.
            await _createV11Constraints(customStatement, db: this);
          }
          if (from < 12) {
            await m.createTable(onlinePlaylistsTable);
            await m.createTable(onlinePlaylistEntriesTable);
          }
          if (from < 11) {
            await _createV11Constraints(customStatement, db: this);
            // Legacy seeds/clients wrote epoch 0 into DateTime columns;
            // cloud sync compares these against server timestamps, so
            // backfill 1970 rows to now rather than syncing bogus dates.
            try {
              final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
              await customStatement(
                  'UPDATE playlists SET created_at = $now WHERE created_at <= 0;');
              await customStatement(
                  'UPDATE playlists SET updated_at = $now WHERE updated_at <= 0;');
              await customStatement(
                  'UPDATE playlist_entries SET added_at = $now WHERE added_at <= 0;');
            } catch (e, st) {
              ErrorLogger.log('Migration playlist_entries.added_at backfill failed',
                  error: e, stackTrace: st, category: 'AppDatabase');
            }
          }
          if (from == 12) {
            // Drop the dead `pending_download_path` column. Drift recreates the
            // table from the current definition and copies the surviving
            // columns; the index over the dropped column must go first.
            //
            // Only the fully-current v12 schema is recreated: older databases
            // can legitimately lack later columns (`uri`) that drift's copy
            // assumes exist. They keep the nullable dead column instead of
            // risking a failed upgrade.
            await customStatement('DROP INDEX IF EXISTS idx_songs_pending_dl;');
            await m.alterTable(TableMigration(songsTable));
            await _createV11Constraints(customStatement, db: this);
            await _createFtsTable(customStatement);
            await customStatement(
                "INSERT INTO songs_fts(songs_fts) VALUES('rebuild');");
          }
          // Must run after every addColumn above: several indexes cover columns a
          // later branch introduces, so creating them mid-ladder fails on an older
          // database. Every statement is IF NOT EXISTS, so re-running is free.
          await _createIndexes(customStatement);
          await _createRemoteSourceIndexes(customStatement);
          await _createTrigramFtsTable(customStatement);
          if (ftsTrigramSupported) {
            try {
              await customStatement(
                  "INSERT INTO songs_fts_trigram(songs_fts_trigram) VALUES('rebuild');");
            } catch (e, st) {
              ftsTrigramSupported = false;
              ErrorLogger.log(
                'songs_fts_trigram rebuild failed during upgrade',
                error: e,
                stackTrace: st,
                category: 'Database',
              );
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
          await customStatement('PRAGMA synchronous = NORMAL;');
          await customStatement('PRAGMA case_sensitive_like = OFF;');
        },
      );
}
