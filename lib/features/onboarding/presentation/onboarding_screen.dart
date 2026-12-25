// lib/features/onboarding/presentation/onboarding_screen.dart
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/injection.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/services/sound_feedback_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/pulsr_haptics.dart';
import '../../../core/widgets/gestures_sheet.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_dialog.dart';
import '../../../core/widgets/pulsr_pressable.dart';
import '../../../core/widgets/pulsr_progress.dart';
import '../../../core/widgets/pulsr_segmented_control.dart';
import '../../../data/scanner/media_scanner_service.dart';
import '../../player/cubit/player_cubit.dart';
import '../../player/presentation/themes/player_theme.dart';
import '../../player/presentation/themes/theme_registry.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/cubit/settings_state.dart';
import '../../settings/presentation/widgets/audio_setup_wizard.dart';

part 'onboarding_steps_part.dart';
part 'onboarding_screen_widgets.dart';

class OnboardingScreen extends StatefulWidget {
  final MediaScannerService scannerService;

  const OnboardingScreen({super.key, required this.scannerService});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  StreamSubscription<ScanProgressUpdate>? _progressSub;
  int _currentPage = 0;
  bool _isLoading = false;
  bool _hasScanned = false;
  bool _notificationsGranted = false;
  bool _awaitingSettingsReturn = false;
  int _scannedTrackCount = 0;
  double? _scanProgress;

