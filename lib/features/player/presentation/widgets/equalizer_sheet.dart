import '../../../../core/widgets/throttled_slider.dart';
// lib/features/player/presentation/widgets/equalizer_sheet.dart
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../../core/services/coach_mark_service.dart';
import '../../../../core/errors/error_message_resolver.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../data/audio/headphone_profiles_repository.dart';
import '../../../../data/audio/dsd_decoder_helper.dart';
import '../../../../domain/models/audio_effects_config.dart';
import '../../../../domain/models/eq_preset.dart';
import '../../../../domain/models/headphone_profile.dart';
import '../../../../domain/models/reverb_preset.dart';
import '../../../../domain/models/audio_output_info.dart';
import '../../cubit/player_cubit.dart';
import '../../cubit/player_state.dart';
import 'dart:async';

import '../../../../core/widgets/pulsr_toast.dart';
import '../../../../data/audio/audio_effects_channel.dart';
import '../../../../data/audio/equalizer_manager.dart';
import 'eq_curve_visualizer.dart';
import 'eq_sheet_math.dart';
import 'autoeq_search_sheet.dart';
import 'compressor_limiter_sheet.dart';
import 'dsp_inspector_sheet.dart';
import 'viper_ddc_sheet.dart';
import 'arbitrary_eq_sheet.dart';
import 'live_prog_sheet.dart';
import 'audio_quality_sheet.dart';
import 'channel_manager_sheet.dart';
import 'multichannel_bass_card.dart';
import 'hrtf_binaural_card.dart';
import '../../../../core/di/injection.dart';
import '../../cubit/controllers/dsp_slice_descriptors.dart';
import '../../../../core/constants/audio_feature_info.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../settings/cubit/settings_state.dart';
import '../../../settings/presentation/widgets/room_correction_sheet.dart';
import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../../core/widgets/pulsr_dialog.dart';
import '../../../../core/widgets/pulsr_pill_tab_bar.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import '../../../../core/utils/pulsr_haptics.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/constants/app_colors.dart';

part 'eq_sheet_shell.dart';
part 'eq_band_slider_column.dart';
part 'eq_preset_carousel.dart';
part 'eq_advanced_controls.dart';
part 'eq_ab_compare_bar.dart';
part 'eq/eq_shell_header.dart';
part 'eq/eq_device_profile_bar.dart';
part 'eq/eq_quick_sound_view.dart';
part 'eq/eq_macro_tone_sliders.dart';
part 'eq/eq_pro_rack_view.dart';
part 'eq/eq_parametric_tab.dart';
part 'eq/eq_parametric_toolbar.dart';
part 'eq/eq_gain_staging_cards.dart';
part 'eq/eq_boost_cards.dart';
part 'eq/eq_autoeq_viper_tab.dart';
part 'eq/eq_spatial_hrtf_tab.dart';
part 'eq/eq_spatial_cards.dart';
part 'eq/eq_balance_reverb_cards.dart';
part 'eq/eq_dynamics_saturation_tab.dart';
part 'eq/eq_dynamics_cards.dart';
part 'eq/eq_loudness_dither_cards.dart';
part 'eq/eq_dynamic_eq_card.dart';

// Rebuild gate for the whole DSP sheet (F-01 / C-01 / H2).
//
// Table-driven DspSlice rebuild gate (one source of truth).
// Position/tick changes and eqPreset gains-only slider drag frames are ignored,
// but any other DSP change triggers rebuild (F-10/B4).
bool dspSheetRebuildGate(PlayerState a, PlayerState b) {
  if (identical(a, b)) return false;
  if (a.errorMessage != b.errorMessage) return true;
  if (a.currentSong?.id != b.currentSong?.id) return true;
  final x = a.dsp;
  final y = b.dsp;
  if (identical(x, y)) return false;
  for (final field in dspSliceFields) {
    if (field.name == 'eqPreset') {
      if (!_eqPresetRebuildEquals(x.eqPreset, y.eqPreset)) return true;
      continue;
    }
    if (!field.valuesEqual(x, y)) {
      return true;
    }
  }
  return false;
}

bool _eqPresetRebuildEquals(EqPreset x, EqPreset y) {
  if (identical(x, y)) return true;
  // AUDIT-FIX (P0-8): compare band count so 10 <-> 32/64 switches rebuild
  // the sheet even when preset name and metadata match, while continuing to
  // ignore per-band gain value churn during slider drags (F-10).
  return x.name == y.name &&
      x.bassBoost == y.bassBoost &&
      x.gains.length == y.gains.length &&
      listEquals(x.customFrequencies, y.customFrequencies) &&
      listEquals(x.qFactors, y.qFactors) &&
      mapEquals(x.bandsMap, y.bandsMap);
}

