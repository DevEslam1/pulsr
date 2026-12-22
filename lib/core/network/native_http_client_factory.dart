import 'dart:async';
import 'dart:io';

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

/// Creates a platform-native [http.Client] with HTTP/2 & HTTP/3 (QUIC) support:
/// - Android: Chromium Cronet ([CronetClient]) with in-memory HTTP cache.
/// - iOS / macOS: Apple NSURLSession ([CupertinoClient]).
/// - Windows / Linux / Web / fallback: standard [http.Client].
///
/// Always gate online calls behind `NetworkAccessGuard` before invoking so
/// the Play Store `prod` (Pure offline) variant remains strictly offline.
class NativeHttpClientFactory {
  NativeHttpClientFactory._();

  static const int _defaultCacheBytes = 4 * 1024 * 1024; // 4 MiB

  static http.Client create({
    bool enableQuic = true,
    bool enableBrotli = true,
    int cacheMaxSizeBytes = _defaultCacheBytes,
    String? userAgent,
  }) {
    if (kIsWeb) {
      return http.Client();
    }
    try {
      if (Platform.isAndroid) {
        final engine = CronetEngine.build(
          cacheMode: CacheMode.memory,
          cacheMaxSize: cacheMaxSizeBytes,
          enableHttp2: true,
          enableQuic: enableQuic,
          enableBrotli: enableBrotli,
          userAgent: userAgent,
        );
        return CronetClient.fromCronetEngine(engine, closeEngine: true);
      }
      if (Platform.isIOS || Platform.isMacOS) {
        final config = URLSessionConfiguration.defaultSessionConfiguration()
          ..cache = URLCache.withCapacity(
            memoryCapacity: cacheMaxSizeBytes,
            diskCapacity: 0,
          );
        return CupertinoClient.fromSessionConfiguration(config);
      }
    } catch (_) {
      // Fall back cleanly to Dart IOClient on headless tests or unsupported hosts.
    }
    return http.Client();
  }

  /// Executes [fn] with exponential backoff + jitter on transient network
  /// errors ([SocketException], [TimeoutException], [http.ClientException]).
  static Future<T> withRetry<T>(
    FutureOr<T> Function() fn, {
    int maxAttempts = 3,
    Duration delayFactor = const Duration(milliseconds: 250),
    Duration maxDelay = const Duration(seconds: 4),
  }) {
    final r = RetryOptions(
      maxAttempts: maxAttempts,
      delayFactor: delayFactor,
      maxDelay: maxDelay,
    );
    return r.retry(
      fn,
      retryIf: (e) =>
          e is SocketException ||
          e is TimeoutException ||
          e is http.ClientException,
    );
  }
}
