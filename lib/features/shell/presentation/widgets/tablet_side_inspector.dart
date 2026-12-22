// lib/features/shell/presentation/widgets/tablet_side_inspector.dart
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../../core/constants/prefs_keys.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../../core/responsive/pulsr_responsive_tokens.dart';
import '../../../../core/services/settings_cache.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_dock_tracker.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../player/cubit/player_state.dart';
import '../../../player/presentation/widgets/lyrics_view.dart';
import '../../../player/presentation/widgets/now_playing_queue_view.dart';
import '../../../settings/cubit/settings_cubit.dart';

import '../../../../core/utils/pulsr_haptics.dart';

@immutable
class _TabletLyricsData {
  final int? songId;
  final String? remoteId;
  final LyricsSlice lyricsSlice;

  const _TabletLyricsData({
    required this.songId,
    required this.remoteId,
    required this.lyricsSlice,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _TabletLyricsData &&
          songId == other.songId &&
          remoteId == other.remoteId &&
          lyricsSlice == other.lyricsSlice;

  @override
  int get hashCode => Object.hash(songId, remoteId, lyricsSlice);
}

/// Data descriptor for an extensible panel tab inside [TabletSideInspector].
class SideInspectorTabDescriptor {
  final String id;
  final String Function(BuildContext context) label;
  final IconData icon;
  final Widget Function(BuildContext context, bool isSelected)? headerWidget;
  final Widget Function(BuildContext context) builder;

  const SideInspectorTabDescriptor({
    required this.id,
    required this.label,
    required this.icon,
    required this.builder,
    this.headerWidget,
  });
}

class TabletSideInspector extends StatefulWidget {
  final VoidCallback onClose;
  final List<SideInspectorTabDescriptor>? customTabs;

  const TabletSideInspector({
    super.key,
    required this.onClose,
    this.customTabs,
  });

  static const double minWidth = 280.0;
  static const double maxWidth = 480.0;

  @override
  State<TabletSideInspector> createState() => TabletSideInspectorState();
}

class TabletSideInspectorState extends State<TabletSideInspector> {
  int _selectedTabIndex = 0;
  double? _customWidth;
  bool _isDragging = false;
  double? _lastScreenWidth;
  double _dragDeltaAccumulator = 0.0;
  String? _loadedDeviceClass;
  DateTime? _lastHandlePointerDownAt;
  Offset? _lastHandlePointerDownPos;
  DateTime? _lastHandleTapAt;

  @visibleForTesting
  double? get customWidth => _customWidth;

  @visibleForTesting
  set customWidth(double? value) => setState(() => _customWidth = value);

  @visibleForTesting
  double get dragDeltaAccumulator => _dragDeltaAccumulator;

  List<SideInspectorTabDescriptor> _resolveTabs(Color activeColor) {
    if (widget.customTabs != null && widget.customTabs!.isNotEmpty) {
      return widget.customTabs!;
    }
    return [
      SideInspectorTabDescriptor(
        id: 'queue',
        label: (context) => context.l10n.queue,
        icon: Icons.queue_music_rounded,
        headerWidget: (context, isSelected) =>
            BlocSelector<PlayerCubit, PlayerState, int>(
          selector: (state) => state.queue.length,
          builder: (context, queueCount) {
            final p = context.palette;
            return Text(
              '${context.l10n.queue} ($queueCount)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.label,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? (p.isHighContrast ? p.onAccent : p.accent)
                    : p.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            );
          },
        ),
        builder: (context) => const Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppSpacing.xxs,
            end: AppSpacing.xs,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          child: NowPlayingQueueView(),
        ),
      ),
      SideInspectorTabDescriptor(
        id: 'lyrics',
        label: (context) => context.l10n.lyricsLabel,
        icon: Icons.lyrics_rounded,
        builder: (context) => Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.xxs,
            end: AppSpacing.xs,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          child: BlocSelector<PlayerCubit, PlayerState, _TabletLyricsData>(
            selector: (state) => _TabletLyricsData(
              songId: state.currentSong?.id,
              remoteId: state.currentSong?.remoteId,
              lyricsSlice: state.lyricsSlice,
            ),
            builder: (context, lyricsData) => LyricsView(
              key: (lyricsData.songId != null || lyricsData.remoteId != null)
                  ? ValueKey(
                      'lyrics_${lyricsData.songId}_${lyricsData.remoteId}')
                  : const ValueKey('lyrics_empty'),
              lyrics: lyricsData.lyricsSlice.lyrics,
              isLoading: lyricsData.lyricsSlice.isLoadingLyrics,
              activeColor: activeColor,
              source: lyricsData.lyricsSlice.lyricsSource,
              onLineTapped: (pos) => context.read<PlayerCubit>().seek(pos),
            ),
          ),
        ),
      ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final deviceClassName = PulsrViewport.fromContext(context).deviceClass.name;
    if (_loadedDeviceClass == null) {
      _loadedDeviceClass = deviceClassName;
      final key = PrefsKeys.tabletInspectorWidthKey(deviceClassName);
      if (SettingsCache().containsKey(key)) {
        _customWidth = SettingsCache()
            .getDouble(key, defaultValue: TabletSideInspector.minWidth)
            .clamp(TabletSideInspector.minWidth, TabletSideInspector.maxWidth);
      }
    } else {
      _loadedDeviceClass = deviceClassName;
    }
    final currentWidth = Adaptive.widthOf(context);
    if (_lastScreenWidth != null &&
        _lastScreenWidth != currentWidth &&
        _lastScreenWidth! > 0) {
      if (_customWidth != null) {
        // Proportionally scale _customWidth so rotation doesn't cause a visual jump
        final ratio = _customWidth! / _lastScreenWidth!;
        _customWidth = (ratio * currentWidth)
            .clamp(TabletSideInspector.minWidth, TabletSideInspector.maxWidth);
      }
    }
    _lastScreenWidth = currentWidth;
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
    final effectiveGlass =
        (glassIntensity * personality.glassTintMultiplier).clamp(0.0, 1.0);
    final tabRadius = BorderRadius.circular(
      personality.tileRadius(customThemeRadius: customRadius),
    );
    final activeTabFg = p.isHighContrast ? p.onAccent : p.accent;
    final activeColor = p.accent;
    final tabs = _resolveTabs(activeColor);
    final isCalm = p.isCalmDensity;
    final isSolidSurface = isCalm || p.isHighContrast;
    final screenWidth = Adaptive.widthOf(context);
    final effectiveMaxWidth = math.max(
      TabletSideInspector.minWidth,
      math.min(TabletSideInspector.maxWidth, screenWidth * 0.48),
    );

    final defaultWidth = (screenWidth * 0.35)
        .clamp(TabletSideInspector.minWidth, effectiveMaxWidth);
    final inspectorWidth = (_customWidth ?? defaultWidth)
        .clamp(TabletSideInspector.minWidth, effectiveMaxWidth);

    final safeTabIndex = _selectedTabIndex.clamp(0, tabs.length - 1);
    final dir = Directionality.of(context);
    final dockHeight = PulsrDockScope.heightOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomClearance =
        dockHeight > 0 ? (dockHeight + safeBottom) : safeBottom;
    final panelSurface = p.isDark ? p.surfaceContainer : p.surface;

    return Container(
      width: inspectorWidth,
      decoration: BoxDecoration(
        color: isSolidSurface ? panelSurface : null,
        gradient: isSolidSurface
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  p.isDark
                      ? p.surfaceContainerHigh.withValues(alpha: 0.55)
                      : p.surfaceElevated,
                  panelSurface,
                ],
                stops: const [0.0, 0.25],
              ),
        border: BorderDirectional(
          start: BorderSide(
            color: _isDragging
                ? p.accent.withValues(alpha: p.isHighContrast ? 1.0 : 0.70)
                : (p.isHighContrast ? p.borderStrong : p.hairline),
            width: _isDragging || p.isHighContrast
                ? 1.5
                : 1.0 * personality.borderWidth,
          ),
        ),
      ),
      child: ClipRect(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // Place the dedicated resize divider gutter on the start edge without
          // overlapping inspector content while keeping GestureDetector last.
          textDirection:
              dir == TextDirection.rtl ? TextDirection.ltr : TextDirection.rtl,
          children: [
            Expanded(
              child: Directionality(
                textDirection: dir,
                child: SafeArea(
                  top: true,
                  bottom: false,
                  left: false,
                  right: false,
                  child: Column(
                    children: [
                      // Header with Recessed Segmented Tabs & Close Button
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: AppSpacing.xs,
                          end: AppSpacing.xs,
                          top: AppSpacing.s10,
                          bottom: AppSpacing.s10,
                        ),
                        child: Row(
                          children: [
                            // Data-driven Segmented Selector
                            Expanded(
                              child: Container(
                                height: PulsrLayoutMetrics.fieldHeight(context),
                                decoration: BoxDecoration(
                                  color: p.surfaceContainer.withValues(
                                    alpha: isSolidSurface
                                        ? 1.0
                                        : (1.0 - (effectiveGlass * 0.08))
                                            .clamp(0.88, 1.0),
                                  ),
                                  borderRadius: tabRadius,
                                  border: Border.all(
                                    color: p.isHighContrast
                                        ? p.borderStrong
                                        : p.hairline,
                                    width: p.isHighContrast
                                        ? 1.5
                                        : 1.0 * personality.borderWidth,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: tabRadius,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (int i = 0; i < tabs.length; i++)
                                        Expanded(
                                          child: Semantics(
                                            button: true,
                                            selected: safeTabIndex == i,
                                            label: tabs[i].label(context),
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                if (_selectedTabIndex != i) {
                                                  PulsrHaptics.selectionClick();
                                                  setState(() =>
                                                      _selectedTabIndex = i);
                                                }
                                              },
                                              child: AnimatedContainer(
                                                duration: context.motionMs(200),
                                                curve: context.motionCurve(
                                                    Curves.easeOutCubic),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: AppSpacing.xs,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: safeTabIndex == i
                                                      ? (p.isHighContrast
                                                          ? p.accent
                                                          : p.accent.withValues(
                                                              alpha: p.isDark
                                                                  ? 0.18
                                                                  : 0.14,
                                                            ))
                                                      : Colors.transparent,
                                                  borderRadius: tabRadius,
                                                  border: safeTabIndex == i &&
                                                          !p.isHighContrast
                                                      ? Border.all(
                                                          color: p.accent
                                                              .withValues(
                                                            alpha: 0.45,
                                                          ),
                                                          width: 1.0 *
                                                              personality
                                                                  .borderWidth,
                                                        )
                                                      : null,
                                                ),
                                                alignment: Alignment.center,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      tabs[i].icon,
                                                      size: 15,
                                                      color: safeTabIndex == i
                                                          ? activeTabFg
                                                          : p.textSecondary,
                                                    ),
                                                    const SizedBox(
                                                        width: AppSpacing.s6),
                                                    Flexible(
                                                      child: tabs[i]
                                                                  .headerWidget !=
                                                              null
                                                          ? tabs[i]
                                                              .headerWidget!(
                                                              context,
                                                              safeTabIndex == i,
                                                            )
                                                          : Text(
                                                              tabs[i].label(
                                                                  context),
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize:
                                                                    AppFontSize
                                                                        .label,
                                                                fontWeight: safeTabIndex ==
                                                                        i
                                                                    ? FontWeight
                                                                        .w700
                                                                    : FontWeight
                                                                        .w600,
                                                                color: safeTabIndex ==
                                                                        i
                                                                    ? activeTabFg
                                                                    : p.textSecondary,
                                                              ),
                                                            ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: AppSpacing.minTouchTarget,
                                minHeight: AppSpacing.minTouchTarget,
                              ),
                              tooltip: context.l10n.close,
                              onPressed: () {
                                PulsrHaptics.selectionClick();
                                widget.onClose();
                              },
                              icon: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: p.surfaceContainerHigh,
                                  border: Border.all(color: p.hairline),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, thickness: 1, color: p.hairline),

                      // Content Area built dynamically from active tab descriptor,
                      // keeping bottom clearance above the floating TabletPlayerBar.
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: bottomClearance),
                          child: AnimatedSwitcher(
                            duration: context.motionMs(200),
                            child: KeyedSubtree(
                              key: ValueKey(
                                  'inspector_tab_${tabs[safeTabIndex].id}'),
                              child: tabs[safeTabIndex].builder(context),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Start-edge non-overlapping drag-to-resize divider handle (12dp strip)
            Semantics(
              label: context.l10n.sidebarSidePanel,
              child: SizedBox(
                key: const Key('tablet_inspector_resize_handle'),
                width: 12,
                child: MouseRegion(
                  cursor: SystemMouseCursors.resizeLeftRight,
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (event) {
                      _lastHandlePointerDownAt = DateTime.now();
                      _lastHandlePointerDownPos = event.position;
                    },
                    onPointerUp: (event) {
                      final downAt = _lastHandlePointerDownAt;
                      final downPos = _lastHandlePointerDownPos;
                      if (downAt == null || downPos == null) return;
                      final isTap =
                          DateTime.now().difference(downAt).inMilliseconds <
                                  250 &&
                              (event.position - downPos).distance < 8.0;
                      if (!isTap) return;
                      final now = DateTime.now();
                      if (_lastHandleTapAt != null &&
                          now.difference(_lastHandleTapAt!).inMilliseconds <
                              320) {
                        _lastHandleTapAt = null;
                        PulsrHaptics.selectionClick();
                        setState(() => _customWidth = null);
                        final key = PrefsKeys.tabletInspectorWidthKey(
                          _loadedDeviceClass ??
                              PulsrViewport.fromContext(context)
                                  .deviceClass
                                  .name,
                        );
                        SettingsCache().remove(key);
                      } else {
                        _lastHandleTapAt = now;
                      }
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (_) {
                        PulsrHaptics.selectionClick();
                        _dragDeltaAccumulator = 0.0;
                        setState(() => _isDragging = true);
                      },
                      onHorizontalDragUpdate: (details) {
                        final isRtl =
                            Directionality.of(context) == TextDirection.rtl;
                        final delta =
                            isRtl ? details.delta.dx : -details.delta.dx;
                        _dragDeltaAccumulator += delta;
                        if (_dragDeltaAccumulator.abs() >= 1.0) {
                          final current = _customWidth ?? defaultWidth;
                          final newWidth =
                              (current + _dragDeltaAccumulator).clamp(
                            TabletSideInspector.minWidth,
                            effectiveMaxWidth,
                          );
                          _dragDeltaAccumulator = 0.0;
                          if (newWidth != _customWidth) {
                            setState(() {
                              _customWidth = newWidth;
                            });
                          }
                        }
                      },
                      onHorizontalDragEnd: (_) {
                        _dragDeltaAccumulator = 0.0;
                        setState(() => _isDragging = false);
                        if (_customWidth != null) {
                          final key = PrefsKeys.tabletInspectorWidthKey(
                            _loadedDeviceClass ??
                                PulsrViewport.fromContext(context)
                                    .deviceClass
                                    .name,
                          );
                          SettingsCache().setDouble(key, _customWidth!);
                        }
                      },
                      onHorizontalDragCancel: () {
                        _dragDeltaAccumulator = 0.0;
                        setState(() => _isDragging = false);
                      },
                      child: SizedBox(
                        width: 12,
                        child: Center(
                          child: AnimatedContainer(
                            duration: context.motionMs(120),
                            width: _isDragging ? 4.5 : 3.0,
                            height: _isDragging ? 52.0 : 32.0,
                            decoration: BoxDecoration(
                              color: _isDragging
                                  ? p.accent
                                  : p.textTertiary.withValues(alpha: 0.36),
                              borderRadius: AppRadii.r4All,
                              boxShadow: _isDragging && !isCalm
                                  ? [
                                      BoxShadow(
                                        color: p.accent.withValues(alpha: 0.45),
                                        blurRadius: 8,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
