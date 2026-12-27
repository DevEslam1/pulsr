import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulsr/data/lyrics/lyrics_offset_store.dart';
import 'package:pulsr/data/lyrics/lyrics_translation_service.dart';
import 'package:pulsr/domain/models/lyrics_line.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LyricsTranslationService.clearCache();
  });

  group('LyricsOffsetStore hardening', () {
    test('clamps offsets to [-5000, 5000] ms and ignores empty paths',
        () async {
      final store = LyricsOffsetStore();
      await store.setOffsetMs('', 500);
      expect(await store.getOffsetMs(''), 0);

      await store.setOffsetMs('/music/high.flac', 99999);
      await store.setOffsetMs('/music/low.flac', -99999);
      expect(await store.getOffsetMs('/music/high.flac'), 5000);
      expect(await store.getOffsetMs('/music/low.flac'), -5000);
    });

    test('evicts oldest entry beyond maxEntries (500)', () async {
      final store = LyricsOffsetStore();
      for (var i = 0; i <= LyricsOffsetStore.maxEntries; i++) {
        await store.setOffsetMs('/music/track_$i.flac', i % 100);
      }
      expect(await store.getOffsetMs('/music/track_0.flac'), 0);
      expect(
        await store
            .getOffsetMs('/music/track_${LyricsOffsetStore.maxEntries}.flac'),
        LyricsOffsetStore.maxEntries % 100,
      );
    });

    test('ignores orphan hash entry without owner marker', () async {
      final store = LyricsOffsetStore();
      const path = '/music/collision.flac';
      await store.setOffsetMs(path, 250);
      final prefs = await SharedPreferences.getInstance();
      final ownerKey = prefs
          .getKeys()
          .firstWhere((k) => k.endsWith('_path') && prefs.getString(k) == path);
      await prefs.remove(ownerKey);

      expect(await store.getOffsetMs(path), 0);
    });
  });

  group('LyricsTranslationService hardening', () {
    const sampleLines = [
      LyricsLine(timestamp: Duration(seconds: 1), text: 'Bonjour le monde'),
      LyricsLine(timestamp: Duration(seconds: 3), text: 'Bonne nuit'),
    ];

    test('translates multi-line batch and serves repeat from LRU cache',
        () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final payload = request.bodyFields['q'] ?? '';
        final translated = payload
            .replaceAll('Bonjour le monde', 'Hello world')
            .replaceAll('Bonne nuit', 'Good night');
        final body = jsonEncode([
          [
            [translated, payload, null, null, 1],
          ],
          null,
          'fr',
        ]);
        return http.Response(body, 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });

      final service = LyricsTranslationService(client: client);
      addTearDown(service.dispose);

      final first = await service.translateLyrics(
        lines: sampleLines,
        targetLanguage: 'en',
        trackId: 't1',
      );
      expect(calls, 1);
      expect(first.fromCache, isFalse);
      expect(first.sourceLanguage, 'fr');
      expect(first.lines[0].translation, 'Hello world');
      expect(first.lines[1].translation, 'Good night');

      final second = await service.translateLyrics(
        lines: sampleLines,
        targetLanguage: 'en',
        trackId: 't1',
      );
      expect(calls, 1);
      expect(second.fromCache, isTrue);
      expect(second.lines[0].translation, 'Hello world');
    });

    test('recovers gracefully on HTTP 429', () async {
      final client = MockClient((_) async => http.Response('rate limit', 429));
      final service = LyricsTranslationService(client: client);
      addTearDown(service.dispose);

      final result = await service.translateLyrics(
        lines: sampleLines,
        targetLanguage: 'en',
        trackId: 't429',
      );
      expect(result.fromCache, isFalse);
      expect(result.lines[0].translation, isNull);
    });

    test('recovers gracefully on timeout and malformed JSON', () async {
      final timeoutClient = MockClient(
        (_) async => throw TimeoutException('simulated timeout'),
      );
      final timeoutService = LyricsTranslationService(client: timeoutClient);
      addTearDown(timeoutService.dispose);
      final timeoutRes = await timeoutService.translateLyrics(
        lines: sampleLines,
        targetLanguage: 'en',
        trackId: 'ttimeout',
      );
      expect(timeoutRes.lines[0].translation, isNull);

      final badJsonClient = MockClient(
        (_) async => http.Response('{not valid json', 200),
      );
      final badJsonService = LyricsTranslationService(client: badJsonClient);
      addTearDown(badJsonService.dispose);
      final badJsonRes = await badJsonService.translateLyrics(
        lines: sampleLines,
        targetLanguage: 'en',
        trackId: 'tbadjson',
      );
      expect(badJsonRes.lines[0].translation, isNull);
    });
  });
}
