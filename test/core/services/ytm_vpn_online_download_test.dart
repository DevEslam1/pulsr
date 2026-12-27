// test/core/services/ytm_vpn_online_download_test.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/errors/ytm_error_classifier.dart';
import 'package:pulsr/data/scanner/media_scanner_service.dart';
import 'package:pulsr/core/services/yt_download_service.dart';
import 'package:pulsr/core/services/ytm_account_service.dart';
import 'package:pulsr/core/services/ytm_circuit_breaker.dart';
import 'package:pulsr/core/services/ytm_service.dart';
import 'package:pulsr/core/services/ytm_url_cache.dart';
import 'package:pulsr/domain/models/ytm_track.dart';
import 'package:pulsr/domain/repositories/music_repository_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAccountService extends Mock implements YtmAccountService {}

class _MockMediaScanner extends Mock implements MediaScannerService {}

class _MockMusicRepo extends Mock implements IMusicRepository {}

const _ytmChannel = MethodChannel(YtmService.channelName);

void _mockYtmChannel(Future<Object?> Function(MethodCall call) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_ytmChannel, handler);
}

Map<String, Object?> _nativeStreamPayload({
  String videoId = 'dQw4w9WgXcQ',
  String url =
      'https://rr1---sn-vpn.googlevideo.com/videoplayback?expire=4102444800',
  String activeClient = 'ANDROID_VR',
}) =>
    {
      'videoId': videoId,
      'url': url,
      'mimeType': 'audio/mp4',
      'container': 'm4a',
      'bitrateKbps': 128,
      'durationMs': 213000,
      'title': 'VPN Test Track',
      'artist': 'VPN Artist',
      'activeClient': activeClient,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late YtmUrlCache urlCache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    urlCache = YtmUrlCache();
    getIt.registerSingleton<YtmUrlCache>(urlCache);
  });

  tearDown(() async {
    _mockYtmChannel((_) async => null);
    await getIt.reset();
  });

  group('Online Mode + VPN (Logged Out / Guest)', () {
    test(
        'resolves stream via native extractor while VPN is active and caches it',
        () async {
      final calls = <MethodCall>[];
      _mockYtmChannel((call) async {
        calls.add(call);
        if (call.method == 'isVpnConnected') return true;
        if (call.method == 'resolveStream') {
          return _nativeStreamPayload(videoId: 'guestVpn001');
        }
        return null;
      });

      final service = YtmService();
      expect(await service.isVpnConnected(), isTrue);

      final stream = await service.resolveStream('guestVpn001');
      expect(stream.videoId, 'guestVpn001');
      expect(stream.url, contains('googlevideo.com'));
      expect(urlCache.get('guestVpn001', quality: 'high'), isNotNull);
    });

    test(
        'handleNetworkChange clears URL cache, bot cooldown, circuit breaker, and native caches',
        () async {
      var nativeClearCount = 0;
      _mockYtmChannel((call) async {
        if (call.method == 'clearNetworkCaches') {
          nativeClearCount++;
          return true;
        }
        if (call.method == 'resolveStream') {
          return _nativeStreamPayload(videoId: 'vpnSwitch01');
        }
        return null;
      });

      final service = YtmService();
      await service.resolveStream('vpnSwitch01');
      expect(urlCache.get('vpnSwitch01', quality: 'high'), isNotNull);

      // Simulate a tripped circuit breaker & bot cooldown from old VPN exit
      for (var i = 0; i < 3; i++) {
        service.breaker.recordFailure(YtmBlockSignal.botChallenge);
        service.breaker.recordFailure(YtmBlockSignal.ipBlocked);
      }
      expect(service.breaker.shouldAllow(YtmBlockSignal.botChallenge), isFalse);
      expect(service.breaker.shouldAllow(YtmBlockSignal.ipBlocked), isFalse);

      await service.handleNetworkChange();

      expect(nativeClearCount, 1);
      expect(urlCache.get('vpnSwitch01', quality: 'high'), isNull);
      expect(service.isBotCoolingDown, isFalse);
      expect(service.breaker.shouldAllow(YtmBlockSignal.botChallenge), isTrue);
      expect(service.breaker.shouldAllow(YtmBlockSignal.ipBlocked), isTrue);
    });

    test(
        'forceRefresh after in-place VPN country switch lifts stale bot cooldown and forwards forceRefresh to native',
        () async {
      var attempt = 0;
      var nativeClearCalls = 0;
      bool? forwardedForceRefresh;

      _mockYtmChannel((call) async {
        if (call.method == 'clearNetworkCaches') {
          nativeClearCalls++;
          return true;
        }
        if (call.method == 'resolveStream') {
          attempt++;
          final args = (call.arguments as Map?) ?? const {};
          forwardedForceRefresh = args['forceRefresh'] as bool?;
          if (attempt == 1) {
            throw PlatformException(
              code: 'BOT_CHALLENGE',
              message: 'Sign in to confirm you are not a bot',
            );
          }
          return _nativeStreamPayload(
            videoId: 'vpnCountry1',
            url:
                'https://rr2---sn-newcountry.googlevideo.com/videoplayback?expire=4102444800',
          );
        }
        return null;
      });

      final service = YtmService();
      // First attempt on blocked VPN country triggers bot cooldown
      await expectLater(
        service.resolveStream('vpnCountry1', allowAlternateFallback: false),
        throwsA(isA<YtmException>()),
      );
      expect(service.isBotCoolingDown, isTrue);

      // User switches VPN country in-place (same tun0, no OS event) and retries
      final recovered = await service.resolveStream(
        'vpnCountry1',
        forceRefresh: true,
        allowAlternateFallback: false,
      );

      expect(nativeClearCalls, greaterThanOrEqualTo(1));
      expect(forwardedForceRefresh, isTrue);
      expect(service.isBotCoolingDown, isFalse);
      expect(recovered.url, contains('sn-newcountry'));
    });
  });

  group('Online Mode + VPN (Logged In)', () {
    test(
        'uses Tier-1 account-bound stream when logged in with dataSyncId on VPN',
        () async {
      final account = _MockAccountService();
      when(() => account.isLoggedIn).thenReturn(true);
      when(() => account.dataSyncId).thenReturn('datasync_test_123');
      when(() => account.resolvePlayerStream('loggedInVpn1', quality: 'high'))
          .thenAnswer((_) async => YtmStream(
                videoId: 'loggedInVpn1',
                url:
                    'https://rr3---sn-auth.googlevideo.com/videoplayback?expire=4102444800',
                mimeType: 'audio/mp4',
                container: 'm4a',
                bitrateKbps: 256,
                duration: const Duration(minutes: 3),
                title: 'Auth VPN Track',
                artist: 'Auth Artist',
              ));
      getIt.registerSingleton<YtmAccountService>(account);

      _mockYtmChannel((call) async {
        if (call.method == 'resolveStream') {
          await Future<void>.delayed(const Duration(seconds: 2));
          return _nativeStreamPayload(videoId: 'loggedInVpn1');
        }
        return null;
      });

      final service = YtmService();
      final stream = await service.resolveStream('loggedInVpn1');
      expect(stream.url, contains('sn-auth'));
      expect(stream.bitrateKbps, 256);
    });

    test(
        'falls back cleanly to native extractor when logged-in Tier-1 hits auth failure on VPN',
        () async {
      final account = _MockAccountService();
      when(() => account.isLoggedIn).thenReturn(true);
      when(() => account.dataSyncId).thenReturn('datasync_expired');
      when(() => account.resolvePlayerStream('authFallback1', quality: 'high'))
          .thenThrow(const YtmException('LOGIN_REQUIRED', 'Expired cookie'));
      getIt.registerSingleton<YtmAccountService>(account);

      _mockYtmChannel((call) async {
        if (call.method == 'resolveStream') {
          return _nativeStreamPayload(
            videoId: 'authFallback1',
            activeClient: 'ANDROID_VR',
          );
        }
        return null;
      });

      final service = YtmService();
      final stream = await service.resolveStream('authFallback1');
      expect(stream.videoId, 'authFallback1');
      expect(stream.url, contains('sn-vpn'));
    });
  });

  group('Downloads + VPN (Policy & Logged-in / Logged-out)', () {
    test(
        'downloadPolicyBlock respects Wi-Fi Only over VPN via underlying Wi-Fi check',
        () async {
      SharedPreferences.setMockInitialValues({'setting_wifi_only_mode': true});

      var wifiBehindVpn = true;
      _mockYtmChannel((call) async {
        if (call.method == 'isWifiConnected') return wifiBehindVpn;
        return null;
      });

      final ytm = YtmService();
      final dl = YtDownloadService(
        HttpClient(),
        ytm,
        _MockMediaScanner(),
        _MockMusicRepo(),
      );

      // Underlying Wi-Fi active behind VPN -> download allowed
      expect(await dl.downloadPolicyBlock(), isNull);

      // Underlying cellular behind VPN -> download blocked
      wifiBehindVpn = false;
      final blocked = await dl.downloadPolicyBlock();
      expect(blocked, isNotNull);
      expect(blocked!.message, contains('Wi-Fi Only'));
    });

    test(
        'downloadPolicyBlock blocks downloads when Offline Only mode is active',
        () async {
      SharedPreferences.setMockInitialValues(
          {'setting_offline_only_mode': true});
      final ytm = YtmService();
      final dl = YtDownloadService(
        HttpClient(),
        ytm,
        _MockMediaScanner(),
        _MockMusicRepo(),
      );

      final blocked = await dl.downloadPolicyBlock();
      expect(blocked, isNotNull);
      expect(blocked!.message, contains('Offline Only'));
    });
  });

  group('VPN App-Resume Recovery (in-place country switch)', () {
    test(
        'onAppResumed clears IP_BLOCKED / BOT_CHALLENGE cooldown and native caches when VPN is active',
        () async {
      var clearedNative = 0;
      _mockYtmChannel((call) async {
        if (call.method == 'isVpnConnected') return true;
        if (call.method == 'clearNetworkCaches') {
          clearedNative++;
          return true;
        }
        return null;
      });

      final ytm = YtmService();
      // Simulate IP_BLOCKED breaker opening on VPN Country A
      for (var i = 0; i < YtmCircuitBreaker.maxConsecutiveFailures; i++) {
        ytm.breaker.recordFailure(YtmBlockSignal.ipBlocked);
      }
      expect(ytm.breaker.shouldAllow(YtmBlockSignal.ipBlocked), isFalse);

      // User switches country in VPN app and returns to Pulsr
      await ytm.onAppResumed();

      expect(ytm.breaker.shouldAllow(YtmBlockSignal.ipBlocked), isTrue);
      expect(clearedNative, 1);
    });

    test('onAppResumed is a no-op when playback is healthy (no active block)',
        () async {
      var clearedNative = 0;
      _mockYtmChannel((call) async {
        if (call.method == 'isVpnConnected') return true;
        if (call.method == 'clearNetworkCaches') {
          clearedNative++;
          return true;
        }
        return null;
      });

      final ytm = YtmService();
      await ytm.onAppResumed();
      expect(clearedNative, 0);
    });

    test(
      'Tier-1 BOT_CHALLENGE during race does not arm global bot cooldown when native Tier-2 succeeds',
      () async {
        final account = _MockAccountService();
        when(() => account.isLoggedIn).thenReturn(true);
        when(() => account.dataSyncId).thenReturn('datasync_race_1');
        when(() => account.resolvePlayerStream('raceBot1', quality: 'high'))
            .thenThrow(const YtmException(
          'BOT_CHALLENGE',
          'Sign in to confirm you are not a bot',
        ));
        getIt.registerSingleton<YtmAccountService>(account);

        _mockYtmChannel((call) async {
          if (call.method == 'resolveStream') {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return _nativeStreamPayload(
              videoId: 'raceBot1',
              activeClient: 'ANDROID_VR',
            );
          }
          return null;
        });

        final service = YtmService();
        final stream = await service.resolveStream('raceBot1');
        expect(stream.videoId, 'raceBot1');
        expect(service.isBotCoolingDown, isFalse);
      },
    );
  });
}
