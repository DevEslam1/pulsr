// lib/core/widgets/pulsr_pill_tab_bar.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/cubit/settings_cubit.dart';
import '../constants/app_radii.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../responsive/pulsr_layout_metrics.dart';
import '../theme/aura_theme.dart';
import '../theme/pulsr_button_style.dart';
import 'pulsr_scroll_edge_fade.dart';

/// {@category DesignSystem}
/// Canonical pill-styled [TabBar] matching the Equalizer / AutoEq / Spatial & DSP
/// tab bar design across the app.
class PulsrPillTabBar extends StatelessWidget {
  final TabController controller;
  final List<Widget> tabs;
  final bool isScrollable;
  final TabAlignment? tabAlignment;
  final EdgeInsetsGeometry? labelPadding;
  final ScrollPhysics? physics;
  final bool scrollEdgeFade;
  final EdgeInsetsGeometry? margin;
  final Key? tabBarKey;

  const PulsrPillTabBar({
    super.key,
    required this.controller,
    required this.tabs,
    this.isScrollable = false,
    this.tabAlignment,
    this.labelPadding,
    this.physics,
    this.scrollEdgeFade = false,
    this.margin,
    this.tabBarKey,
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

  BorderRadius _resolveRadius(
    PulsrThemePersonality personality,
    AppButtonStyle style,
    double customRadius,
  ) {
    switch (style) {
      case AppButtonStyle.capsule:
        return AppRadii.full;
      case AppButtonStyle.rectangular:
        return BorderRadius.circular(
          personality.resolveRadius(
            8.0,
            customThemeRadius: customRadius,
            min: 3.0,
            max: 14.0,
          ),
        );
      case AppButtonStyle.classic:
        return BorderRadius.circular(
          personality.resolveRadius(
            20.0,
            customThemeRadius: customRadius,
            min: 6.0,
            max: 28.0,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final personality = context.personality;
    final style = context.appButtonStyle;
    final customRadius = _watchCustomRadius(context);
    final barRadius = _resolveRadius(personality, style, customRadius);
    final effectiveAlignment =
        tabAlignment ?? (isScrollable ? TabAlignment.start : TabAlignment.fill);
    final effectiveLabelPadding = labelPadding ??
        (isScrollable
            ? const EdgeInsets.symmetric(horizontal: AppSpacing.md)
            : EdgeInsets.zero);

    Widget tabBar = TabBar(
      key: tabBarKey,
      controller: controller,
      isScrollable: isScrollable,
      tabAlignment: effectiveAlignment,
      labelPadding: effectiveLabelPadding,
      indicator: BoxDecoration(
        color: p.accent,
        borderRadius: barRadius,
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: p.onAccent,
      unselectedLabelColor: p.textSecondary,
      labelStyle: const TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontWeight: FontWeight.w700,
        fontSize: AppFontSize.label,
      ),
      unselectedLabelStyle: const TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        fontWeight: FontWeight.w600,
        fontSize: AppFontSize.label,
      ),
      dividerColor: Colors.transparent,
      splashBorderRadius: barRadius,
      physics: physics,
      tabs: tabs,
    );

    if (scrollEdgeFade) {
      tabBar = PulsrScrollEdgeFade(
        enabled: true,
        fadeColor: p.surfaceContainer,
        child: tabBar,
      );
    }

    return Container(
      margin: margin,
      width: double.infinity,
      height: PulsrLayoutMetrics.fieldHeight(context),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: barRadius,
        border: Border.all(
          color: p.isHighContrast ? p.borderStrong : p.hairline,
          width: p.isHighContrast ? 1.5 : 1.0 * personality.borderWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: barRadius,
        child: tabBar,
      ),
    );
  }
}
