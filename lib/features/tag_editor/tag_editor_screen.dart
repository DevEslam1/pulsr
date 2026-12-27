// lib/features/tag_editor/tag_editor_screen.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/di/injection.dart';
import '../../core/services/metadata_search_service.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/utils/error_logger.dart';
import '../../core/utils/l10n_extensions.dart';
import '../../core/widgets/pulsr_back_button.dart';
import '../../core/widgets/pulsr_bottom_sheet.dart';
import '../../core/widgets/pulsr_dialog.dart';
import '../../core/widgets/pulsr_progress.dart';
import '../../data/db/app_database.dart';
import '../../data/scanner/media_scanner_service.dart';
import 'artwork_picker.dart';
import 'tag_editor_cubit.dart';
import 'tag_editor_state.dart';
import 'tag_field_widget.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

class TagEditorScreen extends StatelessWidget {
  final SongsTableData song;
  final List<SongsTableData>? batchSongs;

  const TagEditorScreen({super.key, required this.song, this.batchSongs});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TagEditorCubit(
        song: song,
        batchSongs: batchSongs,
        scannerService: getIt<MediaScannerService>(),
        metadataSearchService: getIt<MetadataSearchService>(),
      ),
      child: const _TagEditorView(),
    );
  }
}

class _TagEditorView extends StatefulWidget {
  const _TagEditorView();

  @override
  State<_TagEditorView> createState() => _TagEditorViewState();
}

class _TagEditorViewState extends State<_TagEditorView> {
  bool _allowPop = false;

