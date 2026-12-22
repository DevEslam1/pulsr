import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulsr/core/constants/app_blur.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_strokes.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/constants/prefs_keys.dart';
import 'package:pulsr/core/services/settings_cache.dart';
import 'package:pulsr/features/settings/cubit/settings_cubit.dart';

import '../../../core/motion/pulsr_motion.dart';
import '../../../core/performance/gpu_budget.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import 'package:pulsr/features/command_palette/presentation/command_palette_sheet.dart';
import 'nav_destinations.dart';

import '../../../core/utils/pulsr_haptics.dart';

class PulsrBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onSwipeDown;
  final VoidCallback? onSwipeUp;
  final bool includeSafeArea;
  final bool iconOnly;
  final bool enableBlur;
  final bool embedded;
  final void Function(int index)? onLongPress;

  const PulsrBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onSwipeDown,
    this.onSwipeUp,
    this.includeSafeArea = true,
    this.iconOnly = false,
    this.enableBlur = false,
    this.embedded = false,
    this.onLongPress,
  });

  @override
  State<PulsrBottomNavBar> createState() => _PulsrBottomNavBarState();
}

class _PulsrBottomNavBarState extends State<PulsrBottomNavBar> {
  double _dragDy = 0;
  final ValueNotifier<double> _visualDyNotifier = ValueNotifier<double>(0.0);
  int _lastDragUpdateMs = 0;

