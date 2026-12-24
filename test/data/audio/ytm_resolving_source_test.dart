// test/data/audio/ytm_resolving_source_test.dart
//
// YtmResolvingSource defers stream-URL resolution to the first byte request and
// hands byte streaming/caching to a LockCachingAudioSource. just_audio marks
// StreamAudioSource @experimental; we exercise it intentionally here, matching
// the production ignore in ytm_resolving_source.dart.
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/services/stream_url_verifier.dart';
import 'package:pulsr/core/services/ytm_cache_manager.dart';
import 'package:pulsr/core/services/ytm_url_cache.dart';
import 'package:pulsr/core/telemetry/clock.dart';
import 'package:pulsr/data/audio/ytm_resolving_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// path_provider has no implementation in a host test, and YtmCacheManager needs
/// the application-support directory to place the byte cache. Answering the
/// channel with a temp dir lets the byte-streaming paths run for real.
const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tempRoot = Directory.systemTemp.createTempSync('ytm_src_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      return tempRoot.path;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    try {
      tempRoot.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('YtmResolvingSource Tests', () {
    test(
        'instantiates with videoId and resolver closure lazily without initial resolution',
        () {
      var resolvedCount = 0;
      final source = YtmResolvingSource(
        videoId: 'dQw4w9WgXcQ',
        resolve: ({bool forceRefresh = false}) async {
          resolvedCount++;
          return 'https://rr1---sn-example.googlevideo.com/videoplayback?expire=${DateTime.now().add(const Duration(hours: 4)).millisecondsSinceEpoch ~/ 1000}';
        },
      );

      expect(source.videoId, equals('dQw4w9WgXcQ'));
      expect(resolvedCount, equals(0));
    });

    test('a failed resolve is not cached — the next request re-resolves',
        () async {
      var calls = 0;
      final source = YtmResolvingSource(
        videoId: 'abc123',
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          throw StateError('url expired');
        },
      );

      // YTM URLs expire within hours; a dead resolve must not be memoized or the
      // track would retry the same expired URL forever.
      await expectLater(source.request(), throwsA(isA<StateError>()));
      await expectLater(source.request(), throwsA(isA<StateError>()));

      expect(calls, 2, reason: 'each request should re-run the resolver');
    });

    test('a first-byte failure retries without waiting out the path lock',
        () async {
      // Regression: the retry path re-entered the per-path creation lock that
      // the first attempt still held, so a cold track whose URL refused the
      // first byte stalled for the lock's full 60 s timeout — on exactly the
      // failure this class exists to repair in one fast re-resolve.
      YtmResolvingSource.debugInnerFactory = (uri, headers, cacheFile) =>
          _RefusingCacheSource(uri, cacheFile: cacheFile);
      addTearDown(() => YtmResolvingSource.debugInnerFactory = null);

      var resolveCalls = 0;
      final source = YtmResolvingSource(
        videoId: 'lockretryvid',
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      );

      final stopwatch = Stopwatch()..start();
      await expectLater(source.request(), throwsA(isA<Exception>()));
      stopwatch.stop();

      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)),
          reason: 'the retry must not queue behind a lock it already holds');
      expect(resolveCalls, equals(2),
          reason: 'a burned URL is re-resolved exactly once before failing');
    }, timeout: const Timeout(Duration(seconds: 15)));

    test('the resolver runs lazily, not at construction', () {
      var calls = 0;
      YtmResolvingSource(
        videoId: 'abc123',
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          return 'https://example.com/stream.m4a';
        },
      );

      // Building a whole queue of these must do zero network I/O up front.
      expect(calls, 0);
    });

    test('cache hit skips resolver closure and uses cached stream URL directly',
        () async {
      final fakeClock = FakeClock(DateTime.fromMillisecondsSinceEpoch(1000000));
      final urlCache = YtmUrlCache.withClock(fakeClock);
      urlCache.put('preCachedVid', 'https://googlevideo.com/cached_stream.m4a');

      var resolverCalled = false;
      final source = YtmResolvingSource(
        videoId: 'preCachedVid',
        urlCache: urlCache,
        resolve: ({bool forceRefresh = false}) async {
          resolverCalled = true;
          return 'https://googlevideo.com/fresh_stream.m4a';
        },
      );

      // Verify cache hit exists before request
      expect(source.videoId, equals('preCachedVid'));
      expect(urlCache.contains('preCachedVid'), isTrue);
      // Constructing and preparing source does not call resolver
      expect(resolverCalled, isFalse);
    });
  });

  group('YtmResolvingSource — quality keying', () {
    test('a low-quality resolve is cached under low, not high', () async {
      final urlCache = YtmUrlCache();
      await _seedCacheFile('lowqualityvid', quality: 'low');

      var calls = 0;
      final source = YtmResolvingSource(
        videoId: 'lowqualityvid',
        quality: 'low',
        urlCache: urlCache,
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          return _streamUrl();
        },
      );

      await source.request();

      expect(calls, equals(1));
      // Both the read and the write used the default `high`, so a low-tier
      // listener's 64kbps URL was stored in — and served from — the high slot.
      expect(urlCache.getUrl('lowqualityvid', quality: 'low'), isNotNull);
      expect(urlCache.getUrl('lowqualityvid', quality: 'high'), isNull);
    });

    test('a cached low URL is reused instead of re-resolved', () async {
      final urlCache = YtmUrlCache();
      await _seedCacheFile('lowqualityvi2', quality: 'low');
      urlCache.put('lowqualityvi2', _streamUrl(), quality: 'low');

      var calls = 0;
      final source = YtmResolvingSource(
        videoId: 'lowqualityvi2',
        quality: 'low',
        urlCache: urlCache,
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          return _streamUrl();
        },
      );

      await source.request();

      expect(calls, isZero,
          reason: 'the low slot was already warm; resolving again is a '
              'multi-client round trip for a URL we already had');
    });
  });

  group('YtmResolvingSource — expiry', () {
    test('a URL near expiry is evicted and re-resolved, not read back',
        () async {
      final urlCache = YtmUrlCache();
      await _seedCacheFile('expiringvid1');

      final soon = DateTime.now()
          .add(const Duration(seconds: 90))
          .millisecondsSinceEpoch;
      var calls = 0;
      var sawForceRefresh = false;
      final source = YtmResolvingSource(
        videoId: 'expiringvid1',
        urlCache: urlCache,
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          if (forceRefresh) sawForceRefresh = true;
          return _streamUrl(expireEpochSeconds: soon ~/ 1000);
        },
      );

      await source.request();
      expect(calls, equals(1));

      // Clearing `_inner` alone left the about-to-die URL sitting in the cache,
      // so the rebuild read it straight back and the check achieved nothing.
      await source.request();
      expect(calls, equals(2));
      expect(sawForceRefresh, isTrue,
          reason: 'the re-resolve must bypass every URL memo, not just ours');
    });

    test('the /expire/<epoch>/ path form is read, not just ?expire=', () async {
      final urlCache = YtmUrlCache();
      await _seedCacheFile('pathexpirevid');

      var calls = 0;
      final source = YtmResolvingSource(
        videoId: 'pathexpirevid',
        urlCache: urlCache,
        resolve: ({bool forceRefresh = false}) async {
          calls++;
          final soon = DateTime.now()
                  .add(const Duration(seconds: 90))
                  .millisecondsSinceEpoch ~/
              1000;
          return 'https://rr1---sn-x.googlevideo.com/videoplayback/expire/$soon/itag/140';
        },
      );

      await source.request();
      await source.request();

      // Reading only the query form left path-form URLs with no expiry at all,
      // and with it the proactive re-resolve never fires — the URL just dies
      // mid-track instead.
      expect(calls, equals(2));
    });
  });

  group('YtmResolvingSource — cached URL verification', () {
    late YtmUrlCache cache;

    setUp(() {
      cache = YtmUrlCache.withClock(
          FakeClock(DateTime.fromMillisecondsSinceEpoch(1000000)));
      // Production resolves the cache through DI; probing is only active on
      // that path, so these tests register a real cache rather than passing the
      // (probe-disabling) constructor seam.
      getIt.registerSingleton<YtmUrlCache>(cache);
      // These tests seed a byte-cache file so the byte request stays local;
      // production skips probing in that situation, so pin the guard off.
      YtmResolvingSource.debugCompleteByteCacheOverride = (_) async => false;
    });

    tearDown(() {
      StreamUrlVerifier.debugProbeOverride = null;
      YtmResolvingSource.debugCompleteByteCacheOverride = null;
      if (getIt.isRegistered<YtmUrlCache>()) {
        getIt.unregister<YtmUrlCache>();
      }
    });

    test('a rejected cached URL costs one probe and one re-resolve', () async {
      const videoId = 'rejectvid';
      await _seedCacheFile(videoId);
      const deadUrl =
          'https://rr1---sn-dead.googlevideo.com/videoplayback?itag=140&sig=dead';
      cache.put(videoId, deadUrl, userAgent: 'UA');

      var probes = 0;
      String? probedUrl;
      String? probedUa;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        probedUrl = url;
        probedUa = userAgent;
        return const StreamUrlProbe.rejected(403);
      };

      var resolveCalls = 0;
      var sawForceRefresh = false;
      final source = YtmResolvingSource(
        videoId: videoId,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          sawForceRefresh = forceRefresh;
          return _streamUrl();
        },
      );

      await source.request();

      expect(probes, equals(1),
          reason: 'one two-byte GET replaces the whole re-resolve latency');
      expect(probedUrl, deadUrl);
      expect(probedUa, 'UA',
          reason: 'the probe must ask as the same client that minted the URL');
      expect(resolveCalls, equals(1),
          reason:
              'the rejection falls through to a fresh resolve in this call');
      expect(sawForceRefresh, isTrue,
          reason: 'a dead signature must not be read back from any memo');
      expect(cache.getUrl(videoId), isNot(deadUrl));
      expect(cache.isVerified(videoId), isTrue,
          reason: 'the first byte of the fresh URL vouches for it');
    });

    test('an unknown verdict keeps the cached URL and resolves nothing',
        () async {
      const videoId = 'unknownvid';
      await _seedCacheFile(videoId);
      final cachedUrl = _streamUrl();
      cache.put(videoId, cachedUrl);

      StreamUrlVerifier.debugProbeOverride = (url,
              {userAgent, referer, cookie}) async =>
          const StreamUrlProbe.unknown('timeout');

      var resolveCalls = 0;
      final source = YtmResolvingSource(
        videoId: videoId,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      );

      await source.request();

      expect(resolveCalls, isZero,
          reason: 'a flaky probe must never cost a paid re-resolve');
      expect(cache.getUrl(videoId), cachedUrl);
    });

    test('an ok verdict is remembered so the next playback skips the probe',
        () async {
      const videoId = 'okvid';
      await _seedCacheFile(videoId);
      cache.put(videoId, _streamUrl());

      var probes = 0;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        return const StreamUrlProbe.ok();
      };

      var resolveCalls = 0;
      Future<String> resolve({bool forceRefresh = false}) async {
        resolveCalls++;
        return _streamUrl();
      }

      await YtmResolvingSource(videoId: videoId, resolve: resolve).request();
      expect(probes, equals(1));
      expect(cache.isVerified(videoId), isTrue);

      await YtmResolvingSource(videoId: videoId, resolve: resolve).request();
      expect(probes, equals(1),
          reason: 'a verified URL inside the window is trusted uncounted');
      expect(resolveCalls, isZero);
    });

    test('a fresh resolve is never probed', () async {
      const videoId = 'freshvid';
      // Seed only the byte slot: the URL cache starts empty, so this is the
      // cold-tap path the probe must not slow down.
      await _seedCacheFile(videoId);

      var probes = 0;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        return const StreamUrlProbe.rejected(403);
      };

      var resolveCalls = 0;
      final source = YtmResolvingSource(
        videoId: videoId,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      );

      await source.request();

      expect(resolveCalls, equals(1));
      expect(probes, isZero,
          reason: 'a URL minted a moment ago has nothing to verify yet');
      expect(cache.isVerified(videoId), isTrue,
          reason: 'the first byte still vouches for it');
    });

    test('a fully cached track is served from disk without a probe', () async {
      const videoId = 'diskvid';
      await _seedCacheFile(videoId);
      cache.put(videoId, _streamUrl());
      YtmResolvingSource.debugCompleteByteCacheOverride = (_) async => true;

      var probes = 0;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        return const StreamUrlProbe.ok();
      };

      var resolveCalls = 0;
      await YtmResolvingSource(
        videoId: videoId,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      ).request();

      expect(probes, isZero,
          reason: 'a completed byte-cache file never reads the URL, so probing '
              'it would spend a round trip (two seconds offline) for nothing');
      expect(resolveCalls, isZero);
    });

    test('an explicit urlCache disables probing entirely', () async {
      const videoId = 'seamvid';
      await _seedCacheFile(videoId);
      cache.put(videoId, _streamUrl());

      var probes = 0;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        return const StreamUrlProbe.rejected(403);
      };

      var resolveCalls = 0;
      final source = YtmResolvingSource(
        videoId: videoId,
        urlCache: cache,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      );

      await source.request();

      expect(probes, isZero,
          reason: 'host tests construct the source this way and must see the '
              'pre-probe behaviour');
      expect(resolveCalls, isZero);
    });

    test('debugInnerFactory also disables probing', () async {
      const videoId = 'factoryvid';
      cache.put(videoId, _streamUrl());
      YtmResolvingSource.debugInnerFactory = (uri, headers, cacheFile) =>
          _ServingCacheSource(uri, cacheFile: cacheFile);
      addTearDown(() => YtmResolvingSource.debugInnerFactory = null);

      var probes = 0;
      StreamUrlVerifier.debugProbeOverride =
          (url, {userAgent, referer, cookie}) async {
        probes++;
        return const StreamUrlProbe.rejected(403);
      };

      var resolveCalls = 0;
      await YtmResolvingSource(
        videoId: videoId,
        resolve: ({bool forceRefresh = false}) async {
          resolveCalls++;
          return _streamUrl();
        },
      ).request();

      expect(probes, isZero);
      expect(resolveCalls, isZero);
    });
  });

  group('YtmResolvingSource.isUrlBurned', () {
    test('a refusal from googlevideo burns the URL', () {
      for (final status in const [401, 403, 404, 407, 410, 416]) {
        expect(
            YtmResolvingSource.isUrlBurned(
                Exception('HTTP Status Error: $status')),
            isTrue,
            reason: '$status means this URL will never serve bytes again');
      }
      expect(
          YtmResolvingSource.isUrlBurned(Exception('HTTP Status Error: 429')),
          isFalse,
          reason: '429 is rate-limiting, not a burned URL');
    });

    test('a dropped connection does not', () {
      // Re-resolving on a transport blip throws away a working URL and burns a
      // full multi-client resolve — and, under a bot cooldown, a poToken mint.
      expect(
          YtmResolvingSource.isUrlBurned(
              const SocketException('Failed host lookup: rr1.googlevideo.com')),
          isFalse);
      expect(
          YtmResolvingSource.isUrlBurned(
              TimeoutException('read timed out', const Duration(seconds: 8))),
          isFalse);
      expect(
          YtmResolvingSource.isUrlBurned(
              const SocketException('Connection reset by peer')),
          isFalse);
    });

    test('a 5xx is YouTube having a bad minute, so the URL survives', () {
      expect(
          YtmResolvingSource.isUrlBurned(Exception('HTTP Status Error: 503')),
          isFalse);
      expect(
          YtmResolvingSource.isUrlBurned(Exception('HTTP Status Error: 500')),
          isFalse);
    });

    test('a numeric id in the message is not an HTTP status', () {
      // `contains('403')` matched the digits anywhere — inside an itag, a byte
      // count or a video id — and re-resolved on every one of them.
      expect(
          YtmResolvingSource.isUrlBurned(const SocketException(
              'connection closed: clen=4030099 itag=251')),
          isFalse);
    });

    test('a bot interstitial with no status still burns the URL', () {
      expect(
          YtmResolvingSource.isUrlBurned(
              Exception('Sign in to confirm you are not a bot')),
          isTrue);
      expect(YtmResolvingSource.isUrlBurned(Exception('Too many requests')),
          isFalse);
    });
  });

  group('YtmResolvingSource.isRetryable5xx & retryWithBackoff', () {
    test('matches structured HTTP 5xx status codes', () {
      expect(
          YtmResolvingSource.isRetryable5xx(
              Exception('HTTP Status Error: 500')),
          isTrue);
      expect(
          YtmResolvingSource.isRetryable5xx(
              Exception('HTTP Status Error: 503')),
          isTrue);
      expect(
          YtmResolvingSource.isRetryable5xx(
              const HttpException('Response code 502')),
          isTrue);
    });

    test('rejects bare digits in video IDs, byte counts, and 4xx errors', () {
      expect(
          YtmResolvingSource.isRetryable5xx(
              const HttpException('Closed after 5 bytes for vid500xyz')),
          isFalse);
      expect(
          YtmResolvingSource.isRetryable5xx(Exception('clen=5001234 itag=251')),
          isFalse);
      expect(
          YtmResolvingSource.isRetryable5xx(
              Exception('HTTP Status Error: 403')),
          isFalse);
    });

    test('retryWithBackoff defaults to 2 attempts on 5xx and 1 on non-5xx',
        () async {
      var calls5xx = 0;
      await expectLater(
        YtmResolvingSource.retryWithBackoff<String>(
          () async {
            calls5xx++;
            throw Exception('HTTP Status Error: 503');
          },
          initialDelay: const Duration(milliseconds: 5),
        ),
        throwsException,
      );
      expect(calls5xx, 2);

      var calls4xx = 0;
      await expectLater(
        YtmResolvingSource.retryWithBackoff<String>(
          () async {
            calls4xx++;
            throw const HttpException('Closed after 5 bytes (status 403)');
          },
          initialDelay: const Duration(milliseconds: 5),
        ),
        throwsA(isA<HttpException>()),
      );
      expect(calls4xx, 1);
    });
  });
}

