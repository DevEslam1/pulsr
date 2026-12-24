import 'dart:async';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulsr/core/constants/app_blur.dart';
import 'package:pulsr/core/constants/app_colors.dart';

import '../../../../core/constants/app_radii.dart';
import '../../../../core/constants/prefs_keys.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/performance/gpu_budget.dart';
import '../../../../core/responsive/layout_delegate.dart';
import '../../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../../core/services/coach_mark_service.dart';
import '../../../../core/services/settings_cache.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_dock_tracker.dart';
import '../../../../core/widgets/pulsr_modal_tracker.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../player/cubit/player_state.dart';
import '../../../player/presentation/mini_player.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../bottom_nav_bar.dart';
import 'dock_style_picker_sheet.dart';

import '../../../../core/utils/pulsr_haptics.dart';

enum DockStackMode {
  /// Default: MiniPlayer is placed above BottomNavBar in vertical order.
  defaultLayout,

  /// Stacked: MiniPlayer is stacked on the BottomNavBar (in front).
  miniPlayerOnTop,

  /// Stacked: BottomNavBar is in front, MiniPlayer is stacked behind it.
  navBarOnTop,

  /// System: MiniPlayer docks to a floating native media pill style above the nav bar.
  system,
}

/// Hides the dock (mini player + nav bar) while any dialog or bottom sheet
/// is open, so nothing renders on top of the modal layer.
class _ModalGate extends StatelessWidget {
  final Widget child;

