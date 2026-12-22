import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_lyric/flutter_lyric.dart' hide LrcParser;
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/theme/pulsr_button_style.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/utils/lrc_parser.dart';
import '../../../../data/lyrics/lyrics_offset_store.dart';
import '../../../../domain/models/lyrics_line.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../settings/cubit/settings_state.dart';
import '../../cubit/player_cubit.dart';
import '../../cubit/player_state.dart';
import 'lyrics_editor_sheet.dart';
import '../themes/player_theme.dart';
import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../data/lyrics/lyrics_translation_service.dart';
import 'lyrics/advanced_lyrics_view.dart';
import 'lyrics_share_card.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../../core/utils/pulsr_haptics.dart';

class LyricsView extends StatefulWidget {
  /// Playback position used to highlight the active line.
  ///
  /// Optional: when null (preferred usage from player themes), the view derives
  /// position ticks from [PlayerCubit] and forwards them to [LyricController].
  final Duration? currentPosition;
  final List<LyricsLine> lyrics;
  final bool isLoading;
  final Color? activeColor;
  final LyricsSource source;
  final ValueChanged<Duration>? onLineTapped;
  final bool transparentBackground;

  /// Test-only counter of lyric-list scans performed to decide whether lyrics
  /// are time-stamped. Equal-content lyric lists must hit the cache and leave
  /// this unchanged.
  @visibleForTesting
  static int debugSyncedScans = 0;

  const LyricsView({
    super.key,
    this.currentPosition,
    required this.lyrics,
    this.isLoading = false,
    this.activeColor,
    this.source = LyricsSource.none,
    this.onLineTapped,
    this.transparentBackground = false,
  });

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  late final LyricController _lyricController;
  Duration _audibleOffset = Duration.zero;

  // Per-file manual sync correction, persisted via [LyricsOffsetStore].
  final LyricsOffsetStore _offsetStore = LyricsOffsetStore();
  int _manualOffsetMs = 0;
  String? _offsetSongPath;

  // Translation and Advanced Lyrics Suite state
  final LyricsTranslationService _translationService =
      LyricsTranslationService();
  bool _isTranslating = false;
  int _translationMode = 0; // 0: off, 1: translated, 2: romanized
  List<LyricsLine>? _translatedLyrics;
  final ValueNotifier<Duration> _advancedPosition =
      ValueNotifier(Duration.zero);

  bool get _hasWordSync => widget.lyrics.any((l) => l.words.isNotEmpty);
  bool get _useAdvancedView =>
      _hasWordSync ||
      _translationMode > 0 ||
      (PlayerSplitViewScope.of(context) && _isSynced);
  List<LyricsLine> get _displayLyrics =>
      (_translationMode > 0 && _translatedLyrics != null)
          ? _translatedLyrics!
          : widget.lyrics;

  Color get _activeColor => widget.activeColor ?? context.palette.accent;

  // Cached synced check. Freezed player states hand this widget an equal but
  // distinct `lyrics` list on every emission, so an identity (`identical`)
  // cache never hit and the whole list was re-scanned on each build; keying on
  // content makes the cache hit, and storing a snapshot copy means an in-place
  // mutation of `widget.lyrics` cannot return a stale verdict either.
  List<LyricsLine>? _syncedCheckSource;
  bool _syncedCache = false;

  bool get _isSynced {
    final lyrics = widget.lyrics;
    final cachedSource = _syncedCheckSource;
    if (cachedSource == null || !listEquals(cachedSource, lyrics)) {
      _syncedCheckSource = List<LyricsLine>.unmodifiable(lyrics);
      // Synced when any line carries a positive timestamp, OR any line has
      // word-level (enhanced LRC) timing — the latter rescues a synced set
      // whose only/first line sits exactly at 0:00 (which a bare
      // `timestamp > 0` check would misclassify as plain text).
      _syncedCache = lyrics.any(
          (line) => line.timestamp > Duration.zero || line.words.isNotEmpty);
      LyricsView.debugSyncedScans++;
    }
    return _syncedCache;
  }

  LyricsSource get _effectiveSource {
    if (widget.source != LyricsSource.none) return widget.source;
    if (widget.lyrics.isNotEmpty) return widget.lyrics.first.source;
    return LyricsSource.none;
  }

  @override
  void initState() {
    super.initState();
    _lyricController = LyricController();
    _syncLyricsToController();
  }

  void _onTapLine(Duration position) {
    PulsrHaptics.selectionClick();
    if (!mounted) return;
    final target =
        position + _audibleOffset + Duration(milliseconds: _manualOffsetMs);
    final effectiveSeek = target.isNegative ? Duration.zero : target;

    if (widget.onLineTapped != null) {
      widget.onLineTapped!(effectiveSeek);
    } else {
      try {
        context.read<PlayerCubit>().seek(effectiveSeek);
      } catch (e, st) {
        ErrorLogger.log('Lyrics tap seek failed',
            error: e, stackTrace: st, category: 'Lyrics');
      }
    }
    _updateProgress(effectiveSeek);
  }

