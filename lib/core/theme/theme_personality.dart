// lib/core/theme/theme_personality.dart
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import '../constants/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/settings/cubit/settings_state.dart';
import '../utils/error_logger.dart';

/// Identifiers for the built-in Pulsr visual theme personalities.
enum PulsrThemePersonalityId {
  auroraGlass,
  studioCrisp,
  velvetOled,
  editorialPaper,
  cyberNeon,
  warmAnalog,
}

/// Structural surface rendering language used by a [PulsrThemePersonality].
enum PulsrSurfaceStyle {
  liquidGlass,
  crispBordered,
  tonalElevated,
  flatMinimal,
}

/// Theme extension describing the structural geometry, surface finish,
/// elevation/glow balance, typographic tracking, motion pacing, and signature
/// accents for a Pulsr theme personality.
@immutable
class PulsrThemePersonality extends ThemeExtension<PulsrThemePersonality> {
  const PulsrThemePersonality({
    required this.id,
    required this.displayName,
    required this.tagline,
    required this.surfaceStyle,
    required this.radiusScale,
    required this.borderWidth,
    required this.glassBlurSigma,
    required this.glassTintMultiplier,
    required this.glowMultiplier,
    required this.shadowStrength,
    required this.displayTrackingOffset,
    required this.labelTrackingOffset,
    required this.motionDurationScale,
    required this.signatureAccent,
    required this.signatureSecondary,
    required this.prefersDarkSurface,
    required this.prefersAmoled,
  });

  final PulsrThemePersonalityId id;
  final String displayName;
  final String tagline;
  final PulsrSurfaceStyle surfaceStyle;
  final double radiusScale;
  final double borderWidth;
  final double glassBlurSigma;
  final double glassTintMultiplier;
  final double glowMultiplier;
  final double shadowStrength;
  final double displayTrackingOffset;
  final double labelTrackingOffset;
  final double motionDurationScale;
  final Color signatureAccent;
  final Color signatureSecondary;
  final bool prefersDarkSurface;
  final bool prefersAmoled;

  static const List<PulsrThemePersonalityId> allIds =
      PulsrThemePersonalityId.values;

  static const PulsrThemePersonality auroraGlass = PulsrThemePersonality(
    id: PulsrThemePersonalityId.auroraGlass,
    displayName: 'Aurora Glass',
    tagline: 'Translucent frosted surfaces & soft glow',
    surfaceStyle: PulsrSurfaceStyle.liquidGlass,
    radiusScale: 1.0,
    borderWidth: 1.0,
    glassBlurSigma: 18.0,
    glassTintMultiplier: 1.0,
    glowMultiplier: 1.0,
    shadowStrength: 1.0,
    displayTrackingOffset: 0.0,
    labelTrackingOffset: 0.0,
    motionDurationScale: 1.0,
    signatureAccent: AppColors.personalityAuroraAccent,
    signatureSecondary: AppColors.personalityAuroraSecondary,
    prefersDarkSurface: true,
    prefersAmoled: false,
  );

  static const PulsrThemePersonality studioCrisp = PulsrThemePersonality(
    id: PulsrThemePersonalityId.studioCrisp,
    displayName: 'Studio Crisp',
    tagline: 'Sharp precision geometry & hairline frames',
    surfaceStyle: PulsrSurfaceStyle.crispBordered,
    radiusScale: 0.48,
    borderWidth: 1.35,
    glassBlurSigma: 0.0,
    glassTintMultiplier: 0.0,
    glowMultiplier: 0.25,
    shadowStrength: 0.55,
    displayTrackingOffset: -0.35,
    labelTrackingOffset: 0.35,
    motionDurationScale: 0.78,
    signatureAccent: AppColors.personalityStudioAccent,
    signatureSecondary: AppColors.personalityStudioSecondary,
    prefersDarkSurface: true,
    prefersAmoled: false,
  );

  static const PulsrThemePersonality velvetOled = PulsrThemePersonality(
    id: PulsrThemePersonalityId.velvetOled,
    displayName: 'Velvet AMOLED',
    tagline: 'Deep pitch-black plush curves & ambient halo',
    surfaceStyle: PulsrSurfaceStyle.tonalElevated,
    radiusScale: 1.18,
    borderWidth: 0.85,
    glassBlurSigma: 10.0,
    glassTintMultiplier: 0.65,
    glowMultiplier: 1.35,
    shadowStrength: 1.25,
    displayTrackingOffset: 0.15,
    labelTrackingOffset: 0.10,
    motionDurationScale: 1.15,
    signatureAccent: AppColors.personalityVelvetAccent,
    signatureSecondary: AppColors.personalityVelvetSecondary,
    prefersDarkSurface: true,
    prefersAmoled: true,
  );