class EqualizerSheet extends StatefulWidget {
  final HeadphoneProfilesRepository? headphoneRepo;
  const EqualizerSheet({super.key, this.headphoneRepo});

  /// Test-only override for the host gate. `Platform.isAndroid` cannot be
  /// injected in a widget test; setting this to `true` mounts the real Android
  /// 3-tab shell so its layout and controls are covered.
  @visibleForTesting
  static bool? debugForceAndroidSurface;

  static Future<void> show(BuildContext context) {
    return PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: false,
      builder: (_) => const EqualizerSheet(),
    );
  }

  @override
  State<EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<EqualizerSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  late final HeadphoneProfilesRepository _headphoneRepo;

  StreamSubscription<int>? _degradedSessionSub;
  bool _degradeSnackQueued = false;

  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isLoadingProfiles = true;
  bool _fallbackAbComparing = false;
  Timer? _crossfeedAuditionTimer;
  bool? _crossfeedPreAuditionEnabled;
  ComparisonSlot _fallbackComparisonSlot = ComparisonSlot.slotA;
  bool? _isStudioModeOverride;
  Timer? _preampDebounce;
  double? _preampPreview;
  int? _lastMacroHapticStep;

  /// F-35: per-band solo/mute are push-to-native only (the engine exposes no
  /// getter), so the sheet owns the transient UI state. Cleared on a band-count
  /// switch because the indices then refer to a different frequency plan.
  final Set<int> _mutedBands = <int>{};
  final Set<int> _soloedBands = <int>{};
  final ValueNotifier<int?> _activeDraggedBandIndex = ValueNotifier<int?>(null);
  bool _autoPreampFallback = false;

  bool get _autoPreampEnabled {
    final manager = _cachedEqualizerManager;
    if (manager != null) return manager.autoPreampEnabled;
    return _autoPreampFallback;
  }

  set _autoPreampEnabled(bool value) {
    _autoPreampFallback = value;
    final manager = _cachedEqualizerManager;
    if (manager != null) {
      unawaited(manager.setAutoPreampEnabled(value));
    }
  }

  bool get _effectiveIsAbComparing {
    final manager = _cachedEqualizerManager;
    if (manager != null) return manager.isAbComparisonActive;
    return _fallbackAbComparing;
  }

  ComparisonSlot get _effectiveComparisonSlot {
    final manager = _cachedEqualizerManager;
    if (manager != null) return manager.activeComparisonSlot;
    return _fallbackComparisonSlot;
  }

  EqualizerManager? _cachedEqualizerManager;

  @override
  void initState() {
    super.initState();
    _headphoneRepo = widget.headphoneRepo ??
        (getIt.isRegistered<HeadphoneProfilesRepository>()
            ? getIt<HeadphoneProfilesRepository>()
            : HeadphoneProfilesRepository());
    try {
      _cachedEqualizerManager = getIt.isRegistered<EqualizerManager>()
          ? getIt<EqualizerManager>()
          : null;
    } catch (_) {
      _cachedEqualizerManager = null;
    }
    _tabController = TabController(length: 4, vsync: this);
    try {
      _fallbackComparisonSlot =
          _cachedEqualizerManager?.activeComparisonSlot ?? ComparisonSlot.slotA;
    } catch (e, st) {
      _fallbackComparisonSlot = ComparisonSlot.slotA;
      ErrorLogger.log('Failed to read active EQ comparison slot',
          error: e, stackTrace: st, category: 'EqualizerSheet');
    }
    try {
      _autoPreampFallback =
          _cachedEqualizerManager?.autoPreampEnabled ?? false;
    } catch (e, st) {
      _autoPreampFallback = false;
      ErrorLogger.log('Failed to read auto-preamp state',
          error: e, stackTrace: st, category: 'EqualizerSheet');
    }
    _loadHeadphoneProfiles();
    _listenForDspAutoDegrade();
    final effectsChannel = AudioEffectsChannel();
    effectsChannel.hasPcmDspPathNotifier.addListener(_onNativeDspPathChanged);
    if (!effectsChannel.hasPcmDspPath) {
      unawaited(effectsChannel.refreshProcessingCapabilities());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        CoachMarkService.maybeShowDspExplainer(context);
      }
    });
  }

  void _onNativeDspPathChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    // Leaving the sheet mid-comparison would otherwise strand the manager's
    // A/B latch: the next sheet open would snap its "original" to the flat
    // preview instead of the user's real curve.
    if (_effectiveIsAbComparing) {
      _fallbackAbComparing = false;
      final manager = _cachedEqualizerManager;
      if (manager != null) {
        unawaited(manager.endAbComparison());
      }
    }
    _crossfeedAuditionTimer?.cancel();
    _crossfeedAuditionTimer = null;
    _crossfeedPreAuditionEnabled = null;
    _preampDebounce?.cancel();
    _preampDebounce = null;
    AudioEffectsChannel()
        .hasPcmDspPathNotifier
        .removeListener(_onNativeDspPathChanged);
    _degradedSessionSub?.cancel();
    _activeDraggedBandIndex.dispose();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // AUDIT-FIX: Guard setState against calls after widget disposal
  void _setStateSafe(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (!(EqualizerSheet.debugForceAndroidSurface ?? Platform.isAndroid)) {
      return Material(
        color: p.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadii.r24)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.s20, AppSpacing.md, AppSpacing.s20, AppSpacing.xl),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                const SizedBox(height: AppSpacing.xl),
                Icon(Icons.equalizer_rounded, color: p.textTertiary, size: 48),
                const SizedBox(height: AppSpacing.md),
                Text(
                  context.l10n.hwFxUnavailable,
                  style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  context.l10n.hwFxDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: p.textSecondary, fontSize: AppFontSize.bodySmall),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isStudioSetting = _isStudioModeOverride ??
        context.select<SettingsCubit, bool>((c) => c.state.isProfessional);

    return BlocListener<PlayerCubit, PlayerState>(
      listenWhen: (prev, curr) =>
          prev.errorMessage != curr.errorMessage && curr.errorMessage != null,
      listener: (ctx, state) {
        final msg = state.errorMessage;
        if (msg != null && msg.isNotEmpty) {
          ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(
              content: Text(resolveUiErrorMessage(ctx, msg)),
              backgroundColor: Theme.of(ctx).colorScheme.error,
              behavior: SnackBarBehavior.floating));
          ctx.read<PlayerCubit>().clearError();
        }
      },
      child: BlocBuilder<PlayerCubit, PlayerState>(
        // DSP sheet ignores playback/position fields entirely - position ticks at
        // 10Hz were rebuilding the whole equalizer UI for nothing.
        //
        // F-10: eqPreset identity changes on EVERY band-drag delta. The gains
        // are consumed exclusively by per-band BlocSelectors and the curve
        // selector further down, so only the preset's name/bassBoost gate this
        // full-sheet rebuild - a drag rebuilds just the dragged slider + curve.
        buildWhen: dspSheetRebuildGate,
        builder: (context, state) {
          final cubit = context.read<PlayerCubit>();
          final dspBlockedGlobal = _dspBlockedReason(context);
          final isStudio = _isStudioModeOverride ?? isStudioSetting;

          // One snack per DSP auto-degrade session (re-arms after recovery).
          if (_degradeSnackQueued) {
            _degradeSnackQueued = false;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  content: Text(context.l10n.audioStageDegraded('DSP')),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            });
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.isLandscape
                    ? (context.isTabletLandscape
                        ? math.min(
                            MediaQuery.sizeOf(context).width * 0.90, 1150.0)
                        : math.min(
                            MediaQuery.sizeOf(context).width * 0.94, 760.0))
                    : Adaptive.sheetConstraints(context).maxWidth,
                maxHeight: MediaQuery.sizeOf(context).height *
                    (context.isLandscape ? 0.95 : 0.84),
              ),
              child: RepaintBoundary(
                child: Material(
                  color: p.surface,
                  borderRadius: context.isLandscape
                      ? AppRadii.r24All
                      : const BorderRadius.vertical(
                          top: Radius.circular(AppRadii.r28)),
                  clipBehavior: Clip.antiAlias,
                  child: SafeArea(
                    top: false,
                    child: context.isLandscape
                        ? _buildLandscapeLayout(
                            context,
                            cubit,
                            state,
                            p,
                            dspBlockedGlobal,
                            isStudio,
                          )
                        : _buildPortraitLayout(
                            context,
                            cubit,
                            state,
                            p,
                            dspBlockedGlobal,
                            isStudio,
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
