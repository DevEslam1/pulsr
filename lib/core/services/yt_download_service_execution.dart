part of 'yt_download_service.dart';

extension _YtDownloadServiceExecution on YtDownloadService {
  Future<Result<int>> _executeDownload(_QueuedDownload task) async {
    final song = task.song;
    final videoId = song.remoteId!;
    final onProgress = task.onProgress;

    final policyBlock = await downloadPolicyBlock();
    if (policyBlock != null) {
      return Left(policyBlock);
    }

    File? temp;
    var bodyCommitted = false;
    File? tempArt;
    Future<String?>? artworkFuture;
    try {
      if (task.isCanceled) {
        return const Left(DownloadFailure('Download canceled'));
      }

      onProgress?.call(const YtDownloadProgress(YtDownloadStage.resolving));
      ErrorLogger.addBreadcrumb('Download resolving: $videoId',
          category: 'download', data: {'videoId': videoId});

      // 1. Ensure PoToken attestation is fresh before requesting stream
      await _ytmService.ensurePoTokenReady();

      final prefs = await SharedPreferences.getInstance();
      final quality = YtDownloadService.resolveDownloadQuality(
        override: task.quality,
        downloadQuality: prefs.getString('setting_download_quality'),
        streamingQuality: prefs.getString('setting_streaming_quality'),
      );
      final dir = await getTemporaryDirectory();
      // Download high-res master artwork in parallel with stream resolution
      // in a run-scoped path so a winding-down cancel never races a retry.
      final rawArtUrl = song.remoteArtworkUrl;
      if (rawArtUrl != null && rawArtUrl.isNotEmpty) {
        final artUrl = CachedArtwork.upgradeToHighResArtwork(rawArtUrl);
        artworkFuture = Future(() async {
          final artFile =
              File(p.join(dir.path, 'ytdl_art_${videoId}_${task.runId}.jpg'));
          for (var attempt = 1; attempt <= 2; attempt++) {
            try {
              if (task.isCanceled) {
                return null;
              }
              await _downloadFileResilient(artUrl, artFile, task, null);
              if (await artFile.exists() && await artFile.length() > 0) {
                tempArt = artFile;
                return artFile.path;
              }
            } catch (e) {
              ErrorLogger.log('Artwork download attempt $attempt failed',
                  error: e, category: 'YTM');
              if (attempt < 2) {
                await Future.delayed(const Duration(seconds: 1));
              }
            }
          }
          return null;
        });
      }

      var stream = await _resolveDownloadStream(videoId, quality,
          title: song.title, artist: song.artist);

      var ext = YtDownloadService.safeExtension(stream.container);
      final minExpected = stream.duration.inSeconds > 0
          ? YtDownloadService.estimateBytes(stream) ~/ 2
          : null;
      final committed = await YtDownloadArtifactStore.findCommittedTemp(
        dir,
        videoId,
        ext,
        minExpectedBytes: minExpected,
        quality: quality,
        container: ext,
      );
      var mimeType = stream.mimeType;

      if (committed != null) {
        temp = committed.file;
        ext = committed.ext;
        bodyCommitted = true;
      } else {
        // Pre-download storage check (BUG-06; F3: [YtDownloadService.requiredPreflightBytes]
        // avoids refusing small tracks with a 100MB floor).
        if (!await YtDownloadArtifactStore.hasFreeDiskSpace(
            YtDownloadService.requiredPreflightBytes(stream))) {
          return const Left(
              StorageFailure('Insufficient storage space for download'));
        }

        temp = File(p.join(dir.path, 'ytdl_$videoId.$ext'));

        if (task.isCanceled) {
          return const Left(DownloadFailure('Download canceled'));
        }

        onProgress
            ?.call(const YtDownloadProgress(YtDownloadStage.downloading, 0));
        ErrorLogger.addBreadcrumb('Download started: $videoId container=$ext',
            category: 'download', data: {'videoId': videoId, 'ext': ext});

        // Mirror progress into the foreground notification so the user can see it
        // with the app closed — the whole point of running the service.
        void reportProgress(YtDownloadProgress p) {
          onProgress?.call(p);
          if (p.stage == YtDownloadStage.downloading) {
            // F5: byte progress reaching 1.0 does NOT mean the job is finished —
            // tagging, saving and indexing still run — and the foreground service
            // treats `progress == 100` as "remove this job, and stop the service
            // if it was the last one". Reporting 1.0 here tore the ongoing
            // notification (and its Resume action) down a few hundred
            // milliseconds early, so hold at 99 until the `done` stage.
            final capped = p.fraction?.clamp(0.0, 0.99);
            _foreground.publish(videoId, song.title, capped);
          }
        }

        // 2. Download audio with transparent 403 re-resolution & resume (206 verified)
        final transferResult = await _downloadAudioWithRetry(
          stream: stream,
          videoId: videoId,
          quality: quality,
          dest: temp,
          task: task,
          onProgress: reportProgress,
        );
        stream = transferResult.stream;

        if (task.isCanceled) {
          return const Left(DownloadFailure('Download canceled'));
        }

        // Download integrity verification (BUG-12)
        if (!await temp.exists()) {
          return const Left(DownloadFailure('Downloaded file was not created'));
        }
        final tempSize = await temp.length();
        if (tempSize < 1024) {
          return const Left(DownloadFailure(
              'Downloaded audio file is corrupt or incomplete'));
        }
        // Only apply the heuristic bitrate/duration estimate when the server
        // did NOT give an exact Content-Length / Content-Range (M-06: prevents
        // false rejection of valid low-bitrate VBR files whose full HTTP body
        // was already verified byte-for-byte).
        final expectedBytes = YtDownloadService.estimateBytes(stream);
        if (!transferResult.transfer.hasVerifiedHttpLength &&
            stream.duration.inSeconds > 0 &&
            tempSize < expectedBytes ~/ 2) {
          return Left(DownloadFailure(
              'Download incomplete: ${tempSize ~/ 1024}KB of ~${expectedBytes ~/ 1024}KB'));
        }

        // The container has to be read from the bytes, not taken on trust. A URL
        // cache entry written by the playback path carries no YtmStream, so its
        // container was *guessed* from the URL and defaulted to m4a — which wrote
        // WebM/Opus bytes into a .m4a and then handed them to the MP4 tagger.
        mimeType = stream.mimeType;
        final sniffed = await YtDownloadService._sniffContainer(temp);
        if (sniffed != null) {
          mimeType = sniffed.mime;
          final sniffedExt = YtDownloadService.safeExtension(sniffed.ext);
          if (sniffedExt != ext) {
            ErrorLogger.addBreadcrumb(
                'Download container corrected: $ext → ${sniffed.ext}',
                category: 'download',
                data: {'videoId': videoId});
            ext = sniffedExt;
            File? renamed;
            try {
              renamed =
                  await temp.rename(p.join(dir.path, 'ytdl_$videoId.$ext'));
            } catch (e, st) {
              ErrorLogger.log('Failed renaming temp download file',
                  error: e, stackTrace: st, category: 'download');
            }
            if (renamed != null) temp = renamed;
          }
        }
      }

      // Repair placeholder metadata from the stream resolver before tagging,
      // naming the file or reconciling the library row.
      final effectiveSong = YtDownloadMetadataResolver.resolve(song, stream);

      // 3. Tagging — artwork embed + tag standardization (TagEditorPlugin) & lyrics fetch
      String? lrcText;
      try {
        final lyricsRepo = getIt.isRegistered<LyricsRepository>()
            ? getIt<LyricsRepository>()
            : null;
        if (lyricsRepo != null) {
          lrcText = await lyricsRepo
              .fetchLyricsLrc(
                title: effectiveSong.title,
                artist: effectiveSong.artist,
                album: effectiveSong.album,
                durationMs: effectiveSong.durationMs,
                videoId: videoId,
              )
              .timeout(const Duration(seconds: 8));
        }
      } catch (e, st) {
        ErrorLogger.log('Download lyrics lookup non-critical failure: $videoId',
            error: e, stackTrace: st, category: 'download');
      }

      var embeddedLyrics = false;
      if (DownloadService.carriesTags(ext)) {
        onProgress?.call(const YtDownloadProgress(YtDownloadStage.tagging));
        ErrorLogger.addBreadcrumb('Download tagging: $videoId',
            category: 'download');
        final artPath = artworkFuture != null
            ? await artworkFuture.timeout(
                const Duration(seconds: 10),
                onTimeout: () => null,
              )
            : null;
        embeddedLyrics = await _tag(temp.path, effectiveSong,
            artworkPath: artPath, lyrics: lrcText);
      }

      if (!bodyCommitted) {
        final verifiedLen = await temp.exists() ? await temp.length() : null;
        await YtDownloadArtifactStore.markCommitted(
          temp,
          videoId,
          quality: quality,
          container: ext,
          sizeBytes: verifiedLen,
        );
        bodyCommitted = true;
      }

      if (task.isCanceled) {
        return const Left(DownloadFailure('Download canceled'));
      }

      onProgress?.call(const YtDownloadProgress(YtDownloadStage.saving));
      ErrorLogger.addBreadcrumb('Download saving to MediaStore: $videoId',
          category: 'download', data: {'videoId': videoId});
      // YtDownloadService.sanitizeFilename, not _sanitize: the hardened version caps the name at
      // 180 *bytes* and dodges the Windows reserved device names. Capping at 120
      // characters let a CJK or emoji title exceed the filesystem's byte limit
      // and MediaStore refused the insert with an opaque failure.
      final displayName = YtDownloadService.sanitizeFilename(
          effectiveSong.artist, effectiveSong.title, ext);
      Object? saved;
      try {
        saved = await YtDownloadService._downloadChannel
            .invokeMethod<Object?>('saveToMusic', {
          'sourcePath': temp.path,
          'displayName': displayName,
          'title': effectiveSong.title,
          'mimeType': mimeType,
        });
      } on MissingPluginException {
        // Non-Android / desktop builds without the native MediaStore channel
        // copy directly into the app's Downloads music folder.
        saved = await _saveToLocalMusicFallback(temp, displayName);
      }
      // New platform builds return {path, contentUri}; older ones returned the
      // path directly, so accept both while the Kotlin side rolls forward.
      final finalPath = saved is Map
          ? saved['path']?.toString()
          : (saved is String ? saved : null);
      final contentUri = saved is Map ? saved['contentUri']?.toString() : null;
      if (finalPath == null || finalPath.isEmpty) {
        return const Left(DownloadFailure('MediaStore did not return a path'));
      }
      _rememberDownloadedPath(videoId, finalPath, contentUri: contentUri);

      // If container does not support embedded tags or embedding failed, save sidecar .lrc
      if ((!embeddedLyrics || !DownloadService.carriesTags(ext)) &&
          lrcText != null &&
          lrcText.trim().isNotEmpty) {
        await _saveSidecarLrc(finalPath, lrcText, contentUri: contentUri);
      }

      onProgress?.call(const YtDownloadProgress(YtDownloadStage.indexing));
      ErrorLogger.addBreadcrumb('Download indexing: $videoId',
          category: 'download', data: {'path': finalPath});
      final realBitrate = stream.bitrateKbps > 0
          ? stream.bitrateKbps
          : (quality == 'low'
              ? 64
              : quality == 'medium'
                  ? 128
                  : 160);
      final realCodec = mimeType.contains('webm') ||
              mimeType.contains('opus') ||
              ext == 'webm'
          ? 'OPUS'
          : 'AAC';
      final reconciled = await _repository.reconcileDownloadedSong(
        oldId: song.id,
        newPath: finalPath,
        fallbackSong: effectiveSong.copyWith(
          bitrateKbps: Value(realBitrate),
          codec: Value(realCodec),
          sampleRate: Value(realCodec == 'OPUS' ? 48000 : 44100),
        ),
      );

      // FIX: Downloaded song repeated twice — full rescan after reconcile creates duplicate path row
      // The file is already indexed via reconcile (old YTM row → local). Triggering a full MediaStore scan
      // inserts a second row with the new MediaStore id for the same file path, causing the double entry
      // on local. Do not rescan the whole library here; deduplication is handled inside reconcile.
      // If needed, a lightweight single-file rescan can be done, but the reconciled row is sufficient.

      AppFailure? reconcileFailure;
      final newId = reconciled.fold((f) {
        reconcileFailure = f;
        return null;
      }, (id) => id);
      if (newId == null) {
        ErrorLogger.log('Download indexing missing library row: $videoId',
            category: 'download');
        await YtDownloadArtifactStore.deleteSavedMedia(
            path: finalPath, contentUri: contentUri);
        forgetDownloadedPath(videoId);
        return Left<AppFailure, int>(reconcileFailure ??
            const DownloadFailure(
                'Downloaded file was not found in the library'));
      }
      onProgress?.call(const YtDownloadProgress(YtDownloadStage.done, 1));
      // F5: the only place allowed to report a finished transfer to the
      // foreground service, now that the byte progress is capped at 99.
      _foreground.publish(videoId, effectiveSong.title, 1);
      ErrorLogger.addBreadcrumb('Download done: $videoId',
          category: 'download', data: {'newId': newId});
      return Right<AppFailure, int>(newId);
    } on StorageFailure catch (e) {
      ErrorLogger.log('YT download storage error: ${e.message}',
          error: e, category: 'download');
      return Left(e);
    } on YtmException catch (e) {
      final classified = YtmErrorClassifier.classify(e);
      ErrorLogger.log(
          'YTM download YtmException: ${e.code} → ${classified.message}',
          error: e,
          category: 'download');
      if (e.isBotBlocked) {
        return Left(DownloadFailure(
          classified.message,
          e,
        ));
      }
      return Left(DownloadFailure(
        e.isNetwork ? 'No connection while downloading' : classified.message,
        e,
      ));
    } on PlatformException catch (e) {
      ErrorLogger.log('YT download native call failed: ${e.code}',
          error: e, category: 'YTM');
      return Left(
          DownloadFailure(e.message ?? 'Failed to save the download', e));
    } on FileSystemException catch (e) {
      try {
        YtDownloadHttpSupport.throwStorageOrOriginal(e);
      } on StorageFailure catch (sf) {
        return Left(sf);
      } catch (_) {
        return Left(DownloadFailure('Download file error: ${e.message}', e));
      }
    } catch (e, st) {
      ErrorLogger.log('YT download failed',
          error: e, stackTrace: st, category: 'YTM');
      return Left(DownloadFailure('Download failed: $e', e));
    } finally {
      final wasCanceled = task.isCanceled;
      await YtDownloadArtifactStore.cleanupScratch(
        temp: (wasCanceled && bodyCommitted) ? null : temp,
        tempArt: tempArt,
        artworkFuture: artworkFuture,
        wasCanceled: wasCanceled,
        isCurrentRun: () => _activeRunGeneration[videoId] == task.runId,
      );
    }
  }
}
