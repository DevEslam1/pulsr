part of 'music_repository.dart';

/// Playlists, online library cache, excluded folders, and queue persistence
/// for [MusicRepository].
mixin _MusicRepositoryPlaylistsAndOnline {
  AppDatabase get _db;

  Expression<bool> _notInExcludedFolders(List<String> excludedFolders);

  // --- PLAYLISTS ---
  Stream<Result<List<PlaylistsTableData>>> watchPlaylists() {
    try {
      return (_db.select(_db.playlistsTable)
            ..orderBy([(t) => OrderingTerm(expression: t.name)]))
          .watch()
          .map((playlists) =>
              Right<AppFailure, List<PlaylistsTableData>>(playlists))
          .onResultError((e, st) => Left<AppFailure, List<PlaylistsTableData>>(
              DatabaseFailure('Failed to watch playlists', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch playlists', e)));
    }
  }

  Future<Result<PlaylistsTableData?>> getPlaylistById(int playlistId) async {
    try {
      final query = _db.select(_db.playlistsTable)
        ..where((t) => t.id.equals(playlistId));
      final playlist = await query.getSingleOrNull();
      return Right(playlist);
    } catch (e) {
      return Left(DatabaseFailure('Failed to get playlist by id', e));
    }
  }

  Future<Result<int>> createPlaylist(String name,
      {bool isSmart = false, String? smartCriteria}) async {
    try {
      final safeName = InputSanitizer.sanitizePlaylistName(name);
      final id = await _db.into(_db.playlistsTable).insert(
            PlaylistsTableCompanion.insert(
              name: safeName,
              isSmart: Value(isSmart),
              smartCriteria: Value(smartCriteria),
            ),
          );
      return Right(id);
    } catch (e) {
      return Left(DatabaseFailure('Failed to create playlist', e));
    }
  }

  Future<Result<void>> renamePlaylist(int playlistId, String newName) async {
    try {
      final safeName = InputSanitizer.sanitizePlaylistName(newName);
      await (_db.update(_db.playlistsTable)
            ..where((t) => t.id.equals(playlistId)))
          .write(
        PlaylistsTableCompanion(
          name: Value(safeName),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to rename playlist', e));
    }
  }

  Future<Result<void>> updateSmartPlaylist(
      int playlistId, String name, String smartCriteria) async {
    try {
      final safeName = InputSanitizer.sanitizePlaylistName(name);
      await (_db.update(_db.playlistsTable)
            ..where((t) => t.id.equals(playlistId)))
          .write(
        PlaylistsTableCompanion(
          name: Value(safeName),
          smartCriteria: Value(smartCriteria),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to update smart playlist', e));
    }
  }

  Future<Result<void>> deletePlaylist(int playlistId) async {
    try {
      await (_db.delete(_db.playlistsTable)
            ..where((t) => t.id.equals(playlistId)))
          .go();
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to delete playlist', e));
    }
  }

  Future<Result<List<PlaylistsTableData>>> getPlaylists() async {
    try {
      final playlists = await (_db.select(_db.playlistsTable)
            ..orderBy([(t) => OrderingTerm(expression: t.name)]))
          .get();
      return Right(playlists);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch playlists', e));
    }
  }

  Stream<Result<List<SongsTableData>>> watchPlaylistSongs(int playlistId) {
    try {
      final query = _db.select(_db.playlistEntriesTable).join([
        innerJoin(_db.songsTable,
            _db.songsTable.id.equalsExp(_db.playlistEntriesTable.songId)),
      ])
        ..where(_db.playlistEntriesTable.playlistId.equals(playlistId))
        ..orderBy(
            [OrderingTerm(expression: _db.playlistEntriesTable.orderIndex)]);

      return query
          .watch()
          .map((rows) => Right<AppFailure, List<SongsTableData>>(
              rows.map((row) => row.readTable(_db.songsTable)).toList()))
          .onResultError((e, st) => Left<AppFailure, List<SongsTableData>>(
              DatabaseFailure('Failed to watch playlist songs', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch playlist songs', e)));
    }
  }

  Future<Result<List<SongsTableData>>> getPlaylistSongs(int playlistId) async {
    try {
      final query = _db.select(_db.playlistEntriesTable).join([
        innerJoin(_db.songsTable,
            _db.songsTable.id.equalsExp(_db.playlistEntriesTable.songId)),
      ])
        ..where(_db.playlistEntriesTable.playlistId.equals(playlistId))
        ..orderBy(
            [OrderingTerm(expression: _db.playlistEntriesTable.orderIndex)]);

      final rows = await query.get();
      final songs = rows.map((row) => row.readTable(_db.songsTable)).toList();
      return Right(songs);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch playlist songs', e));
    }
  }

  Future<Result<void>> addSongToPlaylist(int playlistId, int songId) async {
    try {
      // Atomic check+MAX+insert: closes the dual-add race. The v11 unique
      // index on (playlist_id, song_id) is the final backstop — a conflict
      // insert becomes a no-op instead of a duplicate row.
      await _db.transaction(() async {
        final existing = await (_db.select(_db.playlistEntriesTable)
              ..where((t) =>
                  t.playlistId.equals(playlistId) & t.songId.equals(songId)))
            .getSingleOrNull();
        if (existing != null) return;

        // Use MAX(orderIndex) not COUNT to avoid duplicate orderIndex on concurrent dual add (P2-1)
        final maxExp = _db.playlistEntriesTable.orderIndex.max();
        final maxQuery = _db.selectOnly(_db.playlistEntriesTable)
          ..where(_db.playlistEntriesTable.playlistId.equals(playlistId))
          ..addColumns([maxExp]);
        final maxIdx =
            await maxQuery.map((row) => row.read(maxExp)).getSingle();
        final nextIdx = (maxIdx ?? -1) + 1;

        await _db.into(_db.playlistEntriesTable).insert(
              PlaylistEntriesTableCompanion.insert(
                playlistId: playlistId,
                songId: songId,
                orderIndex: nextIdx,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to add song to playlist', e));
    }
  }

  Future<Result<void>> addSongsToPlaylist(
      int playlistId, List<int> songIds) async {
    try {
      await _db.transaction(() async {
        // Read MAX(orderIndex) inside the same transaction: two concurrent
        // adds used to pick the same next index and one batch then failed
        // against the (playlist_id, order_index) unique index.
        final existingRows = await (_db.select(_db.playlistEntriesTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .get();
        final existingSongIds = existingRows.map((r) => r.songId).toSet();
        int nextOrderIndex = existingRows.isEmpty
            ? 0
            : existingRows.map((r) => r.orderIndex).reduce(max) + 1;
        for (final songId in songIds) {
          if (!existingSongIds.contains(songId)) {
            existingSongIds.add(songId);
            await _db.into(_db.playlistEntriesTable).insert(
                  PlaylistEntriesTableCompanion.insert(
                    playlistId: playlistId,
                    songId: songId,
                    orderIndex: nextOrderIndex++,
                  ),
                );
          }
        }
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to add songs to playlist', e));
    }
  }

  Future<Result<void>> removeSongFromPlaylist(
      int playlistId, int songId) async {
    try {
      await (_db.delete(_db.playlistEntriesTable)
            ..where((t) =>
                t.playlistId.equals(playlistId) & t.songId.equals(songId)))
          .go();
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to remove song from playlist', e));
    }
  }

  Future<Result<void>> reorderPlaylistSongs(
      int playlistId, List<int> orderedSongIds) async {
    try {
      await _db.transaction(() async {
        for (int i = 0; i < orderedSongIds.length; i++) {
          await (_db.update(_db.playlistEntriesTable)
                ..where((t) =>
                    t.playlistId.equals(playlistId) &
                    t.songId.equals(orderedSongIds[i])))
              .write(PlaylistEntriesTableCompanion(orderIndex: Value(i)));
        }
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to reorder playlist songs', e));
    }
  }

  // --- ONLINE LIBRARY CACHE ---

  static YtmTrack _toYtmTrack(OnlinePlaylistEntriesTableData row) => YtmTrack(
        videoId: row.videoId,
        title: row.title,
        artist: row.artist,
        duration: Duration(milliseconds: row.durationMs),
        artworkUrl: row.artworkUrl,
      );

  static OnlinePlaylistEntriesTableCompanion _onlineEntryCompanion({
    required String playlistId,
    required int orderIndex,
    required YtmTrack track,
  }) =>
      OnlinePlaylistEntriesTableCompanion.insert(
        playlistId: playlistId,
        videoId: track.videoId,
        title: track.title,
        artist: Value(track.artist),
        durationMs: Value(track.duration.inMilliseconds),
        artworkUrl: Value(track.artworkUrl),
        orderIndex: orderIndex,
      );

  Stream<Result<List<YtmTrack>>> watchOnlinePlaylistTracks(String playlistId) {
    try {
      final query = _db.select(_db.onlinePlaylistEntriesTable)
        ..where((t) => t.playlistId.equals(playlistId))
        ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]);
      return query
          .watch()
          .map((rows) => Right<AppFailure, List<YtmTrack>>(
              rows.map(_toYtmTrack).toList(growable: false)))
          .onResultError((e, st) => Left<AppFailure, List<YtmTrack>>(
              DatabaseFailure('Failed to watch online playlist tracks', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch online playlist tracks', e)));
    }
  }

  Future<Result<List<YtmTrack>>> getOnlinePlaylistTracks(
      String playlistId) async {
    try {
      final rows = await (_db.select(_db.onlinePlaylistEntriesTable)
            ..where((t) => t.playlistId.equals(playlistId))
            ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
          .get();
      return Right(rows.map(_toYtmTrack).toList(growable: false));
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch online playlist tracks', e));
    }
  }

  Future<Result<OnlinePlaylistsTableData?>> getOnlinePlaylist(
      String playlistId) async {
    try {
      final row = await (_db.select(_db.onlinePlaylistsTable)
            ..where((t) => t.playlistId.equals(playlistId)))
          .getSingleOrNull();
      return Right(row);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch online playlist', e));
    }
  }

  Future<Result<List<OnlinePlaylistsTableData>>> getOnlinePlaylists() async {
    try {
      final rows = await (_db.select(_db.onlinePlaylistsTable)
            ..orderBy([
              (t) => OrderingTerm(expression: t.sortOrder),
              (t) => OrderingTerm(expression: t.title),
            ]))
          .get();
      return Right(rows);
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch online playlists', e));
    }
  }

  Future<Result<void>> cacheOnlinePlaylist({
    required String playlistId,
    required String kind,
    required String title,
    String author = '',
    String? artworkUrl,
    int sortOrder = 0,
    required List<YtmTrack> tracks,
    bool fullSnapshot = true,
  }) async {
    try {
      await _db.transaction(() async {
        final now = DateTime.now();
        final existing = await (_db.select(_db.onlinePlaylistsTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .getSingleOrNull();

        // Video ids are unique within a playlist; keep the first occurrence so
        // a duplicated remote page cannot create a duplicate order slot.
        final uniqueTracks = <String, YtmTrack>{};
        for (final track in tracks) {
          if (track.videoId.isEmpty) continue;
          uniqueTracks.putIfAbsent(track.videoId, () => track);
        }

        await _db.into(_db.onlinePlaylistsTable).insertOnConflictUpdate(
              OnlinePlaylistsTableCompanion.insert(
                playlistId: playlistId,
                title: title,
                author: Value(author),
                artworkUrl: Value(artworkUrl ?? existing?.artworkUrl),
                // Keep the classification the playlist was first cached
                // under: opening it from a pasted URL must not turn an
                // account playlist into a custom one.
                kind: Value(existing?.kind ?? kind),
                sortOrder: Value(sortOrder),
                hasCustomOrder: Value(existing?.hasCustomOrder ?? false),
                cachedAt: Value(
                  fullSnapshot && uniqueTracks.isNotEmpty
                      ? now
                      : existing?.cachedAt,
                ),
                updatedAt: Value(now),
              ),
            );

        // An empty response is ambiguous (truncated body, transient parse
        // failure). Keep the cached list rather than presenting an empty
        // playlist and losing a hand-built order.
        if (uniqueTracks.isEmpty) return;

        final existingEntries =
            await (_db.select(_db.onlinePlaylistEntriesTable)
                  ..where((t) => t.playlistId.equals(playlistId))
                  ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
                .get();

        final orderedIds = <String>[];
        final kept = <String>{};
        if ((existing?.hasCustomOrder ?? false) && existingEntries.isNotEmpty) {
          for (final entry in existingEntries) {
            if (uniqueTracks.containsKey(entry.videoId) &&
                kept.add(entry.videoId)) {
              orderedIds.add(entry.videoId);
            }
          }
          for (final id in uniqueTracks.keys) {
            if (kept.add(id)) orderedIds.add(id);
          }
        } else {
          orderedIds.addAll(uniqueTracks.keys);
        }

        // Replace the snapshot wholesale: simpler than diffing, and the ids of
        // these rows are not referenced anywhere else.
        await (_db.delete(_db.onlinePlaylistEntriesTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .go();

        await _db.batch((batch) {
          for (var i = 0; i < orderedIds.length; i++) {
            batch.insert(
              _db.onlinePlaylistEntriesTable,
              _onlineEntryCompanion(
                playlistId: playlistId,
                orderIndex: i,
                track: uniqueTracks[orderedIds[i]]!,
              ),
            );
          }
        });
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to cache online playlist', e));
    }
  }

  Future<Result<void>> reorderOnlinePlaylistTracks(
      String playlistId, List<String> orderedVideoIds) async {
    try {
      await _db.transaction(() async {
        final entries = await (_db.select(_db.onlinePlaylistEntriesTable)
              ..where((t) => t.playlistId.equals(playlistId))
              ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
            .get();
        if (entries.isEmpty) return;

        final byVideoId = <String, OnlinePlaylistEntriesTableData>{
          for (final entry in entries) entry.videoId: entry,
        };
        final ordered = <String>[];
        final seen = <String>{};
        for (final id in orderedVideoIds) {
          if (byVideoId.containsKey(id) && seen.add(id)) {
            ordered.add(id);
          }
        }
        // Tracks that arrived while the user was dragging keep their relative
        // order and land at the end instead of being dropped.
        for (final entry in entries) {
          if (seen.add(entry.videoId)) ordered.add(entry.videoId);
        }

        await (_db.delete(_db.onlinePlaylistEntriesTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .go();

        await _db.batch((batch) {
          for (var i = 0; i < ordered.length; i++) {
            final entry = byVideoId[ordered[i]]!;
            batch.insert(
              _db.onlinePlaylistEntriesTable,
              _onlineEntryCompanion(
                playlistId: playlistId,
                orderIndex: i,
                track: _toYtmTrack(entry),
              ),
            );
          }
        });

        await (_db.update(_db.onlinePlaylistsTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .write(OnlinePlaylistsTableCompanion(
          hasCustomOrder: const Value(true),
          updatedAt: Value(DateTime.now()),
        ));
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to reorder online playlist', e));
    }
  }

  Future<Result<void>> renameOnlinePlaylist(
      String playlistId, String newTitle) async {
    try {
      await (_db.update(_db.onlinePlaylistsTable)
            ..where((t) => t.playlistId.equals(playlistId)))
          .write(OnlinePlaylistsTableCompanion(
        title: Value(newTitle.trim()),
        updatedAt: Value(DateTime.now()),
      ));
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to rename online playlist', e));
    }
  }

  Future<Result<void>> removeOnlinePlaylist(String playlistId) async {
    try {
      await _db.transaction(() async {
        await (_db.delete(_db.onlinePlaylistEntriesTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .go();
        await (_db.delete(_db.onlinePlaylistsTable)
              ..where((t) => t.playlistId.equals(playlistId)))
            .go();
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to remove online playlist', e));
    }
  }

  Future<Result<void>> clearOnlineLibraryCache(
      {bool onlyAccount = false}) async {
    try {
      await _db.transaction(() async {
        if (onlyAccount) {
          final accountPlaylists = await (_db.select(_db.onlinePlaylistsTable)
                ..where((t) => t.kind.isIn(
                    [OnlineLibraryKind.account, OnlineLibraryKind.liked])))
              .get();
          final ids = accountPlaylists.map((p) => p.playlistId).toList();
          if (ids.isNotEmpty) {
            await (_db.delete(_db.onlinePlaylistEntriesTable)
                  ..where((t) => t.playlistId.isIn(ids)))
                .go();
            await (_db.delete(_db.onlinePlaylistsTable)
                  ..where((t) => t.playlistId.isIn(ids)))
                .go();
          }
        } else {
          await _db.delete(_db.onlinePlaylistEntriesTable).go();
          await _db.delete(_db.onlinePlaylistsTable).go();
        }
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to clear online library cache', e));
    }
  }

  Future<Result<int>> getTotalSongCount({List<String>? excludedFolders}) async {
    try {
      final countExp = _db.songsTable.id.count();
      final query = _db.selectOnly(_db.songsTable)
        ..addColumns([countExp])
        ..where(_db.songsTable.isMissing.equals(false) &
            _db.songsTable.source.equals(SongSource.local) &
            _db.songsTable.path.like('ytmusic://%').not() &
            (_db.songsTable.cueFile.isNull() |
                _db.songsTable.cueStartMs.isNotNull()) &
            _notInExcludedFolders(excludedFolders ?? const []));

      final row = await query.getSingle();
      return Right(row.read(countExp) ?? 0);
    } catch (e) {
      return Left(DatabaseFailure('Failed to get song count', e));
    }
  }

  // --- EXCLUDED FOLDERS ---
  Stream<Result<List<ExcludedFoldersTableData>>> watchExcludedFolders() {
    try {
      return _db
          .select(_db.excludedFoldersTable)
          .watch()
          .map((folders) =>
              Right<AppFailure, List<ExcludedFoldersTableData>>(folders))
          .onResultError((e, st) =>
              Left<AppFailure, List<ExcludedFoldersTableData>>(
                  DatabaseFailure('Failed to watch excluded folders', e)));
    } catch (e) {
      return Stream.value(
          Left(DatabaseFailure('Failed to watch excluded folders', e)));
    }
  }

  Future<Result<List<String>>> getExcludedFolderPaths() async {
    try {
      final rows = await _db.select(_db.excludedFoldersTable).get();
      return Right(rows.map((r) => r.folderPath).toList());
    } catch (e) {
      return Left(DatabaseFailure('Failed to fetch excluded folder paths', e));
    }
  }

  Future<Result<void>> toggleFolderExclusion(String folderPath) async {
    try {
      final existing = await (_db.select(_db.excludedFoldersTable)
            ..where((t) => t.folderPath.equals(folderPath)))
          .getSingleOrNull();
      if (existing != null) {
        await (_db.delete(_db.excludedFoldersTable)
              ..where((t) => t.id.equals(existing.id)))
            .go();
      } else {
        await _db.into(_db.excludedFoldersTable).insert(
              ExcludedFoldersTableCompanion.insert(folderPath: folderPath),
            );
      }
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to toggle folder exclusion', e));
    }
  }

  // --- QUEUE PERSISTENCE ---
  // Ownership (defect 10-01): this Drift table is the cold-resume source of
  // truth for the audio service. [AudioHandler] writes it — a full rewrite on
  // structural queue edits, and a single-row position refresh on the periodic
  // flush — and reads it back on cold start. PlayerCubit's `queue_slots_v1`
  // preference holds the editable 3-slot UI state used for slot switching.
  // Backup restore is the only other writer, by design.
  Future<Result<void>> saveQueue(
      List<int> songIds, int currentIndex, int positionMs) async {
    try {
      await _db.transaction(() async {
        await _db.delete(_db.queueItemsTable).go();
        if (songIds.isEmpty) return;
        const chunkSize = 500;
        final uniqueIds = songIds.toSet().toList(growable: false);
        final existingIds = <int>{};
        for (var i = 0; i < uniqueIds.length; i += chunkSize) {
          final chunk =
              uniqueIds.sublist(i, min(i + chunkSize, uniqueIds.length));
          final existingRows = await (_db.selectOnly(_db.songsTable)
                ..addColumns([_db.songsTable.id])
                ..where(_db.songsTable.id.isIn(chunk)))
              .get();
          for (final r in existingRows) {
            final id = r.read(_db.songsTable.id);
            if (id != null) existingIds.add(id);
          }
        }
        if (existingIds.isEmpty) return;

        // If the song at currentIndex is not yet persisted in songsTable (e.g.
        // an ephemeral online track), assign isCurrent to the nearest persisted
        // queue entry so cold-resume does not lose the current queue marker.
        int? effectiveCurrentIndex;
        if (currentIndex >= 0 &&
            currentIndex < songIds.length &&
            existingIds.contains(songIds[currentIndex])) {
          effectiveCurrentIndex = currentIndex;
        } else {
          final int clampedTarget =
              currentIndex.clamp(0, max(0, songIds.length - 1)).toInt();
          for (var i = clampedTarget; i < songIds.length; i++) {
            if (existingIds.contains(songIds[i])) {
              effectiveCurrentIndex = i;
              break;
            }
          }
          if (effectiveCurrentIndex == null) {
            for (var i = clampedTarget - 1; i >= 0; i--) {
              if (existingIds.contains(songIds[i])) {
                effectiveCurrentIndex = i;
                break;
              }
            }
          }
        }

        await _db.batch((batch) {
          for (int i = 0; i < songIds.length; i++) {
            final id = songIds[i];
            if (!existingIds.contains(id)) continue;
            final isCurr = i == effectiveCurrentIndex;
            batch.insert(
              _db.queueItemsTable,
              QueueItemsTableCompanion.insert(
                songId: id,
                orderIndex: i,
                isCurrent: Value(isCurr),
                positionMs: Value(i == currentIndex ? positionMs : 0),
              ),
            );
          }
        });
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to save queue', e));
    }
  }

  Future<Result<List<QueueItemsTableData>>> getSavedQueue() async {
    try {
      final items = await (_db.select(_db.queueItemsTable)
            ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
          .get();
      return Right(items);
    } catch (e) {
      return Left(DatabaseFailure('Failed to get saved queue', e));
    }
  }

  Future<Result<void>> updateQueuePosition(int positionMs) async {
    try {
      await (_db.update(_db.queueItemsTable)
            ..where((t) => t.isCurrent.equals(true)))
          .write(QueueItemsTableCompanion(positionMs: Value(positionMs)));
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to update queue position', e));
    }
  }

}
