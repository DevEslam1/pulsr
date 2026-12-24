// lib/features/smart_playlist_builder/smart_playlist_builder_screen.dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/di/injection.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/models/smart_playlist_criteria.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'smart_playlist_builder_cubit.dart';
import 'smart_playlist_builder_state.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../core/utils/pulsr_haptics.dart';

class SmartPlaylistBuilderScreen extends StatelessWidget {
  final PlaylistsTableData? initialPlaylist;

  const SmartPlaylistBuilderScreen({super.key, this.initialPlaylist});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SmartPlaylistBuilderCubit>(
      create: (_) {
        final cubit = getIt<SmartPlaylistBuilderCubit>();
        if (initialPlaylist != null) {
          cubit.initWithPlaylist(initialPlaylist!);
        }
        return cubit;
      },
      child: const _SmartPlaylistBuilderView(),
    );
  }
}

class _SmartPlaylistBuilderView extends StatefulWidget {
  const _SmartPlaylistBuilderView();

  @override
  State<_SmartPlaylistBuilderView> createState() =>
      _SmartPlaylistBuilderViewState();
}

class _SmartPlaylistBuilderViewState extends State<_SmartPlaylistBuilderView> {
  late final TextEditingController _nameController;
  late final TextEditingController _limitController;
  String? _limitError;
  String? _lastShownError;

