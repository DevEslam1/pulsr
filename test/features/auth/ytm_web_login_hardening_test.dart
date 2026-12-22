import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/features/auth/presentation/ytm_web_login_sheet.dart';

void main() {
  group('YtmWebLoginSheet.extractCookieStringFromJsResult', () {
    test('returns empty string for null or blank inputs', () {
      expect(YtmWebLoginSheet.extractCookieStringFromJsResult(null), isEmpty);
      expect(YtmWebLoginSheet.extractCookieStringFromJsResult(''), isEmpty);
      expect(YtmWebLoginSheet.extractCookieStringFromJsResult('   '), isEmpty);
      expect(YtmWebLoginSheet.extractCookieStringFromJsResult('""'), isEmpty);
    });

    test('strips surrounding double quotes and trims whitespace', () {
      const raw = '  "SAPISID=abc; __Secure-3PSID=xyz"  ';
      expect(
        YtmWebLoginSheet.extractCookieStringFromJsResult(raw),
        'SAPISID=abc; __Secure-3PSID=xyz',
      );
    });

    test('preserves unquoted cookie headers and internal quotes', () {
      const unquoted = 'SID=123; PREF=f1=500';
      expect(
        YtmWebLoginSheet.extractCookieStringFromJsResult(unquoted),
        unquoted,
      );
      const singleQuote = '"';
      expect(
        YtmWebLoginSheet.extractCookieStringFromJsResult(singleQuote),
        singleQuote,
      );
    });
  });

  group('YtmWebLoginSheet.isWebViewGoneError', () {
    test('treats MissingPluginException as gone', () {
      expect(
        YtmWebLoginSheet.isWebViewGoneError(MissingPluginException('missing')),
        isTrue,
      );
    });

    test('treats invalid_instance_id PlatformException as gone', () {
      expect(
        YtmWebLoginSheet.isWebViewGoneError(
          PlatformException(code: 'invalid_instance_id'),
        ),
        isTrue,
      );
    });

    test('does not classify unrelated errors as gone', () {
      expect(
        YtmWebLoginSheet.isWebViewGoneError(
          PlatformException(code: 'network_error'),
        ),
        isFalse,
      );
      expect(
        YtmWebLoginSheet.isWebViewGoneError(StateError('unexpected')),
        isFalse,
      );
    });
  });

  group('YtmWebLoginSheet.evaluateNavigation hardening', () {
    test('allows null URI and trusted Google/YouTube HTTPS endpoints', () {
      expect(
        YtmWebLoginSheet.evaluateNavigation(null),
        NavigationActionPolicy.ALLOW,
      );
      expect(
        YtmWebLoginSheet.evaluateNavigation(
          Uri.parse('https://music.youtube.com/'),
        ),
        NavigationActionPolicy.ALLOW,
      );
      expect(
        YtmWebLoginSheet.evaluateNavigation(
          Uri.parse('https://accounts.google.com/v3/signin/identifier'),
        ),
        NavigationActionPolicy.ALLOW,
      );
    });

    test('blocks dangerous schemes, play store redirects, and untrusted hosts',
        () {
      final blocked = <String>[
        'javascript:alert(1)',
        'file:///etc/passwd',
        'data:text/html,<script>alert(1)</script>',
        'blob:https://music.youtube.com/abc',
        'market://details?id=com.google.android.apps.youtube.music',
        'intent://music.youtube.com/#Intent;end',
        'https://play.google.com/store/apps/details?id=test',
        'https://evil.example.com/phish',
        'http://music.youtube.com/',
      ];
      for (final raw in blocked) {
        expect(
          YtmWebLoginSheet.evaluateNavigation(Uri.parse(raw)),
          NavigationActionPolicy.CANCEL,
          reason: 'Expected $raw to be cancelled',
        );
      }
    });
  });
}
