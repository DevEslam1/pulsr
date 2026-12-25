import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../theme/aura_theme.dart';
import 'package:pulsr/core/constants/app_spacing.dart';

import '../utils/pulsr_haptics.dart';

/// {@category DesignSystem}
/// A unified back button widget that safely navigates to the previous route,
/// falling back to the Home page ('/') if no routes can be popped.
class PulsrBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final String? tooltip;

  const PulsrBackButton({
    super.key,
    this.onPressed,
    this.color,
    this.size = 22.0,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget),
      tooltip: tooltip ?? MaterialLocalizations.of(context).backButtonTooltip,
      icon: Icon(
        Icons.arrow_back_rounded,
        color: color ?? p.textPrimary,
        size: size,
      ),
      onPressed: () {
        PulsrHaptics.lightImpact();
        if (onPressed != null) {
          onPressed!();
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      },
    );
  }
}
