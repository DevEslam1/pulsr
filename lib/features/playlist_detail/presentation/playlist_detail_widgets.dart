part of 'playlist_detail_screen.dart';

extension _PlaylistDetailWidgets on _PlaylistDetailScreenState {
  Widget _buildPlaylistCover(
    List<SongsTableData> songs,
    PulsrPalette p, {
    double size = 92,
  }) {
    final distinctArts = <({int id, int? albumId, String? remoteUrl})>[];
    final seen = <String>{};
    for (final s in songs) {
      final key = s.artworkUri ?? '${s.albumId ?? s.id}';
      if (seen.add(key)) {
        distinctArts.add((
          id: s.id,
          albumId: s.albumId,
          remoteUrl: s.remoteArtworkUrl ?? s.artworkUri,
        ));
        if (distinctArts.length == 4) break;
      }
    }

    Widget inner;
    if (distinctArts.length >= 4) {
      final half = size / 2;
      inner = SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                CachedArtwork(
                  id: distinctArts[0].id,
                  albumId: distinctArts[0].albumId,
                  remoteUrl: distinctArts[0].remoteUrl,
                  type: ArtworkType.AUDIO,
                  size: half,
                  borderRadius: 0,
                ),
                CachedArtwork(
                  id: distinctArts[1].id,
                  albumId: distinctArts[1].albumId,
                  remoteUrl: distinctArts[1].remoteUrl,
                  type: ArtworkType.AUDIO,
                  size: half,
                  borderRadius: 0,
                ),
              ],
            ),
            Row(
              children: [
                CachedArtwork(
                  id: distinctArts[2].id,
                  albumId: distinctArts[2].albumId,
                  remoteUrl: distinctArts[2].remoteUrl,
                  type: ArtworkType.AUDIO,
                  size: half,
                  borderRadius: 0,
                ),
                CachedArtwork(
                  id: distinctArts[3].id,
                  albumId: distinctArts[3].albumId,
                  remoteUrl: distinctArts[3].remoteUrl,
                  type: ArtworkType.AUDIO,
                  size: half,
                  borderRadius: 0,
                ),
              ],
            ),
          ],
        ),
      );
    } else if (distinctArts.isNotEmpty) {
      inner = CachedArtwork(
        id: distinctArts.first.id,
        albumId: distinctArts.first.albumId,
        remoteUrl: distinctArts.first.remoteUrl,
        type: ArtworkType.AUDIO,
        size: size,
        borderRadius: 0,
      );
    } else {
      inner = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [p.accentContainer, p.surfaceContainerHigh],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(
          playlist.isSmart
              ? Icons.auto_awesome_rounded
              : Icons.queue_music_rounded,
          color: p.accent,
          size: size * 0.42,
        ),
      );
    }

    final cover = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );

    if (widget.isEmbedded) {
      return ExcludeSemantics(child: cover);
    }

    return ExcludeSemantics(
      child: Hero(
        tag: widget.heroTag ?? 'playlist_${playlist.id}',
        child: cover,
      ),
    );
  }

  Widget _buildPlaylistHero(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p,
  ) {
    final totalDurationMs = songs.fold<int>(0, (sum, s) => sum + s.durationMs);

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: Adaptive.pagePadding(context),
        vertical: AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.r20All,
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildPlaylistCover(songs, p, size: 84),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (playlist.isSmart)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: p.accent,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                context.l10n.edit.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: AppTracking.wide,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Semantics(
                      header: true,
                      child: Text(
                        playlist.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: AppFontSize.titleLarge,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    MergeSemantics(
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.l10n.tracksCount(songs.length),
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.label,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (totalDurationMs > 0) ...[
                            ExcludeSemantics(
                              child: Text(
                                '•',
                                style: TextStyle(color: p.textTertiary),
                              ),
                            ),
                            Text(
                              Formatters.formatDurationMs(totalDurationMs),
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.label,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.r14All,
                    ),
                  ),
                  onPressed: () {
                    PulsrHaptics.mediumImpact();
                    context
                        .read<PlayerCubit>()
                        .playSong(songs.first, queue: songs);
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    context.l10n.playAll,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: p.surfaceContainerHigh,
                    foregroundColor: p.textPrimary,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.r14All,
                    ),
                  ),
                  onPressed: () {
                    PulsrHaptics.mediumImpact();
                    final shuffled = List<SongsTableData>.from(songs)
                      ..shuffle();
                    context
                        .read<PlayerCubit>()
                        .playSong(shuffled.first, queue: shuffled);
                  },
                  icon: Icon(Icons.shuffle_rounded, color: p.accent, size: 18),
                  label: Text(
                    context.l10n.shuffle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (AppConfig.ytmEnabled) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  onPressed: () {
                    PulsrHaptics.selectionClick();
                    _downloadPlaylist(context, songs);
                  },
                  icon: const Icon(Icons.download_rounded, size: 20),
                  style: IconButton.styleFrom(
                    backgroundColor: p.accent.withValues(alpha: 0.15),
                    foregroundColor: p.accent,
                  ),
                  tooltip: context.l10n.browseDownloadAllOfflineActive,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReorderContent(BuildContext context, PulsrPalette p) {
    final selectedCount = _selectedReorderIds.length;
    final allSelected =
        _reorderSongs.isNotEmpty && selectedCount == _reorderSongs.length;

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
            itemCount: _reorderSongs.length,
            onReorderItem: _onReorder,
            itemBuilder: (context, index) {
              final song = _reorderSongs[index];
              final selected = _selectedReorderIds.contains(song.id);
              return Semantics(
                key: ValueKey('reorder_song_${song.id}'),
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
                        onTap: () => _toggleReorderSelection(song.id),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: Row(
                            children: [
                              Checkbox(
                                value: selected,
                                onChanged: (_) =>
                                    _toggleReorderSelection(song.id),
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
                                  id: song.id,
                                  albumId: song.albumId,
                                  remoteUrl:
                                      song.remoteArtworkUrl ?? song.artworkUri,
                                  type: ArtworkType.AUDIO,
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
                                      song.title,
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
                                      song.artist,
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
                                    '${context.l10n.reorderSongs}: ${song.title}',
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