  static const PulsrThemePersonality editorialPaper = PulsrThemePersonality(
    id: PulsrThemePersonalityId.editorialPaper,
    displayName: 'Editorial Paper',
    tagline: 'Clean matte print surfaces & refined rhythm',
    surfaceStyle: PulsrSurfaceStyle.flatMinimal,
    radiusScale: 0.72,
    borderWidth: 1.0,
    glassBlurSigma: 0.0,
    glassTintMultiplier: 0.0,
    glowMultiplier: 0.0,
    shadowStrength: 0.65,
    displayTrackingOffset: -0.20,
    labelTrackingOffset: 0.25,
    motionDurationScale: 0.90,
    signatureAccent: AppColors.personalityEditorialAccent,
    signatureSecondary: AppColors.personalityEditorialSecondary,
    prefersDarkSurface: false,
    prefersAmoled: false,
  );

  static const PulsrThemePersonality cyberNeon = PulsrThemePersonality(
    id: PulsrThemePersonalityId.cyberNeon,
    displayName: 'Cyber Neon',
    tagline: 'Angular hardware cuts & vivid dual-tone glow',
    surfaceStyle: PulsrSurfaceStyle.crispBordered,
    radiusScale: 0.32,
    borderWidth: 1.5,
    glassBlurSigma: 14.0,
    glassTintMultiplier: 0.85,
    glowMultiplier: 1.75,
    shadowStrength: 1.35,
    displayTrackingOffset: 0.85,
    labelTrackingOffset: 0.75,
    motionDurationScale: 0.72,
    signatureAccent: AppColors.personalityCyberAccent,
    signatureSecondary: AppColors.personalityCyberSecondary,
    prefersDarkSurface: true,
    prefersAmoled: true,
  );

  static const PulsrThemePersonality warmAnalog = PulsrThemePersonality(
    id: PulsrThemePersonalityId.warmAnalog,
    displayName: 'Warm Analog',
    tagline: 'Tactile hi-fi chassis & warm brass accents',
    surfaceStyle: PulsrSurfaceStyle.tonalElevated,
    radiusScale: 0.90,
    borderWidth: 1.2,
    glassBlurSigma: 6.0,
    glassTintMultiplier: 0.45,
    glowMultiplier: 0.65,
    shadowStrength: 0.90,
    displayTrackingOffset: 0.10,
    labelTrackingOffset: 0.20,
    motionDurationScale: 1.05,
    signatureAccent: AppColors.personalityWarmAccent,
    signatureSecondary: AppColors.personalityWarmSecondary,
    prefersDarkSurface: true,
    prefersAmoled: false,
  );

  /// Returns the structural preset for [id].
  static PulsrThemePersonality forId(PulsrThemePersonalityId id) {
    switch (id) {
      case PulsrThemePersonalityId.auroraGlass:
        return auroraGlass;
      case PulsrThemePersonalityId.studioCrisp:
        return studioCrisp;
      case PulsrThemePersonalityId.velvetOled:
        return velvetOled;
      case PulsrThemePersonalityId.editorialPaper:
        return editorialPaper;
      case PulsrThemePersonalityId.cyberNeon:
        return cyberNeon;
      case PulsrThemePersonalityId.warmAnalog:
        return warmAnalog;
    }
  }

  /// Resolves a base corner radius with this personality's [radiusScale] and
  /// the user's [customThemeRadius] setting (baseline 24.0).
  double resolveRadius(
    double baseRadius, {
    double customThemeRadius = 24.0,
    double min = 4.0,
    double max = 36.0,
  }) {
    final userScale = (customThemeRadius / 24.0).clamp(0.35, 1.5);
    return (baseRadius * radiusScale * userScale).clamp(min, max);
  }

  double cardRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(18.0, customThemeRadius: customThemeRadius, min: 4.0, max: 30.0);

  double sheetRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(28.0, customThemeRadius: customThemeRadius, min: 10.0, max: 36.0);

  double dialogRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(26.0, customThemeRadius: customThemeRadius, min: 8.0, max: 34.0);

  double tileRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(14.0, customThemeRadius: customThemeRadius, min: 4.0, max: 24.0);

  double chipRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(10.0, customThemeRadius: customThemeRadius, min: 4.0, max: 20.0);

  double inputRadius({double customThemeRadius = 24.0}) =>
      resolveRadius(16.0, customThemeRadius: customThemeRadius, min: 4.0, max: 26.0);

  double buttonRadius(AppButtonStyle style, {double customThemeRadius = 24.0}) {
    switch (style) {
      case AppButtonStyle.capsule:
        return 999.0;
      case AppButtonStyle.rectangular:
        return resolveRadius(
          7.0,
          customThemeRadius: customThemeRadius,
          min: 2.0,
          max: 12.0,
        );
      case AppButtonStyle.classic:
        return resolveRadius(
          14.0,
          customThemeRadius: customThemeRadius,
          min: 6.0,
          max: 22.0,
        );
    }
  }

