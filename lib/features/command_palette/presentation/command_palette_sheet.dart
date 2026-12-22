// lib/features/command_palette/presentation/command_palette_sheet.dart
import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/pulsr_haptics.dart';
import '../../../core/widgets/gestures_sheet.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../core/widgets/pulsr_pressable.dart';
import '../../../core/widgets/pulsr_search_field.dart';
import '../../../domain/models/genre_item.dart';
import '../../player/cubit/player_cubit.dart';
import '../../player/cubit/player_state.dart';
import '../../player/presentation/widgets/audio_quality_sheet.dart';
import '../../player/presentation/widgets/equalizer_sheet.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../settings/presentation/widgets/settings_picker_sheets.dart';
import '../../sheets/sleep_timer_sheet.dart';
import '../../shell/presentation/widgets/shortcut_help_sheet.dart';

part 'command_palette_registry.dart';

class CommandPaletteSheet extends StatefulWidget {
  static const String _recentActionsPrefsKey = 'command_palette_recent_actions';
  static const int maxRecentActions = 5;

  static final List<String> _recentActionIds = <String>[];
  static bool _recentLoadedFromPrefs = false;

  /// Most recently executed command IDs (most recent first, capped at
  /// [maxRecentActions]).
  static List<String> get recentActionIds =>
      List<String>.unmodifiable(_recentActionIds);

  /// Records a command execution in MRU order (capped at [maxRecentActions])
  /// and persists it to [SharedPreferences].
  static void recordRecentAction(String id) {
    _recentActionIds.remove(id);
    _recentActionIds.insert(0, id);
    if (_recentActionIds.length > maxRecentActions) {
      _recentActionIds.removeRange(maxRecentActions, _recentActionIds.length);
    }
    _recentLoadedFromPrefs = true;
    unawaited(_persistRecentActions());
  }

  static Future<void> _persistRecentActions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _recentActionsPrefsKey,
        List<String>.of(_recentActionIds),
      );
    } catch (_) {
      // Safe fallback when SharedPreferences is unavailable in isolated tests.
    }
  }

  static Future<bool> _hydrateRecentActions() async {
    if (_recentLoadedFromPrefs) return false;
    _recentLoadedFromPrefs = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_recentActionsPrefsKey);
      if (stored == null || stored.isEmpty) return false;
      var changed = false;
      for (final id in stored.take(maxRecentActions)) {
        if (!_recentActionIds.contains(id) &&
            _recentActionIds.length < maxRecentActions) {
          _recentActionIds.add(id);
          changed = true;
        }
      }
      return changed;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  static void debugResetRecentActions() {
    _recentActionIds.clear();
    _recentLoadedFromPrefs = false;
  }

  static bool _isPaletteOpen = false;
  static int _paletteGeneration = 0;
  static int? _activeShowGeneration;

  @visibleForTesting
  static void debugResetPaletteOpen() {
    _isPaletteOpen = false;
    _activeShowGeneration = null;
    _paletteGeneration++;
  }

  /// App-level context captured by [show] before the sheet is pushed.
  ///
  /// Item callbacks navigate, read cubits and open other sheets; they must not
  /// run against the sheet's own context because popping it deactivates that
  /// context. The sheet prefers the live root-navigator context and falls back
  /// to this one.
  final BuildContext? appContext;

  const CommandPaletteSheet({super.key, this.appContext});

  static Future<void> show(BuildContext context) async {
    if (_isPaletteOpen) return;
    _isPaletteOpen = true;
    final gen = ++_paletteGeneration;
    _activeShowGeneration = gen;
    PulsrHaptics.selectionClick();
    try {
      await PulsrSheetHelper.showPulsrSheet<void>(
        context: context,
        builder: (_) => CommandPaletteSheet(appContext: context),
      );
    } finally {
      if (_paletteGeneration == gen) {
        _isPaletteOpen = false;
        _activeShowGeneration = null;
      }
    }
  }

  @override
  State<CommandPaletteSheet> createState() => _CommandPaletteSheetState();
}

