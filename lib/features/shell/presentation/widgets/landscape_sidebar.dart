import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../../core/constants/prefs_keys.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/services/settings_cache.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/cached_artwork.dart';
import '../../../../core/widgets/pulsr_logo.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../player/cubit/player_state.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../nav_destinations.dart';
import 'package:pulsr/features/command_palette/presentation/command_palette_sheet.dart';

import '../../../../core/utils/pulsr_haptics.dart';

/// The 4 navigation rail display modes based on screen width/posture.
enum SidebarRailMode {
  hidden,
  iconOnly,
  compact,
  expanded,
}

class LandscapeSidebar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool isExtended;
  final VoidCallback onToggleExtended;
  final VoidCallback? onOpenNowPlaying;
  final VoidCallback? onToggleSideInspector;
  final bool isSideInspectorOpen;
  final Map<int, int>? badgeCounts;
  final SidebarRailMode? modeOverride;
  final bool showNowPlayingTile;

  const LandscapeSidebar({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.isExtended,
    required this.onToggleExtended,
    this.onOpenNowPlaying,
    this.onToggleSideInspector,
    this.isSideInspectorOpen = false,
    this.badgeCounts,
    this.modeOverride,
    this.showNowPlayingTile = false,
  });

  static SidebarRailMode resolveMode({
    required BuildContext context,
    SidebarRailMode? modeOverride,
    bool isExtended = false,
    bool isPeeking = false,
  }) {
    if (modeOverride != null) return modeOverride;
    if (isExtended || isPeeking) return SidebarRailMode.expanded;

    final breakpoint = PulsrBreakpoint.of(context);
    final isLandscape = PulsrBreakpoint.isLandscape(context);

    switch (breakpoint) {
      case PulsrBreakpoint.large:
        return SidebarRailMode.expanded;
      case PulsrBreakpoint.expanded:
        return isLandscape ? SidebarRailMode.compact : SidebarRailMode.iconOnly;
      case PulsrBreakpoint.medium:
        return isLandscape ? SidebarRailMode.compact : SidebarRailMode.iconOnly;
      case PulsrBreakpoint.compact:
        return isLandscape ? SidebarRailMode.iconOnly : SidebarRailMode.hidden;
    }
  }

  @override
  State<LandscapeSidebar> createState() => LandscapeSidebarState();
}

class LandscapeSidebarState extends State<LandscapeSidebar> {
  bool _isPeeking = false;
  bool _isHovered = false;
  Timer? _peekTimer;
  Orientation? _lastOrientation;

  @visibleForTesting
  bool get isPeeking => _isPeeking;

  @visibleForTesting
  void triggerPeek() => _triggerPeek();

