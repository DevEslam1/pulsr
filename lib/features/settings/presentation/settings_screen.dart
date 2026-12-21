import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/error_message_resolver.dart';
import '../../../core/widgets/pulsr_segmented_control.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/di/injection.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/missing_artwork_service.dart';
import '../../../core/services/sound_feedback_service.dart';
import '../../../core/services/ytm_account_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../core/widgets/gestures_sheet.dart';
import '../../../core/widgets/pulsr_dialog.dart';
import '../../../core/widgets/pulsr_modal_tracker.dart';
import '../../../core/widgets/pulsr_pressable.dart';
import '../../../core/widgets/pulsr_search_field.dart';
import '../../../core/widgets/pulsr_scroll_edge_fade.dart';
import '../../../core/widgets/pulsr_slider.dart';
import '../../../core/widgets/pulsr_switch.dart';
import '../../auth/presentation/ytm_online_recovery_banner.dart';
import '../../auth/presentation/ytm_web_login_sheet.dart';
import '../../extras/presentation/extras_screen.dart';
import '../../shell/presentation/nav_destinations.dart';
import '../../shell/presentation/widgets/branch_scroll_bus.dart';
import '../../shell/presentation/widgets/dock_style_picker_sheet.dart';
import '../../shell/presentation/widgets/dock_style_controller.dart';
import '../cubit/settings_accessibility_ext.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import '../../../core/utils/platform_capabilities.dart';
import '../../player/presentation/widgets/equalizer_sheet.dart';
import '../../sheets/sleep_timer_sheet.dart';
import 'widgets/audio_setup_wizard.dart';
import 'widgets/audio_sound_section.dart';
import 'widgets/automation_rules_sheet.dart';
import 'widgets/backup_section.dart';
import 'widgets/cast_section.dart';
import 'widgets/device_profiles_section.dart';
import 'widgets/download_settings_tiles.dart';
import 'widgets/experience_mode_section.dart';
import 'widgets/smart_audio_section.dart';
import 'widgets/playback_section.dart';
import 'widgets/scrobbler_settings_modal.dart';
import 'widgets/settings_hero_card.dart';
import 'widgets/settings_picker_sheets.dart';
import 'widgets/settings_section.dart';
import 'widgets/storage_cache_section.dart';
import 'widgets/studio_bridge_footer.dart';
import 'widgets/theme_schedule_row.dart';
import 'widgets/ytm_account_disconnect_dialog.dart';
import 'widgets/settings_tiles.dart';
import 'widgets/discord_rpc_sheet.dart';
import '../../../services/discord/discord_rpc_service.dart';
import '../../../services/updater/app_update_service.dart';
import '../../../core/widgets/highlighted_text.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../core/utils/pulsr_haptics.dart';
part 'sections/settings_screen_models.dart';
part 'sections/category_metadata.dart';
part 'sections/settings_section_primitives.dart';
part 'sections/settings_header_section.dart';
part 'sections/category_filter_bar_section.dart';
part 'sections/appearance_section.dart';
part 'sections/gestures_section.dart';
part 'sections/library_section.dart';
part 'sections/online_section.dart';
part 'sections/privacy_backup_section.dart';
part 'sections/search_results_section.dart';
part 'sections/settings_category_widgets_section.dart';
part 'sections/tablet_layout_section.dart';
part 'sections/phone_layout_section.dart';
part 'sections/settings_screen_controller.dart';

