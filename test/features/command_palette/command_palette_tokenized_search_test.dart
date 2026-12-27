// test/features/command_palette/command_palette_tokenized_search_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/features/command_palette/presentation/command_palette_sheet.dart';

void main() {
  CommandPaletteItem buildItem({
    String id = 'item_1',
    required String title,
    String? subtitle,
    String? shortcut,
    List<String> keywords = const [],
  }) {
    return CommandPaletteItem(
      id: id,
      title: title,
      subtitle: subtitle,
      shortcut: shortcut,
      icon: Icons.play_arrow_rounded,
      section: CommandPaletteSection.actions,
      keywords: keywords,
      onSelect: (_) {},
    );
  }

  group('CommandPaletteItem.matches tokenized search', () {
    final playFavorites = buildItem(title: 'Play Favorites');

    test('matches empty and whitespace-only queries', () {
      expect(playFavorites.matches(''), isTrue);
      expect(playFavorites.matches('   \t  '), isTrue);
    });

    test('supports multi-word tokenized AND matching', () {
      expect(playFavorites.matches('play fav'), isTrue);
      expect(playFavorites.matches('PLAY FAV'), isTrue);
    });

    test('matches tokens regardless of order', () {
      expect(playFavorites.matches('fav play'), isTrue);
      expect(playFavorites.matches('orites pl'), isTrue);
    });

    test('trims leading, trailing, and repeated internal whitespace', () {
      expect(playFavorites.matches('   play    fav   '), isTrue);
      expect(playFavorites.matches('  fav\tplay  '), isTrue);
    });

    test(
        'matches tokens distributed across title, subtitle, shortcut, and keywords',
        () {
      final qualityItem = buildItem(
        id: 'action_audio_quality',
        title: 'Audio Quality',
        subtitle: 'Inspect bit-perfect output',
        shortcut: 'Q',
        keywords: const ['dac', 'flac', 'lossless'],
      );

      expect(qualityItem.matches('flac audio'), isTrue);
      expect(qualityItem.matches('bit-perfect q dac'), isTrue);
      expect(qualityItem.matches('lossless inspect'), isTrue);
    });

    test('rejects queries where any token does not match', () {
      expect(playFavorites.matches('play missing'), isFalse);
      expect(playFavorites.matches('fav shuffle'), isFalse);
      expect(playFavorites.matches('nonexistent'), isFalse);
    });
  });
}