  const _ModalGate({required this.child});

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final isKeyboardOpen = keyboardInset > 0;
    return ValueListenableBuilder<bool>(
      valueListenable: PulsrModalTracker.isModalOpen,
      builder: (context, modalOpen, _) {
        final shouldHide = modalOpen || isKeyboardOpen;
        return AnimatedSlide(
          duration: context.motion(PulsrDurations.layout),
          curve: context.motionCurve(Curves.easeInOutCubic),
          offset: shouldHide ? const Offset(0, 1.4) : Offset.zero,
          child: RepaintBoundary(
            child: ExcludeFocus(
              excluding: shouldHide,
              child: ExcludeSemantics(
                excluding: shouldHide,
                child: IgnorePointer(ignoring: shouldHide, child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}

class StackedBottomDock extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTapNav;
  final VoidCallback onOpenNowPlaying;
  final DockStackMode mode;
  final ValueChanged<DockStackMode> onModeChanged;
  final ShellLayoutMode? layoutMode;

  const StackedBottomDock({
    super.key,
    required this.currentIndex,
    required this.onTapNav,
    required this.onOpenNowPlaying,
    required this.mode,
    required this.onModeChanged,
    this.layoutMode,
  });

  static double scaledMiniPlayerHeight(BuildContext context) =>
      StackedBottomDockState.scaledMiniPlayerHeight(context);

  static double computeDockHeight({
    required bool hasSong,
    required DockStackMode mode,
    required double navBarTotalHeight,
    double keyboardInset = 0.0,
    bool isKeyboardVisible = false,
    double? miniPlayerHeight,
  }) =>
      StackedBottomDockState.computeDockHeight(
        hasSong: hasSong,
        mode: mode,
        navBarTotalHeight: navBarTotalHeight,
        keyboardInset: keyboardInset,
        isKeyboardVisible: isKeyboardVisible,
        miniPlayerHeight:
            miniPlayerHeight ?? PulsrLayoutMetrics.miniPlayerHeight,
      );

  @override
  State<StackedBottomDock> createState() => StackedBottomDockState();
}

class StackedBottomDockState extends State<StackedBottomDock> {
  static const Duration _animDuration = PulsrDurations.page;
  static const Curve _animCurve = Curves.easeOutCubic;
  static const double _peekOffset = PulsrLayoutMetrics.peekOffset;
  static const double _miniPlayerHeight = PulsrLayoutMetrics.miniPlayerHeight;
  static const double _dockPillGap = PulsrLayoutMetrics.dockPillGap;
  double _behindMiniDragDy = 0;
  double _behindNavDragDy = 0;
  double _dockDragDy = 0;

  double? _lastReportedHeight;
  bool? _lastReportedMiniPlayer;
  double? _targetDockHeight;
  bool? _targetMiniPlayer;
  bool _pendingUpdate = false;

  void _maybeUpdateDock({required double height, required bool miniPlayer}) {
    if (_lastReportedHeight == height &&
        _lastReportedMiniPlayer == miniPlayer) {
      return;
    }
    _targetDockHeight = height;
    _targetMiniPlayer = miniPlayer;

    if (_pendingUpdate) return;
    _pendingUpdate = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingUpdate = false;
      if (!mounted) return;
      final h = _targetDockHeight;
      final mp = _targetMiniPlayer;
      if (h != null && mp != null) {
        if (_lastReportedHeight != h || _lastReportedMiniPlayer != mp) {
          _lastReportedHeight = h;
          _lastReportedMiniPlayer = mp;
          PulsrDockTracker.updateDock(height: h, miniPlayer: mp);
        }
      }
    });
  }

  static double scaledMiniPlayerHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    // Matches MiniPlayer's internal vertical geometry: 32 dp fixed chrome
    // (6 dp top padding + 24 dp progress bar + 2 dp hairline border) plus
    // a 52 dp content row scaled by textScaler (clamped to 1.0..1.5).
    const double fixedChrome = 32.0;
    final double baseRowHeight = _miniPlayerHeight - fixedChrome;
    return fixedChrome + baseRowHeight * scale;
  }

  static double computeDockHeight({
    required bool hasSong,
    required DockStackMode mode,
    required double navBarTotalHeight,
    double keyboardInset = 0.0,
    bool isKeyboardVisible = false,
    double miniPlayerHeight = _miniPlayerHeight,
  }) {
    if (isKeyboardVisible || keyboardInset > 0) return 0.0;
    if (!hasSong) return navBarTotalHeight;
    if (mode == DockStackMode.system) {
      return navBarTotalHeight + miniPlayerHeight + 4.0;
    }
    final isStacked = mode != DockStackMode.defaultLayout;
    return !isStacked
        ? (navBarTotalHeight + _dockPillGap + miniPlayerHeight)
        : (_peekOffset + miniPlayerHeight);
  }

  ({
    double miniPlayerHeight,
    double navBarTotalHeight,
    double dockHeight,
  }) _resolveDockHeights(
    BuildContext context, {
    required bool hasSong,
    required DockStackMode mode,
    double keyboardInset = 0.0,
  }) {
    final miniPlayerHeight = scaledMiniPlayerHeight(context);
    final navBarTotalHeight = PulsrLayoutMetrics.navBarTotalHeight(context);
    final dockHeight = computeDockHeight(
      hasSong: hasSong,
      mode: mode,
      navBarTotalHeight: navBarTotalHeight,
      keyboardInset: keyboardInset,
      miniPlayerHeight: miniPlayerHeight,
    );
    return (
      miniPlayerHeight: miniPlayerHeight,
      navBarTotalHeight: navBarTotalHeight,
      dockHeight: dockHeight,
    );
  }

  void _syncDock({required bool hasSong}) {
    if (!mounted) return;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final effectiveLayoutMode =
        widget.layoutMode ?? PulsrLayoutDelegate.of(context).layoutMode;
    if (effectiveLayoutMode == ShellLayoutMode.bottomNavWide) {
      _maybeUpdateDock(
        height: keyboardInset > 0 ? 0.0 : 64.0,
        miniPlayer: keyboardInset > 0 ? false : hasSong,
      );
      return;
    }

    final resolved = _resolveDockHeights(
      context,
      hasSong: hasSong,
      mode: widget.mode,
      keyboardInset: keyboardInset,
    );
    _maybeUpdateDock(
      height: resolved.dockHeight,
      miniPlayer: keyboardInset > 0 ? false : hasSong,
    );
  }

  bool? _lastKnownHasSong;
  int? _lastKnownSongId;
  double? _lastKnownKeyboardInset;
  Orientation? _lastKnownOrientation;
  Size? _lastKnownSize;
  double? _lastKnownTextScale;
  Timer? _dockSyncDebounceTimer;

  @visibleForTesting
  Timer? get dockSyncDebounceTimer => _dockSyncDebounceTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!mounted) return;
    try {
      final currentSong = context.read<PlayerCubit>().state.currentSong;
      final songId = currentSong?.id;
      final hasSong = currentSong != null;
      final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
      final orientation = MediaQuery.orientationOf(context);
      final size = MediaQuery.sizeOf(context);
      final textScale =
          MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
      if (_lastKnownSongId != songId ||
          _lastKnownHasSong != hasSong ||
          _lastKnownKeyboardInset != keyboardInset ||
          _lastKnownOrientation != orientation ||
          _lastKnownSize != size ||
          _lastKnownTextScale != textScale) {
        final isFirstSync = _lastKnownHasSong == null;
        _lastKnownSongId = songId;
        _lastKnownHasSong = hasSong;
        _lastKnownKeyboardInset = keyboardInset;
        _lastKnownOrientation = orientation;
        _lastKnownSize = size;
        _lastKnownTextScale = textScale;
        _dockSyncDebounceTimer?.cancel();
        _dockSyncDebounceTimer = null;
        if (isFirstSync) {
          _syncDock(hasSong: hasSong);
        } else {
          _dockSyncDebounceTimer = Timer(const Duration(milliseconds: 50), () {
            if (!mounted) return;
            _dockSyncDebounceTimer = null;
            _syncDock(hasSong: hasSong);
          });
        }
      }
    } catch (_) {
      // PlayerCubit not yet provided or tree detaching
    }
  }

  @override
  void didUpdateWidget(covariant StackedBottomDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.layoutMode != widget.layoutMode) {
      _dockSyncDebounceTimer?.cancel();
      _dockSyncDebounceTimer = null;
      try {
        final currentSong = context.read<PlayerCubit>().state.currentSong;
        final hasSong = currentSong != null;
        _lastKnownSongId = currentSong?.id;
        _lastKnownHasSong = hasSong;
        _syncDock(hasSong: hasSong);
      } catch (_) {
        if (_lastKnownHasSong != null) {
          _syncDock(hasSong: _lastKnownHasSong!);
        }
      }
    }
  }

