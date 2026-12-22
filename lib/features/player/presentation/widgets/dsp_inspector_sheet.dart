// lib/features/player/presentation/widgets/dsp_inspector_sheet.dart
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/utils/l10n_extensions.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/audio_feature_info.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/telemetry/dsp_reliability_tracker.dart';
import '../../../../data/audio/audio_effects_channel.dart';
import '../../../../data/audio/equalizer_manager.dart';
import '../../../../data/audio/live_output_verdict.dart';
import '../../../../data/audio/audio_handler.dart';
import '../../../../data/audio/dsd_decoder_helper.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/services/usb_exclusive_service.dart';
import '../../../../domain/models/dsp_battery_estimate.dart';
import '../../../settings/cubit/settings_state.dart';
import '../../../../domain/models/audio_output_info.dart';
import '../../../../domain/services/output_path_verdict.dart';
import '../../../../domain/models/dsp_debug_report.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../cubit/player_cubit.dart';

import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'engine_telemetry_panel.dart';
import 'custody_certificate_card.dart';
import 'sync_diagnostics_sheet.dart';
import '../../../../core/utils/error_logger.dart';

part 'dsp_inspector_sheet_widgets.dart';

class DspInspectorSheet extends StatefulWidget {
  const DspInspectorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: false,
      builder: (_) => const DspInspectorSheet(),
    );
  }

  /// Redacts absolute device file paths before exporting for privacy (S2).
  @visibleForTesting
  static String sanitizeReport(String raw) {
    return raw
        .replaceAll(
            RegExp(r'(/data/user/\d+/[^"\s\\]+)'), '[REDACTED_APP_PATH]')
        .replaceAll(RegExp(r'(/storage/emulated/\d+/[^"\s\\]+)'),
            '[REDACTED_STORAGE_PATH]')
        .replaceAll(RegExp(r'([A-Za-z]:\\[^"\s]+)'), '[REDACTED_LOCAL_PATH]');
  }

  @override
  State<DspInspectorSheet> createState() => _DspInspectorSheetState();
}