  void _syncLyricsToController() {
    if (widget.lyrics.isEmpty) {
      _lyricController.clear();
      return;
    }

    if (_isSynced) {
      final lrc = LrcParser.formatToLrc(widget.lyrics);
      _lyricController.load(lrc);

      // Push current position immediately so highlight appears without waiting
      // for the next 200ms tick. Works for both explicit currentPosition and
      // BlocListener-driven mode.
      Duration? pos = widget.currentPosition;
      if (pos == null) {
        try {
          pos = context.read<PlayerCubit>().state.position;
        } catch (e, st) {
          ErrorLogger.log('Lyrics reading PlayerCubit position failed',
              error: e, stackTrace: st, category: 'Lyrics');
        }
      }
      if (pos != null) {
        // Defer one frame so LyricController finishes internal parse.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateProgress(pos!);
        });
      }
    } else {
      // Plain-text lyrics: clear synced controller so stale synced data
      // doesn't leak when switching between synced/plain.
      _lyricController.clear();
    }
  }

  Duration _effectivePosition(Duration position) {
    final manualOffset = Duration(milliseconds: _manualOffsetMs);
    final effective = position - _audibleOffset - manualOffset;
    return effective.isNegative ? Duration.zero : effective;
  }

  void _updateProgress(Duration position) {
    if (!mounted || !_isSynced || widget.lyrics.isEmpty) return;
    final effective = _effectivePosition(position);
    _advancedPosition.value = effective;
    try {
      _lyricController.setPosition(effective);
    } catch (e, st) {
      ErrorLogger.log('Failed to set lyrics progress',
          error: e, stackTrace: st, category: 'Lyrics');
    }
  }

  /// Loads the persisted per-file offset when the current song changes.
  void _syncManualOffset(String? path) {
    if (path == _offsetSongPath) return;
    _offsetSongPath = path;
    if (path == null || path.isEmpty) {
      _applyManualOffset(0);
      return;
    }
    _offsetStore.getOffsetMs(path).catchError((e, st) {
      ErrorLogger.log('Failed to load lyrics manual offset for $path',
          error: e, stackTrace: st, category: 'Lyrics');
      return 0;
    }).then((ms) {
      if (!mounted || _offsetSongPath != path) return;
      _offsetSongPath = path;
      _applyManualOffset(ms);
    });
  }

  void _applyManualOffset(int ms) {
    if (ms == _manualOffsetMs) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _manualOffsetMs = ms);
      Duration? pos = widget.currentPosition;
      if (pos == null) {
        try {
          pos = context.read<PlayerCubit>().state.position;
        } catch (e, st) {
          ErrorLogger.log('PlayerCubit unavailable for manual offset position',
              error: e, stackTrace: st, category: 'Lyrics');
        }
      }
      if (pos != null) _updateProgress(pos);
    });
  }

  void _commitManualOffset(int next) {
    if (mounted) {
      setState(() => _manualOffsetMs = next);
      Duration? pos = widget.currentPosition;
      if (pos == null) {
        try {
          pos = context.read<PlayerCubit>().state.position;
        } catch (e, st) {
          ErrorLogger.log('PlayerCubit unavailable for manual offset position',
              error: e, stackTrace: st, category: 'Lyrics');
        }
      }
      if (pos != null) _updateProgress(pos);
    } else {
      _manualOffsetMs = next;
    }
  }

  String _formatOffsetMs(int ms) => '${ms >= 0 ? '+' : ''}$ms ms';

  Future<void> _applyManualOffsetWithUndo(
    int targetMs, {
    bool showUndoSnack = true,
  }) async {
    final previousMs = _manualOffsetMs;
    final next = targetMs.clamp(-5000, 5000);
    if (next == previousMs) return;

    // Commit synchronously (this runs from a button handler, not build) so
    // rapid consecutive taps accumulate instead of all reading the same stale
    // value while _applyManualOffset's post-frame commit is still pending.
    _commitManualOffset(next);

    final path = _offsetSongPath;
    if (path != null && path.isNotEmpty) {
      if (next == 0) {
        await _offsetStore.clearOffset(path);
      } else {
        await _offsetStore.setOffsetMs(path, next);
      }
    }

    if (showUndoSnack && mounted) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) {
        final l10n = context.l10n;
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(l10n.lyricsOffsetAdjusted(_formatOffsetMs(next))),
            action: SnackBarAction(
              label: l10n.undo,
              onPressed: () {
                unawaited(_applyManualOffsetWithUndo(
                  previousMs,
                  showUndoSnack: false,
                ));
              },
            ),
          ),
        );
      }
    }
  }

  Future<void> _adjustManualOffset(
    int deltaMs, {
    bool showUndoSnack = true,
  }) =>
      _applyManualOffsetWithUndo(
        _manualOffsetMs + deltaMs,
        showUndoSnack: showUndoSnack,
      );

  Future<void> _resetManualOffset() => _applyManualOffsetWithUndo(0);

  Future<void> _showOffsetSheet() async {
    final l10n = context.l10n;
    await PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: false,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final sp = sheetContext.palette;
          final accentCol = widget.activeColor ?? sp.accent;
          return Container(
            padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg, AppSpacing.s20, AppSpacing.lg, AppSpacing.s28),
            decoration: BoxDecoration(
              color: sp.surface,
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.r20)),
              border: Border(top: BorderSide(color: sp.hairline)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.settingsSyncOffset,
                  style: TextStyle(
                      fontSize: AppFontSize.bodyLarge,
                      fontWeight: FontWeight.w800,
                      color: sp.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${_manualOffsetMs >= 0 ? '+' : ''}$_manualOffsetMs ms',
                  style: TextStyle(
                    fontSize: AppFontSize.display,
                    fontWeight: FontWeight.w800,
                    color: accentCol,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final save =
                            _adjustManualOffset(-50, showUndoSnack: false);
                        setSheet(() {});
                        await save;
                      },
                      child: Text(context.l10n.offsetMinus50Ms),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    OutlinedButton(
                      onPressed: () async {
                        final save =
                            _adjustManualOffset(50, showUndoSnack: false);
                        setSheet(() {});
                        await save;
                      },
                      child: Text(context.l10n.offsetPlus50Ms),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton.icon(
                  onPressed: () async {
                    final clear = _resetManualOffset();
                    setSheet(() {});
                    await clear;
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.reset),
                ),
                const SizedBox(height: AppSpacing.xxs),
                FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(l10n.done),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Only reload the controller when the lyrics content or source actually changed,
    // avoiding re-parsing and animation resets caused by Freezed state emissions.
    final lyricsChanged = widget.source != oldWidget.source ||
        (!identical(widget.lyrics, oldWidget.lyrics) &&
            (widget.lyrics.length != oldWidget.lyrics.length ||
                !listEquals(widget.lyrics, oldWidget.lyrics)));
    if (lyricsChanged) {
      _translatedLyrics = null;
      _translationMode = 0;
      _syncLyricsToController();
    }

    if (widget.currentPosition != null &&
        widget.currentPosition != oldWidget.currentPosition) {
      _updateProgress(widget.currentPosition!);
    } else if (lyricsChanged) {
      Duration? pos = widget.currentPosition;
      if (pos == null) {
        try {
          pos = context.read<PlayerCubit>().state.position;
        } catch (e, st) {
          ErrorLogger.log('Failed to read player position for lyrics', error: e, stackTrace: st, category: 'Lyrics');
        }
      }
      if (pos != null) _updateProgress(pos);
    }
  }

  @override
  void dispose() {
    _advancedPosition.dispose();
    _lyricController.dispose();
    _translationService.dispose();
    super.dispose();
  }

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
      setState(() => _isTranslating = true);
      try {
        final locale =
            Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
        final result = await _translationService.translateLyrics(
          lines: widget.lyrics,
          targetLanguage: locale,
        );
        if (!mounted) return;
        if (result.isSameLanguage) {
          setState(() => _isTranslating = false);
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(context.l10n.lyricsTranslationUnavailable),
            ),
          );
          return;
        }
        setState(() {
          _translatedLyrics = result.lines;
          _translationMode = 1;
          _isTranslating = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() => _isTranslating = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.l10n.lyricsTranslationUnavailable),
          ),
        );
      }
    } else if (_translationMode == 1) {
      // Translated -> Romanized
      setState(() => _isTranslating = true);
      try {
        final result = await _translationService.romanizeLyrics(
          lines: widget.lyrics,
        );
        if (mounted) {
          setState(() {
            _translatedLyrics = result.lines;
            _translationMode = 2;
            _isTranslating = false;
          });
        }
      } catch (e, st) {
        ErrorLogger.log('Lyrics romanization failed',
            error: e, stackTrace: st, category: 'Lyrics');
        if (!mounted) return;
        setState(() {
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
      setState(() {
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
      ErrorLogger.log('Failed to read PlayerCubit for current song', error: e, stackTrace: st, category: 'Lyrics');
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
      ErrorLogger.log('Failed to read PlayerCubit for hasSong', error: e, stackTrace: st, category: 'Lyrics');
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
                      ErrorLogger.log('Failed to seek player from lyrics line', error: e, stackTrace: st, category: 'Lyrics');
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    try {
      _audibleOffset = context
          .select<SettingsCubit, Duration>((c) => c.state.audibleLatencyOffset);
    } catch (_) {
      _audibleOffset = Duration.zero;
    }
    try {
      final songKey = context.select<PlayerCubit, String?>((c) {
        final s = c.state.currentSong;
        if (s == null) return null;
        if (s.path.isNotEmpty) return s.path;
        if (s.remoteId != null && s.remoteId!.isNotEmpty) return s.remoteId;
        return 'song_${s.id}';
      });
      _syncManualOffset(songKey);
    } catch (e, st) {
      ErrorLogger.log('Failed to sync manual lyrics offset', error: e, stackTrace: st, category: 'Lyrics');
    }

    if (widget.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: _activeColor),
      );
    }

    if (widget.lyrics.isEmpty) {
      final String noLyricsText = context.l10n.noLyricsFound;
      final topSafe = widget.transparentBackground
          ? MediaQuery.paddingOf(context).top
          : 0.0;

      return Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Container(
            padding: EdgeInsetsDirectional.only(
              top: topSafe,
              start: AppSpacing.lg,
              end: AppSpacing.lg,
              bottom: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lyrics_outlined, size: 48, color: p.textTertiary),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  noLyricsText,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: AppFontSize.bodyLarge,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  context.l10n.placeLrcHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.bodySmall,
                      height: 1.4),
                ),
                const SizedBox(height: AppSpacing.md),
                Builder(
                  builder: (context) {
                    final isCapsule = context.isCapsuleButtons;
                    if (isCapsule) {
                      final lrcRadius = context.buttonRadius(rectRadius: 6.0);
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: lrcRadius,
                          onTap: () {
                            try {
                              context.read<PlayerCubit>().refreshLyrics();
                            } catch (e, st) {
                              ErrorLogger.log('Failed to refresh lyrics on tap', error: e, stackTrace: st, category: 'Lyrics');
                            }
                          },
                          child: Ink(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: PulsrCapsuleStyle.decoration(p,
                                borderRadius: lrcRadius),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.refresh_rounded,
                                  size: 14,
                                  color: PulsrCapsuleStyle.foregroundColor(p),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  context.l10n.searchLyrics,
                                  style: TextStyle(
                                    color: PulsrCapsuleStyle.foregroundColor(p),
                                    fontSize: AppFontSize.label,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    return OutlinedButton.icon(
                      onPressed: () {
                        try {
                          context.read<PlayerCubit>().refreshLyrics();
                        } catch (e, st) {
                          ErrorLogger.log('Failed to refresh lyrics on button press', error: e, stackTrace: st, category: 'Lyrics');
                        }
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(context.l10n.searchLyrics,
                          style: TextStyle(fontSize: AppFontSize.label)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _activeColor,
                        side: BorderSide(
                            color: _activeColor.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r10All),
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget content = _buildContent();

    // Listen to latency offset updates directly so offset slider reacts immediately while paused
    try {
      context.read<SettingsCubit>();
      content = BlocListener<SettingsCubit, SettingsState>(
        listenWhen: (prev, curr) =>
            prev.audibleLatencyOffset != curr.audibleLatencyOffset,
        listener: (context, settingsState) {
          _audibleOffset = settingsState.audibleLatencyOffset;
          Duration? curPos = widget.currentPosition;
          if (curPos == null) {
            try {
              curPos = context.read<PlayerCubit>().state.position;
            } catch (e, st) {
              ErrorLogger.log('Failed to read current position for lyrics gesture', error: e, stackTrace: st, category: 'Lyrics');
            }
          }
          if (curPos != null) {
            _updateProgress(curPos);
          }
        },
        child: content,
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to wrap lyrics view with PlayerCubit listener', error: e, stackTrace: st, category: 'Lyrics');
    }

    // When currentPosition is not explicitly passed, listen to PlayerCubit position ticks
    if (widget.currentPosition == null) {
      try {
        // Resolve the provider inside the guard: the BlocListener only looks it
        // up during mount (outside this try), so without this probe a missing
        // PlayerCubit would throw ProviderNotFoundException.
        context.read<PlayerCubit>();
        content = BlocListener<PlayerCubit, PlayerState>(
          listenWhen: (previous, current) {
            if (!_isSynced) return false;
            return previous.position != current.position ||
                previous.currentSong?.id != current.currentSong?.id;
          },
          listener: (context, state) {
            _updateProgress(state.position);
          },
          child: content,
        );
      } catch (e, st) {
        ErrorLogger.log('Failed to wrap lyrics view with fallback handler', error: e, stackTrace: st, category: 'Lyrics');
      }
    }

    return content;
  }
}