class SettingsScreen extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialSectionId;
  final String? initialSearchQuery;

  const SettingsScreen({
    super.key,
    this.initialCategoryId,
    this.initialSectionId,
    this.initialSearchQuery,
  });

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen>
    with
        SettingsCategoryMetadata,
        SettingsSectionPrimitives,
        SettingsScreenController,
        SettingsHeaderSection,
        CategoryFilterBarSection,
        SettingsAppearanceSection,
        SettingsGesturesSection,
        SettingsLibrarySection,
        SettingsOnlineSection,
        SettingsPrivacyBackupSection,
        SettingsSearchResults,
        SettingsCategoryWidgetsSection,
        TabletLayoutSection,
        PhoneLayoutSection {
  @override
  final ScrollController _scrollController = ScrollController();
  @override
  final TextEditingController _searchController = TextEditingController();
  final Map<String, GlobalKey> _sectionKeys = <String, GlobalKey>{};

  GlobalKey _sectionKeyFor(String sectionId) =>
      _sectionKeys.putIfAbsent(sectionId, GlobalKey.new);

  void _applyDeepLink({
    String? categoryId,
    String? sectionId,
    String? searchQuery,
  }) {
    if (categoryId != null && categoryId.isNotEmpty) {
      final normalized =
          SettingsScreenController.normalizeCategoryId(categoryId);
      if (normalized != _selectedCategoryId) {
        _selectedCategoryId = normalized;
        SettingsScreenController._sessionCategoryId = normalized;
      }
    }
    if (searchQuery != null) {
      final trimmed = searchQuery.trim();
      _searchController.text = trimmed;
      _searchQuery = trimmed.toLowerCase();
    }
    if (sectionId != null && sectionId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _sectionKeys[sectionId]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: context.motionMs(260),
            curve: context.motionCurve(Curves.easeOutCubic),
            alignment: 0.1,
          );
        }
      });
    }
  }

  @override
  String _selectedCategoryId = 'all';
  @override
  String _searchQuery = '';
  VoidCallback? _unregisterBackHandler;

  bool _handleBackToAll() {
    if (!mounted) return false;
    final isLandscapePhone =
        context.isLandscape && MediaQuery.sizeOf(context).height < 500;
    final isTabletView = !isLandscapePhone &&
        ((context.breakpoint >= PulsrBreakpoint.medium &&
                (context.isLandscape || Adaptive.widthOf(context) >= 700)) ||
            context.isTwoPane);
    if (isTabletView) return false;
    if (_selectedCategoryId != 'all') {
      _selectCategory('all');
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _unregisterBackHandler = BranchScrollBus.instance
        .registerBackHandler(settingsDestinationIndex, _handleBackToAll);
    _categories =
        _categoryIds.map((id) => _Category(id, _iconFor(id))).toList();
    _restoreLastCategory();
    _applyDeepLink(
      categoryId: widget.initialCategoryId,
      sectionId: widget.initialSectionId,
      searchQuery: widget.initialSearchQuery,
    );
    // FIX-H05: Debounce search results via Timer with immediate clear on empty
    _bindSearchListener();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategoryId != oldWidget.initialCategoryId ||
        widget.initialSectionId != oldWidget.initialSectionId ||
        widget.initialSearchQuery != oldWidget.initialSearchQuery) {
      setState(() {
        _applyDeepLink(
          categoryId: widget.initialCategoryId,
          sectionId: widget.initialSectionId,
          searchQuery: widget.initialSearchQuery,
        );
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _assignCategoryTitles(context);
  }

  @override
  void dispose() {
    _unregisterBackHandler?.call();
    _unregisterBackHandler = null;
    _searchDebounce?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SettingsCubit, SettingsState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          current.errorMessage != previous.errorMessage,
      listener: (context, state) {
        if (ModalRoute.of(context)?.isCurrent == false) return;
        final message = state.errorMessage;
        if (message == null) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(resolveUiErrorMessage(context, message)),
              backgroundColor: context.palette.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        context.read<SettingsCubit>().clearError();
      },
      child: BlocBuilder<SettingsCubit, SettingsState>(
        buildWhen: SettingsScreenController._settingsBuildWhen,
        builder: (context, state) {
          final cubit = context.read<SettingsCubit>();

          final isLandscapePhone =
              context.isLandscape && MediaQuery.sizeOf(context).height < 500;
          final isTabletView = !isLandscapePhone &&
              ((context.breakpoint >= PulsrBreakpoint.medium &&
                      (context.isLandscape ||
                          Adaptive.widthOf(context) >= 700)) ||
                  context.isTwoPane);
          // H6/M3: A selected category can disappear when Professional mode is
          // turned off (e.g. `profiles`). Normalise the persisted selection in the
          // same frame so the master rail highlight and the detail pane can never
          // disagree, then reset the stale id so it doesn't resurface when
          // Professional mode is re-enabled.
          final categories = _getCategories(context, pro: state.isProfessional);
          var selectedCategoryId = _selectedCategoryId;
          if (selectedCategoryId != 'all' &&
              !categories.any((c) => c.id == selectedCategoryId)) {
            selectedCategoryId = categories.first.id;
            final corrected = selectedCategoryId;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _selectedCategoryId != corrected) {
                setState(() => _selectedCategoryId = corrected);
              }
            });
          }
          final effectiveCategoryId =
              (isTabletView && selectedCategoryId == 'all')
                  ? 'sound'
                  : selectedCategoryId;

          final canPopDirectly = isTabletView || _selectedCategoryId == 'all';
          return PopScope(
            canPop: canPopDirectly,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (PulsrModalTracker.isModalOpen.value) {
                final rootNav = rootNavigatorKey.currentState;
                if (rootNav != null && rootNav.canPop()) {
                  rootNav.maybePop();
                  return;
                }
              }
              _handleBackToAll();
            },
            child: Scaffold(
              body: SafeArea(
                bottom: false,
                child: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: isTabletView
                      ? _buildTabletLayout(
                          context, state, cubit, effectiveCategoryId)
                      : _buildPhoneLayout(context, state, cubit),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
