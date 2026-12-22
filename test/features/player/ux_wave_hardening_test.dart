// test/features/player/ux_wave_hardening_test.dart
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/data/audio/playback_interruption_manager.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/data/repositories/smart_playlist_engine.dart';
import 'package:pulsr/domain/models/smart_playlist_criteria.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlaybackInterruptionManager duck mode switch cleanup', () {
    late PlaybackInterruptionManager manager;

    setUp(() {
      manager = PlaybackInterruptionManager();
    });

    test(
      'onDuckEnd(shouldPauseInstead: true) cleans up _duckDepth and returns unduck when begin used shouldPauseInstead: false',
      () {
        final begin =
            manager.onDuckBegin(isPlaying: true, shouldPauseInstead: false);
        expect(begin, InterruptionDecision.duck);
        expect(manager.isDucked, isTrue);

        final end =
            manager.onDuckEnd(shouldPauseInstead: true, resumeAllowed: true);
        expect(end, InterruptionDecision.unduck);
        expect(manager.isDucked, isFalse);
      },
    );

    test(
      'onDuckEnd(shouldPauseInstead: true) decrements nested duck depth before returning unduck',
      () {
        expect(
          manager.onDuckBegin(isPlaying: true, shouldPauseInstead: false),
          InterruptionDecision.duck,
        );
        expect(
          manager.onDuckBegin(isPlaying: true, shouldPauseInstead: false),
          InterruptionDecision.ignore,
        );
        expect(manager.isDucked, isTrue);

        final firstEnd =
            manager.onDuckEnd(shouldPauseInstead: true, resumeAllowed: true);
        expect(firstEnd, InterruptionDecision.ignore);
        expect(manager.isDucked, isTrue);

        final secondEnd =
            manager.onDuckEnd(shouldPauseInstead: true, resumeAllowed: false);
        expect(secondEnd, InterruptionDecision.unduck);
        expect(manager.isDucked, isFalse);
      },
    );
  });

  group('SmartRuleField.isLossless extended codec & extension coverage', () {
    late AppDatabase db;
    late SmartPlaylistEngine engine;

    const extendedCodecs = <String>[
      'APE',
      'WV',
      'TTA',
      'TAK',
      'MLP',
      'DSD',
      'DSF',
      'DFF',
    ];

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      engine = SmartPlaylistEngine(db);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> insertSong({
      required int id,
      required String title,
      required String path,
      String? codec,
      int? bitDepth,
    }) async {
      await db.into(db.songsTable).insert(
            SongsTableCompanion.insert(
              id: Value(id),
              title: title,
              path: path,
              codec: Value(codec),
              bitDepth: Value(bitDepth),
            ),
          );
    }

    test('recognizes APE, WV, TTA, TAK, MLP, DSD, DSF, DFF by codec', () async {
      for (var i = 0; i < extendedCodecs.length; i++) {
        final codec = extendedCodecs[i];
        await insertSong(
          id: i + 1,
          title: 'Codec_$codec',
          path: '/music/track_$i.bin',
          codec: codec,
          bitDepth: 16,
        );
      }
      await insertSong(
        id: 100,
        title: 'Lossy_MP3',
        path: '/music/lossy.mp3',
        codec: 'MP3',
        bitDepth: 16,
      );

      final lossless = await engine.evaluateCriteria(
        const SmartCriteria(
          rules: [
            SmartRule(
              field: SmartRuleField.isLossless,
              operator: SmartOperator.equals,
              value: 'true',
            ),
          ],
        ),
      );
      final losslessTitles = lossless.map((s) => s.title).toSet();
      expect(
        losslessTitles,
        containsAll({for (final c in extendedCodecs) 'Codec_$c'}),
      );
      expect(losslessTitles, isNot(contains('Lossy_MP3')));

      final lossy = await engine.evaluateCriteria(
        const SmartCriteria(
          rules: [
            SmartRule(
              field: SmartRuleField.isLossless,
              operator: SmartOperator.equals,
              value: 'false',
            ),
          ],
        ),
      );
      final lossyTitles = lossy.map((s) => s.title).toSet();
      expect(lossyTitles, contains('Lossy_MP3'));
      for (final codec in extendedCodecs) {
        expect(lossyTitles, isNot(contains('Codec_$codec')));
      }
    });

    test('recognizes extended lossless file extensions when codec is null',
        () async {
      for (var i = 0; i < extendedCodecs.length; i++) {
        final ext = extendedCodecs[i].toLowerCase();
        await insertSong(
          id: i + 1,
          title: 'Ext_$ext',
          path: '/music/track_$i.$ext',
        );
      }
      await insertSong(
        id: 100,
        title: 'Lossy_OGG',
        path: '/music/lossy.ogg',
      );

      final lossless = await engine.evaluateCriteria(
        const SmartCriteria(
          rules: [
            SmartRule(
              field: SmartRuleField.isLossless,
              operator: SmartOperator.equals,
              value: 'true',
            ),
          ],
        ),
      );
      final losslessTitles = lossless.map((s) => s.title).toSet();
      expect(
        losslessTitles,
        containsAll({for (final c in extendedCodecs) 'Ext_${c.toLowerCase()}'}),
      );
      expect(losslessTitles, isNot(contains('Lossy_OGG')));
    });
  });
}
