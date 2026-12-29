// test/core/services/ytm_service_test.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/errors/ytm_error_classifier.dart';
import 'package:pulsr/core/services/ytm_account_service.dart';
import 'package:pulsr/core/services/ytm_service.dart';
import 'package:pulsr/domain/models/ytm_track.dart';
import 'package:pulsr/features/ytm_search/cubit/ytm_search_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockYtmService extends Mock implements YtmService {}

class MockYtmAccountService extends Mock implements YtmAccountService {}

const _channel = MethodChannel(YtmService.channelName);

void _mockChannel(Future<Object?> Function(MethodCall call) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, handler);
}

Map<String, Object?> _resultRow({
  String videoId = 'dQw4w9WgXcQ',
  String title = 'Never Gonna Give You Up',
}) =>
    {
      'videoId': videoId,
      'title': title,
      'artist': 'Rick Astley',
      'durationMs': 213000,
      'artworkUrl': 'https://lh3.googleusercontent.com/cover',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => _mockChannel((_) async => null));

  group('YtmException classification properties', () {
    test('isNetwork flags timeout and network errors', () {
      expect(const YtmException('YTM_NETWORK').isNetwork, isTrue);
      expect(const YtmException('YTM_TIMEOUT').isNetwork, isTrue);
      expect(const YtmException('YTM_FAILED').isNetwork, isFalse);
      // A 403 is an answer from YouTube, so the route works and only this
      // identity is refused. Counting it as "no network" made every IP block
      // take the offline path, and every offline blip take the 180s IP cooldown.
      expect(const YtmException('IP_BLOCKED').isNetwork, isFalse);
    });

    test('isBotBlocked flags bot keywords and recaptcha', () {
      expect(const YtmException('YTM_BOT_BLOCKED').isBotBlocked, isTrue);
      expect(const YtmException('YTM_RECAPTCHA').isBotBlocked, isTrue);
      expect(
          const YtmException(
                  'YTM_FAILED', 'Sign in to confirm you are not a bot')
              .isBotBlocked,
          isTrue);
      expect(const YtmException('YTM_NETWORK').isBotBlocked, isFalse);
      // A bare LOGIN_REQUIRED is the normal playabilityStatus of a private or
      // members-only track. Reading it as a bot block put the whole service in
      // a 90s cooldown — and invalidated a perfectly good poToken — every time
      // one turned up in a queue. It routes to auth recovery instead.
      expect(const YtmException('YTM_FAILED', 'LOGIN_REQUIRED').isBotBlocked,
          isFalse);
      expect(const YtmException('YTM_FAILED', 'LOGIN_REQUIRED').isAuth, isTrue);
      // Throttling is its own verdict: minting a fresh token and retrying at
      // once is the worst possible response to a 429.
      expect(const YtmException('RATE_LIMITED').isBotBlocked, isFalse);
      expect(const YtmException('RATE_LIMITED').isThrottled, isTrue);
      // …but it still stops the queue rather than failing every track in turn.
      expect(const YtmException('RATE_LIMITED').isFatal, isTrue);
      // 'bot' has to be a word: a message about a bottleneck is not a block.
      expect(
          const YtmException('YTM_FAILED', 'decoder bottleneck').isBotBlocked,
          isFalse);
    });

    test('isAuth flags auth codes and unauthenticated details', () {
      expect(const YtmException('YTM_AUTH').isAuth, isTrue);
      expect(const YtmException('LOGIN_REQUIRED').isAuth, isTrue);
      expect(const YtmException('YTM_FAILED', 'Unauthenticated user').isAuth,
          isTrue);
      expect(const YtmException('YTM_NETWORK').isAuth, isFalse);
    });

    test('isFatal correctly identifies blocking errors', () {
      expect(const YtmException('YTM_NETWORK').isFatal, isFalse);
      expect(const YtmException('YTM_BOT_BLOCKED').isFatal, isTrue);
      expect(const YtmException('YTM_DISABLED').isFatal, isTrue);
      expect(const YtmException('YTM_AUTH').isFatal, isTrue);
      expect(const YtmException('YTM_UNAVAILABLE').isFatal, isFalse);
    });
  });

  group('YtmTrack', () {
    test('songId is negative, deterministic, and distinct per video', () {
      const a = YtmTrack(
          videoId: 'dQw4w9WgXcQ',
          title: 'A',
          artist: 'x',
          duration: Duration.zero);
      const b = YtmTrack(
          videoId: 'dQw4w9WgXcQ',
          title: 'different title',
          artist: 'y',
          duration: Duration.zero);
      const c = YtmTrack(
          videoId: 'aBcDeFgHiJk',
          title: 'A',
          artist: 'x',
          duration: Duration.zero);

      expect(a.songId, isNegative,
          reason: 'MediaStore ids are positive, so these must not be');
      expect(a.songId, equals(b.songId),
          reason: 'the id must depend only on the video id');
      expect(a.songId, isNot(equals(c.songId)));
    });

    test('pathSentinel is the ytmusic scheme, not a filesystem path', () {
      const track = YtmTrack(
          videoId: 'dQw4w9WgXcQ',
          title: 'A',
          artist: 'x',
          duration: Duration.zero);
      expect(track.pathSentinel, equals('ytmusic://dQw4w9WgXcQ'));
    });

    test('fromChannel rejects rows with no id or title', () {
      expect(YtmTrack.fromChannel({'title': 'no id'}), isNull);
      expect(YtmTrack.fromChannel({'videoId': 'dQw4w9WgXcQ', 'title': ''}),
          isNull);
    });

    test(
        'fromChannel defaults a blank artist rather than showing an empty line',
        () {
      final track = YtmTrack.fromChannel({..._resultRow(), 'artist': '  '});
      expect(track!.artist, equals('Unknown Artist'));
    });

    test(
        'toSongData mints a youtube row with the sentinel path and negative id',
        () {
      const track = YtmTrack(
        videoId: 'dQw4w9WgXcQ',
        title: 'Never Gonna Give You Up',
        artist: 'Rick Astley',
        duration: Duration(milliseconds: 213000),
        artworkUrl: 'https://lh3.googleusercontent.com/cover',
      );

      final song = track.toSongData();

      expect(song.id, equals(track.songId));
      expect(song.id, isNegative);
      expect(song.source, equals('youtube'));
      expect(song.path, equals('ytmusic://dQw4w9WgXcQ'));
      expect(song.remoteId, equals('dQw4w9WgXcQ'));
      expect(song.remoteArtworkUrl,
          equals('https://lh3.googleusercontent.com/cover'));
      expect(song.durationMs, equals(213000));
      // Null so album/artist browse never shows a phantom entry for a YT track.
      expect(song.albumId, isNull);
      expect(song.artistId, isNull);
    });
  });

  group('YtmStream', () {
    test('isTaggable only for m4a, because jaudiotagger cannot write Opus', () {
      final m4a = YtmStream.fromChannel({
        'videoId': 'dQw4w9WgXcQ',
        'url': 'https://example.com/a',
        'container': 'm4a',
      });
      final opus = YtmStream.fromChannel({
        'videoId': 'dQw4w9WgXcQ',
        'url': 'https://example.com/a',
        'container': 'webm',
      });
      expect(m4a!.isTaggable, isTrue);
      expect(opus!.isTaggable, isFalse);
    });
  });

  group('YtmService', () {
    test('search maps channel rows and drops malformed ones', () async {
      _mockChannel((call) async {
        expect(call.method, equals('search'));
        expect(call.arguments['query'], equals('rick astley'));
        return [
          _resultRow(),
          {'title': 'missing video id'},
        ];
      });

      final results = await YtmService().search('  rick astley  ');
      expect(results.length, equals(1));
      expect(results.first.videoId, equals('dQw4w9WgXcQ'));
      expect(
          results.first.duration, equals(const Duration(milliseconds: 213000)));
    });

    test('search short-circuits a blank query without touching the channel',
        () async {
      var called = false;
      _mockChannel((_) async {
        called = true;
        return const [];
      });

      expect(await YtmService().search('   '), isEmpty);
      expect(called, isFalse);
    });

    test('a platform error becomes a typed YtmException, not a null result',
        () async {
      _mockChannel((_) async =>
          throw PlatformException(code: 'YTM_NETWORK', message: 'offline'));

      await expectLater(
        YtmService().search('query'),
        throwsA(isA<YtmException>()
            .having((e) => e.isNetwork, 'isNetwork', isTrue)),
      );
    });

    test(
        'resolveStream throws rather than returning null when nothing comes back',
        () async {
      _mockChannel((_) async => null);
      await expectLater(
        YtmService().resolveStream('dQw4w9WgXcQ'),
        throwsA(isA<YtmException>()),
      );
    });

    test(
        'resolveStream surfaces the native BOT_CHALLENGE instead of a generic YTM_FAILED',
        () async {
      _mockChannel((_) async => throw PlatformException(
          code: 'BOT_CHALLENGE', message: 'All clients LOGIN_REQUIRED'));
      await expectLater(
        YtmService().resolveStream('dQw4w9WgXcQ'),
        throwsA(isA<YtmException>()
            .having((e) => e.code, 'code', 'BOT_CHALLENGE')
            .having((e) => e.isBotBlocked, 'isBotBlocked', isTrue)),
      );
    });

    test(
        'resolveStream skips the native tier while bot-cooling down (no chain pileup)',
        () async {
      var resolveCalls = 0;
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          resolveCalls++;
          throw PlatformException(
              code: 'BOT_CHALLENGE', message: 'All clients LOGIN_REQUIRED');
        }
        return false;
      });
      final service = YtmService();
      await expectLater(
          service.resolveStream('dQw4w9WgXcQ'), throwsA(isA<YtmException>()));
      await expectLater(
          service.resolveStream('dQw4w9WgXcQ'), throwsA(isA<YtmException>()));
      expect(resolveCalls, equals(1),
          reason:
              'second resolve must short-circuit to backend, not burn another full chain');
    });

    test(
        'resolveStream fails fast instead of deadlocking when logged in during bot cooldown',
        () async {
      final account = MockYtmAccountService();
      when(() => account.isLoggedIn).thenReturn(true);
      await getIt.reset();
      getIt.registerSingleton<YtmAccountService>(account);
      addTearDown(getIt.reset);

      var resolveCalls = 0;
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          resolveCalls++;
          throw PlatformException(
              code: 'BOT_CHALLENGE', message: 'All clients LOGIN_REQUIRED');
        }
        return false;
      });
      final service = YtmService();
      await expectLater(
          service.resolveStream('dQw4w9WgXcQ'), throwsA(isA<YtmException>()));

      final sw = Stopwatch()..start();
      await expectLater(
        service.resolveStream('otherVideoId'),
        throwsA(isA<YtmException>()
            .having((e) => e.code, 'code', 'BOT_CHALLENGE')),
      );
      sw.stop();

      expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
      expect(resolveCalls, equals(1));
    });

    test('resolveStream forwards quality parameter to platform channel',
        () async {
      _mockChannel((call) async {
        expect(call.method, equals('resolveStream'));
        expect(call.arguments['videoId'], equals('dQw4w9WgXcQ'));
        expect(call.arguments['quality'], equals('low'));
        return {
          'videoId': 'dQw4w9WgXcQ',
          'url': 'https://example.com/stream.m4a',
          'mimeType': 'audio/mp4',
          'container': 'm4a',
          'bitrateKbps': 64,
          'durationMs': 213000,
        };
      });

      final stream =
          await YtmService().resolveStream('dQw4w9WgXcQ', quality: 'low');
      expect(stream.bitrateKbps, equals(64));
    });

    test(
        'resolveStream falls back to resolveAlternateStream for age-restricted / unplayable track',
        () async {
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          final vid = call.arguments['videoId'];
          if (vid == 'restricted123') {
            throw PlatformException(
              code: 'SIGN_IN_REQUIRED',
              message:
                  'This video may be inappropriate for some users. Sign in to confirm your age.',
            );
          } else if (vid == 'alternate456') {
            return {
              'videoId': 'alternate456',
              'url': 'https://example.com/alternate.m4a',
              'mimeType': 'audio/mp4',
              'container': 'm4a',
              'bitrateKbps': 128,
              'durationMs': 180000,
            };
          }
        } else if (call.method == 'search') {
          return [
            {
              'videoId': 'alternate456',
              'title': 'Explicit Hit Song',
              'artist': 'Artist Name',
              'duration': 180,
            }
          ];
        }
        return null;
      });

      final service = YtmService();
      service.debugClearBotCooldown();
      final stream = await service.resolveStream(
        'restricted123',
        title: 'Explicit Hit Song',
        artist: 'Artist Name',
      );

      expect(stream.videoId, equals('alternate456'));
      expect(stream.url, equals('https://example.com/alternate.m4a'));

      // Subsequent resolve of original ID should use the remembered mapping
      final cachedStream = await service.resolveStream('restricted123');
      expect(cachedStream.videoId, equals('alternate456'));
    });

    test('rejects an alternate whose duration does not match the request',
        () async {
      // A ten-hour loop shares the title and artist of the track that was
      // blocked, so only length distinguishes it. The substitute path used to
      // accept the first hit that produced a URL and silently play it.
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          final vid = call.arguments['videoId'];
          if (vid == 'restricted999') {
            throw PlatformException(
              code: 'SIGN_IN_REQUIRED',
              message: 'Sign in to confirm your age.',
            );
          } else if (vid == 'loopVersion1') {
            return {
              'videoId': 'loopVersion1',
              'url': 'https://example.com/loop.m4a',
              'mimeType': 'audio/mp4',
              'container': 'm4a',
              'bitrateKbps': 128,
              'durationMs': 3600000,
            };
          }
        } else if (call.method == 'search') {
          return [
            {
              'videoId': 'loopVersion1',
              'title': 'Explicit Hit Song',
              'artist': 'Artist Name',
              'duration': 3600,
            }
          ];
        }
        return null;
      });

      final service = YtmService();
      service.debugClearBotCooldown();

      await expectLater(
        service.resolveStream(
          'restricted999',
          title: 'Explicit Hit Song',
          artist: 'Artist Name',
          duration: const Duration(seconds: 180),
        ),
        throwsA(isA<YtmException>()),
      );
    });

    test('accepts an alternate within the duration tolerance', () async {
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          final vid = call.arguments['videoId'];
          if (vid == 'restricted888') {
            throw PlatformException(
              code: 'SIGN_IN_REQUIRED',
              message: 'Sign in to confirm your age.',
            );
          } else if (vid == 'closeVersion1') {
            return {
              'videoId': 'closeVersion1',
              'url': 'https://example.com/close.m4a',
              'mimeType': 'audio/mp4',
              'container': 'm4a',
              'bitrateKbps': 128,
              'durationMs': 180000,
            };
          }
        } else if (call.method == 'search') {
          return [
            {
              'videoId': 'closeVersion1',
              'title': 'Explicit Hit Song',
              'artist': 'Artist Name',
              // Two seconds longer than the requested track: the same upload
              // after a lossless re-encode, not a different recording.
              'duration': 182,
            }
          ];
        }
        return null;
      });

      final service = YtmService();
      service.debugClearBotCooldown();

      final stream = await service.resolveStream(
        'restricted888',
        title: 'Explicit Hit Song',
        artist: 'Artist Name',
        duration: const Duration(seconds: 180),
      );

      expect(stream.videoId, equals('closeVersion1'));
    });

    test('resolveStream treats a native AGE_RESTRICTED as restricted, not auth',
        () async {
      _mockChannel((call) async {
        if (call.method == 'resolveStream') {
          final vid = call.arguments['videoId'];
          if (vid == 'age18Restricted') {
            throw PlatformException(
              code: 'AGE_RESTRICTED',
              message: 'Sign in to confirm your age',
            );
          } else if (vid == 'cleanVersion1') {
            return {
              'videoId': 'cleanVersion1',
              'url': 'https://example.com/clean.m4a',
              'mimeType': 'audio/mp4',
              'container': 'm4a',
              'bitrateKbps': 128,
              'durationMs': 180000,
            };
          }
        } else if (call.method == 'search') {
          return [
            {
              'videoId': 'cleanVersion1',
              'title': 'Explicit Hit Song',
              'artist': 'Artist Name',
              'duration': 180,
            }
          ];
        }
        return null;
      });

      final service = YtmService();
      service.debugClearBotCooldown();
      final stream = await service.resolveStream(
        'age18Restricted',
        title: 'Explicit Hit Song',
        artist: 'Artist Name',
      );

      expect(stream.videoId, equals('cleanVersion1'));
      expect(stream.url, equals('https://example.com/clean.m4a'));
    });

    test('resolveAgeGatedStream returns the session-bound native stream',
        () async {
      _mockChannel((call) async {
        if (call.method == 'resolveAgeGatedStream') {
          expect(call.arguments['videoId'], equals('DuQGokwsWF8'));
          return {
            'videoId': 'DuQGokwsWF8',
            'url': 'https://rr1.googlevideo.com/age.m4a',
            'mimeType': 'audio/mp4',
            'container': 'm4a',
            'bitrateKbps': 128,
            'durationMs': 180000,
            'cookies': 'SAPISID=x',
          };
        }
        return null;
      });

      final stream = await YtmService().resolveAgeGatedStream('DuQGokwsWF8');

      expect(stream, isNotNull);
      expect(stream!.url, equals('https://rr1.googlevideo.com/age.m4a'));
      expect(stream.cookies, equals('SAPISID=x'));
    });

    test('resolveAgeGatedStream returns null when the account is refused',
        () async {
      _mockChannel((call) async {
        if (call.method == 'resolveAgeGatedStream') {
          throw PlatformException(
            code: 'AGE_RESTRICTED',
            message: 'Age-gate resolution failed on WEB for age18Restricted',
          );
        }
        return null;
      });

      expect(await YtmService().resolveAgeGatedStream('DuQGokwsWF8'), isNull);
    });

    test('isWifiConnected returns true or false from channel', () async {
      _mockChannel((call) async {
        if (call.method == 'isWifiConnected') return false;
        return null;
      });

      final isWifi = await YtmService().isWifiConnected();
      expect(isWifi, isFalse);
    });

    test('isAvailable reports false for the stub build and caches the answer',
        () async {
      var calls = 0;
      _mockChannel((_) async {
        calls++;
        return false;
      });

      final service = YtmService();
      expect(await service.isAvailable(), isFalse);
      expect(await service.isAvailable(), isFalse);
      expect(calls, equals(1), reason: 'the answer is fixed at compile time');
    });

    test('a bot challenge opens the service gate and the shared breaker', () {
      final service = YtmService();
      service.debugClearBotCooldown();
      service.recordFailure('dQw4w9WgXcQ', const YtmException('BOT_CHALLENGE'));

      expect(service.isBotCoolingDown, isTrue);
      expect(service.breaker.shouldAllow(YtmBlockSignal.botChallenge), isTrue);
      service.recordFailure('dQw4w9WgXcQ', const YtmException('BOT_CHALLENGE'));
      service.recordFailure('dQw4w9WgXcQ', const YtmException('BOT_CHALLENGE'));
      expect(service.breaker.shouldAllow(YtmBlockSignal.botChallenge), isFalse);

      service.debugClearBotCooldown();
      expect(service.breaker.shouldAllow(YtmBlockSignal.botChallenge), isTrue);
      service.dispose();
    });

    test('dispose cancels the bot-cooldown timer and disposes the notifier',
        () {
      final service = YtmService();
      // Arms the 45s cooldown timer via the public failure path.
      service.recordFailure('dQw4w9WgXcQ', const YtmException('BOT_CHALLENGE'));
      expect(service.isBotCoolingDown, isTrue);

      service.dispose();

      // A leaked timer would be reported as a pending timer at test teardown;
      // a leaked notifier would still accept listeners.
      expect(
        () => service.botCooldownNotifier.addListener(() {}),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
        'Dart InnerTube fallback keeps thumbnail artwork so home carousels '
        'are not left blank when the fallback wins the search race', () async {
      SharedPreferences.setMockInitialValues({});
      // Native search comes back empty, so the Dart fallback is promoted.
      _mockChannel((call) async {
        if (call.method == 'search') return const [];
        return null;
      });

      const maxRes = 'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg';
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'contents': {
              'musicResponsiveListItemRenderer': {
                'playlistItemData': {'videoId': 'dQw4w9WgXcQ'},
                'flexColumns': [
                  {
                    'musicResponsiveListItemFlexColumnRenderer': {
                      'text': {
                        'runs': [
                          {'text': 'Never Gonna Give You Up'}
                        ]
                      }
                    }
                  },
                  {
                    'musicResponsiveListItemFlexColumnRenderer': {
                      'text': {
                        'runs': [
                          {'text': 'Rick Astley'}
                        ]
                      }
                    }
                  },
                ],
                'thumbnail': {
                  'musicThumbnailRenderer': {
                    'thumbnail': {
                      'thumbnails': [
                        {
                          'url':
                              'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
                          'width': 480,
                          'height': 360,
                        },
                        {'url': maxRes, 'width': 1280, 'height': 720},
                      ]
                    }
                  }
                },
              }
            }
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = YtmService()..debugHttpClient = client;
      final results = await service.searchWithFallback('rick astley');

      expect(results, hasLength(1));
      expect(results.first.videoId, equals('dQw4w9WgXcQ'));
      expect(results.first.artworkUrl, equals(maxRes),
          reason: 'the Dart fallback used to drop thumbnails entirely, '
              'blanking every home carousel card');
    });
  });

  group('YtmSearchCubit', () {
    late MockYtmService service;

    setUp(() {
      service = MockYtmService();
      when(() => service.invalidatePoToken()).thenAnswer((_) async {});
      when(() => service.ensurePoTokenReady()).thenAnswer((_) async => true);
    });

    test('a stale in-flight search cannot overwrite a newer one', () async {
      final slow = Completer<List<YtmTrack>>();
      final fast = Completer<List<YtmTrack>>();
      when(() => service.searchWithFallback('slow'))
          .thenAnswer((_) => slow.future);
      when(() => service.searchWithFallback('fast'))
          .thenAnswer((_) => fast.future);

      final cubit = YtmSearchCubit(service: service);
      cubit.onQueryChanged('slow');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      cubit.onQueryChanged('fast');
      await Future<void>.delayed(const Duration(milliseconds: 300));

      fast.complete([
        YtmTrack.fromChannel(_resultRow(videoId: 'fastfastfas', title: 'Fast'))!
      ]);
      await Future<void>.delayed(Duration.zero);
      slow.complete([
        YtmTrack.fromChannel(_resultRow(videoId: 'slowslowslo', title: 'Slow'))!
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.results.single.title, equals('Fast'));
      await cubit.close();
    });

    test(
        'a network failure surfaces a message instead of looking like no results',
        () async {
      when(() => service.searchWithFallback(any()))
          .thenThrow(const YtmException('YTM_TIMEOUT'));

      final cubit = YtmSearchCubit(service: service);
      cubit.onQueryChanged('anything');
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.results, isEmpty);
      expect(cubit.state.errorMessage, contains('connection'));
      await cubit.close();
    });

    test('clearing the query cancels the pending debounce', () async {
      when(() => service.searchWithFallback(any()))
          .thenAnswer((_) async => const []);
      when(() => service.isBotCoolingDown).thenReturn(false);
      when(() => service.resolveStream(any())).thenAnswer((_) async =>
          const YtmStream(
              videoId: 'topvideoid1',
              url: 'https://example.com/a.m4a',
              mimeType: 'audio/mp4',
              container: 'm4a',
              bitrateKbps: 128,
              duration: Duration(milliseconds: 200000),
              title: 'Top',
              artist: 'Someone'));

      final cubit = YtmSearchCubit(service: service);
      cubit.onQueryChanged('abc');
      cubit.clearQuery();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      verifyNever(() => service.searchWithFallback(any()));
      expect(cubit.state.query, isEmpty);
      await cubit.close();
    });

    test(
        'a settled search warms the top three hit stream URLs, capped at three',
        () async {
      YtmTrack hit(String id) =>
          YtmTrack.fromChannel(_resultRow(videoId: id, title: id))!;
      when(() => service.searchWithFallback(any())).thenAnswer(
          (_) async => [hit('hit1'), hit('hit2'), hit('hit3'), hit('hit4')]);
      when(() => service.isBotCoolingDown).thenReturn(false);
      when(() => service.resolveStream(any())).thenAnswer((_) async =>
          const YtmStream(
              videoId: 'topvideoid1',
              url: 'https://example.com/a.m4a',
              mimeType: 'audio/mp4',
              container: 'm4a',
              bitrateKbps: 128,
              duration: Duration(milliseconds: 200000),
              title: 'Top',
              artist: 'Someone'));

      final cubit = YtmSearchCubit(service: service);
      cubit.onQueryChanged('something');
      // 300ms query debounce, then the un-staggered warm of the first hit.
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(cubit.state.results.length, equals(4));
      verify(() => service.resolveStream('hit1')).called(1);

      // Hits 2 and 3 follow one stagger each (400ms apart) behind hit 1; the
      // fourth hit is never warmed.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      verify(() => service.resolveStream('hit2')).called(1);
      verify(() => service.resolveStream('hit3')).called(1);
      verifyNever(() => service.resolveStream('hit4'));
      await cubit.close();
    });

    test('no speculative warm while bot-cooling down', () async {
      final top = YtmTrack.fromChannel(
          _resultRow(videoId: 'topvideoid1', title: 'Top'))!;
      when(() => service.searchWithFallback(any()))
          .thenAnswer((_) async => [top]);
      when(() => service.isBotCoolingDown).thenReturn(true);

      final cubit = YtmSearchCubit(service: service);
      cubit.onQueryChanged('something');
      await Future<void>.delayed(const Duration(milliseconds: 400));

      verifyNever(() => service.resolveStream(any()));
      await cubit.close();
    });
  });
}