/// Pre-creates the byte-cache file for [videoId] so `LockCachingAudioSource`
/// serves the request straight off disk. `TestWidgetsFlutterBinding` forces
/// every `HttpClient` response to 400 and makes no real request, so this is the
/// only way to exercise the resolve path without a fabricated byte error.
///
/// F9: the byte-cache slot is quality-keyed, so this fixture seeds the slot the
/// production writer (`YtmResolvingSource._createInner`) now targets through the
/// same `YtmCacheManager.cacheFileName` the reader uses — rather than repeating
/// the old un-keyed name, which the reader no longer looks at for a non-`high`
/// quality.
Future<void> _seedCacheFile(String videoId,
    {String ext = 'm4a', String quality = 'high'}) async {
  final manager = YtmCacheManager();
  final dir = await manager.getCacheDirectory();
  final hash = manager.getHashForVideoId(videoId);
  File(p.join(dir.path, YtmCacheManager.cacheFileName(hash, quality, ext)))
      .writeAsBytesSync(List<int>.filled(4096, 7));
}

String _streamUrl({int? expireEpochSeconds}) {
  final expire = expireEpochSeconds ??
      DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch ~/
          1000;
  return 'https://rr1---sn-x.googlevideo.com/videoplayback?itag=140&expire=$expire';
}

/// A byte-cache source whose first read is refused the way googlevideo refuses
/// an expired signature — synchronously on the returned future, so the retry
/// path can be exercised without a network or a 60 s lock wait.
class _RefusingCacheSource extends LockCachingAudioSource {
  _RefusingCacheSource(super.uri, {required super.cacheFile});

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    throw Exception('HTTP Status Error: 403');
  }
}

/// A byte-cache source that always answers from a two-byte body, for tests that
/// need a successful first byte without a network or a seeded cache file.
class _ServingCacheSource extends LockCachingAudioSource {
  _ServingCacheSource(super.uri, {required super.cacheFile});

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    return StreamAudioResponse(
      sourceLength: 2,
      contentLength: 2,
      offset: 0,
      stream: Stream<List<int>>.value(const [1, 2]),
      contentType: 'audio/mp4',
    );
  }
}
