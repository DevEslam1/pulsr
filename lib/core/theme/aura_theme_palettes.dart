part of 'aura_theme.dart';

/// Semantic tokens consumed by every screen via `context.palette`.
@immutable
class PulsrPalette extends ThemeExtension<PulsrPalette> {
  const PulsrPalette({
    required this.accent,
    required this.onAccent,
    required this.accentContainer,
    required this.glow,
    required this.bg,
    required this.surface,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.favorite,
    required this.success,
    required this.error,
    this.warning = AppColors.warning,
    this.info = AppColors.info,
    required this.isDark,
    required this.playerCard,
    required this.deepShade,
    Color? surfaceElevated,
    Color? surfaceOverlay,
    Color? scrimLight,
    Color? scrimMedium,
    Color? scrimHeavy,
    Color? borderSubtle,
    Color? borderStrong,
    Color? accentSoft,
    Color? accentMedium,
    Color? successSoft,
    Color? errorSoft,
    Color? warningSoft,
    Color? goldAccent,
    this.isCalmDensity = false,
    this.isHighContrast = false,
  })  : _accentMedium = accentMedium,
        _goldAccent = goldAccent,
        surfaceElevated =
            surfaceElevated ?? (isDark ? surfaceContainerHigh : surface),
        surfaceOverlay = surfaceOverlay ??
            (isDark
                ? AppColors.paletteSurfaceOverlayDark
                : AppColors.paletteSurfaceOverlayLight),
        scrimLight = scrimLight ??
            (isDark
                ? AppColors.paletteScrimLightDark
                : AppColors.paletteScrimLightLight),
        scrimMedium = scrimMedium ??
            (isDark
                ? AppColors.paletteScrimMediumDark
                : AppColors.paletteScrimMediumLight),
        scrimHeavy = scrimHeavy ??
            (isDark
                ? AppColors.paletteScrimHeavyDark
                : AppColors.paletteScrimHeavyLight),
        borderSubtle = borderSubtle ?? hairline,
        borderStrong = borderStrong ??
            (isDark
                ? AppColors.paletteBorderStrongDark
                : AppColors.paletteBorderStrongLight),
        accentSoft = accentSoft ?? accentContainer,
        successSoft = successSoft ?? AppColors.paletteSuccessSoft,
        errorSoft = errorSoft ?? AppColors.paletteErrorSoft,
        warningSoft = warningSoft ?? AppColors.paletteWarningSoft;

  final Color accent;
  final Color onAccent;
  final Color accentContainer; // soft accent fill (~12-16% alpha)
  final Color glow; // shadows / halos
  final Color bg;
  final Color surface;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color hairline; // 1px borders
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color favorite;
  final Color success;
  final Color error;
  final Color warning; // attention / caution semantic role
  final Color info; // informational / neutral highlight role

  /// Theme-aware Hi-Res / USB-DAC tier gold.
  ///
  /// Brand gold is intentionally fixed for *dark* surfaces, but at ~1.3:1 it is
  /// invisible on a light card. This resolves to a darkened gold that clears
  /// WCAG AA (4.5:1) against [surface] whenever the palette is light.
  final Color? _goldAccent;

  Color get goldAccent =>
      _goldAccent ?? (isDark ? AppColors.dacGold : AppColors.dacGoldLight);
  final bool isDark;

  /// Readable foreground for surfaces painted with [error].
  Color get onError =>
      error.computeLuminance() > 0.179 ? AppColors.onBright : Colors.white;

  /// Immersive card-player surface (glass card / solid card).
  final Color playerCard;

  /// Deepest immersive-player backdrop below [bg] (circle/classic themes).
  final Color deepShade;

  // â”€â”€ Extended Semantic Surface & Overlay Tokens â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  final Color surfaceElevated;
  final Color surfaceOverlay;
  final Color scrimLight;
  final Color scrimMedium;
  final Color scrimHeavy;
  final Color borderSubtle;
  final Color borderStrong;
  final Color accentSoft; // 12% alpha
  final Color? _accentMedium;
  Color get accentMedium => _accentMedium ?? accent.withValues(alpha: 0.25);
  final Color successSoft;
  final Color errorSoft;
  final Color warningSoft;
  final bool isCalmDensity;
  final bool isHighContrast;

  /// Whether this palette renders over a pure-black AMOLED canvas.
  bool get isAmoled => isDark && bg.computeLuminance() < 0.005;

  /// Glow opacity multiplier (reduced in Calm visual density and High Contrast).
  double get chromeGlowScale =>
      isHighContrast ? 0.0 : (isCalmDensity ? 0.35 : 1.0);

  /// Specular hairline opacity multiplier (reduced in Calm visual density).
  double get specularScale =>
      isHighContrast ? 0.0 : (isCalmDensity ? 0.55 : 1.0);

  Color get background => bg;
  Color get primary => accent;
  Color get surfaceCard => surfaceContainer;
  Color get surfaceVariant => surfaceContainerHigh;
  Color get surfaceContainerHighest => surfaceContainerHigh;