  @override
  void dispose() {
    _visualDyNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final personality = context.personality;
    double glassIntensity = 0.80;
    double customRadius = 24.0;
    try {
      final settings = context.select<SettingsCubit, (double, double)>(
        (c) => (c.state.liquidGlassTint, c.state.customThemeRadius),
      );
      glassIntensity = settings.$1;
      customRadius = settings.$2;
    } catch (_) {
      glassIntensity = SettingsCache().getDouble(
        PrefsKeys.liquidGlassTint,
        defaultValue: 0.80,
      );
      customRadius = SettingsCache().getDouble(
        'setting_custom_theme_radius',
        defaultValue: 24.0,
      );
    }
    final isTablet = context.isTablet;
    final items = pulsrDestinations(context);

    final double maxBarWidth = isTablet ? 640.0 : 540.0;
    final double barHeight = widget.iconOnly ? 48.0 : (isTablet ? 68.0 : 64.0);
    final double baseNavRadius =
        isTablet ? 28.0 : (widget.iconOnly ? 20.0 : 24.0);
    final navRadius = BorderRadius.circular(
      personality.resolveRadius(
        baseNavRadius,
        customThemeRadius: customRadius,
        min: 6.0,
        max: 32.0,
      ),
    );

    if (widget.embedded) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final item in items)
                Expanded(
                  child: _NavTabItem(
                    item: item,
                    index: item.index,
                    isSelected: widget.currentIndex == item.index,
                    p: p,
                    isTablet: isTablet,
                    iconOnly: widget.iconOnly,
                    embedded: true,
                    customThemeRadius: customRadius,
                    onTap: () => widget.onTap(item.index),
                    onLongPress: item.index == 2
                        ? () => (widget.onLongPress != null
                            ? widget.onLongPress!(item.index)
                            : CommandPaletteSheet.show(context))
                        : (widget.onLongPress != null
                            ? () => widget.onLongPress!(item.index)
                            : null),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: widget.includeSafeArea,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          isTablet ? 24 : 12,
          3,
          isTablet ? 24 : 12,
          isTablet ? 12 : 8,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBarWidth),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragStart: (_) {
                _dragDy = 0;
                _lastDragUpdateMs = 0;
              },
              onVerticalDragUpdate: (d) {
                _dragDy += d.delta.dy;
                final now = DateTime.now().millisecondsSinceEpoch;
                if (now - _lastDragUpdateMs < 16) return;
                _lastDragUpdateMs = now;
                final target = (_dragDy * 0.20).clamp(-8.0, 8.0);
                if ((target - _visualDyNotifier.value).abs() > 0.5) {
                  _visualDyNotifier.value = target;
                }
              },
              onVerticalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (_dragDy > 20 || v > 80) {
                  widget.onSwipeDown?.call();
                } else if (_dragDy < -20 || v < -80) {
                  widget.onSwipeUp?.call();
                }
                _dragDy = 0;
                _visualDyNotifier.value = 0;
              },
              onVerticalDragCancel: () {
                _dragDy = 0;
                _visualDyNotifier.value = 0;
              },
              child: ValueListenableBuilder<double>(
                valueListenable: _visualDyNotifier,
                builder: (context, visualDy, child) {
                  final isDraggingDock = visualDy.abs() > 0.5;
                  final isCalm = p.isCalmDensity || GpuBudget.isEnabled;
                  final isHighContrast = p.isHighContrast;
                  final useSolidSurface = isCalm || isHighContrast;
                  return AnimatedContainer(
                    // Direct manipulation must track the finger 1:1. Tweening a
                    // transform that is rewritten every drag frame meant the
                    // dock could never catch up (constant ~120ms lag) and the
                    // backdrop filter re-rasterised on every frame. Once the
                    // drag ends the reset animates normally.
                    duration:
                        isDraggingDock ? Duration.zero : context.motionMs(120),
                    curve: context.motionCurve(Curves.easeOutCubic),
                    transform: Matrix4.translationValues(0, visualDy, 0),
                    height: barHeight,
                    decoration: BoxDecoration(
                      borderRadius: navRadius,
                      boxShadow: [
                        ...PulsrElevation.level4(context),
                        // Intentional accent glow (not depth), brightened while
                        // the dock is being dragged.
                        if (!useSolidSurface)
                          BoxShadow(
                            color: p.accent.withValues(
                              alpha: isDraggingDock
                                  ? (p.isDark ? 0.14 : 0.08)
                                  : (p.isDark ? 0.05 : 0.02),
                            ),
                            blurRadius: 14,
                            spreadRadius: -4,
                            offset: const Offset(0, 2),
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: navRadius,
                      child: Builder(
                        builder: (context) {
                          final effectiveGlass =
                              (glassIntensity * personality.glassTintMultiplier)
                                  .clamp(0.0, 1.0);
                          final blurSigma = AppBlur.clampSigma(
                            personality.glassBlurSigma * effectiveGlass,
                          );
                          final allowBlur = !useSolidSurface &&
                              AppBlur.canBlur(context,
                                  enableBlur: widget.enableBlur) &&
                              personality.glassBlurSigma > 0.0 &&
                              effectiveGlass > 0.01 &&
                              blurSigma > 0.0;
                          final surfaceAlpha = allowBlur
                              ? (lerpDouble(0.98, 0.74, effectiveGlass) ?? 0.86)
                              : (lerpDouble(0.96, 0.86, effectiveGlass) ??
                                  0.91);
                          final bottomAlpha = (surfaceAlpha - 0.04)
                              .clamp(allowBlur ? 0.74 : 0.86, 0.98);
                          final topSurface = p.isDark
                              ? p.surfaceContainerHigh
                              : p.surfaceElevated;
                          final bottomSurface =
                              p.isDark ? p.surfaceContainer : p.surface;
                          final navContainer = DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: navRadius,
                              color: useSolidSurface ? topSurface : null,
                              gradient: useSolidSurface
                                  ? null
                                  : LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        topSurface.withValues(
                                          alpha: surfaceAlpha,
                                        ),
                                        bottomSurface.withValues(
                                          alpha: bottomAlpha,
                                        ),
                                      ],
                                    ),
                              border: Border.all(
                                color: isDraggingDock
                                    ? (isHighContrast
                                        ? p.accent
                                        : p.accent.withValues(alpha: 0.35))
                                    : (isHighContrast
                                        ? p.borderStrong
                                        : p.hairline),
                                width: isHighContrast
                                    ? 1.5
                                    : AppStrokes.hairline *
                                        personality.borderWidth,
                              ),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Subtle top inner specular highlight hairline
                                if (!useSolidSurface)
                                  PositionedDirectional(
                                    top: 0,
                                    start: 24,
                                    end: 24,
                                    child: IgnorePointer(
                                      child: Container(
                                        height: 1,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              AppColors.specularAt(0.0),
                                              p.isDark
                                                  ? AppColors.specularAt(0.12)
                                                  : AppColors.scrimAt(0.04),
                                              AppColors.specularAt(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                // Top gesture grab handle pill
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: IgnorePointer(
                                    child: AnimatedContainer(
                                      duration: context.motionMs(200),
                                      margin: const EdgeInsets.only(top: 3.5),
                                      width: isDraggingDock ? 32 : 24,
                                      height: 2.5,
                                      decoration: BoxDecoration(
                                        color: isDraggingDock
                                            ? p.accent.withValues(alpha: 0.65)
                                            : p.textTertiary
                                                .withValues(alpha: 0.24),
                                        borderRadius: AppRadii.r2All,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      for (final item in items)
                                        Expanded(
                                          child: _NavTabItem(
                                            item: item,
                                            index: item.index,
                                            isSelected: widget.currentIndex ==
                                                item.index,
                                            p: p,
                                            isTablet: isTablet,
                                            iconOnly: widget.iconOnly,
                                            customThemeRadius: customRadius,
                                            onTap: () =>
                                                widget.onTap(item.index),
                                            onLongPress: item.index == 2
                                                ? () => (widget.onLongPress !=
                                                        null
                                                    ? widget.onLongPress!(
                                                        item.index)
                                                    : CommandPaletteSheet.show(
                                                        context))
                                                : (widget.onLongPress != null
                                                    ? () => widget.onLongPress!(
                                                        item.index)
                                                    : null),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (!allowBlur) {
                            return navContainer;
                          }
                          // Isolate the filter layer so the drag transform
                          // does not force a re-raster of the backdrop.
                          return RepaintBoundary(
                            child: ClipRRect(
                              borderRadius: navRadius,
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: blurSigma,
                                  sigmaY: blurSigma,
                                ),
                                child: navContainer,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final PulsrDestination item;
  final int index;
  final bool isSelected;
  final PulsrPalette p;
  final bool isTablet;
  final bool iconOnly;
  final bool embedded;
  final double customThemeRadius;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _NavTabItem({
    required this.item,
    required this.index,
    required this.isSelected,
    required this.p,
    required this.isTablet,
    required this.iconOnly,
    this.embedded = false,
    this.customThemeRadius = 24.0,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final personality = context.personality;
    final double iconSize =
        embedded && !iconOnly ? 20.0 : (isTablet ? 24.0 : 22.0);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final itemRadius = BorderRadius.circular(
      personality.resolveRadius(
        isTablet ? 22.0 : 18.0,
        customThemeRadius: customThemeRadius,
        min: 6.0,
        max: 32.0,
      ),
    );
    final isCalm = p.isCalmDensity || GpuBudget.isEnabled;

    return Semantics(
      selected: isSelected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      sortKey: OrdinalSortKey(index.toDouble()),
      child: Tooltip(
        message: item.label,
        waitDuration: const Duration(milliseconds: 500),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress != null
                ? () {
                    PulsrHaptics.mediumImpact();
                    onLongPress!();
                  }
                : null,
            borderRadius: itemRadius,
            splashColor: p.accent.withValues(alpha: 0.12),
            highlightColor: Colors.transparent,
            child: AnimatedContainer(
              duration: context.motionMs(200),
              curve: context.motionCurve(PulsrMotion.enter),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? 10 : 6,
                vertical: embedded ? 2.0 : AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          p.accent.withValues(alpha: p.isDark ? 0.24 : 0.18),
                          p.accent.withValues(alpha: p.isDark ? 0.08 : 0.05),
                        ],
                      )
                    : null,
                borderRadius: itemRadius,
                border: Border.all(
                  color: isSelected
                      ? p.accent.withValues(alpha: 0.38)
                      : Colors.transparent,
                  width: p.isHighContrast ? 1.5 : (1.1 * personality.borderWidth),
                ),
                boxShadow: isSelected && !isCalm
                    ? [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.20),
                          blurRadius: 10,
                          spreadRadius: -2,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: iconOnly
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: context.motionMs(200),
                          curve: context.motionCurve(Curves.easeOutCubic),
                          height: 2,
                          width: isSelected ? 14 : 0,
                          margin: const EdgeInsets.only(bottom: 2),
                          decoration: BoxDecoration(
                            color: p.accent,
                            borderRadius: AppRadii.r2All,
                            boxShadow: isSelected && !isCalm
                                ? [
                                    BoxShadow(
                                      color: p.accent.withValues(alpha: 0.55),
                                      blurRadius: 5,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        AnimatedScale(
                          scale: isSelected ? 1.12 : 1.0,
                          duration: context.motionMs(200),
                          curve: context.motionCurve(Curves.easeOutBack),
                          child: Icon(
                            isSelected ? item.activeIcon : item.icon,
                            size: iconSize,
                            color: isSelected ? p.accent : p.textSecondary,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Selection LED capsule: grows and lights up when active.
                        AnimatedContainer(
                          duration: context.motionMs(200),
                          curve: context.motionCurve(Curves.easeOutCubic),
                          height: 2.2,
                          width: isSelected ? 18 : 5,
                          margin: const EdgeInsets.only(bottom: AppSpacing.s2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? p.accent
                                : p.textTertiary.withValues(alpha: 0.24),
                            borderRadius: AppRadii.r2All,
                            boxShadow: isSelected && !isCalm
                                ? [
                                    BoxShadow(
                                      color: p.accent.withValues(alpha: 0.55),
                                      blurRadius: 6,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        AnimatedScale(
                          scale: isSelected ? 1.08 : 1.0,
                          duration: context.motionMs(200),
                          curve: context.motionCurve(Curves.easeOutBack),
                          child: Icon(
                            isSelected ? item.activeIcon : item.icon,
                            size: iconSize,
                            color: isSelected ? p.accent : p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Flexible(
                          child: AnimatedDefaultTextStyle(
                            duration: context.motionMs(200),
                            style: TextStyle(
                              fontSize: isTablet
                                  ? AppFontSize.label
                                  : AppFontSize.caption,
                              height: 1.1,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: isSelected ? p.accent : p.textSecondary,
                              letterSpacing: isRtl ? 0 : AppTracking.label,
                              fontFamily: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.fontFamily,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