  void _triggerPeek({bool autoCollapse = true}) {
    _peekTimer?.cancel();
    _peekTimer = null;
    if (!_isPeeking) {
      setState(() => _isPeeking = true);
    }
    if (autoCollapse) {
      _peekTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && !_isHovered) {
          setState(() => _isPeeking = false);
        }
      });
    }
  }

  void _scheduleHoverCollapse() {
    _peekTimer?.cancel();
    _peekTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && !_isHovered && _isPeeking) {
        setState(() => _isPeeking = false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orientation = MediaQuery.orientationOf(context);
    if (_lastOrientation != null && _lastOrientation != orientation) {
      if (_isPeeking) {
        _peekTimer?.cancel();
        _peekTimer = null;
        _isPeeking = false;
      }
    }
    _lastOrientation = orientation;
  }

  @override
  void didUpdateWidget(LandscapeSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExtended != oldWidget.isExtended ||
        widget.modeOverride != oldWidget.modeOverride) {
      if (_isPeeking) {
        _peekTimer?.cancel();
        _peekTimer = null;
        _isPeeking = false;
      }
    }
  }

  @override
  void dispose() {
    _peekTimer?.cancel();
    super.dispose();
  }

  SidebarRailMode _resolveMode(BuildContext context) =>
      LandscapeSidebar.resolveMode(
        context: context,
        modeOverride: widget.modeOverride,
        isExtended: widget.isExtended,
        isPeeking: _isPeeking,
      );

  @override
  Widget build(BuildContext context) {
    final mode = _resolveMode(context);
    if (mode == SidebarRailMode.hidden) return const SizedBox.shrink();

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
    final effectiveGlass =
        (glassIntensity * personality.glassTintMultiplier).clamp(0.0, 1.0);
    final double width = switch (mode) {
      SidebarRailMode.hidden => 0.0,
      SidebarRailMode.iconOnly => 56.0,
      SidebarRailMode.compact => 64.0,
      SidebarRailMode.expanded => 240.0,
    };

    final double iconSize = switch (mode) {
      SidebarRailMode.hidden => 0.0,
      SidebarRailMode.iconOnly => 20.0,
      SidebarRailMode.compact => 22.0,
      SidebarRailMode.expanded => 24.0,
    };

    final double horizontalPadding = switch (mode) {
      SidebarRailMode.hidden => 0.0,
      SidebarRailMode.iconOnly => 4.0,
      SidebarRailMode.compact => 6.0,
      SidebarRailMode.expanded => 12.0,
    };

    final isExtended = mode == SidebarRailMode.expanded;
    final showCompactLabel = mode == SidebarRailMode.compact;
    final targetContentWidth = isExtended ? 240.0 : width;

    final destinations = pulsrRailDestinations(context);
    final primaryItems = destinations.where((d) => d.index <= 2);
    final secondaryItems = destinations.where((d) => d.index >= 3);
    final safePadding = MediaQuery.paddingOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final startInset = isRtl ? safePadding.right : safePadding.left;
    final totalWidth = width > 0 ? (width + startInset) : 0.0;

    final isSolidSurface = p.isCalmDensity || p.isHighContrast;
    final railSurface = p.isDark ? p.surfaceContainer : p.surface;
    final railTopAlpha = (p.isDark ? 0.55 : 0.96) + (effectiveGlass * 0.12);
    final railBottomAlpha = (1.0 - (effectiveGlass * 0.08)).clamp(0.88, 1.0);

    return RepaintBoundary(
      child: MouseRegion(
        onEnter: (_) {
          _isHovered = true;
          if (mode == SidebarRailMode.iconOnly ||
              mode == SidebarRailMode.compact) {
            _triggerPeek(autoCollapse: false);
          } else if (_isPeeking) {
            _peekTimer?.cancel();
            _peekTimer = null;
          }
        },
        onExit: (_) {
          _isHovered = false;
          if (_isPeeking) {
            _scheduleHoverCollapse();
          }
        },
        child: GestureDetector(
          onLongPress: (mode == SidebarRailMode.iconOnly ||
                  mode == SidebarRailMode.compact)
              ? _triggerPeek
              : null,
          child: AnimatedContainer(
            duration: context.motionMs(260),
            curve: context.motionCurve(Curves.easeOutCubic),
            width: totalWidth,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: isSolidSurface ? railSurface : null,
              gradient: isSolidSurface
                  ? null
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        (p.isDark ? p.surfaceContainerHigh : p.surfaceElevated)
                            .withValues(alpha: railTopAlpha.clamp(0.0, 1.0)),
                        railSurface.withValues(alpha: railBottomAlpha),
                      ],
                      stops: const [0.0, 0.35],
                    ),
              border: BorderDirectional(
                end: BorderSide(
                  color: p.isHighContrast ? p.borderStrong : p.hairline,
                  width: p.isHighContrast
                      ? 1.5
                      : 1.0 * personality.borderWidth,
                ),
              ),
            ),
            child: ClipRect(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: startInset),
                child: SafeArea(
                  top: true,
                  bottom: true,
                  left: false,
                  right: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const NeverScrollableScrollPhysics(),
                        child: SizedBox(
                          width: targetContentWidth,
                          height: constraints.maxHeight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // ── Brand Header ──────────────────────────────────────────
                              _SidebarBrandHeader(
                                isExtended: isExtended,
                                onToggle: widget.onToggleExtended,
                                p: p,
                              ),

                              const SizedBox(height: AppSpacing.s6),

                              // ── Main Scrollable Nav List ──────────────────────────────
                              Expanded(
                                child: ListView(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  children: [
                                    for (final item in primaryItems) ...[
                                      _SidebarNavItem(
                                        icon: item.icon,
                                        activeIcon: item.activeIcon,
                                        label: item.label,
                                        tooltip: item.index == 2
                                            ? '${item.label} (Long-press for Command Palette)'
                                            : null,
                                        isSelected:
                                            widget.currentIndex == item.index,
                                        isExtended: isExtended,
                                        iconSize: iconSize,
                                        showCompactLabel: showCompactLabel,
                                        badgeCount:
                                            widget.badgeCounts?[item.index],
                                        customThemeRadius: customRadius,
                                        p: p,
                                        onTap: () {
                                          if (widget.currentIndex !=
                                              item.index) {
                                            widget.onDestinationSelected(
                                                item.index);
                                          } else {
                                            final nav =
                                                Navigator.maybeOf(context);
                                            if (nav != null && nav.canPop()) {
                                              nav.pop();
                                            }
                                          }
                                        },
                                        onLongPress: item.index == 2
                                            ? () => CommandPaletteSheet.show(
                                                context)
                                            : null,
                                      ),
                                      const SizedBox(height: AppSpacing.xxs),
                                    ],

                                    // Single subtle divider between primary items and secondary items
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.s14,
                                        vertical: AppSpacing.s6,
                                      ),
                                      child: Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: p.hairline,
                                      ),
                                    ),

                                    for (final item in secondaryItems) ...[
                                      _SidebarNavItem(
                                        icon: item.icon,
                                        activeIcon: item.activeIcon,
                                        label: item.label,
                                        tooltip: item.index == 2
                                            ? '${item.label} (Long-press for Command Palette)'
                                            : null,
                                        isSelected:
                                            widget.currentIndex == item.index,
                                        isExtended: isExtended,
                                        iconSize: iconSize,
                                        showCompactLabel: showCompactLabel,
                                        badgeCount:
                                            widget.badgeCounts?[item.index],
                                        customThemeRadius: customRadius,
                                        p: p,
                                        onTap: () {
                                          if (widget.currentIndex !=
                                              item.index) {
                                            widget.onDestinationSelected(
                                                item.index);
                                          } else {
                                            final nav =
                                                Navigator.maybeOf(context);
                                            if (nav != null && nav.canPop()) {
                                              nav.pop();
                                            }
                                          }
                                        },
                                        onLongPress: item.index == 2
                                            ? () => CommandPaletteSheet.show(
                                                context)
                                            : null,
                                      ),
                                      const SizedBox(height: AppSpacing.xxs),
                                    ],

                                    // Optional Side Inspector (Queue/Lyrics) Shortcut
                                    if (widget.onToggleSideInspector !=
                                        null) ...[
                                      const SizedBox(height: AppSpacing.xxs),
                                      _SidebarNavItem(
                                        icon: Icons.vertical_split_outlined,
                                        activeIcon:
                                            Icons.vertical_split_rounded,
                                        label: context.l10n.sidebarSidePanel,
                                        isSelected: widget.isSideInspectorOpen,
                                        isExtended: isExtended,
                                        iconSize: iconSize,
                                        showCompactLabel: showCompactLabel,
                                        customThemeRadius: customRadius,
                                        p: p,
                                        trailingBadge: isExtended &&
                                                widget.isSideInspectorOpen
                                            ? context.l10n.badgeOn
                                            : null,
                                        onTap: () {
                                          PulsrHaptics.selectionClick();
                                          widget.onToggleSideInspector!();
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              // ── Bottom Section: Active Song Badge & Collapse Toggle ────
                              _SidebarBottomSection(
                                isExtended: isExtended,
                                p: p,
                                onOpenNowPlaying: widget.onOpenNowPlaying,
                                onToggleExtended: widget.onToggleExtended,
                                showNowPlayingTile: widget.showNowPlayingTile,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarBrandHeader extends StatelessWidget {
  final bool isExtended;
  final VoidCallback onToggle;
  final PulsrPalette p;

  const _SidebarBrandHeader({
    required this.isExtended,
    required this.onToggle,
    required this.p,
  });

  @override
  Widget build(BuildContext context) {
    final isShort = MediaQuery.sizeOf(context).height < 500;
    final topPad = isShort ? AppSpacing.xs : AppSpacing.md;

    Widget buildLogoBadge({double boxSize = 38, double logoSize = 22}) {
      return Container(
        width: boxSize,
        height: boxSize,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.accentContainer,
              Color.alphaBlend(
                p.accent.withValues(alpha: 0.12),
                p.surfaceContainerHighest,
              ),
            ],
          ),
          borderRadius: AppRadii.r12All,
          border: Border.all(
            color: p.accent.withValues(alpha: 0.28),
            width: 1.0,
          ),
        ),
        alignment: Alignment.center,
        child: PulsrLogo(
          size: logoSize,
          color: p.accent,
          glowColor: p.glow,
          animate: false,
        ),
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    if (!isExtended) {
      return Padding(
        padding: EdgeInsetsDirectional.fromSTEB(0, topPad, 0, AppSpacing.xs),
        child: Center(
          child: Semantics(
            button: true,
            label: context.l10n.sidebarExpand,
            child: Tooltip(
              message: context.l10n.sidebarExpand,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onToggle,
                  borderRadius: AppRadii.r14All,
                  child: SizedBox(
                    width: AppSpacing.minTouchTarget,
                    height: AppSpacing.minTouchTarget,
                    child: Center(
                      child: buildLogoBadge(boxSize: 40, logoSize: 24),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTight = constraints.maxWidth < 190;
        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md, topPad, AppSpacing.sm, AppSpacing.xs),
          child: ClipRect(
            child: Row(
              children: [
                buildLogoBadge(boxSize: 38, logoSize: 22),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PULSR',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w900,
                          letterSpacing: AppTracking.widest,
                          fontSize: AppFontSize.bodyLarge,
                        ),
                      ),
                      if (!isTight)
                        Text(
                          context.l10n.studioAudio,
                          style: TextStyle(
                            color: p.accent,
                            fontWeight: FontWeight.w700,
                            letterSpacing: AppTracking.wide,
                            fontSize: AppFontSize.caption,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  tooltip: context.l10n.sidebarCollapse,
                  iconSize: 18,
                  icon: Icon(
                    isRtl
                        ? Icons.keyboard_double_arrow_right_rounded
                        : Icons.keyboard_double_arrow_left_rounded,
                    color: p.textSecondary,
                  ),
                  onPressed: onToggle,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String? tooltip;
  final bool isSelected;
  final bool isExtended;
  final double iconSize;
  final bool showCompactLabel;
  final PulsrPalette p;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? trailingBadge;
  final int? badgeCount;
  final double customThemeRadius;

  const _SidebarNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.tooltip,
    required this.isSelected,
    required this.isExtended,
    required this.iconSize,
    required this.showCompactLabel,
    required this.p,
    required this.onTap,
    this.onLongPress,
    this.trailingBadge,
    this.badgeCount,
    this.customThemeRadius = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    final personality = context.personality;
    final activeColor = p.accent;
    final itemRadius = BorderRadius.circular(
      personality.tileRadius(customThemeRadius: customThemeRadius),
    );

    if (!isExtended) {
      return Semantics(
        selected: isSelected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: Center(
          child: Tooltip(
            message: tooltip ?? label,
            waitDuration: const Duration(milliseconds: 350),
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
                splashColor: activeColor.withValues(alpha: 0.15),
                highlightColor: Colors.transparent,
                child: AnimatedContainer(
                  duration: context.motionMs(200),
                  curve: context.motionCurve(Curves.easeOutCubic),
                  height: showCompactLabel ? 52 : AppSpacing.minTouchTarget,
                  width: showCompactLabel ? 52 : AppSpacing.minTouchTarget,
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              activeColor.withValues(
                                  alpha: p.isDark ? 0.22 : 0.16),
                              activeColor.withValues(
                                  alpha: p.isDark ? 0.08 : 0.05),
                            ],
                          )
                        : null,
                    borderRadius: itemRadius,
                    border: Border.all(
                      color: isSelected
                          ? activeColor.withValues(alpha: 0.38)
                          : Colors.transparent,
                      width: p.isHighContrast
                          ? 1.5
                          : 1.2 * personality.borderWidth,
                    ),
                    boxShadow: isSelected && !p.isCalmDensity
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.20),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: AnimatedScale(
                      scale: isSelected ? 1.08 : 1.0,
                      duration: context.motionMs(200),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            (badgeCount != null && badgeCount! > 0)
                                ? Badge(
                                    label: Text(
                                      badgeCount! > 99 ? '99+' : '$badgeCount',
                                      style: const TextStyle(
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    backgroundColor: activeColor,
                                    textColor: p.onAccent,
                                    child: Icon(
                                      isSelected ? activeIcon : icon,
                                      size: iconSize,
                                      color: isSelected
                                          ? activeColor
                                          : p.textSecondary,
                                    ),
                                  )
                                : Icon(
                                    isSelected ? activeIcon : icon,
                                    size: iconSize,
                                    color: isSelected
                                        ? activeColor
                                        : p.textSecondary,
                                  ),
                            if (showCompactLabel) ...[
                              const SizedBox(height: 2),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppFontSize.caption,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? activeColor
                                          : p.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      selected: isSelected,
      button: true,
      label: label,
      excludeSemantics: true,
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
          splashColor: activeColor.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
          child: AnimatedContainer(
            duration: context.motionMs(200),
            curve: context.motionCurve(Curves.easeOutCubic),
            height: AppSpacing.minTouchTarget,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s10),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? LinearGradient(
                      colors: [
                        activeColor.withValues(alpha: p.isDark ? 0.20 : 0.14),
                        activeColor.withValues(alpha: p.isDark ? 0.06 : 0.04),
                      ],
                    )
                  : null,
              borderRadius: itemRadius,
              border: Border.all(
                color: isSelected
                    ? activeColor.withValues(alpha: 0.34)
                    : Colors.transparent,
                width: p.isHighContrast ? 1.5 : 1.0 * personality.borderWidth,
              ),
            ),
            child: ClipRect(
              child: Row(
                children: [
                  // Indicator Bar
                  AnimatedContainer(
                    duration: context.motionMs(200),
                    width: 3.5,
                    height: isSelected ? 20 : 0,
                    decoration: BoxDecoration(
                      color: isSelected ? activeColor : Colors.transparent,
                      borderRadius: AppRadii.r2All,
                      boxShadow: isSelected && !p.isCalmDensity
                          ? [
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.6),
                                blurRadius: 5,
                              ),
                            ]
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),

                  // Icon
                  AnimatedScale(
                    scale: isSelected ? 1.06 : 1.0,
                    duration: context.motionMs(200),
                    child: Icon(
                      isSelected ? activeIcon : icon,
                      size: iconSize,
                      color: isSelected ? activeColor : p.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),

                  // Label
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.bodySmall,
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? activeColor : p.textPrimary,
                        letterSpacing: AppTracking.label,
                      ),
                    ),
                  ),

                  // Trailing Badge (e.g. Side Panel 'ON' or badgeCount)
                  if (trailingBadge != null ||
                      (badgeCount != null && badgeCount! > 0))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s6,
                        vertical: AppSpacing.s2,
                      ),
                      decoration: BoxDecoration(
                        color: activeColor.withValues(alpha: 0.2),
                        borderRadius: AppRadii.r6All,
                      ),
                      child: Text(
                        trailingBadge ??
                            (badgeCount! > 99 ? '99+' : '$badgeCount'),
                        style: TextStyle(
                          fontSize: AppFontSize.caption,
                          fontWeight: FontWeight.w800,
                          color: activeColor,
                          letterSpacing: AppTracking.overline,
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

class _SidebarBottomSection extends StatelessWidget {
  final bool isExtended;
  final PulsrPalette p;
  final VoidCallback? onOpenNowPlaying;
  final VoidCallback onToggleExtended;
  final bool showNowPlayingTile;

  const _SidebarBottomSection({
    required this.isExtended,
    required this.p,
    required this.onOpenNowPlaying,
    required this.onToggleExtended,
    this.showNowPlayingTile = false,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final expandIcon = isRtl
        ? Icons.keyboard_double_arrow_left_rounded
        : Icons.keyboard_double_arrow_right_rounded;

    if (!showNowPlayingTile) {
      if (isExtended) {
        return const SizedBox(height: AppSpacing.xs);
      }
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          8,
          AppSpacing.xs,
          8,
          AppSpacing.sm,
        ),
        child: IconButton(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          tooltip: context.l10n.sidebarExpand,
          iconSize: 20,
          icon: Icon(
            expandIcon,
            color: p.textSecondary,
          ),
          onPressed: onToggleExtended,
        ),
      );
    }

    return BlocBuilder<PlayerCubit, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentSong != curr.currentSong ||
          prev.isPlaying != curr.isPlaying,
      builder: (context, state) {
        final song = state.currentSong;

        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            isExtended ? 12 : 8,
            AppSpacing.xs,
            isExtended ? 12 : 8,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Now Playing Mini Badge (if active song exists)
              if (song != null) ...[
                if (!isExtended)
                  Semantics(
                    button: true,
                    label: '${song.title} - ${song.artist}',
                    child: Tooltip(
                      message: '${song.title} - ${song.artist}',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onOpenNowPlaying,
                          borderRadius: AppRadii.r12All,
                          child: SizedBox(
                            width: AppSpacing.minTouchTarget,
                            height: AppSpacing.minTouchTarget,
                            child: Center(
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  borderRadius: AppRadii.r12All,
                                  border: Border.all(
                                    color: state.isPlaying
                                        ? p.accent.withValues(alpha: 0.65)
                                        : p.hairline,
                                    width: 1.2,
                                  ),
                                  boxShadow: state.isPlaying && !p.isCalmDensity
                                      ? [
                                          BoxShadow(
                                            color: p.accent
                                                .withValues(alpha: 0.25),
                                            blurRadius: 8,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: ClipRRect(
                                  borderRadius: AppRadii.r12All,
                                  child: CachedArtwork(
                                    id: song.id,
                                    remoteUrl: song.remoteArtworkUrl ??
                                        song.artworkUri,
                                    type: ArtworkType.AUDIO,
                                    size: 44,
                                    borderRadius: 11,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: onOpenNowPlaying,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.s6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color.alphaBlend(
                              p.accent.withValues(
                                  alpha: state.isPlaying ? 0.10 : 0.04),
                              p.surfaceContainerHigh,
                            ),
                            p.surfaceContainer,
                          ],
                        ),
                        borderRadius: AppRadii.r12All,
                        border: Border.all(
                          color: state.isPlaying
                              ? p.accent.withValues(alpha: 0.32)
                              : p.hairline,
                          width: 1,
                        ),
                      ),
                      child: ClipRect(
                        child: Row(
                          children: [
                            CachedArtwork(
                              id: song.id,
                              remoteUrl:
                                  song.remoteArtworkUrl ?? song.artworkUri,
                              type: ArtworkType.AUDIO,
                              size: 30,
                              borderRadius: 7,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppFontSize.label,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppFontSize.caption,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (state.isPlaying)
                              Icon(
                                Icons.graphic_eq_rounded,
                                size: 16,
                                color: p.accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!isExtended) const SizedBox(height: AppSpacing.s6),
              ],

              // Expand / Collapse Bottom Trigger (for collapsed mode)
              if (!isExtended)
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  tooltip: context.l10n.sidebarExpand,
                  iconSize: 20,
                  icon: Icon(
                    expandIcon,
                    color: p.textSecondary,
                  ),
                  onPressed: onToggleExtended,
                ),
            ],
          ),
        );
      },
    );
  }
}