class _DspInspectorSheetState extends State<DspInspectorSheet>
    with WidgetsBindingObserver {
  DspDebugReport? _report;
  String? _loadError;
  bool _isLoading = true;
  bool _isResyncing = false;
  int _pipelineLatencyFrames = 0;
  // Live gain reduction, dB. Shown only when non-zero: an idle limiter is not
  // information, and a chip that always reads 0.0 teaches people to ignore it.
  double _limiterGrDb = 0;
  double _dynEqGrDb = 0;
  double _multibandGrDb = 0;
  DspBatteryEstimate? _batteryEstimate;
  Timer? _autoRefreshTimer;
  bool _refreshInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshReport();
    _startTimer();
  }

  void _startTimer() {
    _autoRefreshTimer?.cancel();
    // Poll every 1.5 seconds while open to show live updates when toggles change
    _autoRefreshTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (mounted) _refreshReport(silent: true);
    });
  }

  void _stopTimer() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      _refreshReport(silent: true);
    } else {
      _stopTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer();
    super.dispose();
  }

  Future<void> _refreshReport({bool silent = false}) async {
    // The 1.5s timer and the manual refresh button can overlap while a slow
    // platform call is in flight. Serialize them so a late response cannot
    // overwrite a newer report or latency sample (same reasoning as the
    // telemetry cubit's in-flight guard).
    if (_refreshInFlight) return;
    _refreshInFlight = true;
    try {
      if (!silent) {
        setState(() => _isLoading = true);
      }
      final channel = AudioEffectsChannel();
      String? reportError;
      final results = await Future.wait<Object?>([
        channel.getDspDebugReport().catchError((Object e, StackTrace _) {
          reportError = e.toString();
          return null;
        }),
        channel.getPipelineLatencyFrames().catchError((_, __) => 0),
        channel.getLimiterGrDb().catchError((_, __) => 0.0),
        channel.getDynEqGrDb().catchError((_, __) => 0.0),
        channel.getMultibandGrDb().catchError((_, __) => 0.0),
        channel
            .getDspBatteryEstimate()
            .catchError((_, __) => const DspBatteryEstimate()),
      ]);
      // getDspDebugReport() is nullable (non-Android / platform failure);
      // casting it to non-null used to throw and discard the latency sample
      // too, leaving the sheet on stale data with no indication.
      final report = results[0] as DspDebugReport?;
      final latencyFrames = results[1] as int? ?? 0;
      if (mounted) {
        setState(() {
          if (report != null) {
            _report = report;
            _loadError = null;
          } else {
            _loadError = reportError ?? 'DSP telemetry unavailable';
          }
          _pipelineLatencyFrames = latencyFrames;
          _limiterGrDb = results[2] as double? ?? 0;
          _dynEqGrDb = results[3] as double? ?? 0;
          _multibandGrDb = results[4] as double? ?? 0;
          _batteryEstimate = results[5] as DspBatteryEstimate?;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString();
          _isLoading = false;
        });
      }
    } finally {
      _refreshInFlight = false;
    }
  }

  Future<void> _resyncDsp(BuildContext context) async {
    if (_isResyncing) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final errorColor = Theme.of(context).colorScheme.error;
    setState(() => _isResyncing = true);
    try {
      if (getIt.isRegistered<EqualizerManager>()) {
        await getIt<EqualizerManager>().resyncActiveEffects();
      } else {
        // Fall back to the live output rate instead of assuming 44.1 kHz:
        // resyncing filter coefficients at the wrong rate shifts the response.
        var fallbackRate = 44100.0;
        try {
          final rate = context
                  .read<SettingsCubit>()
                  .state
                  .currentOutputDevice
                  ?.sampleRate ??
              0;
          if (rate > 0) fallbackRate = rate.toDouble();
        } catch (e, st) {
      ErrorLogger.logSwallowed('_DspInspectorSheetState._resyncDsp', e, st);
    }
        await AudioEffectsChannel().resyncForTrack(fallbackRate);
      }
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.dspResyncSuccess),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.dspResyncFailure(e.toString())),
            backgroundColor: errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResyncing = false);
        await _refreshReport(silent: true);
      }
    }
  }

  String exportReportForShare() {
    final raw = _report?.toFormattedJson() ?? '{}';
    // S2: Redact absolute device file paths before exporting for privacy
    return DspInspectorSheet.sanitizeReport(raw);
  }

  Future<void> _shareReport() async {
    if (_report == null) return;
    final jsonText = exportReportForShare();
    await SharePlus.instance.share(ShareParams(text: jsonText));
  }

  Future<void> _copyReportToClipboard(BuildContext context) async {
    if (_report == null) return;
    // Share and clipboard must expose the same privacy-redacted payload;
    // copying the raw report leaked absolute paths that share redacts.
    final jsonText = exportReportForShare();
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.dspReportCopied),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isEqEnabled =
        context.select<PlayerCubit, bool>((c) => c.state.isEqEnabled);
    final isDspActive =
        context.select<PlayerCubit, bool>((c) => c.state.isDspActive);
    final audioSessionId =
        context.select<PlayerCubit, int?>((c) => c.state.audioSessionId);
    final currentOutputDevice = context.select<SettingsCubit, AudioOutputInfo?>(
        (c) => c.state.currentOutputDevice);

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Adaptive.sheetConstraints(context).maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Material(
          color: p.surface,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(AppRadii.r28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                // Top Handle
                const SizedBox(height: AppSpacing.sm),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.hairline,
                      borderRadius: AppRadii.r2All,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Header
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.15),
                          borderRadius: AppRadii.r10All,
                        ),
                        child: Icon(Icons.sensors_rounded,
                            color: p.accent, size: 20),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.dspInspector,
                              style: TextStyle(
                                fontSize: AppFontSize.bodyLarge,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              context.l10n.dspInspectorDesc,
                              style: TextStyle(
                                fontSize: AppFontSize.label,
                                color: p.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget),
                        tooltip: context.l10n.dspCopyJsonReport,
                        icon: Icon(
                          Icons.copy_rounded,
                          color: _report == null
                              ? p.textSecondary.withValues(alpha: 0.38)
                              : p.accent,
                          size: 20,
                        ),
                        onPressed: _report == null
                            ? null
                            : () => _copyReportToClipboard(context),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget),
                        tooltip: context.l10n.share,
                        icon: Icon(
                          Icons.share_rounded,
                          color: _report == null
                              ? p.textSecondary.withValues(alpha: 0.38)
                              : p.accent,
                          size: 20,
                        ),
                        onPressed:
                            _report == null ? null : () => _shareReport(),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget),
                        tooltip: context.l10n.latencySyncDiagnostics,
                        icon:
                            Icon(Icons.sync_rounded, color: p.accent, size: 20),
                        onPressed: () => SyncDiagnosticsSheet.show(context),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget),
                        tooltip: context.l10n.dspRefreshStatus,
                        icon: Icon(Icons.refresh_rounded,
                            color: p.accent, size: 20),
                        onPressed: () => _refreshReport(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Divider(height: 1, color: p.hairline),

                // Content
                Expanded(
                  child: _isLoading && _report == null
                      ? const SingleChildScrollView(
                          padding: EdgeInsetsDirectional.fromSTEB(
                              AppSpacing.s18,
                              AppSpacing.s14,
                              AppSpacing.s18,
                              AppSpacing.s28),
                          child: SkeletonShimmer(
                            child: Column(
                              children: [
                                SkeletonBox(height: 188, radius: AppRadii.r16),
                                SizedBox(height: AppSpacing.sm),
                                SkeletonBox(height: 96, radius: AppRadii.r16),
                                SizedBox(height: AppSpacing.md),
                                SkeletonBox(height: 72, radius: AppRadii.r12),
                                SizedBox(height: AppSpacing.xs),
                                SkeletonBox(height: 72, radius: AppRadii.r12),
                              ],
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                              AppSpacing.s18,
                              AppSpacing.s14,
                              AppSpacing.s18,
                              AppSpacing.s28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_loadError != null) ...[
                                Container(
                                  margin: const EdgeInsets.only(
                                      bottom: AppSpacing.sm),
                                  padding:
                                      const EdgeInsets.all(AppSpacing.s12),
                                  decoration: BoxDecoration(
                                    color: p.warning.withValues(alpha: 0.12),
                                    borderRadius: AppRadii.r12All,
                                    border: Border.all(
                                      color: p.warning.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline_rounded,
                                        size: 18,
                                        color: p.warning,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _report == null
                                                  ? 'Unable to load DSP telemetry'
                                                  : 'DSP telemetry degraded (showing last snapshot)',
                                              style: TextStyle(
                                                fontSize: AppFontSize.label,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary,
                                              ),
                                            ),
                                            Text(
                                              _loadError!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: AppFontSize.caption,
                                                color: p.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => _refreshReport(),
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              // Master Engine Banner
                              _buildMasterEngineCard(
                                p: p,
                                isEqEnabled: isEqEnabled,
                                isDspActive: isDspActive,
                                audioSessionId: audioSessionId,
                                currentOutputDevice: currentOutputDevice,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const EngineTelemetryPanel(initialExpanded: true),
                              const SizedBox(height: AppSpacing.md),
                              _buildReliabilityCard(p),
                              const SizedBox(height: AppSpacing.md),
                              const CustodyCertificateCard(),
                              const SizedBox(height: AppSpacing.md),
                              _buildAbxEntry(p),
                              const SizedBox(height: AppSpacing.md),

                              // Active Effects Summary Header
                              Row(
                                children: [
                                  Text(
                                    context.l10n.activeAudioStages,
                                    style: TextStyle(
                                      fontSize: AppFontSize.caption,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: AppTracking.wide,
                                      color: p.accent,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.xs,
                                        vertical: AppSpacing.s2),
                                    decoration: BoxDecoration(
                                      color: (_report?.activeEffectNames
                                                  .isNotEmpty ==
                                              true)
                                          ? AppColors.studioGreen
                                              .withValues(alpha: 0.15)
                                          : p.surfaceContainerHigh,
                                      borderRadius: AppRadii.r6All,
                                    ),
                                    child: Text(
                                      context.l10n.dspActiveEffectsCount(
                                          _report?.activeEffectNames.length ??
                                              0),
                                      style: TextStyle(
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w800,
                                        color: (_report?.activeEffectNames
                                                    .isNotEmpty ==
                                                true)
                                            ? AppColors.studioGreen
                                            : p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.s10),

                              // List of DSP stages
                              if (_report != null && _report!.stages.isNotEmpty)
                                ..._report!.stages.map(
                                  (stage) => _buildStageCard(stage, p),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: p.surfaceContainer,
                                    borderRadius: AppRadii.r12All,
                                    border: Border.all(color: p.hairline),
                                  ),
                                  child: Center(
                                    child: Text(
                                      context.l10n.noDspStages,
                                      style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: AppFontSize.label),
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
        ),
      ),
    );
  }

  void _setState(VoidCallback fn) => setState(fn);
}
