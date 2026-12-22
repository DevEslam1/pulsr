// lib/core/widgets/pulsr_icon_button.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_spacing.dart';
import '../motion/pulsr_motion.dart';
import '../theme/aura_theme.dart';
import '../theme/pulsr_button_style.dart';
import 'pulsr_pressable.dart';

/// {@category DesignSystem}
/// Icon button with a guaranteed 48dp minimum touch target,
/// hover highlight, background tint, and badge integration.
class PulsrIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? semanticLabel;
  final Color? iconColor;
  final Color? backgroundColor;

  /// Visual diameter. The interactive target expands to at least 48dp.
  final double size;
  final double iconSize;
  final Widget? badge;
  final BoxBorder? border;

  const PulsrIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.semanticLabel,
    this.iconColor,
    this.backgroundColor,
    this.size = 44.0,
    this.iconSize = 20.0,
    this.badge,
    this.border,
  });

  @override
  State<PulsrIconButton> createState() => _PulsrIconButtonState();
}

class _PulsrIconButtonState extends State<PulsrIconButton> {
  bool _hovered = false;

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
    final p = context.palette;
    final personality = context.personality;
    final style = context.appButtonStyle;
    final customRadius = _watchCustomRadius(context);
    final isCapsule = style == AppButtonStyle.capsule;
    final borderRadius = isCapsule
        ? AppRadii.full
        : BorderRadius.circular(
            personality.buttonRadius(style, customThemeRadius: customRadius),
          );
    final enabled = widget.onPressed != null;

    final effectiveIconColor = widget.iconColor ??
        (enabled
            ? (_hovered ? p.textPrimary : p.textSecondary)
            : p.textTertiary);

    final baseBg = widget.backgroundColor ?? Colors.transparent;
    final effectiveBg = _hovered && enabled && widget.backgroundColor == null
        ? (p.isDark ? AppColors.specularAt(0.08) : AppColors.scrimAt(0.06))
        : baseBg;

    final effectiveBorder = widget.border ??
        (p.isHighContrast
            ? Border.all(color: p.borderStrong, width: 1.5)
            : null);

    Widget button = AnimatedContainer(
      duration: context.motionMs(120),
      curve: context.motionCurve(PulsrMotion.enter),
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: effectiveBg,
        shape: isCapsule ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCapsule ? null : borderRadius,
        border: effectiveBorder,
      ),
      child: Icon(
        widget.icon,
        size: widget.iconSize,
        color: effectiveIconColor,
      ),
    );

    if (widget.badge != null) {
      button = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          button,
          PositionedDirectional(
            top: 2,
            end: 2,
            child: widget.badge!,
          ),
        ],
      );
    }

    button = MouseRegion(
      onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
      onExit: enabled ? (_) => setState(() => _hovered = false) : null,
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: PulsrPressable(
        onTap: widget.onPressed,
        focusBorderRadius: borderRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(child: button),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(
        message: widget.tooltip!,
        child: button,
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.tooltip,
      child: button,
    );
  }
}