class _CommandPaletteSheetState extends State<CommandPaletteSheet> {
  final TextEditingController _searchController = TextEditingController();
  late final FocusNode _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
  int _selectedIndex = 0;
  String _query = '';
  List<CommandPaletteItem>? _cachedAllItems;
  PlayerState? _playerState;
  StreamSubscription<PlayerState>? _playerSub;
  final Map<int, GlobalKey> _itemKeys = <int, GlobalKey>{};
  int? _ownedShowGeneration;

  @override
  void initState() {
    super.initState();
    if (widget.appContext != null && CommandPaletteSheet._isPaletteOpen) {
      _ownedShowGeneration = CommandPaletteSheet._activeShowGeneration;
    }
    _searchController.addListener(_onSearchChanged);
    unawaited(_loadPersistedRecents());
  }

  Future<void> _loadPersistedRecents() async {
    final changed = await CommandPaletteSheet._hydrateRecentActions();
    if (changed && mounted) {
      setState(() {
        _itemKeys.clear();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    PlayerCubit? playerCubit;
    try {
      playerCubit = BlocProvider.of<PlayerCubit>(context, listen: false);
    } catch (e, st) {
      ErrorLogger.log('PlayerCubit unavailable in CommandPalette context',
          error: e, stackTrace: st, category: 'CommandPalette');
    }
    if (playerCubit == null && widget.appContext != null) {
      try {
        playerCubit =
            BlocProvider.of<PlayerCubit>(widget.appContext!, listen: false);
      } catch (e, st) {
        ErrorLogger.log('PlayerCubit unavailable in CommandPalette appContext',
            error: e, stackTrace: st, category: 'CommandPalette');
      }
    }
    if (playerCubit != null) {
      _playerState ??= playerCubit.state;
      if (_playerSub == null) {
        try {
          final dynamic stream = playerCubit.stream;
          if (stream is Stream<PlayerState>) {
            _playerSub = stream.listen((next) {
              if (!mounted) return;
              final prev = _playerState;
              final changed = prev == null ||
                  prev.isPlaying != next.isPlaying ||
                  prev.isMuted != next.isMuted ||
                  prev.isShuffle != next.isShuffle ||
                  prev.currentSong?.isFavorite != next.currentSong?.isFavorite;
              _playerState = next;
              if (changed) {
                setState(() {
                  _cachedAllItems = null;
                });
              }
            });
          }
        } catch (_) {
          // Tests using mock PlayerCubit without a stubbed .stream keep initial snapshot.
        }
      }
    }
    _cachedAllItems = _buildAllItems(context, playerState: _playerState);
  }

  void _onSearchChanged() {
    setState(() {
      _query = _searchController.text.trim();
      _selectedIndex = 0;
      _itemKeys.clear();
    });
  }

  void _scrollToSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _itemKeys[_selectedIndex];
      final itemContext = key?.currentContext;
      if (itemContext != null && itemContext.mounted) {
        final shouldAnimate = PulsrMotion.shouldAnimate(itemContext);
        Scrollable.ensureVisible(
          itemContext,
          alignment: 0.5,
          duration: shouldAnimate ? PulsrDurations.tap : Duration.zero,
          curve: shouldAnimate ? PulsrMotion.enter : Curves.linear,
        );
      }
    });
  }

  @override
  void dispose() {
    if (_ownedShowGeneration != null &&
        CommandPaletteSheet._paletteGeneration == _ownedShowGeneration) {
      CommandPaletteSheet._isPaletteOpen = false;
      CommandPaletteSheet._activeShowGeneration = null;
    }
    _playerSub?.cancel();
    _playerSub = null;
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }


  void _handleSelect(CommandPaletteItem item) {
    PulsrHaptics.lightImpact();
    CommandPaletteSheet.recordRecentAction(item.id);
    // Capture before the pop: after it the sheet's element is unmounted and
    // every item callback (go/push/read/EqualizerSheet.show) would throw.
    final appContext = _resolveAppContext();
    Navigator.of(context).pop();
    if (appContext == null) return;
    // Post-frame so the palette route is off-screen before the destination
    // route or sheet is pushed (avoids a transition race on small devices).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!appContext.mounted) return;
      try {
        item.onSelect(appContext);
      } catch (e, st) {
        ErrorLogger.log(
          'Command palette action failed: ${item.id}',
          error: e,
          stackTrace: st,
          category: 'CommandPalette',
        );
      }
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    final allItems =
        _cachedAllItems ??= _buildAllItems(context, playerState: _playerState);
    final entries = _buildVisibleEntries(allItems);

    if (entries.isEmpty) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _selectedIndex = (_selectedIndex + 1) % entries.length;
      });
      _scrollToSelected();
      return KeyEventResult.handled;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _selectedIndex = (_selectedIndex - 1 + entries.length) % entries.length;
      });
      _scrollToSelected();
      return KeyEventResult.handled;
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_selectedIndex >= 0 && _selectedIndex < entries.length) {
        _handleSelect(entries[_selectedIndex].item);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  String _sectionTitle(BuildContext context, CommandPaletteSection section) {
    final l10n = context.l10n;
    switch (section) {
      case CommandPaletteSection.recent:
        return l10n.sortRadioCardsRecent;
      case CommandPaletteSection.navigation:
        return l10n.commandPaletteSectionRoutes;
      case CommandPaletteSection.actions:
        return l10n.commandPaletteSectionActions;
      case CommandPaletteSection.settings:
        return l10n.commandPaletteSectionSettings;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = context.l10n;
    final shouldAnimate = PulsrMotion.shouldAnimate(context);
    final allItems =
        _cachedAllItems ??= _buildAllItems(context, playerState: _playerState);
    final entries = _buildVisibleEntries(allItems);

    final maxH = math.min(
      Adaptive.sheetMaxHeight(context),
      MediaQuery.sizeOf(context).height * 0.75,
    );

    return Semantics(
      label: l10n.commandPaletteTitle,
      explicitChildNodes: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Input Header
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Semantics(
                textField: true,
                label: l10n.commandPaletteHint,
                child: PulsrSearchField(
                  controller: _searchController,
                  focusNode: _focusNode,
                  hintText: l10n.commandPaletteHint,
                  autofocus: true,
                  onSubmitted: (_) {
                    if (entries.isNotEmpty &&
                        _selectedIndex >= 0 &&
                        _selectedIndex < entries.length) {
                      _handleSelect(entries[_selectedIndex].item);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Divider(color: p.hairline, height: 1),

            // Filtered Items List
            Expanded(
              child: entries.isEmpty
                  ? Semantics(
                      liveRegion: true,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.search_off_rounded,
                                  size: 36,
                                  color: p.textTertiary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                l10n.commandPaletteNoResults,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.body,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                        horizontal: AppSpacing.sm,
                      ),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final item = entry.item;
                        final isHighlighted = index == _selectedIndex;

                        // Insert section separator if first item or section changes
                        final showSectionHeader = index == 0 ||
                            entries[index - 1].displaySection !=
                                entry.displaySection;
                        final sectionTitle =
                            _sectionTitle(context, entry.displaySection);
                        final semanticLabel = item.shortcut != null
                            ? '${item.title}, ${item.shortcut}'
                            : item.title;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showSectionHeader) ...[
                              Semantics(
                                header: true,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    AppSpacing.sm,
                                    AppSpacing.s8,
                                    AppSpacing.sm,
                                    AppSpacing.s4,
                                  ),
                                  child: Text(
                                    sectionTitle,
                                    style: TextStyle(
                                      color: p.textTertiary,
                                      fontSize: AppFontSize.label,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: AppTracking.label,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            Semantics(
                              button: true,
                              selected: isHighlighted,
                              label: semanticLabel,
                              hint: item.subtitle,
                              excludeSemantics: true,
                              child: AnimatedContainer(
                                key: _itemKeys.putIfAbsent(
                                  index,
                                  GlobalKey.new,
                                ),
                                duration: shouldAnimate
                                    ? context.motion(PulsrDurations.tap)
                                    : Duration.zero,
                                curve: context.motionCurve(PulsrMotion.enter),
                                margin: const EdgeInsets.symmetric(
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isHighlighted
                                      ? p.accent.withValues(alpha: 0.14)
                                      : Colors.transparent,
                                  borderRadius: AppRadii.r12All,
                                  border: Border.all(
                                    color: isHighlighted
                                        ? p.accent.withValues(alpha: 0.35)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: PulsrPressable(
                                  pressedScale: 0.985,
                                  onTap: () => _handleSelect(item),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: AppSpacing.minTouchTarget,
                                      minHeight: AppSpacing.minTouchTarget,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: AppSpacing.xs,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              color: isHighlighted
                                                  ? p.accent
                                                  : p.surfaceContainerHigh,
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              item.icon,
                                              size: 17,
                                              color: isHighlighted
                                                  ? p.onAccent
                                                  : p.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(
                                            width: AppSpacing.sm,
                                          ),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                PulsrHighlightedText(
                                                  text: item.title,
                                                  query: _query,
                                                  baseStyle: TextStyle(
                                                    color: p.textPrimary,
                                                    fontSize: AppFontSize.body,
                                                    fontWeight: isHighlighted
                                                        ? FontWeight.w700
                                                        : FontWeight.w600,
                                                  ),
                                                  matchStyle: TextStyle(
                                                    color: p.accent,
                                                    fontSize: AppFontSize.body,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                if (item.subtitle != null) ...[
                                                  const SizedBox(height: 2),
                                                  PulsrHighlightedText(
                                                    text: item.subtitle!,
                                                    query: _query,
                                                    baseStyle: TextStyle(
                                                      color: p.textSecondary,
                                                      fontSize:
                                                          AppFontSize.caption,
                                                    ),
                                                    matchStyle: TextStyle(
                                                      color: p.accent,
                                                      fontSize:
                                                          AppFontSize.caption,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          if (item.shortcut != null) ...[
                                            const SizedBox(
                                              width: AppSpacing.xs,
                                            ),
                                            _ShortcutKeyBadge(
                                              label: item.shortcut!,
                                              isHighlighted: isHighlighted,
                                              palette: p,
                                            ),
                                          ],
                                          const SizedBox(
                                            width: AppSpacing.xxs,
                                          ),
                                          Icon(
                                            Directionality.of(context) ==
                                                    TextDirection.rtl
                                                ? Icons.chevron_left_rounded
                                                : Icons.chevron_right_rounded,
                                            size: 16,
                                            color: isHighlighted
                                                ? p.accent
                                                : p.textTertiary
                                                    .withValues(alpha: 0.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline keyboard shortcut badge rendered on commands with active keybindings.
class _ShortcutKeyBadge extends StatelessWidget {
  final String label;
  final bool isHighlighted;
  final PulsrPalette palette;

  const _ShortcutKeyBadge({
    required this.label,
    required this.isHighlighted,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 26, minHeight: 24),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: isHighlighted
            ? palette.accent.withValues(alpha: 0.16)
            : palette.surfaceContainerHigh,
        borderRadius: AppRadii.r6All,
        border: Border.all(
          color: isHighlighted
              ? palette.accent.withValues(alpha: 0.42)
              : palette.hairline,
          width: 1.0,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: AppFontSize.caption,
          fontWeight: FontWeight.w700,
          color: isHighlighted ? palette.accent : palette.textSecondary,
        ),
      ),
    );
  }
}
