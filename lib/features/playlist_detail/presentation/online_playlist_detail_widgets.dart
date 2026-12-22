part of 'online_playlist_detail_screen.dart';

extension _OnlinePlaylistDetailWidgets on _OnlinePlaylistDetailScreenState {
  void _onReorder(int oldIndex, int newIndex) {
    final reordered = applyPlaylistReorder(
      items: _tracks,
      oldIndex: oldIndex,
      newIndex: newIndex,
      isSelected: (track) => _selectedVideoIds.contains(track.videoId),
    );
    if (_sameTrackOrder(reordered, _tracks)) return;
    PulsrHaptics.lightImpact();
    final previous = _tracks;
    _setState(() => _tracks = reordered);
    _queueOrderSave(previous, reordered);
  }

  void _moveSelected({required bool toTop}) {
    if (_selectedVideoIds.isEmpty) return;
    final reordered = moveSelectedToEdge(
      items: _tracks,
      isSelected: (track) => _selectedVideoIds.contains(track.videoId),
      toTop: toTop,
    );
    if (_sameTrackOrder(reordered, _tracks)) return;
    PulsrHaptics.selectionClick();
    final previous = _tracks;
    _setState(() => _tracks = reordered);
    _queueOrderSave(previous, reordered);
  }

  Future<int?> _showPositionPickerDialog({
    required BuildContext context,
    required int currentCount,
    int? initialPosition,
  }) async {
    final result = await PulsrDialogHelper.showInputDialog(
      context,
      title: context.l10n.moveToPosition,
      message: context.l10n.enterPosition(currentCount),
      initialText: initialPosition != null ? '$initialPosition' : '1',
      hintText: '1 - $currentCount',
      icon: Icons.format_list_numbered_rounded,
      confirmLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
      keyboardType: TextInputType.number,
    );
    if (result == null) return null;
    final parsed = int.tryParse(result.trim());
    if (parsed == null) return null;
    return parsed.clamp(1, currentCount);
  }

  Future<void> _promptMoveSelectedToPosition() async {
    if (_selectedVideoIds.isEmpty || _tracks.isEmpty) return;
    final targetPos = await _showPositionPickerDialog(
      context: context,
      currentCount: _tracks.length,
    );
    if (targetPos == null) return;
    final targetIndex = targetPos - 1;
    final reordered = moveSelectedToPosition<YtmTrack>(
      items: _tracks,
      isSelected: (track) => _selectedVideoIds.contains(track.videoId),
      targetIndex: targetIndex,
    );
    if (_sameTrackOrder(reordered, _tracks)) return;
    final previous = _tracks;
    _setState(() => _tracks = reordered);
    _queueOrderSave(previous, reordered);
  }

  Future<void> _promptMoveSingleToPosition(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final targetPos = await _showPositionPickerDialog(
      context: context,
      currentCount: _tracks.length,
      initialPosition: index + 1,
    );
    if (targetPos == null) return;
    final targetIndex = targetPos - 1;
    final track = _tracks[index];
    final reordered = moveSelectedToPosition<YtmTrack>(
      items: _tracks,
      isSelected: (t) => t.videoId == track.videoId,
      targetIndex: targetIndex,
    );
    if (_sameTrackOrder(reordered, _tracks)) return;
    final previous = _tracks;
    _setState(() => _tracks = reordered);
    _queueOrderSave(previous, reordered);
  }

  void _moveSingleToEdge(int index, {required bool toTop}) {
    if (index < 0 || index >= _tracks.length) return;
    final track = _tracks[index];
    final reordered = moveSelectedToEdge<YtmTrack>(
      items: _tracks,
      isSelected: (t) => t.videoId == track.videoId,
      toTop: toTop,
    );
    if (_sameTrackOrder(reordered, _tracks)) return;
    PulsrHaptics.selectionClick();
    final previous = _tracks;
    _setState(() => _tracks = reordered);
    _queueOrderSave(previous, reordered);
  }