  Future<void> _confirmExit(BuildContext context, TagEditorCubit cubit) async {
    if (cubit.state.status == TagEditorStatus.saving) return;
    if (!cubit.hasUnsavedChanges) {
      Navigator.of(context).maybePop();
      return;
    }
    final discard = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: context.l10n.discardChangesTitle,
      message: context.l10n.discardChangesBody,
      confirmLabel: context.l10n.discard,
      isDestructive: true,
    );
    if (discard == true && context.mounted) {
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkInterruptedBatch();
    });
  }

  Future<void> _checkInterruptedBatch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final checkpoint = prefs.getStringList(TagEditorCubit.batchCheckpointKey);
      if (checkpoint != null && checkpoint.isNotEmpty && mounted) {
        final remaining = await _loadCheckpointSongs(checkpoint);
        if (!mounted) return;
        final l10n = context.l10n;
        PulsrDialogHelper.showPulsrDialog<void>(
          context,
          title: Text(l10n.partialBatchDetected),
          content: Text(
            l10n.tagEditorBatchInterrupted(checkpoint.length),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _dismissInterruptedBatch();
              },
              child: Text(l10n.ok),
            ),
            if (remaining.isNotEmpty)
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _retryInterruptedBatch(remaining);
                },
                child: Text(l10n.tagEditorRetryRemaining(remaining.length)),
              ),
          ],
        );
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to check interrupted batch tag-edit checkpoint',
          error: e, stackTrace: st, category: 'TagEditor');
    }
  }

  Future<void> _dismissInterruptedBatch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await TagEditorCubit.clearBatchCheckpoint(prefs);
    } catch (e, st) {
      ErrorLogger.log('Failed to clear interrupted batch tag-edit checkpoint',
          error: e, stackTrace: st, category: 'TagEditor');
    }
  }

  /// Resolves checkpoint paths back to library rows, preserving their order.
  /// Returns empty when the database is unavailable or a path is gone, in
  /// which case the dialog stays informational and dismissal drops the
  /// checkpoint.
  Future<List<SongsTableData>> _loadCheckpointSongs(List<String> paths) async {
    try {
      if (!getIt.isRegistered<AppDatabase>()) return const [];
      final db = getIt<AppDatabase>();
      final rows = await (db.select(db.songsTable)
            ..where((t) => t.path.isIn(paths)))
          .get();
      final byPath = {for (final row in rows) row.path: row};
      return [
        for (final path in paths)
          if (byPath[path] != null) byPath[path]!,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Re-runs the batch for the checkpoint's remaining files. The checkpoint is
  /// kept until this retry finishes (saveTags rewrites or clears it) or the
  /// user dismisses the dialog.
  Future<void> _retryInterruptedBatch(List<SongsTableData> songs) async {
    if (songs.isEmpty || !mounted) return;
    if (!getIt.isRegistered<MediaScannerService>() ||
        !getIt.isRegistered<MetadataSearchService>()) {
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final errorColor = context.palette.error;
    final accentColor = context.palette.accent;
    final l10n = context.l10n;
    final cubit = TagEditorCubit(
      song: songs.first,
      batchSongs: songs,
      scannerService: getIt<MediaScannerService>(),
      metadataSearchService: getIt<MetadataSearchService>(),
    );
    BuildContext? progressDialogContext;
    if (mounted) {
      unawaited(PulsrDialogHelper.showPulsrDialog<void>(
        context,
        barrierDismissible: false,
        title: Text(l10n.partialBatchDetected),
        content: BlocProvider<TagEditorCubit>.value(
          value: cubit,
          child: BlocBuilder<TagEditorCubit, TagEditorState>(
            builder: (ctx, state) {
              progressDialogContext = ctx;
              final pct = state.batchProgress != null
                  ? '${(state.batchProgress! * 100).toInt()}%'
                  : '';
              return Row(
                children: [
                  state.isBatchMode && state.batchProgress != null
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            value: state.batchProgress,
                            strokeWidth: 2.5,
                            strokeCap: StrokeCap.round,
                            color: accentColor,
                          ),
                        )
                      : PulsrProgressBar.circular(
                          size: 24,
                          strokeWidth: 2.5,
                          color: accentColor,
                        ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      pct.isNotEmpty
                          ? '${l10n.tagEditorRetryRemaining(songs.length)} ($pct)'
                          : l10n.tagEditorRetryRemaining(songs.length),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: const [],
      ));
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = await _awaitInitialLoad(cubit);
      if (!loaded) {
        if (!mounted) return;
        messenger?.clearSnackBars();
        messenger?.showSnackBar(SnackBar(
          content: Text(l10n.tagsSaveError),
          backgroundColor: errorColor,
        ));
        return;
      }
      await cubit.restoreBatchCheckpoint(prefs);
      await cubit.saveTags();
      if (!mounted) return;
      final state = cubit.state;
      final failed = state.batchFailedCount;
      if (failed > 0) {
        messenger?.clearSnackBars();
        messenger?.showSnackBar(SnackBar(
          content: Text(state.errorMessage ?? l10n.tagsSaveError),
          backgroundColor: errorColor,
        ));
      } else if (state.status == TagEditorStatus.success) {
        // A full batch clears its own checkpoint; a lone remaining file takes
        // the single-track path, so clear it here.
        await _dismissInterruptedBatch();
        if (!mounted) return;
        messenger?.clearSnackBars();
        messenger?.showSnackBar(SnackBar(
          content: Text(state.errorMessage ?? l10n.tagsSavedSuccess),
          backgroundColor:
              state.errorMessage != null ? errorColor : accentColor,
        ));
      }
    } finally {
      final dialogCtx = progressDialogContext;
      if (dialogCtx != null && dialogCtx.mounted) {
        Navigator.of(dialogCtx).pop();
      }
      await cubit.close();
    }
  }

  /// Waits for the single-track editor's initial tag read to settle. Saving
  /// while the read is in flight is ignored by the cubit.
  Future<bool> _awaitInitialLoad(TagEditorCubit cubit) async {
    for (var i = 0; i < 40; i++) {
      if (cubit.isClosed) return false;
      final status = cubit.state.status;
      if (status != TagEditorStatus.loading &&
          status != TagEditorStatus.initial) {
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<TagEditorCubit, TagEditorState>(
      listenWhen: (previous, current) {
        final becameSuccess = current.status == TagEditorStatus.success &&
            previous.status != TagEditorStatus.success;
        final becameFailure = current.status == TagEditorStatus.failure &&
            previous.status != TagEditorStatus.failure;
        final errorChanged =
            current.error != null && current.error != previous.error;
        return becameSuccess || becameFailure || errorChanged;
      },
      listener: (context, state) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger == null) return;
        if (state.status == TagEditorStatus.success) {
          if (state.batchFailedCount > 0) {
            // Partial batch: the written files still make this a success, but
            // the failure must not be hidden behind a success toast + pop.
            messenger
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content:
                      Text(state.errorMessage ?? context.l10n.tagsSaveError),
                  backgroundColor: p.error,
                  action: SnackBarAction(
                    label: context.l10n.retry,
                    textColor: p.onError,
                    onPressed: () {
                      if (!mounted) return;
                      context.read<TagEditorCubit>().saveTags();
                    },
                  ),
                ),
              );
            return;
          }
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
            final l10n = context.l10n;
            PulsrDialogHelper.showPulsrDialog<void>(
              context,
              barrierDismissible: false,
              title: Text(l10n.tagsSavedSuccess),
              content: Text(state.errorMessage!),
              actions: [
                FilledButton(
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).pop();
                    _allowPop = true;
                    if (mounted) {
                      setState(() {});
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) Navigator.of(context).pop(true);
                      });
                    }
                  },
                  child: Text(l10n.ok),
                ),
              ],
            );
            return;
          }
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(state.isBatchMode
                    ? '${context.l10n.browseUpdatedPrefix} ${state.batchSongs.length} ${context.l10n.browseTracksSuccessfully}'
                    : context.l10n.tagsSavedSuccess),
                backgroundColor: p.accent,
              ),
            );
          _allowPop = true;
          if (mounted) setState(() {});
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.of(context).pop(true);
          });
        } else if (state.status == TagEditorStatus.failure ||
            state.errorMessage != null) {
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(state.errorMessage ?? context.l10n.tagsSaveError),
                backgroundColor: p.error,
              ),
            );
        }
      },
      builder: (context, state) {
        final cubit = context.read<TagEditorCubit>();
        final isSaving = state.status == TagEditorStatus.saving;
        final isLoading = state.status == TagEditorStatus.loading;
        final isAutoFetching = state.isAutoFetching;

        return PopScope(
          canPop: _allowPop || !cubit.hasUnsavedChanges,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _confirmExit(context, cubit);
          },
          child: Scaffold(
            backgroundColor: p.bg,
            appBar: _TagEditorAppBar(
              state: state,
              cubit: cubit,
              isSaving: isSaving,
              isAutoFetching: isAutoFetching,
              onExit: () => _confirmExit(context, cubit),
            ),
            body: isLoading
                ? Center(child: PulsrProgressBar.circular(color: p.accent))
                : _TagEditorBody(
                    state: state,
                    cubit: cubit,
                    isSaving: isSaving,
                    isAutoFetching: isAutoFetching,
                  ),
          ),
        );
      },
    );
  }
}

