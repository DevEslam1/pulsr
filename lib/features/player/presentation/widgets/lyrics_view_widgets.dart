part of 'lyrics_view.dart';

extension _LyricsViewWidgets on _LyricsViewState {
  Widget _buildSourceBadge(LyricsSource source, bool synced) {
    if (source == LyricsSource.none) return const SizedBox.shrink();

    final String label = switch (source) {
      LyricsSource.embedded =>
        synced ? context.l10n.dspEmbedded : context.l10n.dspEmbeddedUnsynced,
      LyricsSource.externalLrc => context.l10n.lyricsSourceExternalLrc,
      LyricsSource.lrclib => synced ? context.l10n.dspLrcLibSynced : 'LRCLIB',
      LyricsSource.ytmusic => 'YouTube Music',
      LyricsSource.none => '',
    };
    final IconData icon = switch (source) {
      LyricsSource.embedded => Icons.music_note,
      LyricsSource.externalLrc => Icons.subtitles_outlined,
      LyricsSource.lrclib => Icons.cloud_done_rounded,
      LyricsSource.ytmusic => Icons.lyrics_rounded,
      LyricsSource.none => Icons.music_note,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s10, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: _activeColor.withValues(alpha: 0.15),
        borderRadius: AppRadii.r12All,
        border: Border.all(
          color: _activeColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _activeColor),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: TextStyle(
              color: _activeColor,
              fontSize: AppFontSize.caption,
              fontWeight: FontWeight.w600,
              letterSpacing: AppTracking.medium,
            ),
          ),
        ],
      ),
    );
  }

  void _openKaraoke() {
    context.push('/karaoke');
  }

  Future<void> _openEditor() async {
    final PlayerCubit cubit;
    try {
      cubit = context.read<PlayerCubit>();
    } catch (_) {
      return;
    }
    final song = cubit.state.currentSong;
    if (song == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: false,
      builder: (_) => LyricsEditorSheet(
        song: song,
        currentPosition: cubit.state.position,
        initialLyrics: cubit.state.lyrics,
        onSave: (lines) async {
          if (cubit.state.currentSong?.id != song.id) {
            messenger?.showSnackBar(SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(l10n.somethingWentWrong),
            ));
            return;
          }
          final persisted =
              await cubit.updateLyrics(lines, expectedSongId: song.id);
          messenger?.showSnackBar(SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
                persisted ? l10n.dspLyricsSaved : l10n.dspLyricsSessionOnly),
          ));
        },
      ),
    );
  }

  Widget _headerIconButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed, {
    Key? key,
  }) {
    return IconButton(
      key: key,
      icon: Icon(icon, color: _activeColor, size: 20),
      tooltip: tooltip,
      constraints: const BoxConstraints(
        minWidth: AppSpacing.minTouchTarget,
        minHeight: AppSpacing.minTouchTarget,
      ),
      onPressed: onPressed,
    );
  }

  Future<void> _toggleTranslation() async {
    if (_isTranslating || widget.lyrics.isEmpty) return;

    if (_translationMode == 0) {
      // Off -> Translate to locale
      _setState(() => _isTranslating = true);
      try {
        final locale =
            Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
        final result = await _translationService.translateLyrics(
          lines: widget.lyrics,
          targetLanguage: locale,
        );
        if (!mounted) return;
        if (result.isSameLanguage) {
          _setState(() => _isTranslating = false);
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(context.l10n.lyricsTranslationUnavailable),
            ),
          );
          return;
        }
        _setState(() {
          _translatedLyrics = result.lines;
          _translationMode = 1;
          _isTranslating = false;
        });
      } catch (e) {
        if (!mounted) return;
        _setState(() => _isTranslating = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.l10n.lyricsTranslationUnavailable),
          ),
        );
      }
    } else if (_translationMode == 1) {
      // Translated -> Romanized
      _setState(() => _isTranslating = true);
      try {
        final result = await _translationService.romanizeLyrics(
          lines: widget.lyrics,
        );
        if (mounted) {
          _setState(() {
            _translatedLyrics = result.lines;
            _translationMode = 2;
            _isTranslating = false;
          });
        }
      } catch (e, st) {
        ErrorLogger.log('Lyrics romanization failed',
            error: e, stackTrace: st, category: 'Lyrics');
        if (!mounted) return;
        _setState(() {
          _translationMode = 0;
          _translatedLyrics = null;
          _isTranslating = false;
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.l10n.lyricsTranslationUnavailable),
          ),
        );
      }
    } else {
      // Romanized -> Off
      _setState(() {
        _translationMode = 0;
        _translatedLyrics = null;
      });
    }
  }

  void _openShareCard({int initialIndex = 0}) {
    PlayerCubit? cubit;
    try {
      cubit = context.read<PlayerCubit>();
    } catch (e, st) {
      ErrorLogger.log('Failed to read PlayerCubit for current song',
          error: e, stackTrace: st, category: 'Lyrics');
    }
    final song = cubit?.state.currentSong;
    final effective = _displayLyrics;
    if (effective.isEmpty) return;
    final activeCol = widget.activeColor ?? context.palette.accent;
    unawaited(LyricsShareSheet.show(
      context: context,
      lyrics: effective,
      song: song,
      activeColor: activeCol,
      initialLineIndex: initialIndex,
      showTranslation: _translationMode > 0,
    ));
  }

  Widget _buildPersistentOffsetChip(PulsrPalette p) {
    final activeCol = widget.activeColor ?? p.accent;
    final label = _formatOffsetMs(_manualOffsetMs);
    return Semantics(
      button: true,
      label: '${context.l10n.lyricsOffsetChipTooltip}: $label',
      child: Tooltip(
        message: context.l10n.lyricsOffsetChipTooltip,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('lyrics_offset_chip'),
                borderRadius: AppRadii.full,
                onTap: () {
                  PulsrHaptics.selectionClick();
                  unawaited(_showOffsetSheet());
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s10,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: activeCol.withValues(alpha: p.isDark ? 0.22 : 0.16),
                    borderRadius: AppRadii.full,
                    border: Border.all(
                      color: activeCol.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sync_rounded, size: 13, color: activeCol),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        label,
                        style: TextStyle(
                          color: activeCol,
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderActions() {
    PlayerCubit? cubit;
    try {
      cubit = context.read<PlayerCubit>();
    } catch (e, st) {
      ErrorLogger.log('Failed to read PlayerCubit for hasSong',
          error: e, stackTrace: st, category: 'Lyrics');
    }
    final hasSong = cubit?.state.currentSong != null;
    final hasLyrics = widget.lyrics.isNotEmpty;
    final isSynced = _isSynced;
    final p = context.palette;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasSong && isSynced) ...[
          _headerIconButton(
            Icons.remove_circle_outline_rounded,
            context.l10n.lyricsOffsetEarlier,
            () {
              PulsrHaptics.selectionClick();
              unawaited(_adjustManualOffset(-100));
            },
            key: const ValueKey('lyrics_offset_minus_btn'),
          ),
          _headerIconButton(
            Icons.add_circle_outline_rounded,
            context.l10n.lyricsOffsetLater,
            () {
              PulsrHaptics.selectionClick();
              unawaited(_adjustManualOffset(100));
            },
            key: const ValueKey('lyrics_offset_plus_btn'),
          ),
        ],
        if (hasSong)
          _headerIconButton(Icons.sync_rounded, context.l10n.settingsSyncOffset,
              () => unawaited(_showOffsetSheet())),
        if (hasSong)
          _headerIconButton(
              Icons.edit_note_rounded, context.l10n.dspEditLyrics, _openEditor),
        if (hasSong && hasLyrics)
          IconButton(
            icon: _isTranslating
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _activeColor,
                    ),
                  )
                : Icon(
                    _translationMode == 0
                        ? Icons.translate_rounded
                        : (_translationMode == 1
                            ? Icons.g_translate_rounded
                            : Icons.spellcheck_rounded),
                    color: _translationMode > 0 ? p.accent : _activeColor,
                    size: 20,
                  ),
            tooltip: _translationMode == 0
                ? context.l10n.lyricsTranslate
                : (_translationMode == 1
                    ? context.l10n.lyricsRomanize
                    : context.l10n.lyricsOriginal),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            onPressed: _toggleTranslation,
          ),
        if (hasSong && hasLyrics)
          _headerIconButton(
            Icons.share_rounded,
            context.l10n.lyricsShareCard,
            () => _openShareCard(),
          ),
        _headerIconButton(Icons.fullscreen_rounded, context.l10n.dspKaraokeMode,
            _openKaraoke),
      ],
    );
  }

  Widget _buildPlainTextList(PulsrPalette p) {
    final isInSplit = PlayerSplitViewScope.of(context);
    return ListView.builder(
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
      padding: EdgeInsets.symmetric(
        vertical: AppSpacing.lg,
        horizontal: isInSplit ? AppSpacing.md : AppSpacing.s20,
      ),
      itemCount: widget.lyrics.length,
      itemBuilder: (context, index) {
        final line = widget.lyrics[index];
        return InkWell(
          onLongPress: () => _openShareCard(initialIndex: index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
            child: Text(
              line.text,
              textAlign: isInSplit ? TextAlign.start : TextAlign.center,
              style: TextStyle(
                fontSize: isInSplit ? 20.0 : AppFontSize.bodyLarge,
                fontWeight: FontWeight.w500,
                color: (isInSplit && !p.isDark)
                    ? p.textPrimary
                    : (isInSplit
                        ? p.textPrimary.withValues(alpha: 0.88)
                        : p.textPrimary),
                height: 1.4,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSyncedLyricView(PulsrPalette p) {
    final isInSplit = PlayerSplitViewScope.of(context);
    final isSeamless = isInSplit || widget.transparentBackground;
    final activeCol = widget.activeColor ?? p.accent;
    final preset = LyricPreset(
      textStyle: TextStyle(
        fontSize: isSeamless ? AppFontSize.titleLarge : AppFontSize.title,
        fontWeight: FontWeight.w600,
        color: (isSeamless && !p.isDark)
            ? p.textSecondary.withValues(alpha: 0.65)
            : (isSeamless
                ? p.textPrimary.withValues(alpha: 0.46)
                : p.textSecondary.withValues(alpha: 0.7)),
        height: isSeamless ? 1.42 : 1.4,
      ),
      activeTextStyle: TextStyle(
        fontSize: isSeamless ? AppFontSize.display : AppFontSize.headline,
        fontWeight: FontWeight.w800,
        color: (isSeamless && !p.isDark)
            ? p.textPrimary
            : (isSeamless ? p.textPrimary : activeCol),
        height: 1.35,
        shadows: p.isCalmDensity
            ? null
            : [
                Shadow(
                  color: activeCol.withValues(alpha: 0.55),
                  blurRadius: 18,
                ),
              ],
      ),
      highlight: LyricHighlight.solid(activeCol),
      textAlign: isInSplit ? TextAlign.start : TextAlign.center,
      contentAlignment: isInSplit
          ? LyricContentAlignment.start
          : LyricContentAlignment.center,
      lineSpacing: isInSplit ? 26 : 20,
      activeAnchor: LyricAnchor.fraction(isInSplit ? 0.36 : 0.42),
      selectionAnchor: LyricAnchor.fraction(isInSplit ? 0.36 : 0.42),
      edgeFade: LyricEdgeFade.pixels(
          top: isInSplit ? 56 : 36, bottom: isInSplit ? 80 : 36),
      selectionSnapDelay: const Duration(seconds: 2),
      resumeDelay: const Duration(seconds: 4),
      scrollAnimation: LyricScrollAnimation.fixed(
        duration: context.motionMs(260),
      ),
    );

    final effectiveLyrics = _displayLyrics;

    return Stack(
      children: [
        if (!_useAdvancedView)
          RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SizedBox(
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  child: LyricView(
                    controller: _lyricController,
                    preset: preset,
                    onLineTap: (details) => _onTapLine(details.seekPosition),
                  ),
                );
              },
            ),
          ),
        if (_useAdvancedView)
          Positioned.fill(
            child: ValueListenableBuilder<Duration>(
              valueListenable: _advancedPosition,
              builder: (context, position, _) => AdvancedLyricsView(
                lyrics: effectiveLyrics,
                currentPosition: position,
                activeColor: activeCol,
                showTranslation: _translationMode > 0,
                onLineTapped: (seekPos) {
                  final target = seekPos +
                      _audibleOffset +
                      Duration(milliseconds: _manualOffsetMs);
                  final effectiveSeek =
                      target.isNegative ? Duration.zero : target;
                  if (widget.onLineTapped != null) {
                    widget.onLineTapped!(effectiveSeek);
                  } else {
                    try {
                      context.read<PlayerCubit>().seek(effectiveSeek);
                    } catch (e, st) {
                      ErrorLogger.log('Failed to seek player from lyrics line',
                          error: e, stackTrace: st, category: 'Lyrics');
                    }
                  }
                  _updateProgress(effectiveSeek);
                },
                onLineLongPressed: (idx) => _openShareCard(initialIndex: idx),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildContent() {
    final source = _effectiveSource;
    final isSynced = _isSynced;
    final p = context.palette;
    final isInSplit = PlayerSplitViewScope.of(context);
    final isSeamless = isInSplit || widget.transparentBackground;
    final topSafe =
        widget.transparentBackground ? MediaQuery.paddingOf(context).top : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: isSeamless
            ? Colors.transparent
            : p.bg.withValues(alpha: p.isDark ? 0.40 : 0.72),
        borderRadius: isSeamless ? BorderRadius.zero : AppRadii.cardRadius,
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(top: topSafe + AppSpacing.xxl),
            child: isSynced ? _buildSyncedLyricView(p) : _buildPlainTextList(p),
          ),
          PositionedDirectional(
            top: topSafe + 4,
            start: 4,
            end: 8,
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _buildHeaderActions(),
                  ),
                ),
                if (_manualOffsetMs != 0) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  _buildPersistentOffsetChip(p),
                ],
                if (source != LyricsSource.none) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  IgnorePointer(
                    child: _buildSourceBadge(source, isSynced),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
