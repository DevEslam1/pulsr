// lib/core/widgets/pulsr_button.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../motion/pulsr_motion.dart';
import '../theme/aura_theme.dart';
import '../theme/pulsr_button_style.dart';
import 'pulsr_pressable.dart';

/// {@category DesignSystem}
enum PulsrButtonVariant {
  primary,
  secondary,
  tonal,
  ghost,
  destructive,
}

enum PulsrButtonSize {
  sm,
  md,
  lg,
}

/// Unified button component for the Pulsr design system.
class PulsrButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final PulsrButtonVariant variant;
  final PulsrButtonSize size;
  final IconData? icon;
  final bool loading;
  final bool expand;

  const PulsrButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = PulsrButtonVariant.primary,
    this.size = PulsrButtonSize.md,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  @override
  State<PulsrButton> createState() => _PulsrButtonState();
}

class _PulsrButtonState extends State<PulsrButton> {
  bool _hovered = false;

  double get _height {
    switch (widget.size) {
      case PulsrButtonSize.sm:
        return 36.0;
      case PulsrButtonSize.md:
        return 44.0;
      case PulsrButtonSize.lg:
        return 52.0;
    }
  }

  double get _fontSize {
    switch (widget.size) {
      case PulsrButtonSize.sm:
        return AppFontSize.label;
      case PulsrButtonSize.md:
        return AppFontSize.body;
      case PulsrButtonSize.lg:
        return AppFontSize.bodyLarge;
    }
  }

  double get _iconSize {
    switch (widget.size) {
      case PulsrButtonSize.sm:
        return 16.0;
      case PulsrButtonSize.md:
        return 18.0;
      case PulsrButtonSize.lg:
        return 21.0;
    }
  }