  /// Guaranteed WCAG AA contrast (>= 4.5:1) against the accent color.
  Color get textOnAccent {
    final lum = accent.computeLuminance();
    return lum > 0.179 ? AppColors.onBright : Colors.white;
  }

  @override
  PulsrPalette copyWith({
    Color? accent,
    Color? onAccent,
    Color? accentContainer,
    Color? glow,
    Color? bg,
    Color? surface,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? hairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? favorite,
    Color? success,
    Color? error,
    Color? warning,
    Color? info,
    bool? isDark,
    Color? playerCard,
    Color? deepShade,
    Color? surfaceElevated,
    Color? surfaceOverlay,
    Color? scrimLight,
    Color? scrimMedium,
    Color? scrimHeavy,
    Color? borderSubtle,
    Color? borderStrong,
    Color? accentSoft,
    Color? accentMedium,
    Color? successSoft,
    Color? errorSoft,
    Color? warningSoft,
    Color? goldAccent,
    bool? isCalmDensity,
    bool? isHighContrast,
  }) {
    return PulsrPalette(
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentContainer: accentContainer ?? this.accentContainer,
      glow: glow ?? this.glow,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      hairline: hairline ?? this.hairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      favorite: favorite ?? this.favorite,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      isDark: isDark ?? this.isDark,
      playerCard: playerCard ?? this.playerCard,
      deepShade: deepShade ?? this.deepShade,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceOverlay: surfaceOverlay ?? this.surfaceOverlay,
      scrimLight: scrimLight ?? this.scrimLight,
      scrimMedium: scrimMedium ?? this.scrimMedium,
      scrimHeavy: scrimHeavy ?? this.scrimHeavy,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      accentSoft: accentSoft ?? this.accentSoft,
      accentMedium: accentMedium ?? _accentMedium,
      successSoft: successSoft ?? this.successSoft,
      errorSoft: errorSoft ?? this.errorSoft,
      warningSoft: warningSoft ?? this.warningSoft,
      goldAccent: goldAccent ?? _goldAccent,
      isCalmDensity: isCalmDensity ?? this.isCalmDensity,
      isHighContrast: isHighContrast ?? this.isHighContrast,
    );
  }

  @override
  PulsrPalette lerp(covariant ThemeExtension<PulsrPalette>? other, double t) {
    if (other is! PulsrPalette) return this;
    return PulsrPalette(
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t) ??
          accentContainer,
      glow: Color.lerp(glow, other.glow, t) ?? glow,
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceContainer:
          Color.lerp(surfaceContainer, other.surfaceContainer, t) ??
              surfaceContainer,
      surfaceContainerHigh:
          Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t) ??
              surfaceContainerHigh,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary:
          Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      favorite: Color.lerp(favorite, other.favorite, t) ?? favorite,
      success: Color.lerp(success, other.success, t) ?? success,
      error: Color.lerp(error, other.error, t) ?? error,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      info: Color.lerp(info, other.info, t) ?? info,
      isDark: t < 0.5 ? isDark : other.isDark,
      playerCard: Color.lerp(playerCard, other.playerCard, t) ?? playerCard,
      deepShade: Color.lerp(deepShade, other.deepShade, t) ?? deepShade,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
          surfaceElevated,
      surfaceOverlay:
          Color.lerp(surfaceOverlay, other.surfaceOverlay, t) ?? surfaceOverlay,
      scrimLight: Color.lerp(scrimLight, other.scrimLight, t) ?? scrimLight,
      scrimMedium: Color.lerp(scrimMedium, other.scrimMedium, t) ?? scrimMedium,
      scrimHeavy: Color.lerp(scrimHeavy, other.scrimHeavy, t) ?? scrimHeavy,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      accentMedium:
          Color.lerp(accentMedium, other.accentMedium, t) ?? accentMedium,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t) ?? errorSoft,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      goldAccent: Color.lerp(_goldAccent ?? goldAccent, other.goldAccent, t) ??
          goldAccent,
      isCalmDensity: t < 0.5 ? isCalmDensity : other.isCalmDensity,
      isHighContrast: t < 0.5 ? isHighContrast : other.isHighContrast,
    );
  }
}

/// Semantic hardware, scrim, and high-contrast ink tokens for immersive player
/// themes (vinyl, CD, cassette, rotary circle, waveform, and milkdrop).
///
/// Registered in [ThemeData.extensions] by [AuraTheme.customTheme] across Dark,
/// Light, AMOLED, High Contrast, and Dynamic Aura modes. Consume via
/// `context.playerSurfacePalette` or [AuraTheme.surfacePaletteOf].
@immutable
class PlayerSurfacePalette extends ThemeExtension<PlayerSurfacePalette> {
  const PlayerSurfacePalette({
    required this.platterMetal,
    required this.vinylGroove,
    required this.cassetteShell,
    required this.tapeWindow,
    required this.ledGlow,
    required this.scrimStart,
    required this.scrimEnd,
    required this.highContrastInk,
  });

  /// Brushed aluminum / titanium hardware tone (platter rim, tonearm, hub, spindle).
  final Color platterMetal;

