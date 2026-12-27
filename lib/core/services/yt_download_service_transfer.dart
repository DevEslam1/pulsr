part of 'yt_download_service.dart';

extension _YtDownloadServiceTransfer on YtDownloadService {
  /// Downloads the audio into [dest], re-resolving when the URL is the problem.
  /// Returns the stream the bytes actually came from plus whether HTTP verified
  /// exact length — its container decides the file extension and tagging support.
  Future<({YtmStream stream, _TransferOutcome transfer})>
      _downloadAudioWithRetry({
    required YtmStream stream,
    required String videoId,
    required String quality,
    required File dest,
    required _QueuedDownload task,
    required void Function(YtDownloadProgress)? onProgress,
  }) async {
    var currentStream = stream;
    var attempts = 0;
    // 5 attempts: transient blips (dropped socket, 5xx, timeout) are common
    // on mobile, and the repository adds its own outer retries on top.
    const maxAttempts = 5;

    while (true) {
      try {
        if (task.isCanceled) {
          throw const DownloadFailure('Download canceled');
        }

        // Re-resolve anything that cannot survive the whole transfer. The
        // 5-minute playback default was the wrong bar for a download: a long
        // track on a slow link outlived it and died at 403 mid-file.
        if (currentStream.isExpiringSoon(
            YtDownloadService.requiredLifetime(currentStream))) {
          debugPrint(
              '[YtDownloadService] Stream for $videoId cannot outlive the download, re-resolving...');
          currentStream = await _resolveDownloadStream(videoId, quality,
              forceRefresh: true,
              title: task.song.title,
              artist: task.song.artist);
        }

        final transfer = await _downloadFileResilient(
          currentStream.url,
          dest,
          task,
          onProgress,
          userAgent: currentStream.userAgent,
          cookies: currentStream.cookies,
          expectedBytes: YtDownloadService.estimateBytes(currentStream),
          container: currentStream.container,
        );
        return (stream: currentStream, transfer: transfer);
      } catch (e) {
        // A mid-transfer policy flip (Wi-Fi -> cellular in Wi-Fi-only mode)
        // must park the task instead of burning five retries on the blocked
        // path.
        if (await downloadPolicyBlock() != null) rethrow;
        attempts++;
        debugPrint(
            '[YtDownloadService] Download attempt $attempts failed for $videoId: $e');

        if (e is FileSystemException ||
            e is StorageFailure ||
            e is FormatException ||
            attempts >= maxAttempts ||
            task.isCanceled) {
          rethrow;
        }

        // 429 → honour Retry-After (capped by the limiter) before anything else,
        // and tell the shared limiter: this is googlevideo answering *this*
        // device, so the native bucket is exactly the right one to cool down.
        var backedOffFor429 = false;
        if (e is YtmException &&
            (e.code == 'YTM_429' ||
                e.details?.contains('Retry-After') == true)) {
          backedOffFor429 = true;
          final retryMatch =
              RegExp(r'Retry-After:\s*(\d+)').firstMatch(e.details ?? '');
          final retrySec =
              retryMatch != null ? int.tryParse(retryMatch.group(1)!) : null;
          YtmRateLimiter.shared.onRateLimited(retrySec);
          final backoff = YtmRateLimiter.shared.cooldownRemaining;
          final wait = backoff > Duration.zero
              ? (backoff <= const Duration(seconds: 30)
                  ? backoff
                  : const Duration(seconds: 30))
              : Duration(
                  milliseconds:
                      (1000 * (1 << (attempts - 1))).clamp(1000, 15000));
          await Future.delayed(wait);
          if (task.isCanceled) rethrow;
        }

        final expiredSignature =
            e is YtmException && e.code == 'YTM_STREAM_EXPIRED';
        if (!expiredSignature && !YtmErrorClassifier.isUrlBurned(e)) {
          // A dropped connection, not a refusal: the URL still works and the
          // bytes already on disk are still valid, so the retry resumes from
          // them. Re-resolving here threw a good URL away and — because the
          // next lines used to run unconditionally — invalidated a working
          // poToken and paid for a fresh BotGuard round every time a socket
          // hiccuped.
          if (!backedOffFor429) {
            await Future.delayed(Duration(
                milliseconds: (400 * (1 << (attempts - 1))).clamp(400, 8000)));
          }
          continue;
        }

        // Burned URL: honour any active rate-limit cooldown BEFORE
        // re-resolving, otherwise the fresh resolve fails fast against the
        // cooldown and burns through all attempts in milliseconds — the
        // "first N succeed, rest fail instantly" batch pattern.
        if (!backedOffFor429) {
          final cooldown = YtmRateLimiter.shared.cooldownRemaining;
          if (cooldown > Duration.zero) {
            // Cap the wait so one 429 doesn't wedge a slot for minutes; the
            // outer repository retry covers longer blocks.
            final wait = cooldown <= const Duration(seconds: 30)
                ? cooldown
                : const Duration(seconds: 30);
            await Future.delayed(wait);
            if (task.isCanceled) {
              rethrow;
            }
          } else if (!expiredSignature && _ytmService.isBotCoolingDown) {
            // Egress/bot block with no rate-limiter window: back off briefly so
            // the re-resolve below doesn't slam straight into the fail-fast.
            await Future.delayed(Duration(
                milliseconds:
                    (1000 * (1 << (attempts - 1))).clamp(1000, 8000)));
            if (task.isCanceled) {
              rethrow;
            }
          }
        }

        final signal = YtmErrorClassifier.classify(e).signal;
        if (!expiredSignature &&
            (signal == YtmBlockSignal.botChallenge ||
                signal == YtmBlockSignal.poTokenInvalid)) {
          await _ytmService.invalidatePoToken();
          await _ytmService.ensurePoTokenReady();
        }
        currentStream = await _resolveDownloadStream(videoId, quality,
            forceRefresh: true,
            title: task.song.title,
            artist: task.song.artist);
      }
    }
  }