  EdgeInsets get _padding {
    switch (widget.size) {
      case PulsrButtonSize.sm:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.s14);
      case PulsrButtonSize.md:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.s18);
      case PulsrButtonSize.lg:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.lg);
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

  BorderRadius _resolveRadius(
    PulsrThemePersonality personality,
    AppButtonStyle style,
    double customRadius,
  ) {
    final base =
        personality.buttonRadius(style, customThemeRadius: customRadius);
    if (style == AppButtonStyle.capsule || base >= 999.0) {
      return AppRadii.full;
    }
    switch (widget.size) {
      case PulsrButtonSize.sm:
        return BorderRadius.circular((base - 2.0).clamp(2.0, 22.0));
      case PulsrButtonSize.md:
        return BorderRadius.circular(base);
      case PulsrButtonSize.lg:
        return BorderRadius.circular((base + 2.0).clamp(2.0, 26.0));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final personality = context.personality;
    final style = context.appButtonStyle;
    final customRadius = _watchCustomRadius(context);
    final isCapsule = style == AppButtonStyle.capsule;
    final radius = _resolveRadius(personality, style, customRadius);
    final enabled = widget.onPressed != null && !widget.loading;
    final glowScale = p.chromeGlowScale * personality.glowMultiplier;
    final borderScale = personality.borderWidth;

    Color bg;
    Color fg;
    Border? border;
    Gradient? gradient;
    List<BoxShadow>? shadows;

    switch (widget.variant) {
      case PulsrButtonVariant.primary:
        final baseAccent =
            enabled ? p.accent : p.accent.withValues(alpha: 0.32);
        bg = baseAccent;
        fg = enabled ? p.textOnAccent : p.textOnAccent.withValues(alpha: 0.6);
        if (enabled) {
          if (!p.isHighContrast) {
            final topHighlight =
                Color.lerp(baseAccent, Colors.white, _hovered ? 0.18 : 0.12)!;
            gradient = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topHighlight, baseAccent],
            );
          }
          border = Border.all(
            color: p.isHighContrast
                ? p.borderStrong
                : AppColors.specularAt(p.isDark ? 0.22 : 0.30),
            width: p.isHighContrast ? 1.5 : 0.8 * borderScale,
          );
          if (glowScale > 0) {
            shadows = [
              BoxShadow(
                color: p.accent.withValues(
                  alpha: ((_hovered ? 0.36 : 0.22) * glowScale).clamp(0.0, 1.0),
                ),
                blurRadius: _hovered ? 16 : 12,
                spreadRadius: -2,
                offset: const Offset(0, 4),
              ),
            ];
          }
        }
        break;

      case PulsrButtonVariant.secondary:
        if (isCapsule) {
          bg = _hovered && enabled
              ? (p.isHighContrast
                  ? p.surfaceContainerHigh
                  : (p.isDark
                      ? Colors.white.withValues(alpha: 0.20)
                      : AppColors.inkSlateAt(0.11)))
              : PulsrCapsuleStyle.backgroundColor(p, personality: personality);
          fg = enabled ? PulsrCapsuleStyle.foregroundColor(p) : p.textTertiary;
          border = PulsrCapsuleStyle.border(p, personality: personality);
        } else {
          bg =
              _hovered && enabled ? p.surfaceContainerHigh : p.surfaceContainer;
          fg = enabled ? p.textPrimary : p.textTertiary;
          border = Border.all(
            color: p.isHighContrast
                ? p.borderStrong
                : (_hovered && enabled ? p.borderStrong : p.hairline),
            width: p.isHighContrast ? 1.5 : 1.0 * borderScale,
          );
        }
        break;

      case PulsrButtonVariant.tonal:
        if (isCapsule) {
          bg = enabled
              ? (_hovered
                  ? p.accent.withValues(alpha: p.isDark ? 0.30 : 0.22)
                  : p.accent.withValues(alpha: p.isDark ? 0.18 : 0.12))
              : p.surfaceContainer.withValues(alpha: 0.5);
          fg = enabled ? p.accent : p.accent.withValues(alpha: 0.45);
          border = Border.all(
            color: enabled
                ? p.accent.withValues(
                    alpha: p.isHighContrast ? 0.85 : (_hovered ? 0.48 : 0.32),
                  )
                : p.hairline,
            width: p.isHighContrast ? 1.5 : 1.0 * borderScale,
          );
        } else {
          bg = enabled
              ? (_hovered
                  ? p.accent.withValues(alpha: p.isDark ? 0.24 : 0.18)
                  : p.accentSoft)
              : p.accentSoft.withValues(alpha: 0.4);
          fg = enabled ? p.accent : p.accent.withValues(alpha: 0.45);
          border = Border.all(
            color: enabled
                ? p.accent.withValues(
                    alpha: p.isHighContrast ? 0.85 : (_hovered ? 0.38 : 0.22),
                  )
                : Colors.transparent,
            width: p.isHighContrast ? 1.5 : 1.0 * borderScale,
          );
        }
        break;

      case PulsrButtonVariant.ghost:
        bg = _hovered && enabled
            ? (p.isDark ? AppColors.specularAt(0.06) : AppColors.scrimAt(0.05))
            : Colors.transparent;
        fg = enabled ? p.textPrimary : p.textTertiary;
        border = p.isHighContrast && enabled
            ? Border.all(color: p.borderSubtle, width: 1.2)
            : null;
        break;

      case PulsrButtonVariant.destructive:
        bg = enabled
            ? (_hovered ? p.error.withValues(alpha: 0.22) : p.errorSoft)
            : p.errorSoft.withValues(alpha: 0.35);
        fg = enabled ? p.error : p.error.withValues(alpha: 0.45);
        border = Border.all(
          color: enabled
              ? p.error.withValues(alpha: p.isHighContrast ? 0.85 : 0.45)
              : p.hairline,
          width: p.isHighContrast ? 1.5 : 1.0 * borderScale,
        );
        break;
    }

    final labelWidget = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontSize: _fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: AppTracking.title,
        color: fg,
        height: 1.1,
      ),
    );

    final hasLeading = widget.loading || widget.icon != null;

    final Widget content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasLeading) ...[
          AnimatedSwitcher(
            duration: context.motionMs(200),
            child: widget.loading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: _iconSize,
                    height: _iconSize,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(fg),
                    ),
                  )
                : Icon(
                    widget.icon,
                    key: ValueKey(widget.icon),
                    size: _iconSize,
                    color: fg,
                  ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        if (widget.expand) Flexible(child: labelWidget) else labelWidget,
      ],
    );

    final visual = AnimatedContainer(
      duration: context.motionMs(120),
      curve: context.motionCurve(PulsrMotion.enter),
      constraints: BoxConstraints(minHeight: _height),
      padding: _padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      ),
      decoration: BoxDecoration(
        color: gradient == null ? bg : null,
        gradient: gradient,
        borderRadius: radius,
        border: border,
        boxShadow: shadows,
      ),
      child: content,
    );

    final buttonWidget = MouseRegion(
      onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
      onExit: enabled ? (_) => setState(() => _hovered = false) : null,
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Center(
          widthFactor: widget.expand ? null : 1.0,
          child: visual,
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      // `widget.label` is also painted inside the button; exclude the child so
      // the node is announced once rather than twice.
      excludeSemantics: true,
      child: PulsrPressable(
        focusBorderRadius: radius,
        onTap: enabled ? widget.onPressed : null,
        child: buttonWidget,
      ),
    );
  }
}