  Future<void> _showRenameDialog() async {
    final saveFailedText = context.l10n.saveFailed;
    final newTitle = await PulsrDialogHelper.showInputDialog(
      context,
      title: context.l10n.browseRenamePlaylist,
      initialText: _title,
      hintText: context.l10n.playlistName,
      icon: Icons.edit_rounded,
      confirmLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
    );
    if (newTitle != null &&
        newTitle.trim().isNotEmpty &&
        newTitle.trim() != _title) {
      final previousTitle = _title;
      final previousCustomFlag = _hasCustomLocalTitle;
      final trimmed = newTitle.trim();
      _setState(() {
        _title = trimmed;
        _hasCustomLocalTitle = true;
      });
      String? failure;
      try {
        final result =
            await _useCases.renameOnlinePlaylist(_cachePlaylistId, trimmed);
        failure = result.fold((f) => f.message, (_) => null);
      } catch (e) {
        failure = e.toString();
      }
      if (!mounted) return;
      if (failure != null) {
        debugPrint('[ONLINE_PLAYLIST] Failed to rename playlist: $failure');
        _setState(() {
          _title = previousTitle;
          _hasCustomLocalTitle = previousCustomFlag;
        });
        PulsrToast.show(context, message: saveFailedText, isError: true);
        return;
      }
      await _markLocallyRenamed();
      if (!mounted) return;
      try {
        context.read<PlaylistCubit?>()?.syncUpdatedPlaylistFromDetail(
              playlistId: _cachePlaylistId,
              kind: _kind,
              title: trimmed,
              author: _subtitle,
              artworkUrl: _artworkUrl,
              tracks: _tracks,
            );
      } catch (e, st) {
        ErrorLogger.log('Failed to persist reordered online playlist tracks',
            error: e, stackTrace: st, category: 'OnlinePlaylistDetail');
      }
    }
  }

  void _queueOrderSave(List<YtmTrack> previous, List<YtmTrack> next) {
    _reorderedDuringLock++;
    final version = ++_orderSaveVersion;
    final failureText = context.l10n.reorderFailed;
    _orderSaveChain = _orderSaveChain.then((_) async {
      if (version != _orderSaveVersion) return;
      String? failure;
      try {
        final result = await _useCases.reorderOnlinePlaylistTracks(
          _cachePlaylistId,
          [for (final track in next) track.videoId],
        );
        failure = result.fold((f) => f.message, (_) => null);
      } catch (e) {
        failure = e.toString();
      }
      if (!mounted || version != _orderSaveVersion) return;
      if (failure != null) {
        _setState(() => _tracks = previous);
        PulsrToast.show(context, message: failureText, isError: true);
        return;
      }
      _setState(() => _hasCustomOrder = true);
    });
  }

