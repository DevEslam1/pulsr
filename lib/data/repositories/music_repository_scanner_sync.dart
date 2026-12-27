part of 'music_repository.dart';

/// Scanner sync, CUE expansion, orphan cleanup, safe deletion, and download
/// reconciliation for [MusicRepository].
mixin _MusicRepositoryScannerSync {
  AppDatabase get _db;

  // --- BATCH INSERT / SYNC FROM SCANNER & ORPHAN CLEANUP ---
  Future<Result<void>> syncScannedMusic({
    required List<SongsTableCompanion> songs,
    required List<AlbumsTableCompanion> albums,
    required List<ArtistsTableCompanion> artists,
  }) async {
    try {
      // The v11 UNIQUE(path, cue) index is a partial/expression index and so
      // cannot be a Drift upsert target; insertAllOnConflictUpdate only
      // targets the primary key. A rescan whose MediaStore id changed for an
      // unchanged path would therefore raise UNIQUE constraint failed and
      // roll back the whole batch. Remap each incoming row onto the id already
      // owning that (path, cue) first, so the update lands on the existing row
      // and keeps its ratings/play history.
      await _db.transaction(() async {
        // Collapse legacy case-variant duplicates before remapping: the remap
        // keys on lower(path), so a single owner must exist before the upsert
        // can land on it without colliding with a loser's exact path.
        await _dedupeSongsByPath();
        final remappedSongs = await _remapSongsOntoExistingPaths(songs);
        final preservedSongs = await _preserveExistingMetadata(remappedSongs);
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(_db.songsTable, preservedSongs);
          batch.insertAllOnConflictUpdate(_db.albumsTable, albums);
          batch.insertAllOnConflictUpdate(_db.artistsTable, artists);
        });
        // Defensive second pass: the incoming batch itself may contain
        // case-variant duplicates.
        await _dedupeSongsByPath();
        final affectedAlbumIds = <int?>[
          for (final a in albums)
            if (a.id.present) a.id.value,
          for (final s in preservedSongs)
            if (s.albumId.present) s.albumId.value,
        ];
        final affectedArtistIds = <int?>[
          for (final a in artists)
            if (a.id.present) a.id.value,
          for (final s in preservedSongs)
            if (s.artistId.present) s.artistId.value,
        ];
        if (affectedAlbumIds.isNotEmpty || affectedArtistIds.isNotEmpty) {
          await _recalculateAlbumAndArtistCountsForIds(
            albumIds: affectedAlbumIds,
            artistIds: affectedArtistIds,
          );
        }
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to sync scanned music', e));
    }
  }

  /// Deduplicates local rows sharing a normalized path — prevents a downloaded
  /// song appearing twice when the scanner inserts a new row for a path already
  /// owned by a reconciled YTM row. Keep, per path, a downloaded row in
  /// preference to a plain scanned row, then the lowest id so play history
  /// survives. Child rows (playlist membership, queue slots, play history) are
  /// re-pointed to the surviving id before the loser is deleted, so the FK
  /// cascade cannot drop them. Only touched when a path genuinely has >1 local
  /// row (the UNIQUE(path,cue) index makes this unreachable in normal
  /// operation, so this is purely defensive against pre-index rows).
  Future<void> _dedupeSongsByPath() async {
    final rows = await _db
        .customSelect(
          "SELECT s1.id AS id, s1.is_downloaded AS downloaded, "
          "lower(s1.path) AS path_key "
          "FROM songs s1 "
          "WHERE s1.source = 'local' AND s1.path != '' "
          "AND s1.path NOT LIKE 'ytmusic://%' "
          "AND s1.cue_start_ms IS NULL "
          "AND lower(s1.path) IN ("
          "SELECT lower(path) FROM songs "
          "WHERE source = 'local' AND path != '' "
          "AND path NOT LIKE 'ytmusic://%' "
          "AND cue_start_ms IS NULL "
          "GROUP BY lower(path) HAVING COUNT(*) > 1)",
        )
        .get();
    if (rows.isEmpty) return;

    final groups = <String, List<(int, int)>>{};
    for (final row in rows) {
      groups
          .putIfAbsent(row.read<String>('path_key'), () => [])
          .add((row.read<int>('id'), row.read<int>('downloaded')));
    }

    for (final group in groups.values) {
      // Downloaded rows win over plain scanned rows; then the lowest id.
      group.sort((a, b) {
        if (a.$2 != b.$2) return b.$2.compareTo(a.$2);
        return a.$1.compareTo(b.$1);
      });
      final survivorId = group.first.$1;
      for (final loser in group.skip(1)) {
        await _db.customStatement(
          'DELETE FROM playlist_entries WHERE song_id = ? AND playlist_id IN '
          '(SELECT playlist_id FROM playlist_entries WHERE song_id = ?);',
          [loser.$1, survivorId],
        );
        await _db.customStatement(
          'UPDATE playlist_entries SET song_id = ? WHERE song_id = ?;',
          [survivorId, loser.$1],
        );
        await _db.customStatement(
          'UPDATE queue_items SET song_id = ? WHERE song_id = ?;',
          [survivorId, loser.$1],
        );
        await _db.customStatement(
          'UPDATE play_history SET song_id = ? WHERE song_id = ?;',
          [survivorId, loser.$1],
        );
        await _db.customStatement(
          'DELETE FROM songs WHERE id = ?;',
          [loser.$1],
        );
      }
    }
  }

  /// Rewrites incoming scanner rows so their primary key matches any existing
  /// local row that already owns the same `(lower(path), cue window)`. This
  /// turns what would be a UNIQUE(path) violation on a changed MediaStore id
  /// into a primary-key update, preserving the row id and its user data.
  Future<List<SongsTableCompanion>> _remapSongsOntoExistingPaths(
      List<SongsTableCompanion> songs) async {
    if (songs.isEmpty) return songs;

    final paths = <String>{};
    for (final c in songs) {
      final p = c.path.present ? c.path.value : null;
      if (p != null && p.isNotEmpty) paths.add(p);
    }
    if (paths.isEmpty) return songs;

    final pathList = paths.toList();
    final byKey = <(String, int), int>{};
    const batchSize = 400;

    for (var i = 0; i < pathList.length; i += batchSize) {
      final chunk = pathList.sublist(i, min(i + batchSize, pathList.length));
      // Match on lower(path): the keys below are lowercased, and a
      // case-insensitive filesystem reports the same file with different
      // casing across scans. An exact-case IN would miss the owner row and
      // insert a duplicate.
      final lowerChunk = chunk.map((p) => p.toLowerCase()).toList();
      final query = _db.selectOnly(_db.songsTable)
        ..addColumns([
          _db.songsTable.id,
          _db.songsTable.path,
          _db.songsTable.cueStartMs,
        ])
        ..where(_db.songsTable.source.equals(SongSource.local) &
            _db.songsTable.path.lower().isIn(lowerChunk));

      final rows = await query.get();
      for (final row in rows) {
        final id = row.read(_db.songsTable.id);
        final path = row.read(_db.songsTable.path);
        final cueStart = row.read(_db.songsTable.cueStartMs);
        if (id != null && path != null && path.isNotEmpty) {
          byKey[(path.toLowerCase(), cueStart ?? -1)] = id;
        }
      }
    }

    if (byKey.isEmpty) return songs;
    var changed = false;
    final out = <SongsTableCompanion>[];
    for (final c in songs) {
      final path = c.path.present ? c.path.value : null;
      final id = c.id.present ? c.id.value : null;
      if (path != null && path.isNotEmpty && id != null) {
        final key = (
          path.toLowerCase(),
          c.cueStartMs.present ? (c.cueStartMs.value ?? -1) : -1
        );
        final existingId = byKey[key];
        if (existingId != null && existingId != id) {
          out.add(c.copyWith(id: Value(existingId)));
          changed = true;
          continue;
        }
      }
      out.add(c);
    }
    return changed ? out : songs;
  }

  /// Stops a scanner pass from replacing authoritative metadata with the
  /// placeholders MediaStore uses when a container has no readable tags.
  ///
  /// A downloaded WebM/Opus (or a file whose tag write failed) is indexed by
  /// MediaStore as "Unknown Artist"/"Unknown Album" and a file-name title.
  /// Without this merge, every library rescan reverted a correctly reconciled
  /// download back to Unknown Artist.
  Future<List<SongsTableCompanion>> _preserveExistingMetadata(
      List<SongsTableCompanion> songs) async {
    if (songs.isEmpty) return songs;

    final ids = <int>{};
    for (final companion in songs) {
      if (companion.id.present) ids.add(companion.id.value);
    }
    if (ids.isEmpty) return songs;

    final existingById = <int, SongsTableData>{};
    final idList = ids.toList(growable: false);
    const chunkSize = 400;
    for (var i = 0; i < idList.length; i += chunkSize) {
      final chunk = idList.sublist(i, (i + chunkSize).clamp(0, idList.length));
      final rows = await (_db.select(_db.songsTable)
            ..where((t) => t.id.isIn(chunk)))
          .get();
      for (final row in rows) {
        existingById[row.id] = row;
      }
    }
    if (existingById.isEmpty) return songs;

    final out = <SongsTableCompanion>[];
    for (final incoming in songs) {
      if (!incoming.id.present) {
        out.add(incoming);
        continue;
      }
      final existing = existingById[incoming.id.value];
      if (existing == null) {
        out.add(incoming);
        continue;
      }
      out.add(_preserveOneScannedMetadata(incoming, existing));
    }
    return out;
  }

  SongsTableCompanion _preserveOneScannedMetadata(
    SongsTableCompanion incoming,
    SongsTableData existing,
  ) {
    final incomingTitle = incoming.title.present ? incoming.title.value : null;
    final incomingArtist =
        incoming.artist.present ? incoming.artist.value : null;
    final incomingAlbum = incoming.album.present ? incoming.album.value : null;

    final scannerLacksTags =
        MetadataPlaceholders.isUnknownArtist(incomingArtist) ||
            MetadataPlaceholders.isUnknownAlbum(incomingAlbum);
    final downloadedTitleIsSuspect = existing.isDownloaded && scannerLacksTags;

    final keepExistingTitle = (downloadedTitleIsSuspect ||
            MetadataPlaceholders.isUnknownTitle(incomingTitle)) &&
        MetadataPlaceholders.isRealTitle(existing.title);
    final keepExistingArtist =
        MetadataPlaceholders.isUnknownArtist(incomingArtist) &&
            MetadataPlaceholders.isRealArtist(existing.artist);
    final keepExistingAlbum =
        MetadataPlaceholders.isUnknownAlbum(incomingAlbum) &&
            MetadataPlaceholders.isRealAlbum(existing.album);

    final incomingGenre = incoming.genre.present ? incoming.genre.value : null;
    final incomingYear = incoming.year.present ? incoming.year.value : null;
    final incomingTrack =
        incoming.trackNumber.present ? incoming.trackNumber.value : null;
    final incomingDisc =
        incoming.discNumber.present ? incoming.discNumber.value : null;

    return incoming.copyWith(
      title: keepExistingTitle ? Value(existing.title) : incoming.title,
      artist: keepExistingArtist ? Value(existing.artist) : incoming.artist,
      album: keepExistingAlbum ? Value(existing.album) : incoming.album,
      artistId:
          keepExistingArtist ? Value(existing.artistId) : incoming.artistId,
      albumId: keepExistingAlbum ? Value(existing.albumId) : incoming.albumId,
      durationMs: incoming.durationMs.present && incoming.durationMs.value > 0
          ? incoming.durationMs
          : (existing.durationMs > 0
              ? Value(existing.durationMs)
              : incoming.durationMs),
      genre: (incomingGenre == null || incomingGenre.trim().isEmpty) &&
              (existing.genre ?? '').trim().isNotEmpty
          ? Value(existing.genre)
          : incoming.genre,
      year: incomingYear == null && existing.year != null
          ? Value(existing.year)
          : incoming.year,
      trackNumber: incomingTrack == null && existing.trackNumber != null
          ? Value(existing.trackNumber)
          : incoming.trackNumber,
      discNumber: incomingDisc == null && existing.discNumber != null
          ? Value(existing.discNumber)
          : incoming.discNumber,
      fileSize: incoming.fileSize.present && incoming.fileSize.value != null
          ? incoming.fileSize
          : (existing.fileSize != null
              ? Value(existing.fileSize)
              : incoming.fileSize),
      uri: incoming.uri.present && (incoming.uri.value ?? '').isNotEmpty
          ? incoming.uri
          : (existing.uri != null ? Value(existing.uri) : incoming.uri),
      dateAdded: incoming.dateAdded.present && incoming.dateAdded.value != null
          ? incoming.dateAdded
          : (existing.dateAdded != null
              ? Value(existing.dateAdded)
              : incoming.dateAdded),
    );
  }

  /// Deterministic negative primary key for a virtual track expanded from a
  /// CUE sheet. MediaStore ids are positive, so the two id spaces cannot
  /// overlap; the same `path` + track index always maps to the same row, which
  /// keeps repeat scans idempotent (upsert, never a fresh id).
  Future<_CueDiskCheckResult> _checkCueForContainer(
      SongsTableData container) async {
    final cuePath = MusicRepository._siblingCuePath(container.path);
    String? effectiveCuePath;
    String? rawCueContent;
    var cueReadFailed = false;

    if (cuePath.isNotEmpty && await File(cuePath).exists()) {
      try {
        rawCueContent = await File(cuePath).readAsString();
        effectiveCuePath = cuePath;
      } catch (_) {
        cueReadFailed = true;
      }
    } else if (!MusicRepository._embeddedCueMisses.contains(container.path)) {
      MusicRepository.embeddedCueProbeCount++;
      final embedded = await CueParser.extractEmbeddedCueSheet(container.path);
      if (embedded != null && embedded.isNotEmpty) {
        rawCueContent = embedded;
        effectiveCuePath = 'embedded://${container.path}';
      } else {
        MusicRepository._rememberEmbeddedCueMiss(container.path);
      }
    }

    return _CueDiskCheckResult(
      container: container,
      effectiveCuePath: effectiveCuePath,
      rawCueContent: rawCueContent,
      cueReadFailed: cueReadFailed,
    );
  }

  Future<Result<int>> expandCueSheets() async {
    try {
      final containers = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.id.isBiggerThanValue(0) &
                t.source.equals(SongSource.local) &
                t.isMissing.equals(false) &
                t.path.equals('').not() &
                t.path.like('ytmusic://%').not()))
          .get();

      // Batch-fetch existing virtual rows before the loop
      final allVirtualRows = await (_db.select(_db.songsTable)
            ..where((t) => t.cueStartMs.isNotNull()))
          .get();
      final existingVirtualByPath = <String, List<SongsTableData>>{};
      for (final row in allVirtualRows) {
        existingVirtualByPath.putIfAbsent(row.path, () => []).add(row);
      }

      // Run disk checks outside the transaction with bounded concurrency
      const diskCheckChunkSize = 32;
      final diskResults = <_CueDiskCheckResult>[];
      for (var i = 0; i < containers.length; i += diskCheckChunkSize) {
        final end = (i + diskCheckChunkSize < containers.length)
            ? i + diskCheckChunkSize
            : containers.length;
        final chunk = containers.sublist(i, end);
        final results = await Future.wait(chunk.map(_checkCueForContainer));
        diskResults.addAll(results);
      }

      final companions = <SongsTableCompanion>[];
      final newIdsByPath = <String, List<int>>{};
      final coverByContainerId = <int, String>{};
      final coveredPaths = <String>{};
      // Paths whose cue state was conclusively evaluated in this pass. Virtual
      // rows for any other path (e.g. a container that is currently missing or
      // a cue that could not be read) must be preserved: deleting them would
      // cascade away playlist entries and play history for a transient I/O
      // failure.
      final evaluatedPaths = <String>{};
      var expanded = 0;

      for (final result in diskResults) {
        final container = result.container;
        final rawCueContent = result.rawCueContent;
        final effectiveCuePath = result.effectiveCuePath;
        final cueReadFailed = result.cueReadFailed;

        if (rawCueContent == null ||
            rawCueContent.isEmpty ||
            effectiveCuePath == null) {
          MusicRepository._cueContentHashCache.remove(container.path);
          // A failed read is not evidence that the cue sheet disappeared;
          // only a definitively absent/empty cue retires its virtual rows.
          if (!cueReadFailed) evaluatedPaths.add(container.path);
          continue;
        }

        final contentHash = rawCueContent.hashCode;
        final cachedHash = MusicRepository._cueContentHashCache[container.path];
        // If the cue sheet content hasn't changed, reuse existing virtual tracks without re-parsing
        if (cachedHash != null && cachedHash == contentHash) {
          final existingVirtual =
              existingVirtualByPath[container.path] ?? const [];
          if (existingVirtual.isNotEmpty) {
            newIdsByPath[container.path] =
                existingVirtual.map((v) => v.id).toList();
            coverByContainerId[container.id] = effectiveCuePath;
            coveredPaths.add(container.path);
            evaluatedPaths.add(container.path);
            expanded += existingVirtual.length;
            continue;
          }
        }

        final chapters = CueParser.parse(rawCueContent);

        if (chapters.isEmpty) {
          evaluatedPaths.add(container.path);
          continue;
        }
        // Only whole-file album sheets are expanded. Multi-file sheets map
        // chapters onto several source files; expanding the wrong window on
        // this one file would fabricate playback, so skip them.
        final fileNames = chapters
            .map((c) => (c.fileName ?? '').toLowerCase())
            .where((f) => f.isNotEmpty)
            .toSet();
        if (fileNames.length > 1) {
          evaluatedPaths.add(container.path);
          continue;
        }
        // The cue must reference this audio file, not an unrelated sibling.
        if (fileNames.isNotEmpty &&
            !effectiveCuePath.startsWith('embedded://')) {
          final referenced = fileNames.first;
          final audioName = container.path
              .replaceAll('\\', '/')
              .split('/')
              .last
              .toLowerCase();
          if (referenced != audioName) {
            evaluatedPaths.add(container.path);
            continue;
          }
        }
        final virtual = MusicRepository.buildCueExpansion(
          container: container,
          chapters: chapters,
          cuePath: effectiveCuePath,
        );
        if (virtual.isEmpty) {
          evaluatedPaths.add(container.path);
          continue;
        }
        MusicRepository._rememberCueContentHash(container.path, contentHash);
        companions.addAll(virtual);
        newIdsByPath[container.path] = virtual.map((c) => c.id.value).toList();
        coverByContainerId[container.id] = effectiveCuePath;
        coveredPaths.add(container.path);
        evaluatedPaths.add(container.path);
        expanded += virtual.length;
      }

      await _db.transaction(() async {
        // Clear the marker on containers whose cue disappeared so they return
        // to the normal library instead of being hidden forever.
        final markers = await (_db.select(_db.songsTable)
              ..where((t) =>
                  t.cueFile.isNotNull() &
                  t.cueStartMs.isNull() &
                  t.id.isBiggerThanValue(0)))
            .get();
        final markerIdsToClear = <int>[];
        for (final marker in markers) {
          if (coveredPaths.contains(marker.path)) continue;
          // As with virtual rows, only clear markers for containers this pass
          // actually observed; an absent SD card must not unhide a file that
          // still has its cue sheet on disk.
          if (!evaluatedPaths.contains(marker.path)) continue;
          markerIdsToClear.add(marker.id);
        }

        // Drop virtual rows that no longer belong to a live expansion.
        final virtualIdsToDelete = <int>[];
        for (final row in allVirtualRows) {
          // Never delete a virtual row whose container was not conclusively
          // evaluated in this pass (missing/unreadable file): the cue could
          // return on the next scan and the row still owns playlist/history
          // references.
          if (!evaluatedPaths.contains(row.path)) continue;
          final keep = newIdsByPath[row.path];
          if (keep != null && keep.contains(row.id)) continue;
          virtualIdsToDelete.add(row.id);
        }

        await _db.batch((batch) {
          if (companions.isNotEmpty) {
            batch.insertAllOnConflictUpdate(_db.songsTable, companions);
          }
          for (final entry in coverByContainerId.entries) {
            batch.update(
              _db.songsTable,
              SongsTableCompanion(cueFile: Value(entry.value)),
              where: (t) => t.id.equals(entry.key),
            );
          }
          const batchChunkSize = 500;
          for (var i = 0; i < markerIdsToClear.length; i += batchChunkSize) {
            final end = (i + batchChunkSize < markerIdsToClear.length)
                ? i + batchChunkSize
                : markerIdsToClear.length;
            final chunk = markerIdsToClear.sublist(i, end);
            batch.update(
              _db.songsTable,
              const SongsTableCompanion(cueFile: Value(null)),
              where: (t) => t.id.isIn(chunk),
            );
          }
          for (var i = 0; i < virtualIdsToDelete.length; i += batchChunkSize) {
            final end = (i + batchChunkSize < virtualIdsToDelete.length)
                ? i + batchChunkSize
                : virtualIdsToDelete.length;
            final chunk = virtualIdsToDelete.sublist(i, end);
            batch.deleteWhere(
              _db.songsTable,
              (t) => t.id.isIn(chunk),
            );
          }
        });

        // Keep album/artist counts in step inside the transaction.
        await _recalculateAllAlbumAndArtistCounts();
      });

      return Right(expanded);
    } catch (e) {
      return Left(DatabaseFailure('Failed to expand cue sheets', e));
    }
  }

  /// Case-insensitive, separator-normalized containment check matching the
  /// scanner's own exclusion rule, so "hidden" and "missing" cannot disagree.
  static bool _isUnderExcludedFolder(
      String path, List<String> excludedFolderPrefixes) {
    if (excludedFolderPrefixes.isEmpty || path.isEmpty) return false;
    final normPath = path.toLowerCase();
    for (final folder in excludedFolderPrefixes) {
      if (folder.isEmpty) continue;
      final normFolder = folder.toLowerCase();
      // Accept both separators: the row may carry a MediaStore '/' path while
      // the stored exclusion was built with the host separator (or vice versa).
      for (final sep in const ['/', r'\']) {
        final prefix =
            normFolder.endsWith(sep) ? normFolder : '$normFolder$sep';
        if (normPath == normFolder || normPath.startsWith(prefix)) return true;
      }
    }
    return false;
  }

  /// True when the storage volume backing [path] is present/readable.
  ///
  /// Used to distinguish "the user deleted these files" from "the SD card is
  /// unmounted / storage permission was dropped": the latter must never turn
  /// the whole library into missing rows.
  static bool _isStorageVolumeAvailable(String path) {
    try {
      final norm = path.replaceAll('\\', '/');
      final parts =
          norm.split('/').where((segment) => segment.isNotEmpty).toList();
      if (parts.isEmpty) return true;
      if (norm.startsWith('/')) {
        if (parts.length >= 3 &&
            parts[0] == 'storage' &&
            parts[1] == 'emulated') {
          return Directory('/storage/emulated/${parts[2]}').existsSync();
        }
        if (parts.length >= 2 && parts[0] == 'storage') {
          return Directory('/storage/${parts[1]}').existsSync();
        }
        // Internal/root filesystem: the root always exists, so a missing
        // file under it is a real deletion.
        return true;
      }
      if (parts.length >= 2 && parts[0].endsWith(':')) {
        return Directory('${parts[0]}/').existsSync();
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<Result<void>> markSongsMissing(List<int> ids) async {
    final uniqueIds = ids.where((id) => id > 0).toSet().toList();
    if (uniqueIds.isEmpty) return const Right(null);
    try {
      const updateChunkSize = 400;
      await _db.transaction(() async {
        await _db.batch((batch) {
          for (var i = 0; i < uniqueIds.length; i += updateChunkSize) {
            final end = (i + updateChunkSize < uniqueIds.length)
                ? i + updateChunkSize
                : uniqueIds.length;
            batch.update(
              _db.songsTable,
              const SongsTableCompanion(isMissing: Value(true)),
              where: (t) => t.id.isIn(uniqueIds.sublist(i, end)),
            );
          }
        });
        await _recalculateAllAlbumAndArtistCounts();
      });
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure('Failed to mark songs missing', e));
    }
  }

  Future<Result<int>> cleanupOrphanedSongs(
    Set<int> scannedSongIds, {
    List<String> excludedFolderPrefixes = const [],
  }) async {
    try {
      // NOTE: an empty [scannedSongIds] used to abort the whole sweep to
      // protect against unmounted SD cards / OS indexing / permission drops.
      // That also meant a library whose folders were deleted kept every stale
      // row forever, and tapping those rows handed dead paths to the player.
      // Instead we still verify each local file below, but skip paths whose
      // storage volume root is unavailable so an unmounted card is untouched.

      // 1. Fetch all local songs and compute unscanned in Dart memory to avoid SQLite variable limits
      final allLocalSongs = await (_db.select(_db.songsTable)
            ..where((t) =>
                t.id.isBiggerThanValue(0) & t.source.equals(SongSource.local)))
          .get();
      // A user-excluded folder is *hidden*, not missing: the scanner drops
      // those rows from `validSongIds` by design, so treating them as absent
      // would mark them missing and let "remove missing files" hard-delete
      // real library rows (favourites, play counts, ratings).
      final unscannedSongs = allLocalSongs
          .where((s) => !scannedSongIds.contains(s.id))
          .where((s) => !_isUnderExcludedFolder(s.path, excludedFolderPrefixes))
          .toList();

      // 2. Bounded async disk checks without blocking the UI isolate or DB
      // locks: 64-wide concurrency with a cooperative yield between chunks
      // so a 10k SD-card library can't freeze scrolling while orphan
      // cleanup runs. Each check is individually error-isolated — one
      // unreadable file must not abort the whole sweep.
      final trulyMissingIds = <int>[];
      final reappearedIds = <int>[];
      const chunkSize = 64;

      for (var i = 0; i < unscannedSongs.length; i += chunkSize) {
        final end = (i + chunkSize < unscannedSongs.length)
            ? i + chunkSize
            : unscannedSongs.length;
        final chunk = unscannedSongs.sublist(i, end);
        await Future.wait(chunk.map((song) async {
          try {
            if (song.path.isEmpty) {
              trulyMissingIds.add(song.id);
            } else if (song.path.startsWith('content:')) {
              reappearedIds.add(song.id);
            } else {
              if (!_isStorageVolumeAvailable(song.path)) {
                // Volume unmounted or unreachable: leave the row untouched.
                return;
              }
              final exists = await File(song.path).exists();
              if (exists) {
                reappearedIds.add(song.id);
              } else {
                trulyMissingIds.add(song.id);
              }
            }
          } catch (_) {
            // Treat unreadable as missing (marks row, never deletes).
            trulyMissingIds.add(song.id);
          }
        }));
        // Yield to the event loop so UI frames interleave with SD I/O.
        await Future<void>.delayed(Duration.zero);
      }

      // Re-verify the small truly-missing set right before the write: a
      // file reappearing in the scan→check→write gap would otherwise be
      // marked missing until the next scan. content: URIs skip disk I/O.
      final reverifiedMissing = <int>[];
      final reverifiedReappeared = <int>[];
      final unscannedById = {for (final s in unscannedSongs) s.id: s};
      for (final id in trulyMissingIds) {
        final song = unscannedById[id];
        if (song == null) continue;
        if (song.path.isEmpty || song.path.startsWith('content:')) {
          reverifiedMissing.add(id);
          continue;
        }
        if (!_isStorageVolumeAvailable(song.path)) continue;
        try {
          if (await File(song.path).exists()) {
            reverifiedReappeared.add(id);
          } else {
            reverifiedMissing.add(id);
          }
        } catch (_) {
          reverifiedMissing.add(id);
        }
      }
      trulyMissingIds
        ..clear()
        ..addAll(reverifiedMissing);
      reappearedIds.addAll(reverifiedReappeared);

      // P0-6: The missing/active flag writes and the denormalized
      // album/artist count rewrites are one transaction: a crash between them
      // would otherwise leave counts disagreeing with the rows they describe.
      const updateChunkSize = 400;
      await _db.transaction(() async {
        await _db.batch((batch) {
          if (trulyMissingIds.isNotEmpty) {
            for (var i = 0; i < trulyMissingIds.length; i += updateChunkSize) {
              final end = (i + updateChunkSize < trulyMissingIds.length)
                  ? i + updateChunkSize
                  : trulyMissingIds.length;
              final chunk = trulyMissingIds.sublist(i, end);
              batch.update(
                _db.songsTable,
                const SongsTableCompanion(isMissing: Value(true)),
                where: (t) => t.id.isIn(chunk),
              );
            }
          }

          // Ensure newly/currently scanned songs and reappeared songs are marked active (not missing)
          final activeIds = [...scannedSongIds, ...reappearedIds];
          if (activeIds.isNotEmpty) {
            for (var i = 0; i < activeIds.length; i += updateChunkSize) {
              final end = (i + updateChunkSize < activeIds.length)
                  ? i + updateChunkSize
                  : activeIds.length;
              final chunk = activeIds.sublist(i, end);
              batch.update(
                _db.songsTable,
                const SongsTableCompanion(isMissing: Value(false)),
                where: (t) => t.id.isIn(chunk),
              );
            }
          }
        });

        final markedMissingCount = trulyMissingIds.length;

        // Recalculate song counts using active (non-missing) local non-CUE songs
        // and prune albums/artists whose song_count dropped to 0.
        await _recalculateAllAlbumAndArtistCounts();

        return markedMissingCount;
      });

      return Right(trulyMissingIds.length);
    } catch (e) {
      return Left(DatabaseFailure('Failed to cleanup orphaned items', e));
    }
  }

  Future<Result<int>> hardDeleteMissingSongs() async {
    try {
      final deletedCount = await (_db.delete(_db.songsTable)
            ..where((t) =>
                t.isMissing.equals(true) & t.source.equals(SongSource.local)))
          .go();

      await _recalculateAllAlbumAndArtistCounts();

      return Right(deletedCount);
    } catch (e) {
      return Left(DatabaseFailure('Failed to hard delete missing songs', e));
    }
  }

  Future<Result<void>> deleteSongs(List<int> ids) async {
    final res = await deleteSongsWithReport(ids);
    return res.fold(Left.new, (_) => const Right(null));
  }

  /// Resolves the directories Pulsr is allowed to delete local audio from.
  /// Shared with the download-artifact path so both delete surfaces enforce
  /// the same containment policy.
  Future<List<String>> _allowedDeleteRoots() => allowedAppDeleteRoots();

  /// Defensive containment check before deleting a local file. Requires the
  /// path to be a non-empty absolute audio file whose canonical location sits
  /// under an allowed app root. If no root can be resolved, the delete is
  /// refused (fail safe).
  Future<bool> _isSafeLocalDeletePath(String path) async {
    final file = await resolveDeletableAudioFile(
      path,
      allowedExtensions: AudioFormats.supportedExtensions.toList(),
      roots: await _allowedDeleteRoots(),
      logCategory: 'MusicRepository',
    );
    return file != null;
  }

  /// Asks the platform to delete a MediaStore row (and the file behind it).
  /// Returns false on non-Android hosts, when the plugin is missing, or when
  /// the platform reports that it removed nothing.
  Future<bool> _deleteViaMediaStore(String path) async {
    if (!Platform.isAndroid) return false;
    try {
      final deleted = await const MethodChannel(PulsrChannels.ytDownload)
          .invokeMethod<bool>('deleteFromMusic', {'path': path}).timeout(
              const Duration(seconds: 2));
      return deleted ?? false;
    } catch (e, st) {
      ErrorLogger.log('MediaStore delete failed for "$path"',
          error: e, stackTrace: st, category: 'MusicRepository');
      return false;
    }
  }

  Future<Result<List<int>>> deleteSongsWithReport(List<int> ids) async {
    if (ids.isEmpty) return const Right([]);
    try {
      // Chunk large id lists: a "select all" delete over a 10k library would
      // otherwise exceed SQLite's bound-variable limit. The DB portion is one
      // transaction so counts/memberships cannot be left half-applied.
      const chunkSize = 400;
      final songs = <SongsTableData>[];
      final affectedPlaylistIds = <int>{};
      await _db.transaction(() async {
        for (var i = 0; i < ids.length; i += chunkSize) {
          final chunk = ids.sublist(i, min(i + chunkSize, ids.length));
          songs.addAll(await (_db.select(_db.songsTable)
                ..where((t) => t.id.isIn(chunk)))
              .get());
          // Snapshot affected playlists BEFORE the FK cascade wipes membership.
          final playlistIds =
              await (_db.selectOnly(_db.playlistEntriesTable, distinct: true)
                    ..where(_db.playlistEntriesTable.songId.isIn(chunk))
                    ..addColumns([_db.playlistEntriesTable.playlistId]))
                  .map((r) => r.read(_db.playlistEntriesTable.playlistId))
                  .get();
          affectedPlaylistIds.addAll(playlistIds.whereType<int>());
        }
        for (var i = 0; i < ids.length; i += chunkSize) {
          final chunk = ids.sublist(i, min(i + chunkSize, ids.length));
          await (_db.delete(_db.songsTable)..where((t) => t.id.isIn(chunk)))
              .go();
        }
        await _recalculateAllAlbumAndArtistCounts();
      });

      for (final song in songs) {
        if (song.source != SongSource.local) continue;
        if (song.cueStartMs != null) continue;
        final path = song.path;
        if (path.isEmpty || path.startsWith('ytmusic://')) continue;
        try {
          // App-owned files (downloads, cache) are removed directly under the
          // containment guard. Library files in a shared collection cannot be
          // File.delete()'d under scoped storage, so they go through the same
          // MediaStore request the download path uses. Without this the row was
          // deleted but the file survived, and the next scan re-indexed the
          // track with no favourites, ratings or play count.
          if (await _isSafeLocalDeletePath(path)) {
            final file = File(path);
            if (await file.exists()) await file.delete();
          } else if (!await _deleteViaMediaStore(path)) {
            ErrorLogger.log(
              'Deleted song ${song.id} from the library but left its file in place: $path',
              category: 'MusicRepository',
            );
          }
        } catch (e, st) {
          ErrorLogger.log('Failed to delete file for song ${song.id}',
              error: e, stackTrace: st, category: 'MusicRepository');
        }
      }

      if (affectedPlaylistIds.isNotEmpty) {
        ErrorLogger.log(
            'deleteSongs cascaded ${ids.length} song(s) out of ${affectedPlaylistIds.length} playlist(s): $affectedPlaylistIds',
            category: 'MusicRepository');
      }
      return Right(affectedPlaylistIds.toList());
    } catch (e) {
      return Left(DatabaseFailure('Failed to delete songs', e));
    }
  }

  /// Chooses the best real metadata for a merged download row. The existing
  /// row wins, then the download's known value, then the scanner's.
  static String _bestMetadata(
    String current,
    String? downloaded,
    String? scanned,
    bool Function(String?) isPlaceholder,
  ) {
    if (!isPlaceholder(current)) return current;
    if (downloaded != null && !isPlaceholder(downloaded)) return downloaded;
    if (scanned != null && !isPlaceholder(scanned)) return scanned;
    return current;
  }

  /// For a row the scanner created while saving, the download's known value is
  /// authoritative: MediaStore may have guessed from the file name or found no
  /// tags at all.
  static String _downloadedMetadata(
    String scanned,
    String? downloaded,
    bool Function(String?) isPlaceholder,
  ) =>
      (downloaded != null && !isPlaceholder(downloaded)) ? downloaded : scanned;

  static const String _activeLocalNonCueSongSqlPredicate =
      "songs.is_missing = 0 AND songs.source = '${SongSource.local}' "
      "AND songs.path NOT LIKE 'ytmusic://%' "
      "AND (songs.cue_file IS NULL OR songs.cue_start_ms IS NOT NULL)";

  Future<void> _recalculateAllAlbumAndArtistCounts() async {
    await _db.customStatement(
      'UPDATE albums SET song_count = ('
      'SELECT COUNT(*) FROM songs '
      'WHERE songs.album_id = albums.id AND $_activeLocalNonCueSongSqlPredicate'
      '), year = ('
      'SELECT MAX(songs.year) FROM songs '
      'WHERE songs.album_id = albums.id AND songs.year IS NOT NULL AND songs.year > 0 '
      'AND $_activeLocalNonCueSongSqlPredicate'
      ');',
    );
    await _db.customStatement(
      'UPDATE artists SET song_count = ('
      'SELECT COUNT(*) FROM songs '
      'WHERE songs.artist_id = artists.id AND $_activeLocalNonCueSongSqlPredicate'
      '), album_count = ('
      'SELECT COUNT(DISTINCT songs.album_id) FROM songs '
      'WHERE songs.artist_id = artists.id AND songs.album_id IS NOT NULL '
      'AND $_activeLocalNonCueSongSqlPredicate'
      ');',
    );
    await _db.customStatement(
      'DELETE FROM albums WHERE song_count <= 0;',
    );
    await _db.customStatement(
      'DELETE FROM artists WHERE song_count <= 0;',
    );
  }

  Future<void> _recalculateAlbumAndArtistCountsForIds({
    Iterable<int?> albumIds = const [],
    Iterable<int?> artistIds = const [],
  }) async {
    const chunkSize = 400;
    final uniqueAlbumIds =
        albumIds.whereType<int>().where((id) => id > 0).toSet().toList();
    for (var i = 0; i < uniqueAlbumIds.length; i += chunkSize) {
      final chunk = uniqueAlbumIds.sublist(
        i,
        (i + chunkSize).clamp(0, uniqueAlbumIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customStatement(
        'UPDATE albums SET song_count = ('
        'SELECT COUNT(*) FROM songs '
        'WHERE songs.album_id = albums.id AND $_activeLocalNonCueSongSqlPredicate'
        '), year = ('
        'SELECT MAX(songs.year) FROM songs '
        'WHERE songs.album_id = albums.id AND songs.year IS NOT NULL AND songs.year > 0 '
        'AND $_activeLocalNonCueSongSqlPredicate'
        ') WHERE id IN ($placeholders);',
        chunk,
      );
      await _db.customStatement(
        'DELETE FROM albums WHERE id IN ($placeholders) AND song_count <= 0;',
        chunk,
      );
    }

    final uniqueArtistIds =
        artistIds.whereType<int>().where((id) => id > 0).toSet().toList();
    for (var i = 0; i < uniqueArtistIds.length; i += chunkSize) {
      final chunk = uniqueArtistIds.sublist(
        i,
        (i + chunkSize).clamp(0, uniqueArtistIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customStatement(
        'UPDATE artists SET song_count = ('
        'SELECT COUNT(*) FROM songs '
        'WHERE songs.artist_id = artists.id AND $_activeLocalNonCueSongSqlPredicate'
        '), album_count = ('
        'SELECT COUNT(DISTINCT songs.album_id) FROM songs '
        'WHERE songs.artist_id = artists.id AND songs.album_id IS NOT NULL '
        'AND $_activeLocalNonCueSongSqlPredicate'
        ') WHERE id IN ($placeholders);',
        chunk,
      );
      await _db.customStatement(
        'DELETE FROM artists WHERE id IN ($placeholders) AND song_count <= 0;',
        chunk,
      );
    }
  }

  Future<int?> _findOrCreateArtistId(String artistName) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return null;
    final existing = await (_db.select(_db.artistsTable)
          ..where((t) => t.name.lower().equals(trimmed.toLowerCase()))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    return _db.into(_db.artistsTable).insert(
          ArtistsTableCompanion.insert(
            name: trimmed,
            songCount: const Value(1),
          ),
        );
  }

  Future<int?> _findOrCreateAlbumId({
    required String albumTitle,
    required String artistName,
    int? artistId,
    String? artworkUri,
  }) async {
    final trimmedTitle = albumTitle.trim();
    if (trimmedTitle.isEmpty) return null;
    final trimmedArtist = artistName.trim();
    final existing = await (_db.select(_db.albumsTable)
          ..where((t) =>
              t.title.lower().equals(trimmedTitle.toLowerCase()) &
              t.artist.lower().equals(trimmedArtist.toLowerCase()))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    return _db.into(_db.albumsTable).insert(
          AlbumsTableCompanion.insert(
            title: trimmedTitle,
            artist: Value(trimmedArtist),
            artistId: Value(artistId),
            artworkUri: Value(artworkUri),
            songCount: const Value(1),
          ),
        );
  }

  Future<void> _migrateSongReferencesAndDelete({
    required int fromId,
    required int toId,
  }) async {
    if (fromId == toId) return;
    await _db.customStatement(
      'DELETE FROM playlist_entries WHERE song_id = ? AND playlist_id IN '
      '(SELECT playlist_id FROM playlist_entries WHERE song_id = ?);',
      [fromId, toId],
    );
    await _db.customStatement(
      'UPDATE playlist_entries SET song_id = ? WHERE song_id = ?;',
      [toId, fromId],
    );
    await _db.customStatement(
      'UPDATE queue_items SET song_id = ? WHERE song_id = ?;',
      [toId, fromId],
    );
    await _db.customStatement(
      'UPDATE play_history SET song_id = ? WHERE song_id = ?;',
      [toId, fromId],
    );
    await (_db.delete(_db.songsTable)..where((t) => t.id.equals(fromId))).go();
  }

  Future<Result<int?>> reconcileDownloadedSong({
    required int oldId,
    required String newPath,
    String? contentUri,
    SongsTableData? fallbackSong,
  }) async {
    try {
      int? survivingId;
      final fileExists = await File(newPath).exists();

      await _db.transaction(() async {
        final oldRow = await (_db.select(_db.songsTable)
              ..where((t) => t.id.equals(oldId)))
            .getSingleOrNull();

        // Find the row the scanner minted for the downloaded file (case-insensitive).
        var newRow = await (_db.select(_db.songsTable)
              ..where((t) => t.path.lower().equals(newPath.toLowerCase()))
              ..orderBy([
                (t) => OrderingTerm(
                    expression: t.dateAdded, mode: OrderingMode.desc)
              ])
              ..limit(1))
            .getSingleOrNull();

        // Fallback: match on normalized metadata
        final matchMetadata = oldRow ?? fallbackSong;
        if (newRow == null && matchMetadata != null) {
          newRow = await (_db.select(_db.songsTable)
                ..where((t) =>
                    (t.source.equals(SongSource.local) |
                        t.isDownloaded.equals(true)) &
                    t.path.equals('').not() &
                    t.path.like('ytmusic://%').not() &
                    t.title.lower().equals(matchMetadata.title.toLowerCase()) &
                    t.artist
                        .lower()
                        .equals(matchMetadata.artist.toLowerCase()) &
                    t.durationMs.isBetweenValues(
                        matchMetadata.durationMs - 5000,
                        matchMetadata.durationMs + 5000))
                ..orderBy([
                  (t) => OrderingTerm(
                      expression: t.dateAdded, mode: OrderingMode.desc)
                ])
                ..limit(1))
              .getSingleOrNull();

          // Verify the matched row is not flagged as missing (R3-02)
          if (newRow != null && newRow.isMissing) {
            newRow = null;
          }
          // A metadata match on a *different* path that still exists is an
          // unrelated same-title local track, not this download. Hijacking it
          // marked that file downloaded and orphaned the new one.
          if (newRow != null &&
              newRow.path.toLowerCase() != newPath.toLowerCase()) {
            var matchedPathExists = false;
            try {
              matchedPathExists =
                  newRow.path.isNotEmpty && await File(newRow.path).exists();
            } catch (e, st) {
              ErrorLogger.logSwallowed(
                  'MusicRepository._migrateSongReferencesAndDelete.pathExists',
                  e,
                  st);
            }
            if (matchedPathExists) newRow = null;
          }
        }

        final affectedAlbumIds = <int?>{oldRow?.albumId, newRow?.albumId};
        final affectedArtistIds = <int?>{oldRow?.artistId, newRow?.artistId};

        if (newRow == null) {
          if (fileExists) {
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            final pathDupes = await (_db.select(_db.songsTable)
                  ..where((t) =>
                      t.path.lower().equals(newPath.toLowerCase()) &
                      t.id.equals(oldId).not()))
                .get();
            for (final d in pathDupes) {
              affectedAlbumIds.add(d.albumId);
              affectedArtistIds.add(d.artistId);
            }

            if (oldRow != null) {
              var mergedPlayCount = oldRow.playCount;
              var mergedFavorite = oldRow.isFavorite;
              var mergedLastPlayed = oldRow.lastPlayed;
              var mergedLastPos = oldRow.lastPositionMs;
              var mergedGenre = oldRow.genre;

              // Migrate FKs and delete duplicate path rows BEFORE updating oldId's
              // path to newPath so idx_songs_path_cue UNIQUE is never violated.
              for (final d in pathDupes) {
                mergedPlayCount += d.playCount;
                mergedFavorite = mergedFavorite || d.isFavorite;
                if (d.lastPlayed != null &&
                    (mergedLastPlayed == null ||
                        d.lastPlayed! > mergedLastPlayed)) {
                  mergedLastPlayed = d.lastPlayed;
                  mergedLastPos = d.lastPositionMs;
                }
                mergedGenre ??= d.genre;
                try {
                  await _migrateSongReferencesAndDelete(
                    fromId: d.id,
                    toId: oldId,
                  );
                } catch (e, st) {
                  ErrorLogger.log(
                    'Failed to merge duplicate song row ${d.id} into $oldId',
                    error: e,
                    stackTrace: st,
                    category: 'MusicRepository',
                  );
                  rethrow;
                }
              }

              final resolvedDateAdded = (oldRow.dateAdded ?? 0) > 0
                  ? (oldRow.dateAdded! < 10000000000
                      ? oldRow.dateAdded! * 1000
                      : oldRow.dateAdded!)
                  : nowMs;
              final bestTitle = _bestMetadata(oldRow.title, fallbackSong?.title,
                  null, MetadataPlaceholders.isUnknownTitle);
              final bestArtist = _bestMetadata(
                  oldRow.artist,
                  fallbackSong?.artist,
                  null,
                  MetadataPlaceholders.isUnknownArtist);
              final bestAlbum = _bestMetadata(oldRow.album, fallbackSong?.album,
                  null, MetadataPlaceholders.isUnknownAlbum);

              final resolvedArtistId = await _findOrCreateArtistId(bestArtist);
              final resolvedAlbumId = await _findOrCreateAlbumId(
                albumTitle: bestAlbum,
                artistName: bestArtist,
                artistId: resolvedArtistId,
                artworkUri: oldRow.artworkUri,
              );
              affectedArtistIds.add(resolvedArtistId);
              affectedAlbumIds.add(resolvedAlbumId);

              await (_db.update(_db.songsTable)
                    ..where((t) => t.id.equals(oldId)))
                  .write(
                SongsTableCompanion(
                  path: Value(newPath),
                  title: Value(bestTitle),
                  artist: Value(bestArtist),
                  album: Value(bestAlbum),
                  artistId: Value(resolvedArtistId),
                  albumId: Value(resolvedAlbumId),
                  genre: Value(mergedGenre),
                  isFavorite: Value(mergedFavorite),
                  playCount: Value(mergedPlayCount),
                  lastPlayed: Value(mergedLastPlayed),
                  lastPositionMs: Value(mergedLastPos),
                  durationMs: oldRow.durationMs <= 0 &&
                          (fallbackSong?.durationMs ?? 0) > 0
                      ? Value(fallbackSong!.durationMs)
                      : const Value.absent(),
                  source: const Value(SongSource.local),
                  isMissing: const Value(false),
                  isDownloaded: const Value(true),
                  dateAdded: Value(resolvedDateAdded),
                  uri: contentUri != null && contentUri.isNotEmpty
                      ? Value(contentUri)
                      : const Value.absent(),
                  remoteId: (oldRow.remoteId ?? '').trim().isEmpty &&
                          (fallbackSong?.remoteId ?? '').trim().isNotEmpty
                      ? Value(fallbackSong!.remoteId)
                      : const Value.absent(),
                  remoteArtworkUrl:
                      (oldRow.remoteArtworkUrl ?? '').trim().isEmpty &&
                              (fallbackSong?.remoteArtworkUrl ?? '')
                                  .trim()
                                  .isNotEmpty
                          ? Value(fallbackSong!.remoteArtworkUrl)
                          : const Value.absent(),
                  bitrateKbps: fallbackSong?.bitrateKbps != null
                      ? Value(fallbackSong!.bitrateKbps)
                      : const Value.absent(),
                  codec: fallbackSong?.codec != null
                      ? Value(fallbackSong!.codec)
                      : const Value.absent(),
                  sampleRate: fallbackSong?.sampleRate != null
                      ? Value(fallbackSong!.sampleRate)
                      : const Value.absent(),
                ),
              );
              survivingId = oldId;
              await _recalculateAlbumAndArtistCountsForIds(
                albumIds: affectedAlbumIds,
                artistIds: affectedArtistIds,
              );
            } else if (fallbackSong != null) {
              var mergedPlayCount = fallbackSong.playCount;
              var mergedFavorite = fallbackSong.isFavorite;
              var mergedLastPlayed = fallbackSong.lastPlayed;
              var mergedLastPos = fallbackSong.lastPositionMs;
              var mergedGenre = fallbackSong.genre;

              final effectiveAlbum = fallbackSong.album.isNotEmpty
                  ? fallbackSong.album
                  : 'YouTube Music';
              final resolvedArtistId =
                  await _findOrCreateArtistId(fallbackSong.artist);
              final resolvedAlbumId = await _findOrCreateAlbumId(
                albumTitle: effectiveAlbum,
                artistName: fallbackSong.artist,
                artistId: resolvedArtistId,
                artworkUri: fallbackSong.artworkUri,
              );
              affectedArtistIds.add(resolvedArtistId);
              affectedAlbumIds.add(resolvedAlbumId);

              // Insert with temporary empty path if pathDupes exist so oldId
              // exists as FK target before migrating and deleting pathDupes.
              await _db.into(_db.songsTable).insert(
                    SongsTableCompanion(
                      id: Value(oldId),
                      title: Value(fallbackSong.title),
                      artist: Value(fallbackSong.artist),
                      artistId: Value(resolvedArtistId),
                      album: Value(effectiveAlbum),
                      albumId: Value(resolvedAlbumId),
                      durationMs: Value(fallbackSong.durationMs),
                      path: Value(pathDupes.isEmpty ? newPath : ''),
                      source: const Value(SongSource.local),
                      isMissing: const Value(false),
                      isDownloaded: const Value(true),
                      remoteId: Value(fallbackSong.remoteId),
                      remoteArtworkUrl: Value(fallbackSong.remoteArtworkUrl),
                      dateAdded: Value(nowMs),
                      uri: contentUri != null && contentUri.isNotEmpty
                          ? Value(contentUri)
                          : const Value.absent(),
                      bitrateKbps: fallbackSong.bitrateKbps != null
                          ? Value(fallbackSong.bitrateKbps)
                          : const Value.absent(),
                      codec: fallbackSong.codec != null
                          ? Value(fallbackSong.codec)
                          : const Value.absent(),
                      sampleRate: fallbackSong.sampleRate != null
                          ? Value(fallbackSong.sampleRate)
                          : const Value.absent(),
                    ),
                    mode: InsertMode.insertOrReplace,
                  );
              if (pathDupes.isNotEmpty) {
                for (final d in pathDupes) {
                  mergedPlayCount += d.playCount;
                  mergedFavorite = mergedFavorite || d.isFavorite;
                  if (d.lastPlayed != null &&
                      (mergedLastPlayed == null ||
                          d.lastPlayed! > mergedLastPlayed)) {
                    mergedLastPlayed = d.lastPlayed;
                    mergedLastPos = d.lastPositionMs;
                  }
                  mergedGenre ??= d.genre;
                  try {
                    await _migrateSongReferencesAndDelete(
                      fromId: d.id,
                      toId: oldId,
                    );
                  } catch (e, st) {
                    ErrorLogger.log(
                      'Failed to merge duplicate song row ${d.id} into $oldId',
                      error: e,
                      stackTrace: st,
                      category: 'MusicRepository',
                    );
                    rethrow;
                  }
                }
                await (_db.update(_db.songsTable)
                      ..where((t) => t.id.equals(oldId)))
                    .write(SongsTableCompanion(
                  path: Value(newPath),
                  playCount: Value(mergedPlayCount),
                  isFavorite: Value(mergedFavorite),
                  lastPlayed: Value(mergedLastPlayed),
                  lastPositionMs: Value(mergedLastPos),
                  genre: Value(mergedGenre),
                ));
              }
              survivingId = oldId;
              await _recalculateAlbumAndArtistCountsForIds(
                albumIds: affectedAlbumIds,
                artistIds: affectedArtistIds,
              );
            }
          }
          return;
        }

        final newData = newRow;
        final targetId = newData.id;
        survivingId = targetId;

        if (oldRow == null || oldRow.id == targetId) {
          // The scanner already owns the path (or the download row itself is
          // the target). Adopt the download's metadata instead of trusting
          // MediaStore, which falls back to "Unknown Artist" when the
          // container carries no readable tags (WebM/Opus) and otherwise
          // guesses the title from the file name.
          final duplicateOthers = await (_db.select(_db.songsTable)
                ..where((t) =>
                    t.path.lower().equals(newPath.toLowerCase()) &
                    t.id.equals(targetId).not()))
              .get();
          var mergedPlayCount = newData.playCount;
          var mergedFavorite = newData.isFavorite;
          var mergedLastPlayed = newData.lastPlayed;
          var mergedLastPos = newData.lastPositionMs;
          var mergedGenre = newData.genre;
          for (final dupe in duplicateOthers) {
            affectedAlbumIds.add(dupe.albumId);
            affectedArtistIds.add(dupe.artistId);
            mergedPlayCount += dupe.playCount;
            mergedFavorite = mergedFavorite || dupe.isFavorite;
            if (dupe.lastPlayed != null &&
                (mergedLastPlayed == null ||
                    dupe.lastPlayed! > mergedLastPlayed)) {
              mergedLastPlayed = dupe.lastPlayed;
              mergedLastPos = dupe.lastPositionMs;
            }
            mergedGenre ??= dupe.genre;
            try {
              await _migrateSongReferencesAndDelete(
                fromId: dupe.id,
                toId: targetId,
              );
            } catch (e, st) {
              ErrorLogger.log(
                'Failed to merge duplicate song row ${dupe.id} into $targetId',
                error: e,
                stackTrace: st,
                category: 'MusicRepository',
              );
              rethrow;
            }
          }

          final bestTitle = _downloadedMetadata(newData.title,
              fallbackSong?.title, MetadataPlaceholders.isUnknownTitle);
          final bestArtist = _downloadedMetadata(newData.artist,
              fallbackSong?.artist, MetadataPlaceholders.isUnknownArtist);
          final bestAlbum = _downloadedMetadata(newData.album,
              fallbackSong?.album, MetadataPlaceholders.isUnknownAlbum);
          final bestDuration = newData.durationMs > 0
              ? newData.durationMs
              : (fallbackSong?.durationMs ?? 0);
          final bestRemoteId = (newData.remoteId ?? '').trim().isNotEmpty
              ? newData.remoteId
              : fallbackSong?.remoteId;
          final bestArt = (newData.remoteArtworkUrl ?? '').trim().isNotEmpty
              ? newData.remoteArtworkUrl
              : fallbackSong?.remoteArtworkUrl;

          final resolvedArtistId = await _findOrCreateArtistId(bestArtist);
          final resolvedAlbumId = await _findOrCreateAlbumId(
            albumTitle: bestAlbum,
            artistName: bestArtist,
            artistId: resolvedArtistId,
            artworkUri: newData.artworkUri,
          );
          affectedArtistIds.add(resolvedArtistId);
          affectedAlbumIds.add(resolvedAlbumId);

          await (_db.update(_db.songsTable)
                ..where((t) => t.id.equals(targetId)))
              .write(SongsTableCompanion(
            title: Value(bestTitle),
            artist: Value(bestArtist),
            album: Value(bestAlbum),
            artistId: Value(resolvedArtistId),
            albumId: Value(resolvedAlbumId),
            genre: Value(mergedGenre),
            isFavorite: Value(mergedFavorite),
            playCount: Value(mergedPlayCount),
            lastPlayed: Value(mergedLastPlayed),
            lastPositionMs: Value(mergedLastPos),
            durationMs:
                bestDuration > 0 ? Value(bestDuration) : const Value.absent(),
            path:
                newData.path != newPath ? Value(newPath) : const Value.absent(),
            source: const Value(SongSource.local),
            isMissing: const Value(false),
            isDownloaded: const Value(true),
            uri: contentUri != null && contentUri.isNotEmpty
                ? Value(contentUri)
                : const Value.absent(),
            remoteId: bestRemoteId != null && bestRemoteId.trim().isNotEmpty
                ? Value(bestRemoteId)
                : const Value.absent(),
            remoteArtworkUrl: bestArt != null && bestArt.trim().isNotEmpty
                ? Value(bestArt)
                : const Value.absent(),
          ));
          await _recalculateAlbumAndArtistCountsForIds(
            albumIds: affectedAlbumIds,
            artistIds: affectedArtistIds,
          );
          return;
        }
        final oldData = oldRow;

        try {
          await _migrateSongReferencesAndDelete(
            fromId: oldId,
            toId: targetId,
          );
        } catch (e, st) {
          ErrorLogger.log(
              'Constraint exception in reconcileDownloadedSong; marking row as missing',
              error: e,
              stackTrace: st,
              category: 'MusicRepository');
          try {
            await LibraryMaintenanceService.tombstoneSong(_db, oldId);
          } catch (tombstoneError, tombstoneSt) {
            ErrorLogger.log(
              'Failed to tombstone superseded song row $oldId',
              error: tombstoneError,
              stackTrace: tombstoneSt,
              category: 'MusicRepository',
            );
          }
        }

        // Remove any other duplicate path rows BEFORE updating targetId's path
        // to newPath so idx_songs_path_cue UNIQUE is never violated.
        final duplicateOthers = await (_db.select(_db.songsTable)
              ..where((t) =>
                  t.path.lower().equals(newPath.toLowerCase()) &
                  t.id.isNotIn([oldId, targetId])))
            .get();
        var extraPlayCount = 0;
        var extraFavorite = false;
        int? extraLastPlayed;
        int? extraLastPos;
        String? extraGenre;
        for (final dupe in duplicateOthers) {
          affectedAlbumIds.add(dupe.albumId);
          affectedArtistIds.add(dupe.artistId);
          extraPlayCount += dupe.playCount;
          extraFavorite = extraFavorite || dupe.isFavorite;
          if (dupe.lastPlayed != null &&
              (extraLastPlayed == null || dupe.lastPlayed! > extraLastPlayed)) {
            extraLastPlayed = dupe.lastPlayed;
            extraLastPos = dupe.lastPositionMs;
          }
          extraGenre ??= dupe.genre;
          try {
            await _migrateSongReferencesAndDelete(
              fromId: dupe.id,
              toId: targetId,
            );
          } catch (e, st) {
            ErrorLogger.log(
              'Failed to merge duplicate song row ${dupe.id} into $targetId',
              error: e,
              stackTrace: st,
              category: 'MusicRepository',
            );
            rethrow;
          }
        }

        // Merge stats (don't clobber — the scanned row may predate the download).
        int? mergedLastPlayed;
        if (oldData.lastPlayed != null && newData.lastPlayed != null) {
          mergedLastPlayed = oldData.lastPlayed! > newData.lastPlayed!
              ? oldData.lastPlayed
              : newData.lastPlayed;
        } else {
          mergedLastPlayed = oldData.lastPlayed ?? newData.lastPlayed;
        }
        final keepOldPosition =
            (oldData.lastPlayed ?? 0) > (newData.lastPlayed ?? 0);
        int mergedLastPos =
            keepOldPosition ? oldData.lastPositionMs : newData.lastPositionMs;
        if (extraLastPlayed != null &&
            (mergedLastPlayed == null || extraLastPlayed > mergedLastPlayed)) {
          mergedLastPlayed = extraLastPlayed;
          mergedLastPos = extraLastPos ?? mergedLastPos;
        }

        final String effectiveTitle = _bestMetadata(
            oldData.title,
            fallbackSong?.title,
            newData.title,
            MetadataPlaceholders.isUnknownTitle);
        final String effectiveArtist = _bestMetadata(
            oldData.artist,
            fallbackSong?.artist,
            newData.artist,
            MetadataPlaceholders.isUnknownArtist);
        final String effectiveAlbum = _bestMetadata(
            oldData.album,
            fallbackSong?.album,
            newData.album,
            MetadataPlaceholders.isUnknownAlbum);
        final String? effectiveRemoteArt = [
          oldData.remoteArtworkUrl,
          fallbackSong?.remoteArtworkUrl,
          newData.remoteArtworkUrl,
        ].firstWhere((v) => v != null && v.trim().isNotEmpty,
            orElse: () => null);
        final String? effectiveRemoteId = [
          oldData.remoteId,
          fallbackSong?.remoteId,
          newData.remoteId,
        ].firstWhere((v) => v != null && v.trim().isNotEmpty,
            orElse: () => null);

        final resolvedArtistId = await _findOrCreateArtistId(effectiveArtist);
        final resolvedAlbumId = await _findOrCreateAlbumId(
          albumTitle: effectiveAlbum,
          artistName: effectiveArtist,
          artistId: resolvedArtistId,
          artworkUri: newData.artworkUri ?? oldData.artworkUri,
        );
        affectedArtistIds.add(resolvedArtistId);
        affectedAlbumIds.add(resolvedAlbumId);

        await (_db.update(_db.songsTable)..where((t) => t.id.equals(targetId)))
            .write(
          SongsTableCompanion(
            title: Value(effectiveTitle),
            artist: Value(effectiveArtist),
            album: Value(effectiveAlbum),
            artistId: Value(resolvedArtistId),
            albumId: Value(resolvedAlbumId),
            genre: Value(oldData.genre ?? newData.genre ?? extraGenre),
            isFavorite: Value(
                oldData.isFavorite || newData.isFavorite || extraFavorite),
            playCount:
                Value(oldData.playCount + newData.playCount + extraPlayCount),
            lastPlayed: Value(mergedLastPlayed),
            lastPositionMs: Value(mergedLastPos),
            // Carry the video id and online remoteArtworkUrl
            remoteId: Value(effectiveRemoteId),
            remoteArtworkUrl: Value(effectiveRemoteArt),
            path:
                newData.path != newPath ? Value(newPath) : const Value.absent(),
            source: const Value(SongSource.local),
            isMissing: const Value(false),
            isDownloaded: const Value(true),
            uri: contentUri != null && contentUri.isNotEmpty
                ? Value(contentUri)
                : const Value.absent(),
          ),
        );

        await _recalculateAlbumAndArtistCountsForIds(
          albumIds: affectedAlbumIds,
          artistIds: affectedArtistIds,
        );
      });
      return Right(survivingId);
    } catch (e) {
      return Left(DatabaseFailure('Failed to reconcile downloaded song', e));
    }
  }
}

class _CueDiskCheckResult {
  final SongsTableData container;
  final String? effectiveCuePath;
  final String? rawCueContent;
  final bool cueReadFailed;

  const _CueDiskCheckResult({
    required this.container,
    required this.effectiveCuePath,
    required this.rawCueContent,
    required this.cueReadFailed,
  });
}