  /// Deep vinyl disc / microgroove substrate tone.
  final Color vinylGroove;

  /// Skeuomorphic deck / cassette housing surface.
  final Color cassetteShell;

  /// Recessed smoked-acrylic tape window, VFD tray, and hardware readout backdrop.
  final Color tapeWindow;

  /// Optical laser / VFD / LED status glow calibrated for >= 4.5:1 contrast
  /// against [tapeWindow] and [cassetteShell].
  final Color ledGlow;

  /// Leading-edge player scrim / veil (top-edge shader & artwork legibility).
  final Color scrimStart;

  /// Trailing-edge player scrim / veil (bottom-edge control legibility).
  final Color scrimEnd;

  /// High-contrast foreground ink guaranteed >= 4.5:1 against hardware surfaces
  /// ([cassetteShell], [tapeWindow], [vinylGroove]).
  final Color highContrastInk;

  /// Secondary hardware legend ink guaranteed >= 4.5:1 against [cassetteShell]
  /// and [tapeWindow].
  Color get mutedInk => highContrastInk.withValues(alpha: 0.72);

  /// Specular highlight / hairline derived from [highContrastInk].
  Color specularAt(double alpha) => highContrastInk.withValues(alpha: alpha);

  /// Brushed-metal highlight crest derived from [platterMetal].
  Color get platterMetalHighlight =>
      Color.lerp(platterMetal, highContrastInk, 0.35) ?? highContrastInk;

  /// Mid-dark shade of [platterMetal] for metallic gradients and bevels.
  Color get platterMetalDeep =>
      Color.lerp(platterMetal, vinylGroove, 0.50) ?? platterMetal;

  /// Deep shadow shade of [platterMetal] for recessed bearings and screws.
  Color get platterMetalShadow =>
      Color.lerp(platterMetal, vinylGroove, 0.78) ?? vinylGroove;

  /// Hardware drop shadow tint anchored to [AppColors.scrimAt].
  Color shadowAt(double alpha) => AppColors.scrimAt(alpha);

  @override
  PlayerSurfacePalette copyWith({
    Color? platterMetal,
    Color? vinylGroove,
    Color? cassetteShell,
    Color? tapeWindow,
    Color? ledGlow,
    Color? scrimStart,
    Color? scrimEnd,
    Color? highContrastInk,
  }) {
    return PlayerSurfacePalette(
      platterMetal: platterMetal ?? this.platterMetal,
      vinylGroove: vinylGroove ?? this.vinylGroove,
      cassetteShell: cassetteShell ?? this.cassetteShell,
      tapeWindow: tapeWindow ?? this.tapeWindow,
      ledGlow: ledGlow ?? this.ledGlow,
      scrimStart: scrimStart ?? this.scrimStart,
      scrimEnd: scrimEnd ?? this.scrimEnd,
      highContrastInk: highContrastInk ?? this.highContrastInk,
    );
  }

  @override
  PlayerSurfacePalette lerp(
    covariant ThemeExtension<PlayerSurfacePalette>? other,
    double t,
  ) {
    if (other is! PlayerSurfacePalette) return this;
    return PlayerSurfacePalette(
      platterMetal:
          Color.lerp(platterMetal, other.platterMetal, t) ?? platterMetal,
      vinylGroove: Color.lerp(vinylGroove, other.vinylGroove, t) ?? vinylGroove,
      cassetteShell:
          Color.lerp(cassetteShell, other.cassetteShell, t) ?? cassetteShell,
      tapeWindow: Color.lerp(tapeWindow, other.tapeWindow, t) ?? tapeWindow,
      ledGlow: Color.lerp(ledGlow, other.ledGlow, t) ?? ledGlow,
      scrimStart: Color.lerp(scrimStart, other.scrimStart, t) ?? scrimStart,
      scrimEnd: Color.lerp(scrimEnd, other.scrimEnd, t) ?? scrimEnd,
      highContrastInk: Color.lerp(highContrastInk, other.highContrastInk, t) ??
          highContrastInk,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlayerSurfacePalette &&
        other.platterMetal == platterMetal &&
        other.vinylGroove == vinylGroove &&
        other.cassetteShell == cassetteShell &&
        other.tapeWindow == tapeWindow &&
        other.ledGlow == ledGlow &&
        other.scrimStart == scrimStart &&
        other.scrimEnd == scrimEnd &&
        other.highContrastInk == highContrastInk;
  }

  @override
  int get hashCode => Object.hash(
        platterMetal,
        vinylGroove,
        cassetteShell,
        tapeWindow,
        ledGlow,
        scrimStart,
        scrimEnd,
        highContrastInk,
      );
}

extension PulsrThemeX on BuildContext {
  PulsrPalette get palette =>
      Theme.of(this).extension<PulsrPalette>() ?? AuraTheme.defaultDark;
  PlayerSurfacePalette get playerSurfacePalette =>
      AuraTheme.surfacePaletteOf(this);
  bool get isDarkUi => palette.isDark;
}
