// lib/core/widgets/glass_container.dart
import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_blur.dart';
import '../constants/app_colors.dart';
import '../constants/prefs_keys.dart';
import '../performance/gpu_budget.dart';
import '../services/settings_cache.dart';
import '../theme/aura_theme.dart';

/// {@category DesignSystem}
enum GlassTier {
  standard,
  liquid,
  solid,
}

/// Standardized BackdropFilter sigma and opacity pairs for design-system glass surfaces.
enum GlassPreset {
  dock(blur: AppBlur.dock, opacity: 0.72),
  sheet(blur: AppBlur.sheet, opacity: 0.82),
  dialog(blur: AppBlur.dialog, opacity: 0.88),
  chip(blur: AppBlur.chip, opacity: 0.60);

  final double blur;
  final double opacity;
  const GlassPreset({required this.blur, required this.opacity});
}

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final BorderRadius? borderRadius;
  final ShapeBorder? shape;
  final Border? border;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final GlassTier tier;
  final bool enableBlur;
  final List<BoxShadow>? boxShadow;
  final bool specularHighlight;
  final double? tintFactor;
  final bool isLiquid;

  const GlassContainer({
    super.key,
    required this.child,
    this.tier = GlassTier.standard,
    this.blur = 12.0,
    this.opacity = 0.78,
    this.borderRadius,
    this.shape,
    this.border,
    this.padding,
    this.color,
    this.boxShadow,
    this.enableBlur = true,
    this.specularHighlight = false,
    this.tintFactor,
  })  : assert(border == null || shape == null,
            'Provide either border or shape, not both'),
        isLiquid = tier == GlassTier.liquid;

  const GlassContainer.liquid({
    super.key,
    required this.child,
    this.blur = 24.0,
    this.opacity = 0.72,
    this.borderRadius,
    this.shape,
    this.border,
    this.padding,
    this.color,
    this.boxShadow,
    this.enableBlur = true,
    this.specularHighlight = true,
    this.tintFactor,
  })  : assert(border == null || shape == null,
            'Provide either border or shape, not both'),
        tier = GlassTier.liquid,
        isLiquid = true;

  const GlassContainer.solid({
    super.key,
    required this.child,
    this.opacity = 1.0,
    this.borderRadius,
    this.shape,
    this.border,
    this.padding,
    this.color,
    this.boxShadow,
    this.tintFactor,
  })  : assert(border == null || shape == null,
            'Provide either border or shape, not both'),
        tier = GlassTier.solid,
        blur = 0.0,
        enableBlur = false,
        specularHighlight = false,
        isLiquid = false;

  GlassContainer.fromPreset({
    super.key,
    required this.child,
    required GlassPreset preset,
    this.borderRadius,
    this.shape,
    this.border,
    this.padding,
    this.color,
    this.boxShadow,
    this.enableBlur = true,
    this.specularHighlight = false,
    this.tintFactor,
  })  : assert(border == null || shape == null,
            'Provide either border or shape, not both'),
        tier = GlassTier.standard,
        blur = preset.blur,
        opacity = preset.opacity,
        isLiquid = preset == GlassPreset.dock;

  static double? _watchGlassIntensity(BuildContext context) {
    try {
      return context.select<SettingsCubit, double>(
        (c) => c.state.liquidGlassTint,
      );
    } catch (_) {
      return null;
    }
  }

  static double _watchCustomRadius(BuildContext context) {
    try {
      return context.select<SettingsCubit, double>(
        (c) => c.state.customThemeRadius,
      );
    } catch (_) {
      return 24.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppBlur.blurListenable,
      builder: (context, _) => _buildGlass(context),
    );
  }

  Widget _buildGlass(BuildContext context) {
    final p = context.palette;
    final personality = context.personality;
    final customRadius = _watchCustomRadius(context);
    final effectiveRadius = borderRadius ??
        (shape == null
            ? BorderRadius.circular(
                personality.cardRadius(customThemeRadius: customRadius),
              )
            : null);

    final isHighContrast =
        (MediaQuery.maybeHighContrastOf(context) ?? false) ||
            p.isHighContrast;

    // Apply the user's Glass Intensity (0 = solid, 1 = full glass) and
    // preset opacity so glass surfaces respond live to user settings.
    final liveIntensity = _watchGlassIntensity(context);
    final rawTint = (tintFactor ??
            liveIntensity ??
            SettingsCache()
                .getDouble(PrefsKeys.liquidGlassTint, defaultValue: 0.8))
        .clamp(0.0, 1.0);
    final tint = (rawTint * personality.glassTintMultiplier).clamp(0.0, 1.0);
    final canBlur = !isHighContrast &&
        AppBlur.canBlur(context, enableBlur: enableBlur) &&
        blur > 0 &&
        personality.glassBlurSigma > 0.0 &&
        tint > 0.0;
    final rawTintAlpha = (opacity * (0.35 + 0.65 * tint)).clamp(0.0, 1.0);
    final tintAlpha = (isHighContrast || !canBlur)
        ? math.max(rawTintAlpha, AppBlur.solidFallbackMinAlpha)
        : rawTintAlpha;
    final base = color ?? (p.isDark ? p.surfaceContainer : p.surface);
    // A caller-supplied colour used to bypass the tint maths entirely, which
    // meant an opaque colour painted a slab over its own BackdropFilter and
    // made the blur invisible. The caller's alpha is now a *cap* that the
    // glass intensity modulates, so every glass surface actually diffuses
    // what is behind it. [GlassTier.solid] is the one exception: it exists to
    // be genuinely opaque.
    final desiredAlpha = base.a * (tier == GlassTier.solid ? 1.0 : tintAlpha);
    final baseColor = base.withValues(alpha: desiredAlpha.clamp(0.0, 1.0));

    final showLiquidSheen = !isHighContrast &&
        (isLiquid || specularHighlight) &&
        personality.glassTintMultiplier > 0.0;

    final effectiveBorder = border ??
        Border.all(
          color: isHighContrast
              ? p.borderStrong
              : (showLiquidSheen && p.isDark
                  ? AppColors.specularAt(
                      (p.isAmoled ? 0.18 : 0.15) * p.specularScale)
                  : p.hairline),
          width: isHighContrast ? 1.5 : (1.0 * personality.borderWidth),
        );

    final effectiveShadow = GpuBudget.shouldUseHeavyShadows ? boxShadow : null;

    final Gradient? liquidGradient = showLiquidSheen
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                    baseColor,
                    Colors.white,
                    (p.isDark ? 0.055 : 0.12) * p.specularScale,
                  ) ??
                  baseColor,
              baseColor,
            ],
          )
        : null;

    final decoration = shape != null
        ? ShapeDecoration(
            color: liquidGradient == null ? baseColor : null,
            gradient: liquidGradient,
            shape: shape!,
            shadows: effectiveShadow,
          )
        : BoxDecoration(
            color: liquidGradient == null ? baseColor : null,
            gradient: liquidGradient,
            borderRadius: effectiveRadius,
            border: effectiveBorder,
            boxShadow: effectiveShadow,
          );

    final Widget paddedChild =
        padding != null ? Padding(padding: padding!, child: child) : child;

    final Widget decoratedContent = Container(
      decoration: decoration,
      child: paddedChild,
    );

    if (!canBlur) {
      if (shape != null) {
        return ClipPath(
          clipper: ShapeBorderClipper(shape: shape!),
          child: decoratedContent,
        );
      }
      return ClipRRect(
        borderRadius: effectiveRadius ?? BorderRadius.zero,
        child: decoratedContent,
      );
    }

    final baseSigma = AppBlur.clampSigma(blur);
    final effectiveSigma =
        (baseSigma * (personality.glassBlurSigma / 18.0)).clamp(0.0, 32.0);

    Widget blurred;
    if (shape != null) {
      blurred = ClipPath(
        clipper: ShapeBorderClipper(shape: shape!),
        child: BackdropFilter(
          filter:
              ImageFilter.blur(sigmaX: effectiveSigma, sigmaY: effectiveSigma),
          child: decoratedContent,
        ),
      );
    } else {
      blurred = ClipRRect(
        borderRadius: effectiveRadius ?? BorderRadius.zero,
        child: BackdropFilter(
          filter:
              ImageFilter.blur(sigmaX: effectiveSigma, sigmaY: effectiveSigma),
          child: decoratedContent,
        ),
      );
    }

    return RepaintBoundary(child: blurred);
  }
}
