part of 'radio_screen.dart';

extension _RadioScreenItemBuilders on _RadioScreenState {
  Widget _buildStationItem(
    BuildContext context, {
    required RadioStation station,
    required PlayerCubit playerCubit,
    required bool isCardMode,
    required bool isCompactLandscape,
  }) {
    final p = context.palette;

    return BlocBuilder<PlayerCubit, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentSong?.path != curr.currentSong?.path ||
          prev.currentSong?.album != curr.currentSong?.album ||
          prev.isPlaying != curr.isPlaying ||
          prev.isBuffering != curr.isBuffering ||
          prev.errorMessage != curr.errorMessage,
      builder: (context, playerState) {
        final isCurrent = playerState.currentSong?.path == station.url;
        final isPlaying = isCurrent && playerState.isPlaying;
        final isBuffering = isCurrent && playerState.isBuffering;
        final errorMessage = isCurrent ? playerState.errorMessage : null;
        final hasError = errorMessage != null && errorMessage.isNotEmpty;
        final icyNowPlaying =
            isCurrent ? (playerState.currentSong?.album.trim() ?? '') : '';

        final langCode = Localizations.localeOf(context).languageCode;
        final isArabic = langCode == 'ar';
        final displayStationName =
            RadioStationStore.localizedStationName(station, langCode);
        final localizedStation = station.copyWith(name: displayStationName);

        final tile = ListTile(
          dense: isCompactLandscape,
          contentPadding: EdgeInsetsDirectional.fromSTEB(
            isCardMode ? AppSpacing.sm : AppSpacing.md,
            isCompactLandscape ? 0 : AppSpacing.xxs,
            isCardMode ? AppSpacing.xs : AppSpacing.sm,
            isCompactLandscape ? 0 : AppSpacing.xxs,
          ),
          leading: _StationArtwork(
            station: station,
            isPlaying: isPlaying,
          ),
          title: MarqueeText(
            text: displayStationName,
            textAlign: TextAlign.start,
            allowUserPause: false,
            showTooltip: false,
            velocity: 28.0,
            blankSpace: 36.0,
            style: TextStyle(
              color: hasError
                  ? p.error
                  : (isCurrent ? p.accent : p.textPrimary),
              fontWeight: FontWeight.w600,
              fontSize: AppFontSize.callout,
            ),
          ),
          subtitle: Row(
            children: [
              if (hasError) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: p.error,
                  ),
                ),
              ] else if (station.genre != null &&
                  station.genre!.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentContainer.withValues(alpha: 0.35),
                    borderRadius: AppRadii.r6All,
                  ),
                  child: Text(
                    station.genre!,
                    style: TextStyle(
                      color: p.accent,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              Expanded(
                child: MarqueeText(
                  text: hasError
                      ? errorMessage
                      : icyNowPlaying.isNotEmpty
                          ? '♫ $icyNowPlaying'
                          : _stationFallbackSubtitle(station,
                              isArabic: isArabic),
                  textAlign: TextAlign.start,
                  allowUserPause: false,
                  showTooltip: false,
                  velocity: 24.0,
                  blankSpace: 32.0,
                  style: TextStyle(
                    color: hasError
                        ? p.error
                        : (icyNowPlaying.isNotEmpty
                            ? p.accent
                            : p.textSecondary),
                    fontWeight: (hasError || icyNowPlaying.isNotEmpty)
                        ? FontWeight.w600
                        : FontWeight.normal,
                    fontSize: AppFontSize.label,
                  ),
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                tooltip: context.l10n.radioEdit,
                icon: Icon(
                  Icons.edit_rounded,
                  color: p.textSecondary,
                  size: 20,
                ),
                onPressed: () => _showAddDialog(initial: station),
              ),
              MergeSemantics(
                child: Semantics(
                  toggled: isPlaying,
                  child: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    tooltip: hasError
                        ? context.l10n.retry
                        : isPlaying
                            ? context.l10n.pause
                            : context.l10n.radioPlay,
                    icon: isBuffering
                        ? PulsrProgressBar.circular(
                            size: 22,
                            strokeWidth: 2.2,
                            color: p.accent,
                          )
                        : Icon(
                            hasError
                                ? Icons.refresh_rounded
                                : isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_fill_rounded,
                            color: hasError ? p.error : p.accent,
                            size: 32,
                          ),
                    onPressed: () {
                      if (hasError) {
                        playerCubit.playRadioStation(localizedStation);
                      } else if (isCurrent) {
                        playerCubit.togglePlayPause();
                      } else {
                        playerCubit.playRadioStation(localizedStation);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          onTap: () {
            if (hasError) {
              playerCubit.playRadioStation(localizedStation);
            } else if (isCurrent) {
              playerCubit.togglePlayPause();
            } else {
              playerCubit.playRadioStation(localizedStation);
            }
          },
          onLongPress: () => _showStationActions(station),
        );

        final semanticTile = Semantics(
          container: true,
          selected: isCurrent,
          customSemanticsActions: {
            CustomSemanticsAction(label: context.l10n.radioEdit): () =>
                _showAddDialog(initial: station),
            CustomSemanticsAction(label: context.l10n.radioDelete): () =>
                _confirmDelete(station),
            CustomSemanticsAction(label: context.l10n.sortRadioCardsTitle):
                () => _showStationActions(station),
          },
          child: tile,
        );

        if (!isCardMode) return semanticTile;

        return Material(
          color: isCurrent
              ? p.accentContainer.withValues(alpha: 0.18)
              : p.surfaceContainer.withValues(alpha: 0.65),
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.r14All,
            side: BorderSide(
              color: isCurrent ? p.accent.withValues(alpha: 0.45) : p.hairline,
              width: isCurrent ? 1.2 : 1.0,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Center(child: semanticTile),
        );
      },
    );
  }

  Widget _buildEmptyLibraryState(
    PulsrPalette p,
    BoxConstraints viewport, {
    required bool isCompactLandscape,
  }) {
    final avatarSize = isCompactLandscape ? 56.0 : 76.0;
    final iconSize = isCompactLandscape ? 28.0 : 38.0;

    return RefreshIndicator(
      onRefresh: _reload,
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: isCompactLandscape ? AppSpacing.md : AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: avatarSize,
                        height: avatarSize,
                        decoration: BoxDecoration(
                          color: p.accentContainer.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.radio_rounded,
                          size: iconSize,
                          color: p.accent,
                        ),
                      ),
                    ),
                    SizedBox(
                      height:
                          isCompactLandscape ? AppSpacing.sm : AppSpacing.s20,
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        context.l10n.radioEmptyTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: AppFontSize.title,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      context.l10n.radioEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppFontSize.bodySmall,
                        height: 1.45,
                      ),
                    ),
                    SizedBox(
                      height:
                          isCompactLandscape ? AppSpacing.md : AppSpacing.lg,
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.s10,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _showAddDialog,
                          icon: const Icon(Icons.add_rounded, size: 20),
                          label: Text(
                            context.l10n.radioAddStation,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: AppSpacing.sm,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadii.r14All,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _importCurated,
                          icon: const Icon(Icons.explore_rounded, size: 18),
                          label: Text(context.l10n.radioCuratedBrowse),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.accent,
                            side: BorderSide(
                              color: p.accent.withValues(alpha: 0.5),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s20,
                              vertical: AppSpacing.sm,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadii.r14All,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioStationActionsSheet extends StatelessWidget {
  final RadioStation station;
  final String displayStationName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onOpenSortSheet;
  final void Function(String sortBy, bool ascending) onSelectSort;

  const _RadioStationActionsSheet({
    required this.station,
    required this.displayStationName,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenSortSheet,
    required this.onSelectSort,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: ValueListenableBuilder<String>(
            valueListenable: RadioStationStore.radioSortBy,
            builder: (context, activeSort, _) {
              return ValueListenableBuilder<bool>(
                valueListenable: RadioStationStore.radioSortAsc,
                builder: (context, activeAsc, _) {
                  final isCustomSort = activeSort != 'default' || !activeAsc;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Row(
                        children: [
                          _StationArtwork(station: station, isPlaying: false),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    displayStationName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: AppFontSize.title,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  station.genre != null &&
                                          station.genre!.isNotEmpty
                                      ? station.genre!
                                      : station.url,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: AppFontSize.caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Divider(color: p.hairline, height: 1),
                      const SizedBox(height: AppSpacing.xs),

                      // Edit tile
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r12All,
                        ),
                        leading: const Icon(Icons.edit_rounded),
                        title: Text(context.l10n.radioEdit),
                        onTap: onEdit,
                      ),

                      // Delete tile
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r12All,
                        ),
                        leading: const Icon(Icons.delete_outline_rounded),
                        title: Text(context.l10n.radioDelete),
                        onTap: onDelete,
                      ),

                      const SizedBox(height: AppSpacing.xs),
                      Divider(color: p.hairline, height: 1),
                      const SizedBox(height: AppSpacing.sm),

                      // Sort section header
                      Row(
                        children: [
                          ExcludeSemantics(
                            child: Icon(Icons.sort_rounded,
                                size: 16, color: p.accent),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Semantics(
                            header: true,
                            child: Text(
                              context.l10n.sortRadioCardsTitle,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.caption,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (isCustomSort)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                              ),
                              onPressed: () {
                                onSelectSort('default', true);
                                PulsrToast.show(
                                  context,
                                  message:
                                      context.l10n.radioCardOrderResetToast,
                                  isSuccess: true,
                                );
                              },
                              icon: Icon(
                                Icons.restart_alt_rounded,
                                size: 15,
                                color: p.accent,
                              ),
                              label: Text(
                                context.l10n.resetRadioCardOrder,
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),

                      // Row of sort chips: Default, A-Z (or Z-A), Recent
                      Row(
                        children: [
                          _RadioSortOptionChip(
                            icon: Icons.auto_awesome_rounded,
                            label: context.l10n.sortRadioCardsDefault,
                            selected: activeSort == 'default' && activeAsc,
                            onTap: () => onSelectSort('default', true),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _RadioSortOptionChip(
                            icon: Icons.sort_by_alpha_rounded,
                            label: (activeSort == 'name' && !activeAsc)
                                ? 'Z–A'
                                : context.l10n.sortRadioCardsAlphabetical,
                            selected: activeSort == 'name',
                            onTap: () {
                              final nextAsc =
                                  activeSort == 'name' ? !activeAsc : true;
                              onSelectSort('name', nextAsc);
                            },
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _RadioSortOptionChip(
                            icon: Icons.history_rounded,
                            label: context.l10n.sortRadioCardsRecent,
                            selected: activeSort == 'recent' ||
                                activeSort == 'lastPlayed',
                            onTap: () => onSelectSort('recent', false),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RadioSortOptionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RadioSortOptionChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadii.r12All,
          child: InkWell(
            borderRadius: AppRadii.r12All,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: AnimatedContainer(
                duration: context.motion(PulsrMotion.layout),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? p.accent.withValues(alpha: 0.16)
                      : p.surfaceContainerHigh.withValues(alpha: 0.55),
                  borderRadius: AppRadii.r12All,
                  border: Border.all(
                    color: selected
                        ? p.accent.withValues(alpha: 0.60)
                        : p.hairline.withValues(alpha: 0.7),
                    width: selected ? 1.2 : 0.8,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        icon,
                        size: 18,
                        color: selected ? p.accent : p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? p.accent : p.textPrimary,
                        fontSize: AppFontSize.caption,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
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
  }
}
