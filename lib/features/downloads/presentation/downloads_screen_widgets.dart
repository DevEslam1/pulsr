part of 'downloads_screen.dart';

extension _DownloadsScreenWidgets on _DownloadsScreenState {
  Widget _buildTaskTile(
    BuildContext context,
    DownloadTask task,
    bool playable,
    bool isSelected,
    PulsrPalette p,
  ) {
    return Padding(
      key: ValueKey(task.videoId),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
      child: InkWell(
        borderRadius: AppRadii.r16All,
        onLongPress: () {
          Feedback.forLongPress(context);
          _setState(() {
            if (isSelected) {
              _selectedVideoIds.remove(task.videoId);
            } else {
              _selectedVideoIds.add(task.videoId);
            }
          });
        },
        onTap: () {
          if (_isSelectionMode) {
            _setState(() {
              if (isSelected) {
                _selectedVideoIds.remove(task.videoId);
              } else {
                _selectedVideoIds.add(task.videoId);
              }
            });
          } else if (playable) {
            _playCompleted(context, task);
          }
        },
        child: Row(
          children: [
            AnimatedSize(
              duration: context.motion(PulsrMotion.state),
              curve: context.motionCurve(PulsrMotion.enter),
              child: AnimatedSwitcher(
                duration: context.motion(PulsrMotion.state),
                reverseDuration: context.motion(PulsrMotion.state),
                switchInCurve: context.motionCurve(PulsrMotion.enter),
                switchOutCurve: context.motionCurve(PulsrMotion.exit),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SizeTransition(
                    sizeFactor: animation,
                    axis: Axis.horizontal,
                    child: child,
                  ),
                ),
                child: _isSelectionMode
                    ? Row(
                        key: const ValueKey('selection_checkbox_row'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: isSelected,
                            activeColor: p.accent,
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadii.r4All,
                            ),
                            onChanged: (val) {
                              HapticFeedback.selectionClick();
                              _setState(() {
                                if (val == true) {
                                  _selectedVideoIds.add(task.videoId);
                                } else {
                                  _selectedVideoIds.remove(task.videoId);
                                }
                              });
                            },
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                        ],
                      )
                    : const SizedBox.shrink(
                        key: ValueKey('no_selection_checkbox')),
              ),
            ),
            Expanded(
              child: BlocSelector<DownloadsCubit, DownloadsState, DownloadTask>(
                selector: (state) => state.tasks[task.videoId] ?? task,
                builder: (context, latest) => DownloadTile(task: latest),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBulkActionsBar(BuildContext context, List<DownloadTask> tasks) {
    final p = context.palette;
    final l10n = AppLocalizations.of(context)!;
    final isVisible = _isSelectionMode;
    final selectedTasks = isVisible
        ? tasks.where((t) => _selectedVideoIds.contains(t.videoId)).toList()
        : const <DownloadTask>[];
    final hasFailed =
        selectedTasks.any((t) => t.status == DownloadStatus.failed);
    final completedWithSong = selectedTasks
        .where(
            (t) => t.status == DownloadStatus.complete && t.localSongId != null)
        .toList();

    final shouldAnimate = PulsrMotion.shouldAnimate(context);

    return AnimatedSwitcher(
      duration:
          shouldAnimate ? context.motion(PulsrDurations.layout) : Duration.zero,
      reverseDuration:
          shouldAnimate ? context.motion(PulsrDurations.layout) : Duration.zero,
      switchInCurve: context.motionCurve(PulsrMotion.enter),
      switchOutCurve: context.motionCurve(PulsrMotion.exit),
      transitionBuilder: (child, animation) {
        return SizeTransition(
          sizeFactor: animation,
          child: FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
        );
      },
      child: isVisible
          ? SafeArea(
              key: const ValueKey('downloads_bulk_actions_bar'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceContainer,
                  border: Border(top: BorderSide(color: p.hairline)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.scrimAt(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: p.error),
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      label: Text(l10n.delete),
                      onPressed: selectedTasks.isEmpty
                          ? null
                          : () =>
                              _confirmDeleteSelected(context, selectedTasks),
                    ),
                    if (hasFailed)
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: p.accent),
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        label: Text(l10n.retry),
                        onPressed: () =>
                            _retrySelectedFailed(context, selectedTasks),
                      ),
                    if (completedWithSong.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                            foregroundColor: p.textPrimary),
                        icon: const Icon(Icons.playlist_add_rounded, size: 20),
                        label: Text(l10n.addToPlaylist),
                        onPressed: () =>
                            _addSelectedToPlaylist(context, completedWithSong),
                      ),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(
              key: ValueKey('downloads_bulk_actions_bar_empty'),
            ),
    );
  }

  Future<void> _confirmDeleteSelected(
      BuildContext context, List<DownloadTask> selectedTasks) async {
    final l10n = AppLocalizations.of(context)!;
    final count = selectedTasks.length;
    final confirmed = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: l10n.delete,
      message: l10n.removeSelectedDownloadsConfirm(count),
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      isDestructive: true,
    );
    if (confirmed == true && context.mounted) {
      final cubit = context.read<DownloadsCubit>();
      await _deleteTasksBounded(cubit, selectedTasks);
      if (mounted) _setState(() => _selectedVideoIds.clear());
    }
  }

  Future<void> _retrySelectedFailed(
      BuildContext context, List<DownloadTask> selectedTasks) async {
    if (_retryingBatch) return;
    final offlineOnly =
        context.read<SettingsCubit?>()?.state.offlineOnlyMode ?? false;
    if (offlineOnly) {
      PulsrToast.show(
        context,
        message: context.l10n.offlineOnlyMode,
        icon: Icons.wifi_off_rounded,
      );
      return;
    }
    final failedIds = selectedTasks
        .where((t) => t.status == DownloadStatus.failed)
        .map((t) => t.videoId)
        .toList();
    if (failedIds.isEmpty) return;
    final cubit = context.read<DownloadsCubit>();
    _setState(() {
      _retryingBatch = true;
      _selectedVideoIds.clear();
    });
    // Paced inside the cubit: a raw concurrent loop here fired every retry at
    // once and tripped YouTube's 429/bot throttling.
    var queued = 0;
    try {
      queued = await cubit.retryDownloads(failedIds);
    } catch (e, st) {
      ErrorLogger.log('Failed to retry selected downloads',
          error: e, stackTrace: st, category: 'Downloads');
    } finally {
      if (mounted) {
        _setState(() => _retryingBatch = false);
      }
    }
    if (!mounted) return;
    _showRequeued(queued);
  }

  /// Re-queues every failed task with the cubit's pacing and reports the count.
  Future<void> _retryAllFailed() async {
    if (_retryingBatch) return;
    final offlineOnly =
        context.read<SettingsCubit?>()?.state.offlineOnlyMode ?? false;
    if (offlineOnly) {
      PulsrToast.show(
        context,
        message: context.l10n.offlineOnlyMode,
        icon: Icons.wifi_off_rounded,
      );
      return;
    }
    final cubit = context.read<DownloadsCubit>();
    _setState(() => _retryingBatch = true);
    var queued = 0;
    try {
      queued = await cubit.retryAllFailed();
    } catch (e, st) {
      ErrorLogger.log('Failed to retry all downloads',
          error: e, stackTrace: st, category: 'Downloads');
    } finally {
      if (mounted) {
        _setState(() => _retryingBatch = false);
      }
    }
    if (!mounted) return;
    _showRequeued(queued);
  }

  void _showRequeued(int count) {
    if (count <= 0) return;
    PulsrToast.show(
      context,
      message: context.l10n.downloadsRequeued(count),
      icon: Icons.schedule_rounded,
    );
  }

  Future<void> _addSelectedToPlaylist(
      BuildContext context, List<DownloadTask> completedTasks) async {
    final db = _db;
    if (db == null) return;
    final songIds =
        completedTasks.map((t) => t.localSongId).whereType<int>().toSet();
    if (songIds.isEmpty) return;
    final songs = await (db.select(db.songsTable)
          ..where((t) => t.id.isIn(songIds)))
        .get();
    if (songs.isEmpty || !context.mounted) return;
    await AddToPlaylistSheet.show(
      context,
      song: songs.first,
      songs: songs,
    );
    if (mounted) _setState(() => _selectedVideoIds.clear());
  }

  Future<void> _playCompleted(BuildContext context, DownloadTask task) async {
    final localId = task.localSongId;
    final filePath = task.filePath;
    if (localId == null && (filePath == null || filePath.isEmpty)) return;
    final downloadsCubit = context.read<DownloadsCubit>();
    final playerCubit = context.read<PlayerCubit>();
    final l10n = AppLocalizations.of(context)!;
    try {
      final db = _db;
      if (db == null) {
        ErrorLogger.log('Database not available for downloaded song playback',
            category: 'Downloads');
        if (context.mounted) {
          PulsrToast.show(
            context,
            message: l10n.libraryReadError,
            icon: Icons.error_outline_rounded,
            isError: true,
          );
        }
        return;
      }
      var song = localId == null
          ? null
          : await (db.select(db.songsTable)..where((t) => t.id.equals(localId)))
              .getSingleOrNull();
      if (song == null && filePath != null && filePath.isNotEmpty) {
        song = await (db.select(db.songsTable)
              ..where((t) => t.path.equals(filePath)))
            .getSingleOrNull();
      }
      if (!context.mounted || !mounted) return;
      if (song == null) {
        PulsrToast.show(
          context,
          message: l10n.songNotFound,
          icon: Icons.music_off_rounded,
          isError: true,
          actionLabel: l10n.delete,
          onActionPressed: () {
            if (!downloadsCubit.isClosed) {
              downloadsCubit.deleteDownload(task.videoId);
            }
          },
        );
        return;
      }
      if (!playerCubit.isClosed) {
        playerCubit.playSong(song);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to play downloaded song',
          error: e, stackTrace: st, category: 'Downloads');
      if (context.mounted) {
        PulsrToast.show(
          context,
          message: l10n.songNotFound,
          icon: Icons.music_off_rounded,
          isError: true,
        );
      }
    }
  }

  Future<void> _confirmClearCompleted(
      BuildContext context, List<DownloadTask> completedTasks) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: l10n.clear,
      message: l10n.clearCompletedDownloadsConfirm(completedTasks.length),
      confirmLabel: l10n.clear,
      cancelLabel: l10n.cancel,
      isDestructive: true,
    );

    if (confirmed == true && context.mounted) {
      final cubit = context.read<DownloadsCubit>();
      await _deleteTasksBounded(cubit, completedTasks);
    }
  }

  Future<void> _deleteTasksBounded(
    DownloadsCubit cubit,
    List<DownloadTask> tasks, {
    int maxConcurrency = 4,
  }) async {
    for (var i = 0; i < tasks.length; i += maxConcurrency) {
      final end = (i + maxConcurrency < tasks.length)
          ? i + maxConcurrency
          : tasks.length;
      final chunk = tasks.sublist(i, end);
      await Future.wait(chunk.map((t) => cubit.deleteDownload(t.videoId)));
    }
  }
}
