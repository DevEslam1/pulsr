part of 'library_screen.dart';

extension _LibraryScreenActionsPart on _LibraryScreenState {
  Widget _buildBatchActionTile({
    required IconData icon,
    required String title,
    required Color iconColor,
    required PulsrPalette p,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: AppRadii.r12All),
      leading: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.14),
          borderRadius: AppRadii.r10All,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isDestructive ? p.error : p.textPrimary,
          fontWeight: isDestructive ? FontWeight.w700 : FontWeight.w600,
          fontSize: AppFontSize.body,
        ),
      ),
      onTap: onTap,
    );
  }

  void _showBatchActionsSheet(
    BuildContext context,
    LibraryState state,
    LibraryCubit cubit,
    PlayerCubit playerCubit,
  ) {
    final count = state.selectedSongIds.length;
    final p = context.palette;

    PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      builder: (sheetContext) {
        return PulsrBottomSheet(
          title: Text(
            context.l10n.batchActionsSheetTitle,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            context.l10n.batchActionsSelected(count),
            style: TextStyle(color: p.textSecondary),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildBatchActionTile(
                  icon: Icons.playlist_play_rounded,
                  title: context.l10n.playNext,
                  iconColor: p.accent,
                  p: p,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final selected = await cubit.getSelectedSongs();
                    if (!context.mounted) return;
                    SoundFeedbackService.playSuccess(mirrorHaptics: true);
                    for (final s in selected.reversed) {
                      playerCubit.playNext(s);
                    }
                    cubit.clearSelection();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text(context.l10n.addedToQueue(selected.length)),
                      ),
                    );
                  },
                ),
                _buildBatchActionTile(
                  icon: Icons.queue_music_rounded,
                  title: context.l10n.addToQueue,
                  iconColor: p.primary,
                  p: p,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final selected = await cubit.getSelectedSongs();
                    if (!context.mounted) return;
                    SoundFeedbackService.playSuccess(mirrorHaptics: true);
                    for (final s in selected) {
                      playerCubit.addToQueue(s);
                    }
                    cubit.clearSelection();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text(context.l10n.addedToQueue(selected.length)),
                      ),
                    );
                  },
                ),
                _buildBatchActionTile(
                  icon: Icons.playlist_add_rounded,
                  title: context.l10n.addToPlaylist,
                  iconColor: p.info,
                  p: p,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final selected = await cubit.getSelectedSongs();
                    if (!context.mounted) return;
                    if (selected.isNotEmpty) {
                      AddToPlaylistSheet.show(
                        context,
                        song: selected.first,
                        songs: selected,
                      );
                    }
                  },
                ),
                _buildBatchActionTile(
                  icon: Icons.edit_note_rounded,
                  title: context.l10n.browseBatchEditTags,
                  iconColor: p.warning,
                  p: p,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final selected = await cubit.getSelectedSongs();
                    if (!context.mounted) return;
                    if (selected.isNotEmpty) {
                      cubit.clearSelection();
                      context.push('/tag-editor', extra: selected);
                    }
                  },
                ),
                _buildBatchActionTile(
                  icon: Icons.delete_outline_rounded,
                  title: context.l10n.delete,
                  iconColor: p.error,
                  isDestructive: true,
                  p: p,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final confirmed = await PulsrDialogHelper.showConfirmDialog(
                      context,
                      title: context.l10n.delete,
                      message: context.l10n.deleteMultipleConfirmation(count),
                      icon: Icons.delete_outline_rounded,
                      confirmLabel: context.l10n.delete,
                      cancelLabel: context.l10n.cancel,
                      isDestructive: true,
                    );
                    if (confirmed != true || !context.mounted) return;
                    SoundFeedbackService.playWarning(mirrorHaptics: true);
                    final removed = await cubit.deleteSelectedSongs();
                    if (!context.mounted) return;
                    if (removed <= 0) {
                      final err = cubit.state.errorMessage;
                      if (err != null && err.isNotEmpty) {
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(context.l10n.failedToDelete(err)),
                              backgroundColor: p.error,
                            ),
                          );
                      }
                      return;
                    }
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            removed == 1
                                ? context.l10n.songDeleted
                                : context.l10n.songsDeleted,
                          ),
                        ),
                      );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSortAndViewSheet(
    BuildContext context,
    LibraryState state,
    LibraryCubit cubit,
  ) {
    final activeTab = _activeTab;
    final isSongsTab = activeTab == null || activeTab == LibraryTabItem.songs;
    final activeSort = isSongsTab
        ? LibraryTabSortSpec(sortBy: state.sortBy, ascending: state.ascending)
        : _tabSortFor(activeTab.name);
    final customOptions = isSongsTab
        ? null
        : LibraryTabSort.optionsForTab(context, activeTab.name);

    void applySort(String sort, bool asc) {
      if (isSongsTab) {
        cubit.updateSort(sort, asc);
      } else {
        _setTabSort(activeTab.name, sort, asc);
      }
    }

    PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: true,
      builder: (sheetContext) {
        final p = sheetContext.palette;
        final isGrid = state.viewMode == LibraryViewMode.grid;
        return Column(
          key: const ValueKey('library_sort_and_view_sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildSortAndViewActionChip(
                      sheetContext,
                      key: const ValueKey('library_sheet_layout_toggle'),
                      icon: isGrid
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      label: isGrid
                          ? sheetContext.l10n.libraryListView
                          : sheetContext.l10n.libraryGridView,
                      p: p,
                      selected: isGrid,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        cubit.toggleViewMode();
                      },
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _buildSortAndViewActionChip(
                      sheetContext,
                      key: const ValueKey('library_sheet_customize_tabs'),
                      icon: Icons.dashboard_customize_rounded,
                      label: sheetContext.l10n.libraryManageTabs,
                      p: p,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _showManageTabsSheet(context, state);
                      },
                    ),
                    if (_canSelectAllOnActiveTab) ...[
                      const SizedBox(width: AppSpacing.xs),
                      _buildSortAndViewActionChip(
                        sheetContext,
                        key: const ValueKey('library_sheet_select_all'),
                        icon: Icons.select_all_rounded,
                        label: sheetContext.l10n.selectAllAction,
                        p: p,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _selectAllInCurrentTab(state, cubit);
                        },
                      ),
                    ],
                    const SizedBox(width: AppSpacing.xs),
                    _buildSortAndViewActionChip(
                      sheetContext,
                      key: const ValueKey('library_sheet_settings'),
                      icon: Icons.settings_outlined,
                      label: sheetContext.l10n.settings,
                      p: p,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.go('/settings');
                      },
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SortFilterSheet(
                currentSort: activeSort.sortBy,
                ascending: activeSort.ascending,
                options: customOptions,
                onApply: applySort,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSortAndViewActionChip(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required PulsrPalette p,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: AppColors.fadeStopTransparent,
        borderRadius: AppRadii.r12All,
        child: InkWell(
          key: key,
          borderRadius: AppRadii.r12All,
          onTap: () {
            PulsrHaptics.selectionClick();
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
              minWidth: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? p.accent.withValues(alpha: 0.14)
                  : p.surfaceContainer,
              borderRadius: AppRadii.r12All,
              border: Border.all(
                color: selected ? p.accent.withValues(alpha: 0.35) : p.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? p.accent : p.textSecondary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? p.accent : p.textPrimary,
                    fontSize: AppFontSize.label,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showManageTabsSheet(
    BuildContext context,
    LibraryState state,
  ) {
    PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: false,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalContext, setSheetState) {
            final p = modalContext.palette;
            final inactiveTabs = LibraryTabItem.values
                .where((t) => !_activeTabs.contains(t))
                .toList();

            return PulsrBottomSheetContainer(
              title: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          modalContext.l10n.libraryManageTabs,
                          style: TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          modalContext.l10n.libraryTabsReorder(
                            _activeTabs.length,
                            LibraryTabItem.values.length,
                          ),
                          style: TextStyle(
                            fontSize: AppFontSize.caption,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      _resetDefaultTabs();
                      setSheetState(() {});
                    },
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: Text(
                      modalContext.l10n.reset,
                      style: const TextStyle(fontSize: AppFontSize.label),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: p.textSecondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                    ),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(sheetContext).size.height * 0.58,
                  ),
                  child: ReorderableListView.builder(
                    key: ValueKey(
                      'reorder_list_${_activeTabs.map((t) => t.name).join('_')}',
                    ),
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    buildDefaultDragHandles: false,
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, child) {
                          return Material(
                            color: AppColors.fadeStopTransparent,
                            elevation: 6,
                            shadowColor: p.scrimMedium,
                            borderRadius: AppRadii.r18All,
                            child: child,
                          );
                        },
                        child: child,
                      );
                    },
                    itemCount: _activeTabs.length,
                    itemBuilder: (context, i) {
                      final item = _activeTabs[i];
                      return _buildReorderTabRow(
                        modalContext,
                        key: ValueKey('reorder_item_${item.name}'),
                        item: item,
                        state: state,
                        index: i,
                        p: p,
                        onRemove: () {
                          _toggleTab(item);
                          setSheetState(() {});
                        },
                      );
                    },
                    footer: inactiveTabs.isEmpty
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.s6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xxs,
                                    vertical: AppSpacing.xs,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                        color: p.textSecondary,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text(
                                        modalContext.l10n.libraryInactiveTabs(
                                          inactiveTabs.length,
                                        ),
                                        style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: AppFontSize.caption,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: AppTracking.label,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ...inactiveTabs.map(
                                  (item) => _buildInactiveTabRow(
                                    modalContext,
                                    key: ValueKey('inactive_${item.name}'),
                                    item: item,
                                    state: state,
                                    p: p,
                                    onAdd: () {
                                      _toggleTab(item);
                                      setSheetState(() {});
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                    onReorderItem: (oldIndex, newIndex) {
                      _onReorderTabs(oldIndex, newIndex);
                      setSheetState(() {});
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReorderTabRow(
    BuildContext context, {
    required Key key,
    required LibraryTabItem item,
    required LibraryState state,
    required int index,
    required PulsrPalette p,
    required VoidCallback onRemove,
  }) {
    final itemColor = item.color(p);
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.r18All,
        border: Border.all(
          color: p.hairline,
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.xs,
                  end: AppSpacing.s10,
                ),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  color: p.textSecondary,
                  size: 22,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: itemColor.withValues(alpha: 0.15),
                borderRadius: AppRadii.r12All,
              ),
              child: Icon(item.icon, color: itemColor, size: 20),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: AppFontSize.body,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    item.subtitle(context, state),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.label,
                    ),
                  ),
                ],
              ),
            ),
            PulsrSwitch(
              value: true,
              onChanged: _activeTabs.length > 1 ? (_) => onRemove() : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInactiveTabRow(
    BuildContext context, {
    required Key key,
    required LibraryTabItem item,
    required LibraryState state,
    required PulsrPalette p,
    required VoidCallback onAdd,
  }) {
    final itemColor = item.color(p);
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: p.surfaceContainer.withValues(alpha: 0.45),
        borderRadius: AppRadii.r18All,
        border: Border.all(
          color: p.hairline,
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xs,
                end: AppSpacing.s10,
              ),
              child: Icon(
                Icons.drag_indicator_rounded,
                color: p.textSecondary.withValues(alpha: 0.25),
                size: 22,
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: itemColor.withValues(alpha: 0.12),
                borderRadius: AppRadii.r12All,
              ),
              child: Icon(
                item.icon,
                color: itemColor.withValues(alpha: 0.7),
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: AppFontSize.body,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    item.subtitle(context, state),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.label,
                    ),
                  ),
                ],
              ),
            ),
            PulsrSwitch(
              value: false,
              onChanged: (_) => onAdd(),
            ),
          ],
        ),
      ),
    );
  }
}
