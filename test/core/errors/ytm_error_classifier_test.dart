// test/core/errors/ytm_error_classifier_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:pulsr/core/errors/ytm_error_classifier.dart';

void main() {
  group('YtmErrorClassifier Tests', () {
    test('classifies network and timeout errors correctly', () {
      const netEx = YtmException('YTM_NETWORK', 'Socket closed');
      final info = YtmErrorClassifier.classify(netEx);

      expect(info.message, contains('No connection'));
      expect(info.recoveryAction, equals(YtmRecoveryAction.retryWithBackoff));
    });

    test('recognises common bad-connection wording as transport failure', () {
      for (final text in [
        'Bad connection',
        'SocketException: Connection reset by peer',
        'unexpected end of stream',
        'SSLHandshakeException: handshake failed',
        'Unable to resolve host music.youtube.com',
        'java.net.SocketTimeoutException: timed out',
      ]) {
        final info = YtmErrorClassifier.classify(Exception(text));
        expect(info.signal, YtmBlockSignal.networkUnavailable, reason: text);
        expect(info.message, contains('No connection'), reason: text);
      }
    });

    test(
        'detects age-restricted (+18) content without claiming a session expired',
        () {
      final info = YtmErrorClassifier.classify(
        Exception(
            'This video may be inappropriate for some users. Sign in to confirm your age.'),
      );

      expect(info.signal, YtmBlockSignal.ageRestricted);
      expect(info.recoveryAction, YtmRecoveryAction.skipToNextTrack);
      expect(info.message, contains('age-restricted'));
      expect(info.message, isNot(contains('session expired')));
    });

    test('age-restricted codes are unavailable but not an auth failure', () {
      const error = YtmException('AGE_RESTRICTED');

      expect(error.signal, YtmBlockSignal.ageRestricted);
      expect(error.isAgeRestricted, isTrue);
      expect(error.isUnavailable, isTrue);
      expect(error.isAuth, isFalse);
      expect(YtmErrorClassifier.classify(error).message, contains('+18'));
    });

    test('the two tracks in PLeJ2ovI_SQw4 are age-gated, not session expiry',
        () {
      // DuQGokwsWF8 ("Go Fuck Yourself") and F3T70bRdfVA ("2FUKKINCOCKY")
      // both answer LOGIN_REQUIRED / "Sign in to confirm your age" on YouTube.
      for (final videoId in ['DuQGokwsWF8', 'F3T70bRdfVA']) {
        final error = YtmException(
          'AGE_RESTRICTED',
          'Sign in to confirm your age',
          videoId,
        );
        final info = YtmErrorClassifier.classify(error);

        expect(error.isAgeRestricted, isTrue, reason: videoId);
        expect(error.isAuth, isFalse, reason: videoId);
        expect(info.signal, YtmBlockSignal.ageRestricted, reason: videoId);
        expect(info.recoveryAction, YtmRecoveryAction.skipToNextTrack,
            reason: videoId);
        expect(info.message, contains('age-verified'), reason: videoId);
      }
    });

    test('does not mistake robot track titles or age walls for a bot challenge',
        () {
      expect(
        YtmErrorClassifier.classify(Exception('Robot Rock - Daft Punk')).signal,
        isNot(YtmBlockSignal.botChallenge),
      );
      expect(
        YtmErrorClassifier.classify(Exception('Age verification required'))
            .signal,
        YtmBlockSignal.ageRestricted,
      );
      expect(
        YtmErrorClassifier.classify(Exception('verification required')).signal,
        isNot(YtmBlockSignal.botChallenge),
      );
    });

    test(
        'a generic ExoPlayer source error gets actionable copy and re-resolves',
        () {
      final error = PlayerException(0, 'Source error', null);
      final info = YtmErrorClassifier.classify(error);

      expect(info.message, isNot(contains('Source error')));
      expect(info.message, contains('Stream failed'));
      expect(YtmErrorClassifier.isUrlBurned(error), isTrue);
      expect(YtmErrorClassifier.displayMessage(error), info.message);
    });

    test('a source error carrying HTTP 403 is an expired link, not a bot block',
        () {
      final error =
          PlayerException(0, 'Source error: Invalid response code: 403', null);
      final info = YtmErrorClassifier.classify(error);

      expect(info.message, contains('Stream link expired'));
      expect(info.signal, isNot(YtmBlockSignal.botChallenge));
      expect(YtmErrorClassifier.isUrlBurned(error), isTrue);
    });

    test(
        'a source error carrying a reset is a transport retry, not a burned URL',
        () {
      final error =
          PlayerException(0, 'Source error: Connection reset by peer', null);
      final info = YtmErrorClassifier.classify(error);

      expect(info.signal, YtmBlockSignal.networkUnavailable);
      expect(YtmErrorClassifier.isUrlBurned(error), isFalse);
    });

    test('classifies bot blocked errors correctly', () {
      const botEx = YtmException(
          'YTM_BOT_BLOCKED', 'Sign in to confirm that you are not a bot');
      final info = YtmErrorClassifier.classify(botEx);

      expect(info.signal, equals(YtmBlockSignal.botChallenge));
      expect(info.recoveryAction,
          equals(YtmRecoveryAction.invalidatePoTokenAndRetry));
    });

    test('classifies recaptcha challenges correctly', () {
      const recaptchaEx = YtmException('YTM_RECAPTCHA', 'Captcha required');
      final info = YtmErrorClassifier.classify(recaptchaEx);

      expect(info.signal, equals(YtmBlockSignal.botChallenge));
      expect(info.recoveryAction,
          equals(YtmRecoveryAction.invalidatePoTokenAndRetry));
    });

    test('classifies session expired / auth errors correctly', () {
      const authEx = YtmException('YTM_AUTH', 'Session expired');
      final info = YtmErrorClassifier.classify(authEx);

      expect(info.signal, equals(YtmBlockSignal.signInRequired));
      expect(info.recoveryAction, equals(YtmRecoveryAction.showLoginPrompt));
    });

    test('classifies unavailable tracks correctly', () {
      const unavailEx =
          YtmException('YTM_UNAVAILABLE', 'Video is private or deleted');
      final info = YtmErrorClassifier.classify(unavailEx);

      expect(info.signal, equals(YtmBlockSignal.videoGone));
      expect(info.recoveryAction, equals(YtmRecoveryAction.skipToNextTrack));
    });

    test('classifies disabled build errors correctly', () {
      const disabledEx = YtmException('YTM_DISABLED');
      final info = YtmErrorClassifier.classify(disabledEx);

      expect(info.message, contains('not available in this build'));
      expect(info.recoveryAction, equals(YtmRecoveryAction.none));
    });

    test('a bare media-URL 403 spends the link, not the identity', () {
      // just_audio's proxy reports `HTTP Status Error: 403` with no YouTube
      // body. Classifying that as a bot challenge armed the global cooldown
      // and threw away a working poToken over one expired signature — and the
      // re-mint window then produced unattested URLs that 403'd again.
      final forbiddenErr = Exception('HTTP Status Error: 403');
      final info = YtmErrorClassifier.classify(forbiddenErr);

      expect(info.signal, isNull);
      expect(info.recoveryAction, equals(YtmRecoveryAction.retryWithBackoff));
      expect(info.message, contains('Stream link expired'));
      expect(YtmErrorClassifier.isUrlBurned(forbiddenErr), isTrue);
    });

    test('classifies 407 Proxy Authentication errors correctly', () {
      final proxyErr =
          Exception('curl: (7) CONNECT tunnel failed, response 407');
      final info = YtmErrorClassifier.classify(proxyErr);

      expect(info.signal, equals(YtmBlockSignal.ipBlocked));
      expect(info.recoveryAction, equals(YtmRecoveryAction.rotatePath));

      const proxyEx = YtmException('YTM_PROXY_AUTH');
      final infoCode = YtmErrorClassifier.classify(proxyEx);
      expect(infoCode.recoveryAction, equals(YtmRecoveryAction.rotatePath));
    });

    test('classifies SABR enforced errors correctly', () {
      const sabrEx = YtmException(
          'SABR_ENFORCED', 'YouTube is forcing SABR streaming for this client');
      final info = YtmErrorClassifier.classify(sabrEx);

      expect(info.signal, equals(YtmBlockSignal.sabrEnforced));
      // SABR is decided per upload, not per route: every client receives the
      // same formats for the same video, so rotating the identity/route cannot
      // help. The recoverable move is a different upload, then the next track.
      expect(info.recoveryAction, equals(YtmRecoveryAction.skipToNextTrack));

      final strErr = Exception('server-based adaptive bitrate enforced');
      final strInfo = YtmErrorClassifier.classify(strErr);
      expect(strInfo.signal, equals(YtmBlockSignal.sabrEnforced));
      expect(strInfo.recoveryAction, equals(YtmRecoveryAction.skipToNextTrack));
    });
  });

  // The playback path and the download path both have to answer "resolve a new
  // URL, or retry this one?", and they need opposite remedies: a dropped
  // connection treated as a burned URL throws away a working URL, deletes the
  // bytes already on disk and pays for a fresh multi-client resolve, while a
  // burned URL treated as a blip retries a dead URL until the attempts run out.
  group('isUrlBurned', () {
    test('is true for the statuses that spend a URL', () {
      expect(
          YtmErrorClassifier.isUrlBurned(Exception('HTTP Status Error: 403')),
          isTrue);
      expect(YtmErrorClassifier.isUrlBurned(Exception('HTTP 404 on resume')),
          isTrue);
      expect(
          YtmErrorClassifier.isUrlBurned(
              const YtmException('YTM_429', 'HTTP 429 Retry-After: 30')),
          isFalse);
      expect(
          YtmErrorClassifier.isUrlBurned(Exception('HTTP 410 Gone')), isTrue);
      expect(
          YtmErrorClassifier.isUrlBurned(
              Exception('response code 416 Range Not Satisfiable')),
          isTrue);
    });

    test('is false for a 5xx, which is YouTube\'s own hiccup', () {
      expect(YtmErrorClassifier.isUrlBurned(Exception('HTTP 500')), isFalse);
      expect(YtmErrorClassifier.isUrlBurned(Exception('HTTP 503')), isFalse);
    });

    test('is false for transport failures', () {
      expect(
          YtmErrorClassifier.isUrlBurned(
              Exception('SocketException: Connection reset by peer')),
          isFalse);
      expect(
          YtmErrorClassifier.isUrlBurned(
              Exception('TimeoutException after 0:00:45.000000')),
          isFalse);
      expect(
          YtmErrorClassifier.isUrlBurned(
              const YtmException('YTM_NETWORK', 'Failed host lookup')),
          isFalse);
    });

    test('is not fooled by digits that are not a status', () {
      // A byte count, a bitrate or an itag in the message used to be read as an
      // HTTP verdict by a bare `contains('403')`.
      expect(
          YtmErrorClassifier.isUrlBurned(Exception(
              'Connection closed before full body clen=4030099 itag=251')),
          isFalse);
      expect(
          YtmErrorClassifier.isUrlBurned(
              const DownloadFailureLike('Incomplete download: 100/200 bytes')),
          isFalse);
    });

    test('is true for a bot interstitial and a rate-limit phrase', () {
      expect(
          YtmErrorClassifier.isUrlBurned(
              Exception('Sign in to confirm you’re not a bot')),
          isTrue);
      expect(YtmErrorClassifier.isUrlBurned(Exception('Too many requests')),
          isFalse);
    });
  });

  group('YtmException.isFatal vs retryability', () {
    test('network errors are retryable and not fatal', () {
      for (final code in ['YTM_NETWORK', 'YTM_TIMEOUT', 'YTM_OFFLINE']) {
        final ex = YtmException(code);
        expect(ex.isNetwork, isTrue, reason: code);
        expect(ex.isFatal, isFalse, reason: code);
        expect(ex.isTerminalResolveFailure, isFalse, reason: code);
        expect(YtmErrorClassifier.classify(ex).recoveryAction,
            YtmRecoveryAction.retryWithBackoff,
            reason: code);
      }
    });
  });
}

/// Stands in for `DownloadFailure`, which lives behind an fpdart import the
/// classifier does not need: what matters here is a plain object whose
/// `toString()` carries byte counts.
class DownloadFailureLike {
  final String message;
  const DownloadFailureLike(this.message);

  @override
  String toString() => 'DownloadFailure: $message';
}