class _TagEditorAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _TagEditorAppBar({
    required this.state,
    required this.cubit,
    required this.isSaving,
    required this.isAutoFetching,
    required this.onExit,
  });

  final TagEditorState state;
  final TagEditorCubit cubit;
  final bool isSaving;
  final bool isAutoFetching;
  final VoidCallback onExit;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final unsupportedReason = state.isBatchMode
        ? null
        : TagEditorCubit.unsupportedTrackReason(state.song);
    final isReadOnly = unsupportedReason != null;
    final saveDisabled = isSaving || isAutoFetching || isReadOnly;
    return AppBar(
      backgroundColor: p.bg,
      elevation: 0,
      leading: PulsrBackButton(onPressed: onExit),
      title: Text(
        state.isBatchMode
            ? '${context.l10n.browseBatchEdit} (${state.batchSongs.length} ${context.l10n.browseTracks})'
            : context.l10n.tagEditor,
        style: TextStyle(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: AppFontSize.title,
        ),
      ),
      actions: [
        BlocBuilder<TagEditorCubit, TagEditorState>(
          buildWhen: (a, b) =>
              a.title != b.title ||
              a.artist != b.artist ||
              a.album != b.album ||
              a.genre != b.genre ||
              a.year != b.year ||
              a.trackNumber != b.trackNumber ||
              a.discNumber != b.discNumber ||
              a.comment != b.comment ||
              a.lyrics != b.lyrics ||
              a.status != b.status ||
              a.newArtworkPath != b.newArtworkPath ||
              a.removeArtwork != b.removeArtwork,
          builder: (context, _) {
            final canUndo = context.read<TagEditorCubit>().canUndo;
            return IconButton(
              constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget),
              tooltip: context.l10n.undo,
              icon: const Icon(Icons.undo_rounded),
              onPressed: canUndo && !isSaving && !isReadOnly
                  ? () => cubit.undo()
                  : null,
            );
          },
        ),
        TextButton(
          onPressed: saveDisabled ? null : () => cubit.saveTags(),
          child: isSaving
              ? PulsrProgressBar.circular(
                  size: AppSpacing.s18,
                  strokeWidth: 2,
                  color: p.accent,
                )
              : Text(
                  context.l10n.save,
                  style: TextStyle(
                    color: saveDisabled ? p.textTertiary : p.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: AppFontSize.bodyLarge,
                  ),
                ),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}

class _TagEditorBody extends StatelessWidget {
  const _TagEditorBody({
    required this.state,
    required this.cubit,
    required this.isSaving,
    required this.isAutoFetching,
  });

  final TagEditorState state;
  final TagEditorCubit cubit;
  final bool isSaving;
  final bool isAutoFetching;

  @override
  Widget build(BuildContext context) {
    final unsupportedReason = state.isBatchMode
        ? null
        : TagEditorCubit.unsupportedTrackReason(state.song);
    final isReadOnly = unsupportedReason != null;
    final p = context.palette;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Stack(
          children: [
            ExcludeSemantics(
              excluding: isSaving,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s20, vertical: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isReadOnly)
                      Container(
                        key: const ValueKey('tag_editor_readonly_banner'),
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: p.error.withValues(alpha: 0.1),
                          borderRadius: AppRadii.r12All,
                          border: Border.all(
                            color: p.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.lock_outline_rounded,
                                color: p.error, size: 20),
                            const SizedBox(width: AppSpacing.s10),
                            Expanded(
                              child: Text(
                                unsupportedReason,
                                style: TextStyle(
                                  fontSize: AppFontSize.label,
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (state.isBatchMode)
                      _BatchEditBanner(count: state.batchSongs.length),
                    IgnorePointer(
                      ignoring: isReadOnly,
                      child: ExcludeFocus(
                        excluding: isReadOnly,
                        child: Opacity(
                          opacity: isReadOnly ? 0.55 : 1.0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ArtworkPicker(
                                songId: state.song.id,
                                newArtworkPath: state.newArtworkPath,
                                artworkBytes: state.artworkBytes,
                                removeArtwork: state.removeArtwork,
                                onPick: () => cubit.pickArtwork(),
                                onRemove: () => cubit.removeArtworkImage(),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Center(
                                child: _AutoFetchButton(
                                  state: state,
                                  cubit: cubit,
                                  isSaving: isSaving,
                                  isAutoFetching: isAutoFetching,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s20),
                              _TagFields(state: state, cubit: cubit),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            ),
            if (isSaving) _SavingOverlay(state: state),
          ],
        ),
      ),
    );
  }
}

class _BatchEditBanner extends StatelessWidget {
  const _BatchEditBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: p.accent.withValues(alpha: 0.12),
        borderRadius: AppRadii.r12All,
        border: Border.all(color: p.accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.checklist_rounded, color: p.accent, size: 20),
          const SizedBox(width: AppSpacing.s10),
          Expanded(
            child: Text(
              context.l10n.browseBatchEditingBody(count),
              style: TextStyle(
                  fontSize: AppFontSize.label,
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoFetchButton extends StatefulWidget {
  const _AutoFetchButton({
    required this.state,
    required this.cubit,
    required this.isSaving,
    required this.isAutoFetching,
  });

  final TagEditorState state;
  final TagEditorCubit cubit;
  final bool isSaving;
  final bool isAutoFetching;

  @override
  State<_AutoFetchButton> createState() => _AutoFetchButtonState();
}

class _AutoFetchButtonState extends State<_AutoFetchButton> {
  bool _inFlight = false;

  Future<void> _run(BuildContext context) async {
    if (_inFlight ||
        widget.cubit.state.isAutoFetching ||
        widget.isAutoFetching ||
        widget.isSaving) {
      return;
    }
    setState(() => _inFlight = true);
    final p = context.palette;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      if (widget.state.isBatchMode) {
        final resolved = await widget.cubit.autoFetchBatchTags();
        if (!context.mounted) return;
        final message = resolved > 0
            ? 'Online metadata filled for $resolved track${resolved == 1 ? '' : 's'} (shared fields only)'
            : context.l10n.noOnlineMetadata;
        messenger?.clearSnackBars();
        messenger?.showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: resolved > 0 ? p.accent : null,
          ),
        );
        return;
      }

      widget.cubit.setAutoFetching(true);
      final List<OnlineTrackMetadata> matches;
      try {
        matches = await widget.cubit.searchOnlineMatches();
      } finally {
        if (!widget.cubit.isClosed) {
          widget.cubit.setAutoFetching(false);
        }
      }
      if (!context.mounted) return;
      if (matches.isEmpty) {
        messenger?.clearSnackBars();
        messenger?.showSnackBar(
            SnackBar(content: Text(context.l10n.noOnlineMetadata)));
        return;
      }

      if (matches.length == 1) {
        final ok = await widget.cubit.applyMetadataResult(matches.first);
        if (ok && context.mounted) {
          messenger?.clearSnackBars();
          messenger?.showSnackBar(SnackBar(
            content: Text(context.l10n.onlineMetadataApplied),
            backgroundColor: p.accent,
          ));
        }
        return;
      }

      final selected =
          await PulsrSheetHelper.showPulsrSheet<OnlineTrackMetadata>(
        context: context,
        builder: (ctx) => _MetadataMatchSheet(matches: matches),
      );

      if (selected != null && context.mounted) {
        final ok = await widget.cubit.applyMetadataResult(selected);
        if (ok && context.mounted) {
          messenger?.clearSnackBars();
          messenger?.showSnackBar(SnackBar(
            content: Text(context.l10n.onlineMetadataApplied),
            backgroundColor: p.accent,
          ));
        }
      }
    } finally {
      if (mounted) setState(() => _inFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final locked = _inFlight || widget.isAutoFetching || widget.isSaving;
    return OutlinedButton.icon(
      onPressed: locked ? null : () => _run(context),
      icon: widget.isAutoFetching
          ? PulsrProgressBar.circular(
              size: AppSpacing.md,
              strokeWidth: 2,
              color: p.accent,
            )
          : Icon(Icons.auto_awesome_rounded, size: 18, color: p.accent),
      label: Text(
        widget.isAutoFetching
            ? context.l10n.browseSearchingOnlineMetadata
            : context.l10n.browseAutoFetchTags,
        style: TextStyle(
          color: p.accent,
          fontWeight: FontWeight.w600,
          fontSize: AppFontSize.body,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: p.accent.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.r12All,
        ),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.s10),
      ),
    );
  }
}

class _MetadataMatchSheet extends StatelessWidget {
  const _MetadataMatchSheet({required this.matches});

  final List<OnlineTrackMetadata> matches;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cachePx = (44 * MediaQuery.devicePixelRatioOf(context)).round();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 8),
            child: Text(
              '${context.l10n.browseSelectBestMatch} (${matches.length})',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: AppFontSize.bodyLarge,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: matches.length <= 5,
              itemCount: matches.length,
              separatorBuilder: (_, __) =>
                  Divider(color: p.hairline, height: 1),
              itemBuilder: (ctx, idx) {
                final item = matches[idx];
                return ListTile(
                  leading: item.artworkUrl != null
                      ? ClipRRect(
                          borderRadius: AppRadii.r8All,
                          child: Image.network(
                            item.artworkUrl!,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            cacheWidth: cachePx,
                            cacheHeight: cachePx,
                            loadingBuilder: (context, child, progress) =>
                                progress == null
                                    ? child
                                    : Container(
                                        width: 44,
                                        height: 44,
                                        color: p.surfaceContainer,
                                        child: Center(
                                          child: PulsrProgressBar.circular(
                                            size: 16,
                                            strokeWidth: 2,
                                            color: p.accent,
                                          ),
                                        ),
                                      ),
                            errorBuilder: (_, __, ___) =>
                                Icon(Icons.music_note_rounded, color: p.accent),
                          ),
                        )
                      : Icon(Icons.music_note_rounded, color: p.accent),
                  title: Text(
                    item.title,
                    style: TextStyle(
                        color: p.textPrimary, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${item.artist} • ${item.album}${item.releaseYear != null ? " (${item.releaseYear})" : ""}',
                    style: TextStyle(
                        color: p.textSecondary, fontSize: AppFontSize.label),
                  ),
                  onTap: () => Navigator.of(ctx).pop(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TagFields extends StatelessWidget {
  const _TagFields({required this.state, required this.cubit});

  final TagEditorState state;
  final TagEditorCubit cubit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!state.isBatchMode)
          TagFieldWidget(
            label: context.l10n.songTitle,
            initialValue: state.title,
            icon: Icons.title_rounded,
            onChanged: cubit.updateTitle,
          ),
        TagFieldWidget(
          label: context.l10n.artist,
          initialValue: state.artist,
          icon: Icons.person_outline_rounded,
          onChanged: cubit.updateArtist,
        ),
        TagFieldWidget(
          label: context.l10n.album,
          initialValue: state.album,
          icon: Icons.album_outlined,
          onChanged: cubit.updateAlbum,
        ),
        TagFieldWidget(
          label: context.l10n.genre,
          initialValue: state.genre,
          icon: Icons.category_outlined,
          onChanged: cubit.updateGenre,
        ),
        Row(
          children: [
            Expanded(
              child: TagFieldWidget(
                label: context.l10n.year,
                initialValue: state.year,
                icon: Icons.calendar_today_outlined,
                keyboardType: TextInputType.number,
                onChanged: cubit.updateYear,
              ),
            ),
            if (!state.isBatchMode) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TagFieldWidget(
                  label: context.l10n.trackNumber,
                  initialValue: state.trackNumber,
                  icon: Icons.format_list_numbered_rounded,
                  keyboardType: TextInputType.number,
                  onChanged: cubit.updateTrackNumber,
                ),
              ),
            ],
          ],
        ),
        if (!state.isBatchMode)
          TagFieldWidget(
            label: context.l10n.browseDiscNumber,
            initialValue: state.discNumber,
            icon: Icons.album_outlined,
            keyboardType: TextInputType.number,
            hintText: 'e.g. 1',
            onChanged: cubit.updateDiscNumber,
          ),
        TagFieldWidget(
          label: context.l10n.browseComment,
          initialValue: state.comment,
          icon: Icons.comment_outlined,
          onChanged: cubit.updateComment,
        ),
        if (!state.isBatchMode)
          TagFieldWidget(
            label: context.l10n.lyrics,
            initialValue: state.lyrics,
            icon: Icons.lyrics_outlined,
            maxLines: 4,
            hintText: context.l10n.browseEnterLyrics,
            onChanged: cubit.updateLyrics,
          ),
      ],
    );
  }
}

class _SavingOverlay extends StatelessWidget {
  const _SavingOverlay({required this.state});

  final TagEditorState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        color: AppColors.scrimLight,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              state.isBatchMode && state.batchProgress != null
                  ? SizedBox(
                      width: 180,
                      child: PulsrProgressBar.determinate(
                        value: state.batchProgress!,
                        height: 6,
                        color: p.accent,
                      ),
                    )
                  : PulsrProgressBar.circular(
                      size: 32,
                      strokeWidth: 2.8,
                      color: p.accent,
                    ),
              if (state.isBatchMode && state.batchProgress != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${(state.batchProgress! * 100).toInt()}%',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
