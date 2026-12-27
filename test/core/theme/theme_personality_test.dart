// test/core/theme/theme_personality_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/core/theme/pulsr_button_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ThemePersonalityController.reset();
  });

  tearDown(() {
    ThemePersonalityController.reset();
  });

  group('PulsrThemePersonality presets', () {
    test('all 6 ids return distinct structural personalities', () {
      const ids = PulsrThemePersonalityId.values;
      expect(ids, hasLength(6));

      final presets = ids.map(PulsrThemePersonality.forId).toList();
      expect(presets.map((p) => p.id).toSet(), hasLength(6));
      expect(presets.map((p) => p.displayName).toSet(), hasLength(6));
      expect(presets.map((p) => p.tagline).toSet(), hasLength(6));
      expect(presets.map((p) => p.radiusScale).toSet(), hasLength(6));
      expect(presets.map((p) => p.glowMultiplier).toSet(), hasLength(6));
      expect(presets.map((p) => p.signatureSecondary).toSet(), hasLength(6));

      // Verify key structural fields are populated across all presets.
      for (final p in presets) {
        expect(PulsrSurfaceStyle.values, contains(p.surfaceStyle));
        expect(p.borderWidth, greaterThan(0.0));
        expect(p.glassBlurSigma, greaterThanOrEqualTo(0.0));
      }

      // Distinct surface styles and border widths exist across the family.
      expect(presets.map((p) => p.surfaceStyle).toSet().length, greaterThan(1));
      expect(presets.map((p) => p.borderWidth).toSet().length, greaterThan(1));
    });

    test('structural differentiation matches personality identity', () {
      final studioCrisp =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.studioCrisp);
      final editorialPaper =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.editorialPaper);
      final cyberNeon =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.cyberNeon);
      final velvetOled =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.velvetOled);

      expect(studioCrisp.glassBlurSigma, 0.0);
      expect(editorialPaper.glassBlurSigma, 0.0);

      expect(cyberNeon.radiusScale, lessThan(0.4));
      final maxGlow = PulsrThemePersonalityId.values
          .map((id) => PulsrThemePersonality.forId(id).glowMultiplier)
          .reduce((a, b) => a > b ? a : b);
      expect(cyberNeon.glowMultiplier, equals(maxGlow));

      expect(velvetOled.radiusScale, greaterThan(1.1));
      expect(velvetOled.prefersAmoled, isTrue);
    });
  });

  group('Radius scaling and button style differentiation', () {
    test(
        'buttonRadius and PulsrCapsuleStyle keep rectangular < classic < capsule',
        () {
      for (final id in PulsrThemePersonalityId.values) {
        final personality = PulsrThemePersonality.forId(id);
        final rect = personality.buttonRadius(
          AppButtonStyle.rectangular,
          customThemeRadius: 24.0,
        );
        final classic = personality.buttonRadius(
          AppButtonStyle.classic,
          customThemeRadius: 24.0,
        );
        final capsule = personality.buttonRadius(
          AppButtonStyle.capsule,
          customThemeRadius: 24.0,
        );

        expect(
          rect,
          lessThan(classic),
          reason: '$id: rectangular must be sharper than classic',
        );
        expect(
          classic,
          lessThan(capsule),
          reason: '$id: classic must be smaller than capsule',
        );
      }

      final rectBorder =
          PulsrCapsuleStyle.resolveRadius(AppButtonStyle.rectangular);
      final classicBorder =
          PulsrCapsuleStyle.resolveRadius(AppButtonStyle.classic);
      final capsuleBorder =
          PulsrCapsuleStyle.resolveRadius(AppButtonStyle.capsule);

      expect(rectBorder.topLeft.x, lessThan(classicBorder.topLeft.x));
      expect(classicBorder.topLeft.x, lessThan(capsuleBorder.topLeft.x));
    });

    test(
        'cardRadius, sheetRadius, and dialogRadius scale with customThemeRadius',
        () {
      final aurora =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.auroraGlass);

      expect(
        aurora.cardRadius(customThemeRadius: 12.0),
        lessThan(aurora.cardRadius(customThemeRadius: 24.0)),
      );
      expect(
        aurora.cardRadius(customThemeRadius: 24.0),
        lessThan(aurora.cardRadius(customThemeRadius: 32.0)),
      );

      expect(
        aurora.sheetRadius(customThemeRadius: 12.0),
        lessThan(aurora.sheetRadius(customThemeRadius: 24.0)),
      );
      expect(
        aurora.sheetRadius(customThemeRadius: 24.0),
        lessThan(aurora.sheetRadius(customThemeRadius: 32.0)),
      );

      expect(
        aurora.dialogRadius(customThemeRadius: 12.0),
        lessThan(aurora.dialogRadius(customThemeRadius: 24.0)),
      );
      expect(
        aurora.dialogRadius(customThemeRadius: 24.0),
        lessThan(aurora.dialogRadius(customThemeRadius: 32.0)),
      );
    });
  });

  group('AuraTheme personality and component theme wiring', () {
    test('registers PulsrThemePersonality extension and dual-tone secondary',
        () {
      const seed = Color(0xFFE11D48);
      const secondary = Color(0xFF00C2FF);
      final cyber =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.cyberNeon);

      final theme = AuraTheme.customTheme(
        seed,
        brightness: Brightness.dark,
        personality: cyber,
        secondaryAccent: secondary,
      );

      final ext = theme.extension<PulsrThemePersonality>();
      expect(ext, isNotNull);
      expect(ext!.id, PulsrThemePersonalityId.cyberNeon);
      expect(theme.colorScheme.secondary, equals(secondary));
      expect(
        theme.colorScheme.secondary,
        isNot(equals(theme.colorScheme.primary)),
      );
    });

    test('applies VisualDensity based on isCalmDensity', () {
      final calm = AuraTheme.customTheme(
        const Color(0xFF0EA5E9),
        isCalmDensity: true,
      );
      final standard = AuraTheme.customTheme(
        const Color(0xFF0EA5E9),
        isCalmDensity: false,
      );

      expect(calm.visualDensity, VisualDensity.comfortable);
      expect(standard.visualDensity, VisualDensity.standard);
    });

    test('populates extended Material component themes', () {
      final theme = AuraTheme.customTheme(
        const Color(0xFF8B5CF6),
        brightness: Brightness.dark,
      );

      expect(theme.textSelectionTheme.cursorColor, isNotNull);
      expect(theme.floatingActionButtonTheme.backgroundColor, isNotNull);
      expect(theme.floatingActionButtonTheme.shape, isNotNull);
      expect(theme.searchBarTheme.backgroundColor, isNotNull);
      expect(theme.dropdownMenuTheme.menuStyle, isNotNull);
      expect(theme.expansionTileTheme.iconColor, isNotNull);
      expect(theme.datePickerTheme.backgroundColor, isNotNull);
      expect(theme.timePickerTheme.backgroundColor, isNotNull);
    });

    test('customTheme dims white point when dimWhitePoint is true', () {
      final normal = AuraTheme.customTheme(
        const Color(0xFF8B5CF6),
        brightness: Brightness.dark,
        isAmoled: true,
        dimWhitePoint: false,
      );
      final dimmed = AuraTheme.customTheme(
        const Color(0xFF8B5CF6),
        brightness: Brightness.dark,
        isAmoled: true,
        dimWhitePoint: true,
      );

      final normalPalette = normal.extension<PulsrPalette>()!;
      final dimmedPalette = dimmed.extension<PulsrPalette>()!;

      expect(
        dimmedPalette.textPrimary.computeLuminance(),
        lessThan(normalPalette.textPrimary.computeLuminance()),
      );
    });

    test('highContrastThemeFor forwards personality, boldText, and secondary',
        () {
      final velvet =
          PulsrThemePersonality.forId(PulsrThemePersonalityId.velvetOled);
      const secondary = Color(0xFFFF2E93);

      final hcRegular = AuraTheme.highContrastThemeFor(
        Brightness.dark,
        seed: const Color(0xFF8B5CF6),
        personality: velvet,
        secondaryAccent: secondary,
        isBoldText: false,
        dimWhitePoint: true,
      );
      final hcBold = AuraTheme.highContrastThemeFor(
        Brightness.dark,
        seed: const Color(0xFF8B5CF6),
        personality: velvet,
        secondaryAccent: secondary,
        isBoldText: true,
        dimWhitePoint: true,
      );

      expect(
        hcBold.extension<PulsrThemePersonality>()?.id,
        PulsrThemePersonalityId.velvetOled,
      );
      expect(hcBold.colorScheme.secondary, equals(secondary));
      expect(
        hcBold.textTheme.bodyLarge?.fontWeight,
        isNot(equals(hcRegular.textTheme.bodyLarge?.fontWeight)),
      );
    });
  });

  group('ThemePersonalityController', () {
    test('set and reset update notifier and current personality', () async {
      expect(
        ThemePersonalityController.personality.value,
        PulsrThemePersonalityId.auroraGlass,
      );
      expect(
        ThemePersonalityController.current.id,
        PulsrThemePersonalityId.auroraGlass,
      );

      await ThemePersonalityController.set(PulsrThemePersonalityId.cyberNeon);
      expect(
        ThemePersonalityController.personality.value,
        PulsrThemePersonalityId.cyberNeon,
      );
      expect(
        ThemePersonalityController.current.id,
        PulsrThemePersonalityId.cyberNeon,
      );

      ThemePersonalityController.reset();
      expect(
        ThemePersonalityController.personality.value,
        PulsrThemePersonalityId.auroraGlass,
      );
      expect(
        ThemePersonalityController.current.id,
        PulsrThemePersonalityId.auroraGlass,
      );
    });
  });
}