  @override
  void dispose() {
    _dockSyncDebounceTimer?.cancel();
    _dockSyncDebounceTimer = null;
    _pendingUpdate = false;
    _targetDockHeight = null;
    _targetMiniPlayer = null;
    _lastReportedHeight = null;
    _lastReportedMiniPlayer = null;
    PulsrDockTracker.updateDock(height: 0.0, miniPlayer: false);
    super.dispose();
  }

  void _setMode(DockStackMode nextMode) {
    if (widget.mode == nextMode) return;
    PulsrHaptics.lightImpact();
    widget.onModeChanged(nextMode);
    CoachMarkService.maybeShowDockSwipeHint(context);
  }

  void _handleSwipeDown() {
    _showDockStylePicker();
  }

  void _handleSwipeUp() {
    if (widget.mode != DockStackMode.defaultLayout) {
      _setMode(DockStackMode.defaultLayout);
    } else {
      widget.onOpenNowPlaying();
    }
  }

  bool _pickerOpen = false;

  void _showDockStylePicker() {
    if (_pickerOpen) return;
    _pickerOpen = true;
    PulsrHaptics.mediumImpact();
    DockStylePickerSheet.show(
      context,
      current: widget.mode,
      onSelected: _setMode,
    ).whenComplete(() {
      _pickerOpen = false;
    });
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
    final animDuration = context.motion(_animDuration);
    final animCurve = context.motionCurve(_animCurve);
    final isTablet = Adaptive.isTablet(context);
    final double maxDockWidth = isTablet ? 640.0 : 540.0;
    final double navBarTotalHeight =
        PulsrLayoutMetrics.navBarTotalHeight(context);

    return _ModalGate(
      child: BlocListener<PlayerCubit, PlayerState>(
        listenWhen: (prev, curr) =>
            (prev.currentSong != null) != (curr.currentSong != null),
        listener: (context, state) =>
            _syncDock(hasSong: state.currentSong != null),
        child: BlocSelector<PlayerCubit, PlayerState, bool>(
          selector: (state) => state.currentSong != null,
          builder: (context, hasSong) {
            final effectiveLayoutMode =
                widget.layoutMode ?? PulsrLayoutDelegate.of(context).layoutMode;

            if (effectiveLayoutMode == ShellLayoutMode.bottomNavWide) {
              final safePadding = MediaQuery.paddingOf(context);
              final leftPad =
                  safePadding.left > 0 ? safePadding.left + 4.0 : 14.0;
              final rightPad =
                  safePadding.right > 0 ? safePadding.right + 4.0 : 14.0;
              final isRtl = Directionality.of(context) == TextDirection.rtl;
              final startPad = isRtl ? rightPad : leftPad;
              final endPad = isRtl ? leftPad : rightPad;
              final isCalmWide =
                  p.isCalmDensity || GpuBudget.isEnabled || p.isHighContrast;
              final wideRadius = BorderRadius.circular(
                personality.resolveRadius(
                  24.0,
                  customThemeRadius: customRadius,
                  min: 6.0,
                  max: 32.0,
                ),
              );
              final effectiveGlass =
                  (glassIntensity * personality.glassTintMultiplier)
                      .clamp(0.0, 1.0);
              final wideBlurSigma = AppBlur.clampSigma(
                personality.glassBlurSigma * effectiveGlass,
              );
              final allowWideBlur = !isCalmWide &&
                  AppBlur.canBlur(context, enableBlur: true) &&
                  personality.glassBlurSigma > 0.0 &&
                  effectiveGlass > 0.01 &&
                  wideBlurSigma > 0.0;
              final wideSurfaceAlpha = allowWideBlur
                  ? (lerpDouble(0.98, 0.74, effectiveGlass) ?? 0.86)
                  : (lerpDouble(0.96, 0.86, effectiveGlass) ?? 0.91);
              final wideBottomAlpha = (wideSurfaceAlpha - 0.04)
                  .clamp(allowWideBlur ? 0.74 : 0.86, 0.98);
              final wideTopSurface =
                  p.isDark ? p.surfaceContainerHigh : p.surfaceElevated;
              final wideBottomSurface =
                  p.isDark ? p.surfaceContainer : p.surface;
              final wideDockContent = DecoratedBox(
                decoration: BoxDecoration(
                  color: isCalmWide ? wideTopSurface : null,
                  gradient: isCalmWide
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            wideTopSurface.withValues(alpha: wideSurfaceAlpha),
                            wideBottomSurface.withValues(
                              alpha: wideBottomAlpha,
                            ),
                          ],
                        ),
                  borderRadius: wideRadius,
                  border: Border.all(
                    color: p.isHighContrast ? p.borderStrong : p.hairline,
                    width: p.isHighContrast
                        ? 1.5
                        : 1.0 * personality.borderWidth,
                  ),
                ),
                child: Row(
                  children: [
                    if (hasSong) ...[
                      Expanded(
                        flex: 5,
                        child: MiniPlayerHorizontal(
                          onTap: widget.onOpenNowPlaying,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 30,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              p.hairline.withValues(alpha: 0.0),
                              p.hairline,
                              p.hairline.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: PulsrBottomNavBar(
                          currentIndex: widget.currentIndex,
                          onTap: widget.onTapNav,
                          includeSafeArea: false,
                          iconOnly: true,
                          embedded: true,
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: PulsrBottomNavBar(
                          currentIndex: widget.currentIndex,
                          onTap: widget.onTapNav,
                          includeSafeArea: false,
                          iconOnly: false,
                          embedded: true,
                        ),
                      ),
                    ],
                  ],
                ),
              );
              return SafeArea(
                top: false,
                left: false,
                right: false,
                bottom: true,
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    startPad,
                    4,
                    endPad,
                    4,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: 860, maxHeight: 56),
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: wideRadius,
                          boxShadow: PulsrElevation.level4(context),
                        ),
                        child: RepaintBoundary(
                          child: ClipRRect(
                            borderRadius: wideRadius,
                            child: allowWideBlur
                                ? BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: wideBlurSigma,
                                      sigmaY: wideBlurSigma,
                                    ),
                                    child: wideDockContent,
                                  )
                                : wideDockContent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            // If no song is active, render only the standalone navigation bar
            if (!hasSong) {
              return PulsrBottomNavBar(
                currentIndex: widget.currentIndex,
                onTap: widget.onTapNav,
                includeSafeArea: true,
                enableBlur: true,
              );
            }

            final mode = widget.mode;
            final isStacked = mode != DockStackMode.defaultLayout;
            final isNavBarOnTop = mode == DockStackMode.navBarOnTop;

            final resolved = _resolveDockHeights(
              context,
              hasSong: true,
              mode: mode,
            );
            final double miniPlayerHeight = resolved.miniPlayerHeight;
            final double dockHeight = resolved.dockHeight;

            // Calculate card bottom offsets, scales, and opacities
            final double miniPlayerBottom;
            final double miniPlayerScale;
            final double miniPlayerOpacity;

            final double navBarBottom;
            final double navBarScale;
            final double navBarOpacity;

            switch (mode) {
              case DockStackMode.defaultLayout:
                miniPlayerBottom = navBarTotalHeight + _dockPillGap;
                miniPlayerScale = 1.0;
                miniPlayerOpacity = 1.0;
                navBarBottom = 0.0;
                navBarScale = 1.0;
                navBarOpacity = 1.0;
                break;
              case DockStackMode.system:
                miniPlayerBottom = navBarTotalHeight + 4.0;
                miniPlayerScale = 0.98;
                miniPlayerOpacity = 1.0;
                navBarBottom = 0.0;
                navBarScale = 1.0;
                navBarOpacity = 1.0;
                break;
              case DockStackMode.miniPlayerOnTop:
                miniPlayerBottom = 0.0;
                miniPlayerScale = 1.0;
                miniPlayerOpacity = 1.0;
                navBarBottom =
                    miniPlayerHeight - navBarTotalHeight + _peekOffset;
                navBarScale = 0.95;
                navBarOpacity = 0.72;
                break;
              case DockStackMode.navBarOnTop:
                miniPlayerBottom = _peekOffset;
                miniPlayerScale = 0.95;
                miniPlayerOpacity = 0.72;
                navBarBottom = 0.0;
                navBarScale = 1.0;
                navBarOpacity = 1.0;
                break;
            }

            final bool isCalm = p.isCalmDensity || GpuBudget.isEnabled;
            final List<BoxShadow> stackedElevationShadow = [
              BoxShadow(
                color: AppColors.scrimAt(
                    (p.isDark ? 0.48 : 0.20) * (isCalm ? 0.55 : 1.0)),
                blurRadius: isCalm ? 12 : 20,
                spreadRadius: -1,
                offset: const Offset(0, -4),
              ),
              if (!isCalm)
                BoxShadow(
                  color: p.accent.withValues(alpha: p.isDark ? 0.08 : 0.04),
                  blurRadius: 14,
                  spreadRadius: -2,
                  offset: const Offset(0, 2),
                ),
            ];

            // ── Card 1: Mini Player Card ──
            final bool isMiniBehind = isStacked && isNavBarOnTop;
            Widget miniPlayerWidget = MiniPlayer(
              onTap: widget.onOpenNowPlaying,
              onSwipeDown: _handleSwipeDown,
              onSwipeUp: _handleSwipeUp,
              onLongPress: _showDockStylePicker,
            );

            final dockShadowRadius =
                isTablet ? AppRadii.r28All : AppRadii.r24All;

            if (isStacked && !isMiniBehind) {
              miniPlayerWidget = DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: dockShadowRadius,
                  boxShadow: stackedElevationShadow,
                ),
                child: miniPlayerWidget,
              );
            }

            Widget wrapBehindCard(
              Widget child,
              DockStackMode targetMode, {
              required bool isMini,
            }) {
              return Semantics(
                button: true,
                label: isMini
                    ? context.l10n.expandPlayer
                    : context.l10n.dockStyleTitle,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setMode(targetMode),
                  onVerticalDragStart: (_) {
                    if (isMini) {
                      _behindMiniDragDy = 0;
                    } else {
                      _behindNavDragDy = 0;
                    }
                  },
                  onVerticalDragUpdate: (d) {
                    if (isMini) {
                      _behindMiniDragDy += d.delta.dy;
                    } else {
                      _behindNavDragDy += d.delta.dy;
                    }
                  },
                  onVerticalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    final dragDy =
                        isMini ? _behindMiniDragDy : _behindNavDragDy;
                    if (dragDy > 40 || v > 120) {
                      _handleSwipeDown();
                    } else if (dragDy < -40 || v < -120) {
                      _handleSwipeUp();
                    }
                    if (isMini) {
                      _behindMiniDragDy = 0;
                    } else {
                      _behindNavDragDy = 0;
                    }
                  },
                  onVerticalDragCancel: () {
                    if (isMini) {
                      _behindMiniDragDy = 0;
                    } else {
                      _behindNavDragDy = 0;
                    }
                  },
                  child: AbsorbPointer(child: child),
                ),
              );
            }

            if (isMiniBehind) {
              miniPlayerWidget = wrapBehindCard(
                miniPlayerWidget,
                DockStackMode.miniPlayerOnTop,
                isMini: true,
              );
            }

            final Widget miniPlayerCard = AnimatedPositionedDirectional(
              key: const ValueKey('dock_mini_player_positioned'),
              duration: animDuration,
              curve: animCurve,
              start: 0,
              end: 0,
              bottom: miniPlayerBottom,
              child: _AnimatedCardTransform(
                duration: animDuration,
                curve: animCurve,
                scale: miniPlayerScale,
                opacity: miniPlayerOpacity,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxDockWidth),
                    child: miniPlayerWidget,
                  ),
                ),
              ),
            );

            // ── Card 2: Bottom Navigation Bar Card ──
            final bool isBarBehind = isStacked && !isNavBarOnTop;
            Widget navBarWidget = PulsrBottomNavBar(
              currentIndex: widget.currentIndex,
              onTap: widget.onTapNav,
              onSwipeDown: _handleSwipeDown,
              onSwipeUp: _handleSwipeUp,
              includeSafeArea: false,
              enableBlur: true,
            );

            if (isStacked && isNavBarOnTop) {
              navBarWidget = DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: dockShadowRadius,
                  boxShadow: stackedElevationShadow,
                ),
                child: navBarWidget,
              );
            }

            if (isBarBehind) {
              navBarWidget = wrapBehindCard(
                navBarWidget,
                DockStackMode.navBarOnTop,
                isMini: false,
              );
            }

            final Widget navBarCard = AnimatedPositionedDirectional(
              key: const ValueKey('dock_nav_bar_positioned'),
              duration: animDuration,
              curve: animCurve,
              start: 0,
              end: 0,
              bottom: navBarBottom,
              child: _AnimatedCardTransform(
                duration: animDuration,
                curve: animCurve,
                scale: navBarScale,
                opacity: navBarOpacity,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxDockWidth),
                    child: navBarWidget,
                  ),
                ),
              ),
            );

            // Z-order: The top card must be rendered second in the Stack.
            final List<Widget> stackChildren = isNavBarOnTop
                ? [miniPlayerCard, navBarCard]
                : [navBarCard, miniPlayerCard];

            return SafeArea(
              top: false,
              left: false,
              right: false,
              bottom: true,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragStart: (_) => _dockDragDy = 0,
                onVerticalDragUpdate: (d) => _dockDragDy += d.delta.dy,
                onVerticalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (_dockDragDy > 40 || v > 120) {
                    _handleSwipeDown();
                  } else if (_dockDragDy < -40 || v < -120) {
                    _handleSwipeUp();
                  }
                  _dockDragDy = 0;
                },
                onVerticalDragCancel: () => _dockDragDy = 0,
                child: AnimatedContainer(
                  duration: animDuration,
                  curve: animCurve,
                  height: dockHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: stackChildren,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedCardTransform extends ImplicitlyAnimatedWidget {
  final double scale;
  final double opacity;
  final Widget child;

  const _AnimatedCardTransform({
    required this.scale,
    required this.opacity,
    required this.child,
    required super.duration,
    required super.curve,
  });

  @override
  AnimatedWidgetBaseState<_AnimatedCardTransform> createState() =>
      _AnimatedCardTransformState();
}

class _AnimatedCardTransformState
    extends AnimatedWidgetBaseState<_AnimatedCardTransform> {
  Tween<double>? _scaleTween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _scaleTween = visitor(
      _scaleTween,
      widget.scale,
      (dynamic value) => Tween<double>(begin: value as double),
    ) as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    final currentScale = _scaleTween?.evaluate(animation) ?? widget.scale;
    return Transform.scale(
      scale: currentScale,
      alignment: Alignment.bottomCenter,
      child: AnimatedOpacity(
        duration: context.motion(const Duration(milliseconds: 120)),
        curve: context.motionCurve(PulsrMotion.enter),
        opacity: widget.opacity.clamp(0.0, 1.0),
        child: widget.child,
      ),
    );
  }
}
