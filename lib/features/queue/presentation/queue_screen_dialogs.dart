part of 'queue_screen.dart';

Future<void> _handleQueueMenuAction(BuildContext context, String value) async {
  final cubit = context.read<PlayerCubit>();
  final playerState = cubit.state;
  switch (value) {
    case 'clear':
      final confirm = await PulsrDialogHelper.showConfirmDialog(
        context,
        title: context.l10n.queue,
        message: context.l10n.clearQueueConfirm,
        icon: Icons.clear_all_rounded,
        confirmLabel: context.l10n.clear,
        isDestructive: true,
      );
      if (confirm == true && context.mounted) {
        PulsrHaptics.destructive();
        SoundFeedbackService.playWarning();
        final removed = List.of(playerState.queue);
        final removedIndex = playerState.currentIndex;
        await cubit.clearQueue();
        if (context.mounted) {
          // Undo for destructive clear (gap 10-03).
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.queueCleared),
              action: SnackBarAction(
                label: context.l10n.undo,
                onPressed: () {
                  PulsrHaptics.confirm();
                  SoundFeedbackService.playSuccess();
                  try {
                    cubit.restoreQueue(removed, removedIndex);
                  } catch (e, st) {
                    ErrorLogger.log(
                      'Queue undo failed',
                      error: e,
                      stackTrace: st,
                      category: 'Queue',
                    );
                  }
                },
              ),
            ),
          );
        }
      }
      break;
    case 'shuffle':
      PulsrHaptics.tap();
      SoundFeedbackService.playClick();
      await cubit.tieredShuffle();
      break;
    case 'autodj':
      // Auto-DJ: append tracks similar to the current song.
      final seed = playerState.currentSong;
      if (seed == null) break;
      // Auto-DJ only needs a similarity pool, not the
      // whole table: bound the UI-isolate fetch so a
      // 20k-track library cannot stall the tap.
      final songsRes = await getIt<GetSongsUseCase>().getAllSongs(limit: 1500);
      if (!context.mounted) break;
      final all =
          songsRes.fold<List<SongsTableData>?>((l) => null, (r) => r);
      if (all == null) {
        PulsrToast.show(
          context,
          message: context.l10n.somethingWentWrong,
          isError: true,
        );
        break;
      }
      if (all.isEmpty) {
        PulsrToast.show(
          context,
          message: context.l10n.autoDjEmpty,
        );
        break;
      }
      final exclude = cubit.state.queue.map((s) => s.id).toSet();
      final dj = getIt<PlaylistSuggestionsService>()
          .buildAutoDjQueue(seed, all, limit: 10, excludeIds: exclude);
      if (!context.mounted) break;
      if (dj.isEmpty) {
        PulsrToast.show(
          context,
          message: context.l10n.autoDjEmpty,
        );
      } else {
        await cubit.addAllToQueue(dj);
        if (context.mounted) {
          PulsrToast.show(
            context,
            message: context.l10n.autoDjAdded(dj.length),
            isSuccess: true,
          );
        }
      }
      break;
    case 'save':
      final defaultName =
          '${context.l10n.queue} ${DateTime.now().toIso8601String().substring(0, 10)}';
      final name = await PulsrDialogHelper.showInputDialog(
        context,
        title: context.l10n.saveAsPlaylist,
        initialText: defaultName,
        icon: Icons.playlist_add_rounded,
        confirmLabel: context.l10n.save,
        cancelLabel: context.l10n.cancel,
      );
      if (name != null && name.isNotEmpty && context.mounted) {
        // Re-read after the dialog await: the queue may have
        // been reordered/cleared while the dialog was open,
        // so the stale `playerState` must not be used.
        final songIds = cubit.state.queue.map((s) => s.id).toList();
        final result = await getIt<PlaylistUseCases>().createPlaylist(name);
        await result.fold(
          (failure) async {
            if (context.mounted) {
              PulsrToast.show(
                context,
                message: '${context.l10n.saveFailed}: ${failure.message}',
                isError: true,
              );
            }
          },
          (playlistId) async {
            final addResult = await getIt<PlaylistUseCases>()
                .addSongsToPlaylist(playlistId, songIds);
            if (!context.mounted) return;
            addResult.fold(
              (failure) {
                PulsrToast.show(
                  context,
                  message: '${context.l10n.saveFailed}: ${failure.message}',
                  isError: true,
                );
              },
              (_) {
                PulsrToast.show(
                  context,
                  message: context.l10n.queueSaved,
                  isSuccess: true,
                );
              },
            );
          },
        );
      }
      break;
  }
}

List<PopupMenuEntry<String>> _buildQueueMenuItems(BuildContext context) {
  final p = context.palette;
  return [
    PopupMenuItem(
      value: 'shuffle',
      child: Row(
        children: [
          const Icon(Icons.shuffle),
          const SizedBox(width: AppSpacing.xs),
          Text(context.l10n.shuffle),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'autodj',
      child: Row(
        children: [
          const Icon(Icons.auto_awesome_rounded),
          const SizedBox(width: AppSpacing.xs),
          Text(context.l10n.autoMix),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'save',
      child: Row(
        children: [
          const Icon(Icons.playlist_add),
          const SizedBox(width: AppSpacing.xs),
          Text(context.l10n.saveAsPlaylist),
        ],
      ),
    ),
    const PopupMenuDivider(),
    PopupMenuItem(
      value: 'clear',
      child: Row(
        children: [
          Icon(Icons.clear_all, color: p.error),
          const SizedBox(width: AppSpacing.xs),
          Text(
            context.l10n.clearQueue,
            style: TextStyle(color: p.error),
          ),
        ],
      ),
    ),
  ];
}