  @override
  void initState() {
    super.initState();
    final state = context.read<SmartPlaylistBuilderCubit>().state;
    _nameController = TextEditingController(text: state.name);
    _limitController =
        TextEditingController(text: state.criteria.limit?.toString() ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<SmartPlaylistBuilderCubit, SmartPlaylistBuilderState>(
      listener: (context, state) {
        final error = state.errorMessage;
        if (error == null) {
          _lastShownError = null;
          return;
        }
        // Only surface a new error once; the cubit preserves errorMessage
        // across mutations and re-emitting the same SnackBar on every state
        // change spams the user.
        if (error == _lastShownError) return;
        _lastShownError = error;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: p.error,
          ),
        );
      },
      builder: (context, state) {
        final cubit = context.read<SmartPlaylistBuilderCubit>();

        return PulsrPagePopScope(
          child: Scaffold(
            appBar: AppBar(
              leading: const PulsrBackButton(),
              title: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: p.accent, size: 22),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      state.isEditing
                          ? context.l10n.editPlaylist
                          : context.l10n.createSmartPlaylist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: AppFontSize.title),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton.icon(
                  onPressed: state.isSubmitting || _limitError != null
                      ? null
                      : () async {
                          final success = await cubit.savePlaylist();
                          if (success && context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                  icon: state.isSubmitting
                      ? SizedBox(
                          width: AppSpacing.md,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: p.accent),
                        )
                      : Icon(Icons.check_rounded, color: p.accent),
                  label: Text(
                    context.l10n.save,
                    style:
                        TextStyle(color: p.accent, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: EdgeInsetsDirectional.fromSTEB(context.pagePadding,
                      AppSpacing.sm, context.pagePadding, 160),
                  children: [
                    // Quick-start templates (preset rule sets).
                    if (SmartCriteria.presetTemplates.isNotEmpty) ...[
                      Text(context.l10n.suggestedForYou,
                          style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w700,
                              letterSpacing: AppTracking.wide)),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        height: AppSpacing.s40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: SmartCriteria.presetTemplates.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final entry = SmartCriteria.presetTemplates.entries
                                .elementAt(index);
                            return ActionChip(
                              avatar: Icon(Icons.auto_awesome_rounded,
                                  size: 16, color: p.accent),
                              label: Text(_localizedTemplateTitle(
                                  context.l10n, entry.key)),
                              onPressed: () {
                                if (_limitError != null) {
                                  setState(() => _limitError = null);
                                }
                                cubit.applyTemplate(entry.value);
                                _limitController.text =
                                    entry.value.limit?.toString() ?? '';
                                if (_nameController.text.trim().isEmpty) {
                                  final label = _localizedTemplateTitle(
                                      context.l10n, entry.key);
                                  _nameController.text = label;
                                  cubit.updateName(label);
                                }
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Playlist Name Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: p.surfaceContainer,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(color: p.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.playlistName,
                              style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: AppTracking.wide)),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: _nameController,
                            onChanged: cubit.updateName,
                            decoration: InputDecoration(
                              hintText: context.l10n.smartPlaylistNameHint,
                              filled: true,
                              fillColor: p.surfaceContainerHigh,
                              border: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(
                                      Radius.circular(AppRadii.r12)),
                                  borderSide: BorderSide.none),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Match Logic Toggle
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: p.surfaceContainer,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(color: p.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.matchLogic,
                              style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: AppTracking.wide)),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: Center(
                                      child: Text(context.l10n.matchAllRules)),
                                  selected: state.criteria.matchAll,
                                  selectedColor:
                                      p.accent.withValues(alpha: 0.25),
                                  labelStyle: TextStyle(
                                    color: state.criteria.matchAll
                                        ? p.accent
                                        : p.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) {
                                    PulsrHaptics.selectionClick();
                                    cubit.toggleMatchAll(true);
                                  },
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: ChoiceChip(
                                  label: Center(
                                      child: Text(context.l10n.matchAnyRule)),
                                  selected: !state.criteria.matchAll,
                                  selectedColor:
                                      p.accent.withValues(alpha: 0.25),
                                  labelStyle: TextStyle(
                                    color: !state.criteria.matchAll
                                        ? p.accent
                                        : p.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) {
                                    PulsrHaptics.selectionClick();
                                    cubit.toggleMatchAll(false);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Rules Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(context.l10n.rulesLabel,
                            style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.caption,
                                fontWeight: FontWeight.w700,
                                letterSpacing: AppTracking.wide)),
                        TextButton.icon(
                          onPressed: () {
                            cubit.addRule(const SmartRule(
                              field: SmartRuleField.genre,
                              operator: SmartOperator.contains,
                              value: '',
                            ));
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: Text(context.l10n.addRule),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),

                    ...List.generate(state.criteria.rules.length, (index) {
                      final rule = state.criteria.rules[index];
                      return _RuleCard(
                        key: ValueKey('rule_$index'),
                        rule: rule,
                        onChanged: (updated) =>
                            cubit.updateRule(index, updated),
                        onDelete: () => cubit.removeRule(index),
                      );
                    }),

                    const SizedBox(height: AppSpacing.md),

                    // Options Card (Limit & Sorting)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: p.surfaceContainer,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(color: p.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.sortingLimit,
                              style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: AppTracking.wide)),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.l10n.sortField,
                                        style: TextStyle(
                                            fontSize: AppFontSize.label,
                                            color: p.textSecondary)),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Row(
                                      children: [
                                        Expanded(
                                          child:
                                              DropdownButtonFormField<String>(
                                            initialValue: const {
                                              'title',
                                              'artist',
                                              'album',
                                              'dateAdded',
                                              'playCount',
                                              'lastPlayed',
                                              'durationMs',
                                              'year',
                                              'rating',
                                              'bpm',
                                            }.contains(state.criteria.sortBy)
                                                ? state.criteria.sortBy!
                                                : 'title',
                                            decoration: InputDecoration(
                                              filled: true,
                                              fillColor: p.surface,
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                      horizontal: AppSpacing.sm,
                                                      vertical: AppSpacing.xs),
                                              border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.all(
                                                          Radius.circular(
                                                              AppRadii.r10)),
                                                  borderSide: BorderSide.none),
                                            ),
                                            items: [
                                              DropdownMenuItem(
                                                  value: 'title',
                                                  child: Text(
                                                      context.l10n.titleLabel)),
                                              DropdownMenuItem(
                                                  value: 'artist',
                                                  child: Text(
                                                      context.l10n.artist)),
                                              DropdownMenuItem(
                                                  value: 'album',
                                                  child:
                                                      Text(context.l10n.album)),
                                              DropdownMenuItem(
                                                  value: 'dateAdded',
                                                  child: Text(context
                                                      .l10n.sortDateAdded)),
                                              DropdownMenuItem(
                                                  value: 'playCount',
                                                  child: Text(context
                                                      .l10n.playCountLabel)),
                                              DropdownMenuItem(
                                                  value: 'lastPlayed',
                                                  child: Text(context
                                                      .l10n.lastPlayedLabel)),
                                              DropdownMenuItem(
                                                  value: 'durationMs',
                                                  child: Text(context
                                                      .l10n.sortDuration)),
                                              DropdownMenuItem(
                                                  value: 'year',
                                                  child: Text(
                                                      context.l10n.yearLabel)),
                                              DropdownMenuItem(
                                                  value: 'rating',
                                                  child: Text(
                                                      context.l10n.ruleRating)),
                                              DropdownMenuItem(
                                                  value: 'bpm',
                                                  child: Text(context.l10n
                                                      .smartCriteriaFieldBpm)),
                                            ],
                                            onChanged: (val) =>
                                                cubit.setSortBy(val),
                                          ),
                                        ),
                                        IconButton(
                                          constraints: const BoxConstraints(
                                              minWidth:
                                                  AppSpacing.minTouchTarget,
                                              minHeight:
                                                  AppSpacing.minTouchTarget),
                                          tooltip: state.criteria.sortAscending
                                              ? context.l10n.sortDescending
                                              : context.l10n.sortAscending,
                                          icon: Icon(
                                            state.criteria.sortAscending
                                                ? Icons.arrow_upward_rounded
                                                : Icons.arrow_downward_rounded,
                                            size: 18,
                                            color: p.accent,
                                          ),
                                          onPressed: () => cubit.setSortBy(
                                            state.criteria.sortBy ?? 'title',
                                            sortAscending:
                                                !state.criteria.sortAscending,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.l10n.trackLimit,
                                        style: TextStyle(
                                            fontSize: AppFontSize.label,
                                            color: p.textSecondary)),
                                    const SizedBox(height: AppSpacing.xxs),
                                    TextField(
                                      controller: _limitController,
                                      keyboardType: TextInputType.number,
                                      onChanged: (val) {
                                        final trimmed = val.trim();
                                        if (trimmed.isEmpty) {
                                          if (_limitError != null) {
                                            setState(() => _limitError = null);
                                          }
                                          cubit.setLimit(null);
                                          return;
                                        }
                                        final parsed = int.tryParse(trimmed);
                                        if (parsed == null || parsed <= 0) {
                                          setState(() => _limitError =
                                              context.l10n.invalidNumber);
                                          return;
                                        }
                                        if (_limitError != null) {
                                          setState(() => _limitError = null);
                                        }
                                        cubit.setLimit(parsed);
                                      },
                                      decoration: InputDecoration(
                                        hintText: context.l10n.unlimited,
                                        errorText: _limitError,
                                        filled: true,
                                        fillColor: p.surface,
                                        contentPadding: EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm,
                                            vertical: AppSpacing.xs),
                                        border: OutlineInputBorder(
                                            borderRadius: BorderRadius.all(
                                                Radius.circular(AppRadii.r10)),
                                            borderSide: BorderSide.none),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Live Match Preview Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(context.l10n.matchingPreview,
                            style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.caption,
                                fontWeight: FontWeight.w700,
                                letterSpacing: AppTracking.wide)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s10,
                              vertical: AppSpacing.xxs),
                          decoration: BoxDecoration(
                            color: p.accent.withValues(alpha: 0.15),
                            borderRadius: AppRadii.r12All,
                          ),
                          child: Text(
                            context.l10n
                                .previewTrackCount(state.previewSongs.length),
                            style: TextStyle(
                                color: p.accent,
                                fontWeight: FontWeight.w700,
                                fontSize: AppFontSize.label),
                          ),
                        ),
                      ],
                    ),
                    if (state.previewTruncated)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxs),
                        child: Text(
                          context.l10n.previewTruncated(
                              SmartPlaylistBuilderCubit.previewCap),
                          style: TextStyle(
                              color: p.textTertiary,
                              fontSize: AppFontSize.caption),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),

                    if (state.previewSongs.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: p.surfaceContainer.withValues(alpha: 0.5),
                          borderRadius: AppRadii.cardRadius,
                          border: Border.all(
                              color: p.hairline.withValues(alpha: 0.5)),
                        ),
                        child: Center(
                          child: Text(
                            context.l10n.noRuleMatch,
                            style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.bodySmall),
                          ),
                        ),
                      )
                    else
                      Material(
                        color: p.surfaceContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.cardRadius,
                          side: BorderSide(color: p.hairline),
                        ),
                        child: SizedBox(
                          height:
                              math.min(260.0, state.previewSongs.length * 64.0),
                          child: ListView.separated(
                            itemCount: state.previewSongs.length,
                            separatorBuilder: (_, __) =>
                                Divider(height: 1, color: p.hairline),
                            itemBuilder: (context, index) {
                              final song = state.previewSongs[index];
                              return ListTile(
                                dense: true,
                                leading: CachedArtwork(
                                  id: song.id,
                                  remoteUrl: song.remoteArtworkUrl,
                                  type: ArtworkType.AUDIO,
                                  size: 36,
                                  borderRadius: 8,
                                ),
                                title: Text(song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: AppFontSize.bodySmall,
                                        color: p.textPrimary)),
                                subtitle: Text(
                                  '${song.artist} • ${Formatters.formatDuration(Duration(milliseconds: song.durationMs))}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: AppFontSize.caption),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    const SizedBox(height: AppSpacing.s40),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RuleCard extends StatefulWidget {
  final SmartRule rule;
  final ValueChanged<SmartRule> onChanged;
  final VoidCallback onDelete;

  const _RuleCard({
    super.key,
    required this.rule,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_RuleCard> createState() => _RuleCardState();
}

class _RuleCardState extends State<_RuleCard> {
  late final TextEditingController _valueController;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController(text: widget.rule.value);
  }

  @override
  void didUpdateWidget(covariant _RuleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rule.value != widget.rule.value &&
        _valueController.text != widget.rule.value) {
      _valueController.text = widget.rule.value;
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final availableOperators = _operatorsForField(widget.rule.field);
    final selectedOperator = availableOperators.contains(widget.rule.operator)
        ? widget.rule.operator
        : availableOperators.first;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: p.hairline),
      ),
      child: Semantics(
        container: true,
        label: '${context.l10n.smartRules}: ${widget.rule.field.label}',
        child: Column(
          children: [
            Row(
              children: [
                // Field Dropdown
                Expanded(
                  flex: 3,
                  child: Semantics(
                    label: context.l10n.smartFieldLabel,
                    child: DropdownButtonFormField<SmartRuleField>(
                      key: ValueKey('field_${widget.rule.field.name}'),
                      initialValue: widget.rule.field,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: p.surfaceContainerHigh,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s10,
                            vertical: AppSpacing.s6),
                        border: const OutlineInputBorder(
                            borderRadius:
                                BorderRadius.all(Radius.circular(AppRadii.r8)),
                            borderSide: BorderSide.none),
                      ),
                      items: SmartRuleField.values.map((f) {
                        return DropdownMenuItem(
                          value: f,
                          child: Text(_localizedFieldLabel(context.l10n, f),
                              style: const TextStyle(
                                  fontSize: AppFontSize.bodySmall,
                                  fontWeight: FontWeight.w600)),
                        );
                      }).toList(),
                      onChanged: (f) {
                        if (f != null) {
                          final allowedOps = _operatorsForField(f);
                          final nextOp =
                              allowedOps.contains(widget.rule.operator)
                                  ? widget.rule.operator
                                  : allowedOps.first;
                          widget.onChanged(
                            widget.rule.copyWith(field: f, operator: nextOp),
                          );
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),

                // Operator Dropdown
                Expanded(
                  flex: 3,
                  child: Semantics(
                    label: context.l10n.smartOperatorLabel,
                    child: DropdownButtonFormField<SmartOperator>(
                      key: ValueKey(
                          '${widget.rule.field.key}_${selectedOperator.key}'),
                      initialValue: selectedOperator,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: p.surfaceContainerHigh,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s10,
                            vertical: AppSpacing.s6),
                        border: const OutlineInputBorder(
                            borderRadius:
                                BorderRadius.all(Radius.circular(AppRadii.r8)),
                            borderSide: BorderSide.none),
                      ),
                      items: availableOperators.map((o) {
                        return DropdownMenuItem(
                          value: o,
                          child: Text(_localizedOperatorLabel(context.l10n, o),
                              style: const TextStyle(
                                  fontSize: AppFontSize.bodySmall,
                                  fontWeight: FontWeight.w600)),
                        );
                      }).toList(),
                      onChanged: (o) {
                        if (o != null) {
                          widget.onChanged(widget.rule.copyWith(operator: o));
                        }
                      },
                    ),
                  ),
                ),

                IconButton(
                  constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget),
                  icon: Icon(Icons.close_rounded, size: 20, color: p.error),
                  tooltip: context.l10n.delete,
                  onPressed: widget.onDelete,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            // Value Input
            if (widget.rule.field == SmartRuleField.isFavorite ||
                widget.rule.field == SmartRuleField.isLossless)
              Semantics(
                label: context.l10n.smartPlaylistValueLabel,
                child: DropdownButtonFormField<String>(
                  initialValue: widget.rule.value.toLowerCase() == 'true' ||
                          widget.rule.value == '1'
                      ? 'true'
                      : 'false',
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: p.surfaceContainerHigh,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10, vertical: AppSpacing.s6),
                    border: const OutlineInputBorder(
                        borderRadius:
                            BorderRadius.all(Radius.circular(AppRadii.r8)),
                        borderSide: BorderSide.none),
                  ),
                  items: [
                    DropdownMenuItem(
                        value: 'true', child: Text(context.l10n.yesBool)),
                    DropdownMenuItem(
                        value: 'false', child: Text(context.l10n.noBool)),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      widget.onChanged(widget.rule.copyWith(value: val));
                    }
                  },
                ),
              )
            else
              Semantics(
                label: context.l10n.smartPlaylistValueLabel,
                child: TextField(
                  controller: _valueController,
                  onChanged: (val) {
                    var normalized = val;
                    if (widget.rule.field == SmartRuleField.durationMs) {
                      normalized = _parseDurationInput(val);
                    }
                    widget.onChanged(widget.rule.copyWith(value: normalized));
                  },
                  keyboardType:
                      (widget.rule.field == SmartRuleField.playCount ||
                              widget.rule.field == SmartRuleField.year ||
                              widget.rule.field == SmartRuleField.decade ||
                              widget.rule.field == SmartRuleField.rating ||
                              widget.rule.field == SmartRuleField.bpm ||
                              widget.rule.operator == SmartOperator.withinDays)
                          ? TextInputType.number
                          : TextInputType.text,
                  decoration: InputDecoration(
                    hintText: _getHintForField(
                        context, widget.rule.field, widget.rule.operator),
                    filled: true,
                    fillColor: p.surfaceContainerHigh,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    border: const OutlineInputBorder(
                        borderRadius:
                            BorderRadius.all(Radius.circular(AppRadii.r8)),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _localizedFieldLabel(AppLocalizations l, SmartRuleField field) =>
      switch (field) {
        SmartRuleField.playCount => l.smartCriteriaFieldPlayCount,
        SmartRuleField.artist => l.artist,
        SmartRuleField.album => l.album,
        SmartRuleField.title => l.title,
        SmartRuleField.genre => l.genre,
        SmartRuleField.year => l.year,
        SmartRuleField.decade => l.smartCriteriaFieldDecade,
        SmartRuleField.isLossless => l.smartCriteriaFieldLossless,
        SmartRuleField.dateAdded => l.smartCriteriaFieldDateAdded,
        SmartRuleField.durationMs => l.duration,
        SmartRuleField.isFavorite => l.favorite,
        SmartRuleField.rating => l.smartCriteriaFieldRating,
        SmartRuleField.lastPlayed => l.smartCriteriaFieldLastPlayed,
        SmartRuleField.bpm => l.smartCriteriaFieldBpm,
        SmartRuleField.loudnessRange => l.smartCriteriaFieldLra,
        SmartRuleField.bitrate => l.smartCriteriaFieldBitrate,
      };

  List<SmartOperator> _operatorsForField(SmartRuleField field) =>
      switch (field) {
        SmartRuleField.artist ||
        SmartRuleField.album ||
        SmartRuleField.title ||
        SmartRuleField.genre =>
          const [
            SmartOperator.equals,
            SmartOperator.contains,
            SmartOperator.notContains,
            SmartOperator.startsWith,
          ],
        SmartRuleField.isLossless || SmartRuleField.isFavorite => const [
            SmartOperator.equals,
          ],
        SmartRuleField.dateAdded || SmartRuleField.lastPlayed => const [
            SmartOperator.withinDays,
            SmartOperator.equals,
            SmartOperator.greaterThan,
            SmartOperator.lessThan,
            SmartOperator.greaterThanOrEqual,
            SmartOperator.lessThanOrEqual,
            SmartOperator.between,
          ],
        SmartRuleField.playCount ||
        SmartRuleField.year ||
        SmartRuleField.decade ||
        SmartRuleField.durationMs ||
        SmartRuleField.rating ||
        SmartRuleField.bpm ||
        SmartRuleField.loudnessRange ||
        SmartRuleField.bitrate =>
          const [
            SmartOperator.equals,
            SmartOperator.greaterThan,
            SmartOperator.lessThan,
            SmartOperator.greaterThanOrEqual,
            SmartOperator.lessThanOrEqual,
            SmartOperator.between,
          ],
      };

  String _localizedOperatorLabel(AppLocalizations l, SmartOperator op) =>
      switch (op) {
        SmartOperator.equals ||
        SmartOperator.greaterThan ||
        SmartOperator.lessThan ||
        SmartOperator.greaterThanOrEqual ||
        SmartOperator.lessThanOrEqual =>
          op.label,
        SmartOperator.contains => l.smartRuleOpContains,
        SmartOperator.notContains => l.smartRuleOpNotContains,
        SmartOperator.startsWith => l.smartRuleOpStartsWith,
        SmartOperator.withinDays => l.smartCriteriaOpWithinDays,
        SmartOperator.between => l.smartCriteriaOpBetween,
      };

  String _getHintForField(
      BuildContext context, SmartRuleField field, SmartOperator op) {
    final l = context.l10n;
    if (op == SmartOperator.withinDays) return l.smartPlaylistHintDays;
    if (op == SmartOperator.between) return l.smartPlaylistHintBetween;
    switch (field) {
      case SmartRuleField.playCount:
        return l.smartPlaylistHintPlayCount;
      case SmartRuleField.artist:
        return l.smartPlaylistHintArtist;
      case SmartRuleField.album:
        return l.smartPlaylistAlbumHint;
      case SmartRuleField.title:
        return l.smartPlaylistTitleHint;
      case SmartRuleField.genre:
        return l.smartPlaylistGenreHint;
      case SmartRuleField.year:
        return l.smartPlaylistHintYear;
      case SmartRuleField.decade:
        return l.smartPlaylistHintDecade;
      case SmartRuleField.isLossless:
        return l.smartPlaylistHintLossless;
      case SmartRuleField.dateAdded:
        return l.smartPlaylistHintDateAdded;
      case SmartRuleField.durationMs:
        return l.smartPlaylistHintDuration;
      case SmartRuleField.lastPlayed:
        return l.smartPlaylistHintLastPlayed;
      case SmartRuleField.rating:
        return l.smartPlaylistHintRating;
      default:
        return l.smartPlaylistHintValueDefault;
    }
  }

  static String _parseDurationInput(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.contains(':')) return raw;
    final parts = trimmed.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0].trim());
      final s = int.tryParse(parts[1].trim());
      if (m != null && s != null && m >= 0 && s >= 0 && s < 60) {
        return ((m * 60 + s) * 1000).toString();
      }
    }
    return raw;
  }
}

String _localizedTemplateTitle(AppLocalizations l, String key) {
  switch (key) {
    case 'Recently Added':
      return l.recentlyAdded;
    case 'Most Played':
      return l.mostPlayed;
    case 'Top Rated':
      return l.ruleRating;
    default:
      return key;
  }
}
