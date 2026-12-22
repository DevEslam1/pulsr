// lib/core/widgets/pulsr_card.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_spacing.dart';
import '../motion/pulsr_motion.dart';
import '../theme/aura_theme.dart';
import 'glass_container.dart';
import 'pulsr_pressable.dart';

/// {@category DesignSystem}
enum PulsrCardElevation {
  none,
  low,
  medium,
  high,
}

enum PulsrCardVariant {
  filled,
  outlined,
  elevated,
  glass,
}

class PulsrCard extends StatefulWidget {
  final Widget child;
  final PulsrCardVariant variant;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderRadius;
  final PulsrCardElevation elevation;
  final List<BoxShadow>? boxShadow;
  final Clip clipBehavior;
  final bool enableHoverScale;

  const PulsrCard({
    super.key,
    required this.child,
    this.variant = PulsrCardVariant.filled,
    this.padding = const EdgeInsets.all(AppSpacing.cardPad),
    this.margin,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.elevation = PulsrCardElevation.none,
    this.boxShadow,
    this.clipBehavior = Clip.antiAlias,
    this.enableHoverScale = true,
  });

  @override
  State<PulsrCard> createState() => _PulsrCardState();
}

class _PulsrCardState extends State<PulsrCard> {
  bool _isHovered = false;

  static double _watchCustomRadius(BuildContext context) {
    try {
      return context.select<SettingsCubit, double>(
        (c) => c.state.customThemeRadius,
      );
    } catch (_) {
      return 24.0;
    }
  }

  Color _resolveBackground(PulsrPalette p) {
    if (widget.backgroundColor != null) return widget.backgroundColor!;
    if (widget.selected) {
      return p.accentSoft;
    }
    switch (widget.variant) {
      case PulsrCardVariant.filled:
        return _isHovered ? p.surfaceContainerHigh : p.surfaceContainer;
      case PulsrCardVariant.outlined:
        return _isHovered
            ? p.surfaceContainer.withValues(alpha: 0.45)
            : Colors.transparent;
      case PulsrCardVariant.elevated:
        return p.surfaceElevated;
      case PulsrCardVariant.glass:
        return p.surfaceContainer;
    }
  }

  Color _resolveBorderColor(PulsrPalette p, {bool isGlassSurface = false}) {
    if (widget.borderColor != null) return widget.borderColor!;
    if (widget.selected) return p.accent;
    if (_isHovered) return p.borderStrong;
    switch (widget.variant) {
      case PulsrCardVariant.filled:
        return p.borderSubtle;
      case PulsrCardVariant.outlined:
        return p.hairline;
      case PulsrCardVariant.elevated:
        return p.hairline;
      case PulsrCardVariant.glass:
        return (isGlassSurface && p.isDark)
            ? AppColors.specularAt(
                (p.isAmoled ? 0.18 : 0.15) * p.specularScale,
              )
            : p.hairline;
    }
  }

  List<BoxShadow>? _resolveShadows(
    PulsrPalette p,
    PulsrThemePersonality personality,
  ) {
    if (widget.boxShadow != null) return widget.boxShadow;
    if (widget.selected) {
      final glowScale = p.chromeGlowScale * personality.glowMultiplier;
      if (glowScale <= 0) return null;
      return [
        BoxShadow(
          color: p.accent.withValues(
            alpha: ((p.isDark ? 0.18 : 0.10) * glowScale).clamp(0.0, 1.0),
          ),
          blurRadius: 16,
          spreadRadius: -2,
          offset: const Offset(0, 4),
        ),
      ];
    }

    if (widget.elevation == PulsrCardElevation.none) {
      if (widget.variant == PulsrCardVariant.elevated) {
        return _isHovered
            ? PulsrElevation.level2(context)
            : PulsrElevation.level1(context);
      }
      return _isHovered ? PulsrElevation.level1(context) : null;
    }

    switch (widget.elevation) {
      case PulsrCardElevation.none:
        return _isHovered ? PulsrElevation.level1(context) : null;
      case PulsrCardElevation.low:
        return _isHovered
            ? PulsrElevation.level2(context)
            : PulsrElevation.level1(context);
      case PulsrCardElevation.medium:
        return _isHovered
            ? PulsrElevation.level3(context)
            : PulsrElevation.level2(context);
      case PulsrCardElevation.high:
        return _isHovered
            ? PulsrElevation.level4(context)
            : PulsrElevation.level3(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final personality = context.personality;
    final customRadius = _watchCustomRadius(context);
    final effectiveBorderRadius = widget.borderRadius ??
        personality.cardRadius(customThemeRadius: customRadius);
    final radius = AppRadii.circular(effectiveBorderRadius);
    final isGlassSurface = widget.variant == PulsrCardVariant.glass &&
        personality.glassTintMultiplier > 0.0 &&
        !p.isHighContrast;

    final bg = _resolveBackground(p);
    final border = Border.all(
      color: _resolveBorderColor(p, isGlassSurface: isGlassSurface),
      width: widget.selected
          ? (p.isHighContrast ? 2.0 : 1.5 * personality.borderWidth)
          : (p.isHighContrast ? 1.5 : 1.0 * personality.borderWidth),
    );
    final shadows = _resolveShadows(p, personality);

    final Widget content = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    final isTappable = widget.onTap != null || widget.onLongPress != null;

    Widget card;
    if (isGlassSurface) {
      card = Container(
        margin: widget.margin,
        child: GlassContainer(
          borderRadius: radius,
          border: border,
          color: widget.selected
              ? p.accentSoft
              : (widget.backgroundColor ??
                  (p.isDark ? p.surfaceContainer : p.surface)),
          opacity: p.isDark ? 0.68 : 0.78,
          specularHighlight: true,
          boxShadow: shadows,
          child: content,
        ),
      );
    } else {
      card = AnimatedContainer(
        duration: context.motionMs(200),
        curve: context.motionCurve(Curves.easeOutCubic),
        margin: widget.margin,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: border,
          boxShadow: shadows,
        ),
        clipBehavior: widget.clipBehavior,
        child: content,
      );
    }

    if (isTappable) {
      card = MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: SystemMouseCursors.click,
        child: AnimatedScale(
          scale: widget.enableHoverScale && _isHovered && context.motionEnabled
              ? 1.012
              : 1.0,
          duration: context.motionMs(200),
          curve: context.motionCurve(Curves.easeOutCubic),
          child: PulsrPressable(
            pressedScale: 0.985,
            focusBorderRadius: radius,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: card,
          ),
        ),
      );
    }

    return card;
  }
}
