import 'dart:async';
import 'dart:collection';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/bloc/base_cubit.dart';
import '../../../core/constants/prefs_keys.dart';
import '../../../core/errors/error_message_resolver.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/responsive/layout_delegate.dart';
import '../../../core/responsive/pulsr_hinge_gap.dart';
import '../../../core/responsive/pulsr_responsive_tokens.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/services/settings_cache.dart';
import '../../../core/services/system_ui_controller.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/a11y_live_announcer.dart';
import '../../../core/widgets/gesture_hint_overlay.dart';
import '../../../core/widgets/pulsr_dock_tracker.dart';
import '../../../core/widgets/pulsr_error_boundary.dart';
import '../../../core/widgets/pulsr_modal_tracker.dart';
import '../../../core/widgets/pulsr_toast.dart';
import '../../player/cubit/player_cubit.dart';
import '../../player/cubit/player_state.dart';
import '../../player/presentation/widgets/tablet_player_bar.dart';
import '../../settings/presentation/widgets/settings_picker_sheets.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import 'widgets/branch_scroll_bus.dart';
import 'widgets/dock_style_controller.dart';
import 'widgets/landscape_sidebar.dart';
import 'widgets/player_shortcut_scope.dart';
import 'widgets/stacked_bottom_dock.dart';
import 'widgets/tablet_side_inspector.dart';

import '../../../core/utils/pulsr_haptics.dart';

class AppShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;
  const AppShell({super.key, required this.navigationShell});

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> with WidgetsBindingObserver {
  bool _isSideInspectorOpen = false;
  bool? _isSidebarExtended;
  String? _loadedSidebarDeviceClass;
  // FIX-H9: Cap tab history at 50 entries with O(1) ListQueue trimming
  static const int _maxTabHistory = 50;
  final ListQueue<int> _tabHistory = ListQueue<int>()..add(0);
  int _lastNavMs = 0;
  int _lastPopMs = 0;
  final GlobalKey _branchShellKey =
      GlobalKey(debugLabel: 'app_shell_active_branch');
  final Stopwatch _backPressStopwatch = Stopwatch();
  StreamSubscription<UiEffect>? _downloadEffectsSub;

  @visibleForTesting
  Stopwatch get backPressStopwatch => _backPressStopwatch;

  void _onModalStateChanged() {
    if (mounted) {
      _syncSystemUiForOrientation();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PulsrModalTracker.isModalOpen.addListener(_onModalStateChanged);
    DockStyleController.load();
    _downloadEffectsSub =
        context.read<YtmDownloadCubit?>()?.effects.listen(_showDownloadEffect);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        maybeShowVersionGatedWhatsNew(context);
      }
    });
  }

  void _showDownloadEffect(UiEffect effect) {
    if (!mounted || effect is! ShowToastEffect) return;
    PulsrToast.show(
      context,
      message: effect.message,
      icon: Icons.error_outline_rounded,
      isError: true,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final deviceClassName = PulsrViewport.fromContext(context).deviceClass.name;
    if (_loadedSidebarDeviceClass != deviceClassName) {
      _loadedSidebarDeviceClass = deviceClassName;
      final key = PrefsKeys.sidebarExtendedKey(deviceClassName);
      _isSidebarExtended = SettingsCache().containsKey(key)
          ? SettingsCache().getBool(key)
          : null;
    }
    _syncSystemUiForOrientation();
  }

  void _syncSystemUiForOrientation([Orientation? orientation]) {
    final currentOrientation = orientation ?? MediaQuery.orientationOf(context);
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isModalOpen = PulsrModalTracker.isModalOpen.value;

    final shouldBeImmersive = currentOrientation == Orientation.landscape &&
        !isKeyboardOpen &&
        !isModalOpen;

    SystemUiController.instance
        .syncMode(owner: 'app_shell', immersive: shouldBeImmersive);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backPressStopwatch
      ..stop()
      ..reset();
    if (state == AppLifecycleState.resumed) {
      SystemUiController.instance.invalidate();
      _syncSystemUiForOrientation();
    }
  }

  @override
  void dispose() {
    _backPressStopwatch
      ..stop()
      ..reset();
    _downloadEffectsSub?.cancel();
    PulsrModalTracker.isModalOpen.removeListener(_onModalStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    SystemUiController.instance.releaseImmersive('app_shell');
    super.dispose();
  }

  void _onTapNav(int index) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastNavMs < 200) return;
    _lastNavMs = nowMs;
    _backPressStopwatch
      ..stop()
      ..reset();

    PulsrHaptics.selectionClick();
    final isSameTab = index == widget.navigationShell.currentIndex;

    if (!isSameTab && (_tabHistory.isEmpty || _tabHistory.last != index)) {
      _tabHistory.addLast(index);
      while (_tabHistory.length > _maxTabHistory) {
        _tabHistory.removeFirst();
      }
    }
    try {
      widget.navigationShell.goBranch(
        index,
        initialLocation: isSameTab,
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to navigate to branch $index',
          error: e, stackTrace: st, category: 'Shell');
      try {
        widget.navigationShell.goBranch(0);
      } catch (fallbackError, fallbackSt) {
        ErrorLogger.log('Fallback navigation to Home branch failed',
            error: fallbackError, stackTrace: fallbackSt, category: 'Shell');
      }
    }
    if (isSameTab && mounted) {
      BranchScrollBus.instance.scrollActiveBranchToTop(
        branchIndex: index,
        branchContext: _branchShellKey.currentContext,
        primaryFallback: PrimaryScrollController.maybeOf(context),
        reduceMotion: !context.motionEnabled,
        duration: context.motionMs(260),
        curve: context.motionCurve(Curves.easeOutCubic),
      );
    }
  }

  void _openNowPlaying(BuildContext context) {
    context.pushDebounced('/now-playing');
  }

  @visibleForTesting
  Future<void> handlePop({
    bool didPop = false,
    bool? isInspectorOpenOverride,
    bool ignoreThrottle = false,
  }) async {
    if (didPop) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (!ignoreThrottle && nowMs - _lastPopMs < 200) return;
    _lastPopMs = nowMs;

    // 1. If any dialog, bottom sheet, or modal route is open on the root navigator, pop it first:
    final rootNav = rootNavigatorKey.currentState;
    if (PulsrModalTracker.isModalOpen.value &&
        rootNav != null &&
        rootNav.canPop()) {
      _backPressStopwatch
        ..stop()
        ..reset();
      await rootNav.maybePop();
      return;
    }
    if (rootNav != null && rootNav.canPop()) {
      _backPressStopwatch
        ..stop()
        ..reset();
      await rootNav.maybePop();
      return;
    }

    // 2. If side inspector is open in landscape mode, close it first:
    final inspectorOpen = isInspectorOpenOverride ??
        (PulsrLayoutDelegate.of(context).showSideInspector &&
            _isSideInspectorOpen);
    if (inspectorOpen) {
      _backPressStopwatch
        ..stop()
        ..reset();
      setState(() => _isSideInspectorOpen = false);
      return;
    }

    // 2.5. Let the active branch consume intra-screen back (e.g. Settings
    // category tab -> "All") before popping tab history.
    if (BranchScrollBus.instance
        .handleBranchBack(widget.navigationShell.currentIndex)) {
      _backPressStopwatch
        ..stop()
        ..reset();
      return;
    }

    // 3. Back navigation through tab history until Home:
    if (_tabHistory.length > 1) {
      _backPressStopwatch
        ..stop()
        ..reset();
      _tabHistory.removeLast();
      final prevIndex = _tabHistory.last;
      try {
        widget.navigationShell.goBranch(prevIndex);
      } catch (e, st) {
        ErrorLogger.log('Failed to navigate back to branch $prevIndex',
            error: e, stackTrace: st, category: 'Shell');
        try {
          widget.navigationShell.goBranch(0);
        } catch (fallbackError, fallbackSt) {
          ErrorLogger.log('Fallback back-navigation to Home branch failed',
              error: fallbackError, stackTrace: fallbackSt, category: 'Shell');
        }
      }
      setState(() {});
      return;
    }

    // 4. If not on the Home tab (0), go back to Home:
    if (widget.navigationShell.currentIndex != 0) {
      _backPressStopwatch
        ..stop()
        ..reset();
      _tabHistory.clear();
      _tabHistory.addLast(0);
      try {
        widget.navigationShell.goBranch(0);
      } catch (e, st) {
        ErrorLogger.log('Failed to return to Home branch',
            error: e, stackTrace: st, category: 'Shell');
      }
      setState(() {});
      return;
    }

    // 5. On Home tab: double back press to exit application safely
    if (!_backPressStopwatch.isRunning ||
        _backPressStopwatch.elapsed > const Duration(seconds: 3)) {
      _backPressStopwatch
        ..reset()
        ..start();
      PulsrToast.show(
        context,
        message: context.l10n.pressBackAgainToExit,
        icon: Icons.logout_rounded,
      );
      return;
    }

    _backPressStopwatch
      ..stop()
      ..reset();
    try {
      await SystemNavigator.pop();
    } finally {
      _backPressStopwatch
        ..stop()
        ..reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final layoutDelegate = PulsrLayoutDelegate.of(context);
    final useRail = layoutDelegate.showRail;
    final canShowInspector = layoutDelegate.showSideInspector;
    // Never keep the inspector "open" once the layout no longer supports it
    // (e.g. rotating a tablet to a compact phone layout).
    final inspectorOpen = canShowInspector && _isSideInspectorOpen;
    final extendedRail = _isSidebarExtended ?? layoutDelegate.railExpanded;

    return BlocListener<PlayerCubit, PlayerState>(
      listenWhen: (prev, curr) =>
          curr.errorMessage != null && curr.errorMessage != prev.errorMessage,
      listener: (context, state) {
        final message = state.errorMessage;
        if (message == null) return;
        PulsrToast.show(
          context,
          message: resolveUiErrorMessage(context, message),
          icon: Icons.error_outline_rounded,
          isError: true,
        );
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) => handlePop(
          didPop: didPop,
          isInspectorOpenOverride: inspectorOpen,
        ),
        child: PlayerShortcutScope.wrapPlayer(
          child: TickerMode(
            // Pause background tab and mini-player tickers while a full-screen
            // route (such as NowPlayingScreen, which is opaque: false) sits on top.
            enabled: ModalRoute.of(context)?.isCurrent ?? true,
            child: A11yLiveAnnouncer(
              child: _buildShellContent(
                context,
                layoutDelegate: layoutDelegate,
                useRail: useRail,
                canShowInspector: canShowInspector,
                inspectorOpen: inspectorOpen,
                extendedRail: extendedRail,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShellContent(
    BuildContext context, {
    required PulsrLayoutDelegate layoutDelegate,
    required bool useRail,
    required bool canShowInspector,
    required bool inspectorOpen,
    required bool extendedRail,
  }) {
    // Phone / Compact Layout (bottom dock)
    if (!useRail) {
      final p = context.palette;
      final bottomInset = MediaQuery.paddingOf(context).bottom;
      return Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: PulsrDockAware(
                // A build error in one branch must not take down the dock or
                // the mini player: the boundary keeps the rest of the shell
                // alive and offers a retry for the failed subtree.
                child: PulsrErrorBoundary(
                  category: 'Shell.branch',
                  child: KeyedSubtree(
                    key: _branchShellKey,
                    child: widget.navigationShell,
                  ),
                ),
              ),
            ),
            // Smooth bottom fade scrim behind the floating dock so scrolled
            // content never bleeds visibly beneath or between the floating bars.
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: ValueListenableBuilder<double>(
                    valueListenable: PulsrDockTracker.dockHeight,
                    builder: (context, dockHeight, _) {
                      final scrimHeight =
                          (dockHeight > 0 ? dockHeight : 76.0) +
                              bottomInset +
                              28.0;
                      return Container(
                        height: scrimHeight,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.35, 0.72, 1.0],
                            colors: [
                              p.bg.withValues(alpha: 0.0),
                              p.bg.withValues(alpha: 0.72),
                              p.bg.withValues(alpha: 0.96),
                              p.bg,
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: ValueListenableBuilder<DockStackMode>(
                valueListenable: DockStyleController.mode,
                builder: (context, dockMode, _) {
                  final dock = StackedBottomDock(
                    currentIndex: widget.navigationShell.currentIndex,
                    onTapNav: _onTapNav,
                    onOpenNowPlaying: () => _openNowPlaying(context),
                    mode: dockMode,
                    layoutMode: layoutDelegate.layoutMode,
                    onModeChanged: DockStyleController.set,
                  );
                  final dockDuration = context.motion(PulsrDurations.page);
                  if (dockDuration == Duration.zero) return dock;
                  return AnimatedSize(
                    // The first song used to swap the whole dock subtree in a
                    // single frame — the one un-animated transition in a player
                    // where every later track change is choreographed. Growing
                    // the surface (and clipping the child) makes the mini player
                    // slide into existence instead of hard-cutting.
                    duration: dockDuration,
                    curve: context.motionCurve(PulsrMotion.enter),
                    alignment: AlignmentDirectional.bottomCenter,
                    child: dock,
                  );
                },
              ),
            ),
            // One-time education for the dock styles.
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: BlocBuilder<PlayerCubit, PlayerState>(
                buildWhen: (prev, curr) =>
                    (prev.currentSong != null) != (curr.currentSong != null),
                builder: (context, state) => state.currentSong == null
                    ? const SizedBox.shrink()
                    : GestureHintOverlay(
                        hintKey: 'dock_style',
                        message: context.l10n.dockStyleHint,
                        icon: Icons.vertical_align_bottom_rounded,
                        padding: const EdgeInsetsDirectional.only(
                          bottom: 132,
                          start: 16,
                          end: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
      );
    }

    // ── Tablet Layout (side rail + docked player bar) ──────────────────
    return Scaffold(
      body: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(
          children: [
            // Left Custom Aura Navigation Sidebar
            FocusTraversalOrder(
              order: const NumericFocusOrder(1.0),
              child: LandscapeSidebar(
                currentIndex: widget.navigationShell.currentIndex,
                onDestinationSelected: _onTapNav,
                isExtended: extendedRail,
                onToggleExtended: () {
                  final next = !extendedRail;
                  setState(() => _isSidebarExtended = next);
                  final deviceClassName = _loadedSidebarDeviceClass ??
                      PulsrViewport.fromContext(context).deviceClass.name;
                  SettingsCache().setBool(
                    PrefsKeys.sidebarExtendedKey(deviceClassName),
                    next,
                  );
                },
                onOpenNowPlaying: () => _openNowPlaying(context),
                onToggleSideInspector: canShowInspector
                    ? () => setState(
                        () => _isSideInspectorOpen = !_isSideInspectorOpen)
                    : null,
                isSideInspectorOpen: inspectorOpen,
                showNowPlayingTile: false,
              ),
            ),
            const PulsrHingeGap.horizontal(),

            // Main Content Area with Bottom Docked Player Bar
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                left: Directionality.of(context) == TextDirection.rtl,
                right: Directionality.of(context) != TextDirection.rtl,
                child: Stack(
                  children: [
                    // Upper Screen Row: Active Screen + Optional Side Inspector
                    Positioned.fill(
                      child: Row(
                        children: [
                          Expanded(
                            child: FocusTraversalOrder(
                              order: const NumericFocusOrder(2.0),
                              child: PulsrDockAware(
                                heightIncludesSafeArea: true,
                                child: PulsrErrorBoundary(
                                  category: 'Shell.branch',
                                  child: KeyedSubtree(
                                    key: _branchShellKey,
                                    child: widget.navigationShell,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: context.motionMs(260),
                            switchInCurve:
                                context.motionCurve(Curves.easeOutCubic),
                            switchOutCurve:
                                context.motionCurve(Curves.easeInCubic),
                            transitionBuilder: (child, animation) =>
                                SizeTransition(
                              sizeFactor: animation,
                              axis: Axis.horizontal,
                              alignment: AlignmentDirectional.centerStart,
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                            child: inspectorOpen
                                ? FocusTraversalOrder(
                                    key:
                                        const ValueKey('tablet_side_inspector'),
                                    order: const NumericFocusOrder(3.0),
                                    child: PulsrDockAware(
                                      heightIncludesSafeArea: true,
                                      child: TabletSideInspector(
                                        onClose: () => setState(
                                            () => _isSideInspectorOpen = false),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),

                    // Bottom Docked Tablet Player Bar
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(4.0),
                        child: TabletPlayerBar(
                          onOpenNowPlaying: () => _openNowPlaying(context),
                          onToggleSideInspector: canShowInspector
                              ? () => setState(() =>
                                  _isSideInspectorOpen = !_isSideInspectorOpen)
                              : null,
                          isInspectorOpen: inspectorOpen,
                        ),
                      ),
                    ),
                    if (canShowInspector)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 0,
                        child: GestureHintOverlay(
                          hintKey: 'tablet_split_view',
                          message: context.l10n.tabletSplitViewHint,
                          icon: Icons.view_sidebar_rounded,
                          padding: const EdgeInsetsDirectional.only(
                            bottom: 96,
                            start: 16,
                            end: 16,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
