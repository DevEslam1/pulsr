part of 'yt_download_service.dart';

extension _YtDownloadServiceParallel on YtDownloadService {
  Future<_TransferOutcome> _downloadParallel(
    Uri uri,
    File dest,
    int total,
    _QueuedDownload task,
    void Function(YtDownloadProgress)? onProgress, {
    String? userAgent,
    String? cookies,
    String? container,
  }) async {
    if (total < YtDownloadTransferPolicy.minChunkThreshold) {
      return await _downloadSequential(uri, dest, task, onProgress,
          userAgent: userAgent,
          cookies: cookies,
          expectedBytes: total,
          container: container);
    }

    final stopwatch = Stopwatch()..start();
    double throughputMbps = 10.0;
    try {
      if (getIt.isRegistered<AdaptiveBufferEngine>()) {
        throughputMbps = getIt<AdaptiveBufferEngine>().averageNetworkSpeedMbps;
      }
    } catch (e) {
      ErrorLogger.addBreadcrumb(
        'Adaptive throughput unavailable, using default chunk plan ($e)',
        category: 'download',
      );
    }
    var concurrentChunks = YtDownloadTransferPolicy.optimalChunkCount(
      total,
      throughputMbps: throughputMbps,
    );
    final tempParts = <File>[];
    final dir = dest.parent;
    final stamp = File('${dest.path}.parts');

    // Parts left behind by an earlier attempt are reusable only if they were
    // written for a body of exactly this size and container.
    final baseStamp = YtDownloadService.resumeStampFor(
        container: container ?? 'bin',
        expectedBytes: total,
        videoId: task.song.remoteId);
    var expectedStamp = '$baseStamp|chunks=$concurrentChunks';
    var resumable = false;
    try {
      if (await stamp.exists()) {
        final existing = (await stamp.readAsString()).trim();
        final prefix = '$baseStamp|chunks=';
        if (existing.startsWith(prefix)) {
          final previousChunks =
              int.tryParse(existing.substring(prefix.length));
          if (previousChunks != null &&
              previousChunks >= 1 &&
              previousChunks <= 8) {
            concurrentChunks = previousChunks;
            expectedStamp = existing;
          }
        }
        resumable = existing == expectedStamp;
      }
    } catch (e, st) {
      ErrorLogger.log('Failed checking chunk resume stamp',
          error: e, stackTrace: st, category: 'download');
    }
    if (!resumable) {
      // Clean any stale numbered parts left by an earlier chunk split.
      final partPrefix = '${p.basename(dest.path)}.part';
      try {
        await for (final entity in dir.list()) {
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (name.startsWith(partPrefix) &&
              int.tryParse(name.substring(partPrefix.length)) != null) {
            await entity.delete().catchError((_) => entity);
          }
        }
      } catch (e, st) {
        ErrorLogger.log('Failed cleaning stale chunk files',
            error: e, stackTrace: st, category: 'download');
      }
    }
    final chunkSize = (total / concurrentChunks).ceil();
    try {
      await stamp.writeAsString(expectedStamp, flush: true);
    } catch (e, st) {
      ErrorLogger.log('Failed writing chunk resume stamp',
          error: e, stackTrace: st, category: 'download');
    }

    final chunkReceived = List<int>.filled(concurrentChunks, 0);
    var sessionBytes = 0;
    var lastEmitTime = 0;
    var mergeCompleted = false;
    var keepParts = false;

    final chunkRequests = <HttpClientRequest>{};
    void abortSiblingRequests() {
      for (final req in chunkRequests.toList()) {
        try {
          req.abort();
        } catch (e, st) {
          ErrorLogger.log('Failed aborting chunk download request',
              error: e, stackTrace: st, category: 'download');
        }
      }
      chunkRequests.clear();
    }

    final futures = <Future<void>>[];

    try {
      // FIX-A02: Outer try to catch _RangeIgnored outside the inner try/finally
      try {
        try {
          final freeBytes = await YtDownloadService._downloadChannel
                  .invokeMethod<int>('getFreeDiskSpace') ??
              0;
          if (freeBytes > 0 && freeBytes < total * 2) {
            throw const StorageFailure('Insufficient storage space');
          }
        } catch (e) {
          if (e is StorageFailure || e is DownloadFailure) rethrow;
        }

        for (var i = 0; i < concurrentChunks; i++) {
          final chunkIndex = i;
          final start = i * chunkSize;
          final end =
              (i == concurrentChunks - 1) ? total - 1 : (start + chunkSize - 1);
          if (start >= total) break;

          final partFile =
              File(p.join(dir.path, '${p.basename(dest.path)}.part$i'));
          tempParts.add(partFile);

          futures.add(() async {
            final expectedSize = end - start + 1;
            var have = 0;
            try {
              if (await partFile.exists()) {
                have = resumable ? await partFile.length() : 0;
                if (have > expectedSize) have = 0;
                if (have == 0) await partFile.delete();
              }
            } catch (_) {
              have = 0;
            }
            chunkReceived[chunkIndex] = have;
            if (have == expectedSize) return;

            if (task.isCanceled) {
              throw const DownloadFailure('Download canceled');
            }

            final req = await _http
                .getUrl(uri)
                .timeout(YtDownloadService._stallTimeout);
            _trackRequest(task.runId, req);
            chunkRequests.add(req);
            try {
              YtDownloadTransferPolicy.applyHeaders(req, userAgent,
                  cookies: cookies, range: 'bytes=${start + have}-$end');
              final resp =
                  await req.close().timeout(YtDownloadService._stallTimeout);

              if (resp.statusCode == 429) {
                final retryAfter =
                    resp.headers.value(HttpHeaders.retryAfterHeader);
                final retrySec = int.tryParse(retryAfter ?? '');
                await YtDownloadHttpSupport.drainSmall(resp);
                throw YtmException('YTM_429',
                    'HTTP 429 Rate limited${retrySec != null ? ' Retry-After: $retrySec' : ''}');
              }
              if (resp.statusCode == HttpStatus.forbidden ||
                  resp.statusCode == HttpStatus.unauthorized) {
                await YtDownloadHttpSupport.drainSmall(resp);
                throw YtmException('YTM_STREAM_EXPIRED',
                    'HTTP ${resp.statusCode} on chunk $chunkIndex');
              }
              if (resp.statusCode == HttpStatus.ok ||
                  resp.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
                if (resp.statusCode == HttpStatus.ok) {
                  await YtDownloadHttpSupport.abortBody(resp);
                } else {
                  await YtDownloadHttpSupport.drainSmall(resp);
                }
                throw const _RangeIgnored();
              }
              if (resp.statusCode != HttpStatus.partialContent) {
                await YtDownloadHttpSupport.drainSmall(resp);
                throw DownloadFailure(
                    'HTTP ${resp.statusCode} for chunk $chunkIndex');
              }

              final sink = partFile.openWrite(
                  mode: have > 0 ? FileMode.append : FileMode.write);
              var unflushedBytes = 0;
              const flushThresholdBytes = 512 * 1024;
              try {
                await for (final chunk
                    in resp.timeout(YtDownloadService._stallTimeout)) {
                  if (task.isCanceled) {
                    throw const DownloadFailure('Download canceled');
                  }
                  await _assertTransferPolicy();
                  try {
                    sink.add(chunk);
                    unflushedBytes += chunk.length;
                    if (unflushedBytes >= flushThresholdBytes) {
                      unflushedBytes = 0;
                      await sink.flush();
                    }
                  } on FileSystemException catch (e) {
                    YtDownloadHttpSupport.throwStorageOrOriginal(e);
                  }
                  chunkReceived[chunkIndex] += chunk.length;
                  sessionBytes += chunk.length;
                  final totalReceived = chunkReceived.reduce((a, b) => a + b);
                  if (onProgress != null && total > 0) {
                    final now = DateTime.now().millisecondsSinceEpoch;
                    if (now - lastEmitTime > 80 || totalReceived >= total) {
                      lastEmitTime = now;
                      final elapsedSeconds =
                          stopwatch.elapsedMilliseconds / 1000.0;
                      final speedKbps = elapsedSeconds > 0
                          ? (sessionBytes / elapsedSeconds) / 1024.0
                          : 0.0;
                      final fraction = (totalReceived / total).clamp(0.0, 1.0);
                      final remainingBytes =
                          (total - totalReceived).clamp(0, total);
                      final etaSeconds = (speedKbps > 0 && remainingBytes > 0)
                          ? (remainingBytes / (speedKbps * 1024.0)).round()
                          : null;

                      onProgress(YtDownloadProgress(
                        YtDownloadStage.downloading,
                        fraction,
                        speedKbps,
                        etaSeconds,
                      ));
                    }
                  }
                }
                try {
                  await sink.flush();
                } on FileSystemException catch (e) {
                  YtDownloadHttpSupport.throwStorageOrOriginal(e);
                }
              } on FileSystemException catch (e) {
                YtDownloadHttpSupport.throwStorageOrOriginal(e);
              } finally {
                try {
                  await sink.close();
                } on FileSystemException catch (e) {
                  YtDownloadHttpSupport.throwStorageOrOriginal(e);
                }
              }
            } finally {
              _untrackRequest(task.runId, req);
              chunkRequests.remove(req);
            }
          }());
        }

        await Future.wait(futures, eagerError: true);
        if (sessionBytes > 0) {
          _sampleThroughput(sessionBytes, stopwatch.elapsed);
        }

        // Check cancellation BEFORE merge to prevent corrupt file
        if (task.isCanceled) {
          throw const DownloadFailure('Download canceled');
        }

        // Verify total received byte sum and chunk file integrity
        if (total > 0) {
          final totalReceivedBytes = chunkReceived.reduce((a, b) => a + b);
          if (totalReceivedBytes != total) {
            throw DownloadFailure(
                'Parallel download byte mismatch: received $totalReceivedBytes, expected $total');
          }
          final chunkCount = tempParts.length;
          for (int i = 0; i < chunkCount; i++) {
            final part = tempParts[i];
            if (!await part.exists()) {
              throw DownloadFailure('Chunk $i file missing after download');
            }
            final partSize = await part.length();
            final expectedSize = (i == chunkCount - 1)
                ? total - (chunkSize * (chunkCount - 1))
                : chunkSize;
            if (partSize != expectedSize) {
              throw DownloadFailure(
                  'Chunk $i incomplete: $partSize/$expectedSize bytes');
            }
          }
        }

        // Final cancellation check right before merge
        if (task.isCanceled) {
          throw const DownloadFailure('Download canceled');
        }

        final mergePartFile = File('${dest.path}.mergepart');
        final outSink = mergePartFile.openWrite();
        try {
          for (final part in tempParts) {
            if (task.isCanceled) {
              throw const DownloadFailure('Download canceled');
            }
            if (await part.exists()) {
              await outSink.addStream(part.openRead());
            }
          }
          await outSink.flush();
        } on FileSystemException catch (e) {
          YtDownloadHttpSupport.throwStorageOrOriginal(e);
        } finally {
          try {
            await outSink.close();
          } on FileSystemException catch (e) {
            YtDownloadHttpSupport.throwStorageOrOriginal(e);
          }
        }

        // Verify merged total size and atomically rename (BUG-014)
        if (total > 0) {
          final finalSize = await mergePartFile.length();
          if (finalSize != total) {
            await mergePartFile.delete().catchError((_) => mergePartFile);
            throw DownloadFailure(
                'Merged file size mismatch: $finalSize/$total');
          }
        }
        if (await mergePartFile.exists()) {
          if (await dest.exists()) {
            await dest.delete();
          }
          await mergePartFile.rename(dest.path);
        }
        mergeCompleted = true;
        await YtDownloadArtifactStore.deleteLegacySequentialPart(dest.path);
        return _TransferOutcome(
          verifiedHttpBytes: total,
          hasVerifiedHttpLength: total > 0,
        );
      } catch (e) {
        abortSiblingRequests();
        _abortRequestsForRun(task.runId);
        await Future.wait(futures.map((f) => f.catchError((_) {})));
        if (e is _RangeIgnored) {
          rethrow; // FIX-A02: Bubble _RangeIgnored to outer catch
        }
        keepParts = _partsWorthKeeping(e);
        rethrow;
      } finally {
        final mergePartFile = File('${dest.path}.mergepart');
        try {
          if (await mergePartFile.exists()) {
            await mergePartFile.delete();
          }
        } catch (e, st) {
          ErrorLogger.log('Failed deleting merge part file',
              error: e, stackTrace: st, category: 'download');
        }

        if (mergeCompleted || !keepParts) {
          for (final part in tempParts) {
            try {
              if (await part.exists()) {
                await part.delete();
              }
            } catch (e, st) {
              ErrorLogger.log('Failed deleting download chunk part',
                  error: e, stackTrace: st, category: 'download');
            }
          }
          try {
            if (await stamp.exists()) {
              await stamp.delete();
            }
          } catch (e, st) {
            ErrorLogger.log('Failed deleting resume stamp file',
                error: e, stackTrace: st, category: 'download');
          }
        }

        if (!mergeCompleted) {
          try {
            if (await dest.exists()) {
              await dest.delete();
            }
          } catch (e, st) {
            ErrorLogger.log('Failed deleting partial dest file',
                error: e, stackTrace: st, category: 'download');
          }
        }
      }
    } on _RangeIgnored {
      for (final part in tempParts) {
        try {
          if (await part.exists()) {
            await part.delete();
          }
        } catch (e, st) {
          ErrorLogger.log('Failed deleting leftover chunk part',
              error: e, stackTrace: st, category: 'download');
        }
      }
      try {
        if (await stamp.exists()) {
          await stamp.delete();
        }
      } catch (e, st) {
        ErrorLogger.log('Failed deleting leftover resume stamp',
            error: e, stackTrace: st, category: 'download');
      }
      debugPrint(
          '[YtDownloadService] Server ignored Range mid-transfer; retrying as a single request');
      return await _downloadSequential(uri, dest, task, onProgress,
          userAgent: userAgent,
          cookies: cookies,
          expectedBytes: total,
          container: container);
    }
  }
}