  Future<_TransferOutcome> _downloadFileResilient(
    String url,
    File dest,
    _QueuedDownload task,
    void Function(YtDownloadProgress)? onProgress, {
    String? userAgent,
    String? cookies,
    int? expectedBytes,
    String? container,
  }) async {
    final uri = Uri.parse(url);
    int total = -1;
    var rangesSupported = false;

    try {
      final probeReq = await _http
          .openUrl('GET', uri)
          .timeout(YtDownloadService._stallTimeout);
      _trackRequest(task.runId, probeReq);
      try {
        YtDownloadTransferPolicy.applyHeaders(probeReq, userAgent,
            cookies: cookies, range: 'bytes=0-0');
        final probeResp =
            await probeReq.close().timeout(const Duration(seconds: 20));

        final status = probeResp.statusCode;
        final acceptRanges =
            probeResp.headers.value(HttpHeaders.acceptRangesHeader);
        final contentRange =
            probeResp.headers.value(HttpHeaders.contentRangeHeader);
        if (contentRange != null && contentRange.contains('/')) {
          total = int.tryParse(contentRange.split('/').last) ?? -1;
        }
        if (total <= 0 && probeResp.contentLength > 0) {
          total = probeResp.contentLength;
        }

        if (status == HttpStatus.forbidden ||
            status == HttpStatus.unauthorized) {
          await YtDownloadHttpSupport.drainSmall(probeResp);
          throw YtmException(
              'YTM_STREAM_EXPIRED', 'HTTP $status on stream probe');
        }

        rangesSupported =
            status == HttpStatus.partialContent && acceptRanges != 'none';
        if (rangesSupported || status != HttpStatus.ok) {
          await YtDownloadHttpSupport.drainSmall(probeResp);
        } else {
          await YtDownloadHttpSupport.abortBody(probeResp);
        }
      } finally {
        _untrackRequest(task.runId, probeReq);
      }
    } catch (e) {
      if (e is YtmException || e is DownloadFailure || e is StorageFailure) {
        rethrow;
      }
      debugPrint(
          '[YtDownloadService] Range probe failed ($e); using a single request');
    }

    if (rangesSupported &&
        total >= YtDownloadTransferPolicy.minChunkThreshold) {
      return await _downloadParallel(uri, dest, total, task, onProgress,
          userAgent: userAgent, cookies: cookies, container: container);
    }

    return await _downloadSequential(uri, dest, task, onProgress,
        userAgent: userAgent,
        cookies: cookies,
        expectedBytes: expectedBytes,
        container: container);
  }

  Future<String?> _saveToLocalMusicFallback(
      File temp, String displayName) async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, 'PulsrDownloads'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final target = File(p.join(dir.path, displayName));
      await temp.copy(target.path);
      return target.path;
    } on FileSystemException catch (e) {
      YtDownloadHttpSupport.throwStorageOrOriginal(e);
    }
  }

  Future<void> _saveSidecarLrc(
    String finalPath,
    String lrcText, {
    String? contentUri,
  }) async {
    await DownloadService.writeSidecarLrc(finalPath, lrcText);
    final sibling = File('${p.withoutExtension(finalPath)}.lrc');
    try {
      if (await sibling.exists()) return;
    } catch (e, st) {
      ErrorLogger.log('Failed checking sibling LRC file',
          error: e, stackTrace: st, category: 'download');
    }

    // Android scoped storage can deny direct sibling writes inside public
    // /Music directories; try platform helper and /Music/Lyrics fallback.
    try {
      await YtDownloadService._downloadChannel
          .invokeMethod<Object?>('writeSidecarLrc', {
        'audioPath': finalPath,
        'contentUri': contentUri,
        'lrcContent': lrcText,
      });
      if (await sibling.exists()) return;
    } catch (e, st) {
      ErrorLogger.log('Failed writing sibling LRC via native channel',
          error: e, stackTrace: st, category: 'download');
    }

    try {
      final parentDir = Directory(p.dirname(finalPath));
      if (!await parentDir.exists()) return;
      final lyricsDir = Directory(p.join(parentDir.path, 'Lyrics'));
      if (!await lyricsDir.exists()) {
        await lyricsDir.create();
      }
      final alt = File(p.join(
          lyricsDir.path, '${p.basenameWithoutExtension(finalPath)}.lrc'));
      await alt.writeAsString(lrcText);
    } catch (e, st) {
      // Best-effort: local app cache remains available via LyricsRepository.
      ErrorLogger.log('Failed writing fallback LRC file',
          error: e, stackTrace: st, category: 'download');
    }
  }
}