  @override
  PulsrThemePersonality copyWith({
    PulsrThemePersonalityId? id,
    String? displayName,
    String? tagline,
    PulsrSurfaceStyle? surfaceStyle,
    double? radiusScale,
    double? borderWidth,
    double? glassBlurSigma,
    double? glassTintMultiplier,
    double? glowMultiplier,
    double? shadowStrength,
    double? displayTrackingOffset,
    double? labelTrackingOffset,
    double? motionDurationScale,
    Color? signatureAccent,
    Color? signatureSecondary,
    bool? prefersDarkSurface,
    bool? prefersAmoled,
  }) {
    return PulsrThemePersonality(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      tagline: tagline ?? this.tagline,
      surfaceStyle: surfaceStyle ?? this.surfaceStyle,
      radiusScale: radiusScale ?? this.radiusScale,
      borderWidth: borderWidth ?? this.borderWidth,
      glassBlurSigma: glassBlurSigma ?? this.glassBlurSigma,
      glassTintMultiplier: glassTintMultiplier ?? this.glassTintMultiplier,
      glowMultiplier: glowMultiplier ?? this.glowMultiplier,
      shadowStrength: shadowStrength ?? this.shadowStrength,
      displayTrackingOffset:
          displayTrackingOffset ?? this.displayTrackingOffset,
      labelTrackingOffset: labelTrackingOffset ?? this.labelTrackingOffset,
      motionDurationScale: motionDurationScale ?? this.motionDurationScale,
      signatureAccent: signatureAccent ?? this.signatureAccent,
      signatureSecondary: signatureSecondary ?? this.signatureSecondary,
      prefersDarkSurface: prefersDarkSurface ?? this.prefersDarkSurface,
      prefersAmoled: prefersAmoled ?? this.prefersAmoled,
    );
  }

  @override
  PulsrThemePersonality lerp(
    covariant ThemeExtension<PulsrThemePersonality>? other,
    double t,
  ) {
    if (other is! PulsrThemePersonality) return this;
    final snap = t < 0.5 ? this : other;
    return PulsrThemePersonality(
      id: snap.id,
      displayName: snap.displayName,
      tagline: snap.tagline,
      surfaceStyle: snap.surfaceStyle,
      radiusScale: lerpDouble(radiusScale, other.radiusScale, t) ?? radiusScale,
      borderWidth: lerpDouble(borderWidth, other.borderWidth, t) ?? borderWidth,
      glassBlurSigma:
          lerpDouble(glassBlurSigma, other.glassBlurSigma, t) ?? glassBlurSigma,
      glassTintMultiplier:
          lerpDouble(glassTintMultiplier, other.glassTintMultiplier, t) ??
              glassTintMultiplier,
      glowMultiplier:
          lerpDouble(glowMultiplier, other.glowMultiplier, t) ?? glowMultiplier,
      shadowStrength:
          lerpDouble(shadowStrength, other.shadowStrength, t) ?? shadowStrength,
      displayTrackingOffset:
          lerpDouble(displayTrackingOffset, other.displayTrackingOffset, t) ??
              displayTrackingOffset,
      labelTrackingOffset:
          lerpDouble(labelTrackingOffset, other.labelTrackingOffset, t) ??
              labelTrackingOffset,
      motionDurationScale:
          lerpDouble(motionDurationScale, other.motionDurationScale, t) ??
              motionDurationScale,
      signatureAccent:
          Color.lerp(signatureAccent, other.signatureAccent, t) ??
              signatureAccent,
      signatureSecondary:
          Color.lerp(signatureSecondary, other.signatureSecondary, t) ??
              signatureSecondary,
      prefersDarkSurface: snap.prefersDarkSurface,
      prefersAmoled: snap.prefersAmoled,
    );
  }
}

/// Single source of truth for the active [PulsrThemePersonalityId].
///
/// Mirrors [DockStyleController]: notifies listeners immediately and persists
/// the selected personality to [SharedPreferences].
class ThemePersonalityController {
  ThemePersonalityController._();

  static const String prefsKey = 'setting_theme_personality';

  static final ValueNotifier<PulsrThemePersonalityId> personality =
      ValueNotifier<PulsrThemePersonalityId>(
    PulsrThemePersonalityId.auroraGlass,
  );

  static PulsrThemePersonality get current =>
      PulsrThemePersonality.forId(personality.value);

  /// Restores the persisted theme personality (call once at startup).
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(prefsKey);
      if (name == null) return;
      personality.value = PulsrThemePersonalityId.values.firstWhere(
        (id) => id.name == name,
        orElse: () => PulsrThemePersonalityId.auroraGlass,
      );
    } catch (_) {
      // Preference store unavailable — keep the default.
    }
  }

  /// Updates the active theme personality and persists it.
  static Future<void> set(PulsrThemePersonalityId next) async {
    if (next == personality.value) return;
    personality.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, next.name);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist theme personality preference',
        error: e,
        stackTrace: st,
        category: 'Theme',
      );
    }
  }

  @visibleForTesting
  static void reset() =>
      personality.value = PulsrThemePersonalityId.auroraGlass;
}

/// Convenience accessor for the active [PulsrThemePersonality] on [BuildContext].
extension PulsrThemePersonalityContextX on BuildContext {
  PulsrThemePersonality get personality =>
      Theme.of(this).extension<PulsrThemePersonality>() ??
      ThemePersonalityController.current;
}
