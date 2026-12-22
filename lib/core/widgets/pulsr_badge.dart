import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_radii.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../theme/aura_theme.dart';
import '../theme/pulsr_button_style.dart';

/// {@category DesignSystem}
enum PulsrBadgeColor {
  accent,
  success,
  error,
  warning,
  neutral,
}

/// Unified badge and status indicator widget for Pulsr.
class PulsrBadge extends StatelessWidget {
  final String? label;
  final PulsrBadgeColor color;
  final bool dot;

  const PulsrBadge({
    super.key,
    this.label,
    this.color = PulsrBadgeColor.accent,
    this.dot = false,
  });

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

    final BorderRadius badgeRadius;
    switch (style) {
      case AppButtonStyle.capsule:
        badgeRadius = AppRadii.full;
        break;
      case AppButtonStyle.rectangular:
        badgeRadius = BorderRadius.circular(
          personality.resolveRadius(
            4.0,
            customThemeRadius: customRadius,
            min: 2.0,
            max: 8.0,
          ),
        );
        break;
      case AppButtonStyle.classic:
        badgeRadius = BorderRadius.circular(
          personality.resolveRadius(
            6.0,
            customThemeRadius: customRadius,
            min: 3.0,
            max: 12.0,
          ),
        );
        break;
    }

    Color bg;
    Color fg;

    switch (color) {
      case PulsrBadgeColor.accent:
        bg = p.accentSoft;
        fg = p.accent;
        break;
      case PulsrBadgeColor.success:
        bg = p.successSoft;
        fg = p.success;
        break;
      case PulsrBadgeColor.error:
        bg = p.errorSoft;
        fg = p.error;
        break;
      case PulsrBadgeColor.warning:
        bg = p.warningSoft;
        fg = p.warning;
        break;
      case PulsrBadgeColor.neutral:
        bg = p.surfaceContainerHigh;
        fg = p.textSecondary;
        break;
    }

    if (dot) {
      final dotWidget = Container(
        width: 8.0,
        height: 8.0,
        decoration: BoxDecoration(
          color: fg,
          shape: BoxShape.circle,
        ),
      );
      if (label == null || label!.isEmpty) {
        return ExcludeSemantics(child: dotWidget);
      }
      return Semantics(label: label, child: dotWidget);
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: badgeRadius,
        border: Border.all(
          color: fg.withValues(alpha: p.isHighContrast ? 0.72 : 0.28),
          width: p.isHighContrast ? 1.2 : 0.8 * personality.borderWidth,
        ),
      ),
      child: Text(
        label ?? '',
        style: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallbacks,
          fontSize: AppFontSize.caption,
          fontWeight: FontWeight.w800,
          letterSpacing: AppTracking.label,
          color: fg,
          height: 1.1,
        ),
      ),
    );
  }
}