  Widget _buildReorderContent(PulsrPalette p) {
    final selectedCount = _selectedVideoIds.length;
    final allSelected = _tracks.isNotEmpty && selectedCount == _tracks.length;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsetsDirectional.fromSTEB(
            Adaptive.pagePadding(context),
            AppSpacing.sm,
            Adaptive.pagePadding(context),
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: p.surfaceContainer,
            border: Border(bottom: BorderSide(color: p.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(Icons.swap_vert_rounded,
                        size: 16, color: p.accent),
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        selectedCount > 0
                            ? context.l10n.selectedCount(selectedCount)
                            : context.l10n.reorderInstructions,
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.s6,
                runSpacing: AppSpacing.s6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => _selectAllForReorder(!allSelected),
                    icon: Icon(
                      allSelected
                          ? Icons.deselect_rounded
                          : Icons.select_all_rounded,
                      size: 18,
                    ),
                    label: Text(
                      allSelected
                          ? context.l10n.browseDeselect
                          : context.l10n.selectAllAction,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: selectedCount == 0
                        ? null
                        : () => _moveSelected(toTop: true),
                    icon: const Icon(
                      Icons.vertical_align_top_rounded,
                      size: 18,
                    ),
                    label: Text(context.l10n.moveToTop),
                  ),
                  OutlinedButton.icon(
                    onPressed: selectedCount == 0
                        ? null
                        : () => _moveSelected(toTop: false),
                    icon: const Icon(
                      Icons.vertical_align_bottom_rounded,
                      size: 18,
                    ),
                    label: Text(context.l10n.moveToBottom),
                  ),
                  OutlinedButton.icon(
                    onPressed: selectedCount == 0
                        ? null
                        : _promptMoveSelectedToPosition,
                    icon: const Icon(
                      Icons.format_list_numbered_rounded,
                      size: 18,
                    ),
                    label: Text(context.l10n.moveToPosition),
                  ),
                  FilledButton.icon(
                    onPressed: _exitReorderMode,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(context.l10n.reorderDone),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: EdgeInsets.only(
              top: AppSpacing.xs,
              bottom: PulsrLayoutMetrics.scrollBottom(context),
            ),
            itemCount: _tracks.length,
            onReorderItem: _onReorder,
            itemBuilder: (context, index) {
              final track = _tracks[index];
              final selected = _selectedVideoIds.contains(track.videoId);
              return Semantics(
                key: ValueKey('online_reorder_${track.videoId}'),
                container: true,
                selected: selected,
                customSemanticsActions: {
                  CustomSemanticsAction(label: context.l10n.moveToTop): () =>
                      _moveSingleToEdge(index, toTop: true),
                  CustomSemanticsAction(label: context.l10n.moveToBottom): () =>
                      _moveSingleToEdge(index, toTop: false),
                  CustomSemanticsAction(label: context.l10n.moveToPosition):
                      () => _promptMoveSingleToPosition(index),
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: Adaptive.pagePadding(context),
                    vertical: 2,
                  ),
                  child: AnimatedContainer(
                    duration: context.motion(PulsrMotion.state),
                    decoration: BoxDecoration(
                      color: selected
                          ? p.accent.withValues(alpha: p.isDark ? 0.14 : 0.08)
                          : p.surface,
                      borderRadius: AppRadii.r16All,
                      border: Border.all(
                        color: selected
                            ? p.accent.withValues(alpha: 0.35)
                            : Colors.transparent,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _toggleReorderSelection(track.videoId),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: Row(
                            children: [
                              Checkbox(
                                value: selected,
                                onChanged: (_) =>
                                    _toggleReorderSelection(track.videoId),
                                activeColor: p.accent,
                                checkColor: p.onAccent,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadii.circular(AppRadii.r6),
                                ),
                              ),
                              Container(
                                width: 30,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? p.accent.withValues(alpha: 0.2)
                                      : p.surfaceContainerHigh,
                                  borderRadius: AppRadii.r8All,
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color:
                                        selected ? p.accent : p.textSecondary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: AppFontSize.caption,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              ExcludeSemantics(
                                child: CachedArtwork(
                                  id: track.songId,
                                  remoteUrl: track.artworkUrl,
                                  size: 44,
                                  borderRadius: 10,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: AppFontSize.body,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.s2),
                                    Text(
                                      track.artist,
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
                              PopupMenuButton<String>(
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  size: 20,
                                  color: p.textTertiary,
                                ),
                                tooltip: context.l10n.moveToPosition,
                                onSelected: (val) {
                                  if (val == 'top') {
                                    _moveSingleToEdge(index, toTop: true);
                                  } else if (val == 'bottom') {
                                    _moveSingleToEdge(index, toTop: false);
                                  } else if (val == 'position') {
                                    _promptMoveSingleToPosition(index);
                                  }
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: 'top',
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.vertical_align_top_rounded,
                                          size: 18,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(context.l10n.moveToTop),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'position',
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.format_list_numbered_rounded,
                                          size: 18,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(context.l10n.moveToPosition),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'bottom',
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.vertical_align_bottom_rounded,
                                          size: 18,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(context.l10n.moveToBottom),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Semantics(
                                label:
                                    '${context.l10n.reorderSongs}: ${track.title}',
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: AppSpacing.minTouchTarget,
                                      minHeight: AppSpacing.minTouchTarget,
                                    ),
                                    child: Center(
                                      child: Icon(
                                        Icons.drag_handle_rounded,
                                        color: p.textTertiary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