  /// Total interactive walkthrough steps:
  /// 0: Welcome + Storage/Notification Permissions with live scanned track counter
  /// 1: Interactive Experience Mode (Normal vs Professional) + top 4 Player Themes live preview
  /// 2: Optional 1-tap AudioSetupWizard launch or "Start Listening" primary action
  static const int _pageCount = 3;
  int get _lastPage => _pageCount - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindProgressStream();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingSettingsReturn) {
      _awaitingSettingsReturn = false;
      unawaited(_recheckStoragePermissionAfterSettings());
    }
  }

  Future<void> _recheckStoragePermissionAfterSettings() async {
    try {
      final granted = await widget.scannerService.checkPermission();
      if (granted && mounted && !_hasScanned && !_isLoading) {
        setState(() => _isLoading = true);
        try {
          await _scanLibrary();
        } finally {
          if (mounted) setState(() => _isLoading = false);
        }
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to re-check storage permission after returning from settings',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
    }
  }

  void _bindProgressStream() {
    try {
      final stream = widget.scannerService.detailedProgress;
      _progressSub = stream.listen((update) {
        if (!mounted) return;
        setState(() {
          _scannedTrackCount = update.scannedCount;
          _scanProgress = update.progress;
        });
      });
    } catch (_) {
      // Safe fallback when a mock scanner does not stub detailedProgress.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressSub?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  String _startListeningLabel(BuildContext context) =>
      context.l10n.onboardingStartListening;

  Widget _animateIfEnabled(
    BuildContext context,
    Widget child,
    Widget Function(Animate) effect,
  ) {
    if (!PulsrMotion.shouldAnimate(context)) return child;
    return effect(child.animate());
  }

  Future<void> _handleGrantAccess({bool completeOnSuccess = true}) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final granted = await widget.scannerService.requestPermission();
      if (!granted) {
        if (mounted) {
          await _handleDeniedStorageAccess(
            completeOnSuccess: completeOnSuccess,
          );
        }
        return;
      }

      if (!kIsWeb && Platform.isAndroid && mounted) {
        await _requestNotificationPermission();
      }

      await _scanLibrary();
      if (completeOnSuccess) {
        await _completeOnboarding();
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Onboarding permission grant flow failed',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(context.l10n.somethingWentWrong),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: context.l10n.skipAction,
                onPressed: completeOnSuccess ? _completeOnboarding : _nextPage,
              ),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleStartListening() async {
    if (_isLoading) return;
    if (_hasScanned) {
      await _completeOnboarding();
      return;
    }
    await _handleGrantAccess(completeOnSuccess: true);
  }

  Future<void> _requestNotificationPermission() async {
    final allow = await PulsrDialogHelper.showCustomDialog<bool>(
      context,
      builder: (ctx) => PulsrDialog(
        title: context.l10n.notificationPermissionTitle,
        icon: Icons.notifications_active_rounded,
        content: Text(context.l10n.notificationPermissionRationale),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.notificationPermissionNotNow),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.l10n.notificationPermissionAllow),
          ),
        ],
      ),
    );

    if (allow == true && mounted) {
      try {
        final status = await Permission.notification.request();
        if (status.isDenied || status.isPermanentlyDenied) {
          final messenger = mounted ? ScaffoldMessenger.of(context) : null;
          final msg = mounted ? context.l10n.onboardingNotificationDenied : '';
          await _setNotificationDeniedPref(true);
          if (mounted) setState(() => _notificationsGranted = false);
          if (mounted && messenger != null) {
            messenger
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  behavior: SnackBarBehavior.floating,
                  action: SnackBarAction(
                    label: context.l10n.openSettings,
                    onPressed: _openNotificationSettings,
                  ),
                ),
              );
          }
        } else if (status.isGranted) {
          await _setNotificationDeniedPref(false);
          if (mounted) setState(() => _notificationsGranted = true);
        }
      } catch (e, st) {
        final messenger = mounted ? ScaffoldMessenger.of(context) : null;
        final msg = mounted ? context.l10n.onboardingNotificationDenied : '';
        await _setNotificationDeniedPref(true);
        ErrorLogger.log(
          'Notification permission request failed',
          error: e,
          stackTrace: st,
          category: 'Onboarding',
        );
        if (mounted && messenger != null) {
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(msg),
                behavior: SnackBarBehavior.floating,
                action: SnackBarAction(
                  label: context.l10n.openSettings,
                  onPressed: _openNotificationSettings,
                ),
              ),
            );
        }
      }
    }
  }

  Future<void> _openNotificationSettings() async {
    await openAppSettings();
    try {
      final status = await Permission.notification.status;
      final denied = status.isDenied || status.isPermanentlyDenied;
      await _setNotificationDeniedPref(denied);
      if (mounted) {
        setState(() => _notificationsGranted = status.isGranted);
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to re-check notification permission',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
    }
  }

  Future<void> _setNotificationDeniedPref(bool denied) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notification_permission_denied', denied);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist notification permission flag',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
    }
  }

  Future<void> _scanLibrary() async {
    try {
      final count = await widget.scannerService.scanDeviceLibrary();
      if (mounted) {
        setState(() {
          _scannedTrackCount = count;
          _hasScanned = true;
          _scanProgress = 1.0;
        });
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Library scan failed during onboarding',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text(context.l10n.onboardingScanFailed)),
          );
      }
    }
  }

  Future<void> _handleDeniedStorageAccess({
    bool completeOnSuccess = true,
  }) async {
    final action = await PulsrDialogHelper.showCustomDialog<String>(
      context,
      builder: (ctx) => PulsrDialog(
        title: context.l10n.audioAccessRequired,
        icon: Icons.folder_shared_rounded,
        content: Text(context.l10n.onboardingPermissionRationale),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'limited'),
            child: Text(context.l10n.continueLimitedAccess),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'settings'),
            child: Text(context.l10n.openSettings),
          ),
        ],
      ),
    );

    if (action == 'limited') {
      if (completeOnSuccess) {
        await _completeOnboarding();
      } else {
        _nextPage();
      }
    } else if (action == 'settings') {
      _awaitingSettingsReturn = true;
      await openAppSettings();
    }
  }

  Future<void> _completeOnboarding() async {
    try {
      SoundFeedbackService.playSuccess(mirrorHaptics: true);
    } catch (e, st) {
      ErrorLogger.log(
        'SoundFeedbackService failed',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_completed', true);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to save onboarding_completed pref',
        error: e,
        stackTrace: st,
        category: 'Onboarding',
      );
    }
    if (mounted) {
      context.go('/');
    }
  }

  void _nextPage() {
    SoundFeedbackService.playClick(mirrorHaptics: true);
    if (_currentPage < _lastPage) {
      final target = _currentPage + 1;
      if (!PulsrMotion.shouldAnimate(context)) {
        _pageController.jumpToPage(target);
      } else {
        _pageController.nextPage(
          duration: context.motionMs(320),
          curve: context.motionCurve(Curves.easeInOut),
        );
      }
    }
  }

  void _previousPage() {
    SoundFeedbackService.playClick(mirrorHaptics: true);
    if (_currentPage > 0) {
      final target = _currentPage - 1;
      if (!PulsrMotion.shouldAnimate(context)) {
        _pageController.jumpToPage(target);
      } else {
        _pageController.previousPage(
          duration: context.motionMs(260),
          curve: context.motionCurve(Curves.easeInOut),
        );
      }
    }
  }

  void _jumpToPage(int index) {
    if (index == _currentPage) return;
    PulsrHaptics.selection();
    if (!PulsrMotion.shouldAnimate(context)) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: context.motionMs(320),
        curve: context.motionCurve(Curves.easeInOut),
      );
    }
  }

  void _skipToFinal() {
    SoundFeedbackService.playClick(mirrorHaptics: true);
    if (!PulsrMotion.shouldAnimate(context)) {
      _pageController.jumpToPage(_lastPage);
    } else {
      _pageController.animateToPage(
        _lastPage,
        duration: context.motionMs(400),
        curve: context.motionCurve(Curves.easeInOut),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isLandscape = context.isLandscape;
    final shouldAnimate = PulsrMotion.shouldAnimate(context);

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          PositionedDirectional(
            top: -120,
            start: 0,
            end: 0,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: shouldAnimate ? context.motionMs(320) : Duration.zero,
                height: 360,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      p.accent.withValues(alpha: p.isDark ? 0.14 : 0.10),
                      Colors.transparent,
                    ],
                    radius: 0.85,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // ---------- Top Bar with Brand, Step Pill & Skip ----------
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                        maxWidth: PulsrLayoutMetrics.compactDialogMaxWidth),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: isLandscape ? AppSpacing.xxs : AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s10,
                              vertical: AppSpacing.xxs,
                            ),
                            decoration: BoxDecoration(
                              color: p.accent.withValues(alpha: 0.12),
                              borderRadius: AppRadii.r10All,
                              border: Border.all(
                                color: p.accent.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.graphic_eq_rounded,
                                  size: 16,
                                  color: p.accent,
                                ),
                                const SizedBox(width: AppSpacing.xxs),
                                Text(
                                  'PULSR',
                                  style: TextStyle(
                                    fontSize: AppFontSize.label,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: AppTracking.widest,
                                    color: p.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Semantics(
                            liveRegion: true,
                            label: context.l10n.onboardingPageIndicator(
                              _currentPage + 1,
                              _pageCount,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: AppSpacing.s2,
                              ),
                              decoration: BoxDecoration(
                                color: p.surfaceContainer,
                                borderRadius: AppRadii.r8All,
                                border: Border.all(color: p.hairline),
                              ),
                              child: Text(
                                '${_currentPage + 1} / $_pageCount',
                                style: TextStyle(
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w700,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: _currentPage < _lastPage
                                  ? TextButton(
                                      onPressed: _skipToFinal,
                                      style: TextButton.styleFrom(
                                        foregroundColor: p.textSecondary,
                                        minimumSize: const Size(
                                          AppSpacing.minTouchTarget,
                                          AppSpacing.minTouchTarget,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadii.r10All,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              context.l10n.skipAction,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: AppFontSize.label,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.xxs),
                                          Icon(
                                            Directionality.of(context) ==
                                                    TextDirection.rtl
                                                ? Icons
                                                    .keyboard_double_arrow_left_rounded
                                                : Icons
                                                    .keyboard_double_arrow_right_rounded,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox(
                                      height: AppSpacing.minTouchTarget,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // ---------- 3-Step Interactive PageView ----------
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                    },
                    children: [
                      _buildStep1(context),
                      _buildStep2(context),
                      _buildStep3(context),
                    ],
                  ),
                ),

                // ---------- Bottom Navigation & Page Indicators ----------
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                        maxWidth: PulsrLayoutMetrics.compactDialogMaxWidth),
                    child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.s28,
                        AppSpacing.xxs,
                        AppSpacing.s28,
                        isLandscape ? AppSpacing.xs : AppSpacing.md,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_pageCount, (index) {
                              final isActive = index == _currentPage;
                              return Semantics(
                                button: true,
                                selected: isActive,
                                label: context.l10n.onboardingPageIndicator(
                                  index + 1,
                                  _pageCount,
                                ),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _jumpToPage(index),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: AppSpacing.minTouchTarget,
                                      minHeight: AppSpacing.minTouchTarget,
                                    ),
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: shouldAnimate
                                            ? context.motionMs(260)
                                            : Duration.zero,
                                        curve: context
                                            .motionCurve(PulsrMotion.enter),
                                        height: isLandscape ? 6 : 8,
                                        width: isActive
                                            ? (isLandscape ? 24 : 30)
                                            : (isLandscape ? 8 : 10),
                                        decoration: BoxDecoration(
                                          color: isActive
                                              ? p.accent
                                              : p.hairline
                                                  .withValues(alpha: 0.8),
                                          borderRadius: AppRadii.r4All,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          SizedBox(
                            height:
                                isLandscape ? AppSpacing.xxs : AppSpacing.xs,
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: AppSpacing.minTouchTarget,
                            ),
                            child: Row(
                              children: [
                                if (_currentPage > 0) ...[
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border.all(color: p.hairline),
                                      borderRadius: AppRadii.r16All,
                                    ),
                                    child: IgnorePointer(
                                      ignoring: _isLoading,
                                      child: Opacity(
                                        opacity: _isLoading ? 0.38 : 1.0,
                                        child: PulsrBackButton(
                                          onPressed: _previousPage,
                                          size: 20,
                                          tooltip: context.l10n.previous,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                ],
                                Expanded(
                                  child: _currentPage == _lastPage
                                      ? FilledButton(
                                          key: const ValueKey(
                                              'onboarding_start_listening_btn'),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: p.accent,
                                            foregroundColor: p.onAccent,
                                            minimumSize: const Size.fromHeight(
                                              AppSpacing.minTouchTarget,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.md,
                                              vertical: AppSpacing.xs,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: AppRadii.r16All,
                                            ),
                                            elevation: 2,
                                          ),
                                          onPressed: _isLoading
                                              ? null
                                              : _handleStartListening,
                                          child: _isLoading
                                              ? PulsrProgressBar.circular(
                                                  size: 22,
                                                  strokeWidth: 2.5,
                                                  color: p.onAccent,
                                                )
                                              : Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons.play_arrow_rounded,
                                                      size: 22,
                                                    ),
                                                    const SizedBox(
                                                      width: AppSpacing.xs,
                                                    ),
                                                    Flexible(
                                                      child: Text(
                                                        _startListeningLabel(
                                                            context),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: AppFontSize
                                                              .bodyLarge,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        )
                                      : FilledButton.tonal(
                                          key: const ValueKey(
                                              'onboarding_next_btn'),
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                p.surfaceContainerHigh,
                                            foregroundColor: p.textPrimary,
                                            minimumSize: const Size.fromHeight(
                                              AppSpacing.minTouchTarget,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.md,
                                              vertical: AppSpacing.xs,
                                            ),
                                            side: BorderSide(
                                              color: p.hairline,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: AppRadii.r16All,
                                            ),
                                          ),
                                          onPressed: _nextPage,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  context.l10n.next,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize:
                                                        AppFontSize.bodyLarge,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(
                                                width: AppSpacing.xs,
                                              ),
                                              Icon(
                                                Icons.adaptive
                                                    .arrow_forward_rounded,
                                                size: 20,
                                                color: p.accent,
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}
