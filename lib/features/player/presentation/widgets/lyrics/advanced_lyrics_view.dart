import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/constants/app_blur.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';
import 'package:pulsr/core/performance/gpu_budget.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/domain/models/lyrics_line.dart';
import '../../themes/player_theme.dart';

import '../../../../../core/utils/pulsr_haptics.dart';

/// Advanced word-level / syllable sweep karaoke lyrics renderer.
///
/// Features:
/// - Syllable sweep fill using `ShaderMask` + `LinearGradient` across word `startMs` & `endMs`.
/// - Subtle glow and physical lift for the active word being sung.
/// - Background vocal detection and styling (italics + muted opacity).
/// - Duet alignment (start vs end alignment per line).
/// - Translation & Romanization sub-line display.
/// - Dynamic auto-scrolling with `Scrollable.ensureVisible(alignment: 0.35)`.
/// - Distance-based opacity and depth-of-field blur.
class AdvancedLyricsView extends StatefulWidget {
  final List<LyricsLine> lyrics;
  final Duration currentPosition;
  final Color activeColor;
  final ValueChanged<Duration>? onLineTapped;
  final void Function(int lineIndex)? onLineLongPressed;
  final bool showTranslation;
  final bool replaceOriginalWithTranslation;

  /// Test-only probe reporting the per-index [GlobalKey] cache whenever it is
  /// pruned or grown. Used by the regression test that the cache tracks the
  /// current lyric set instead of the largest one ever rendered.
  @visibleForTesting
  static void Function(Map<int, GlobalKey> lineKeys)? debugOnLineKeysChanged;

  const AdvancedLyricsView({
    super.key,
    required this.lyrics,
    required this.currentPosition,
    required this.activeColor,
    this.onLineTapped,
    this.onLineLongPressed,
    this.showTranslation = false,
    this.replaceOriginalWithTranslation = false,
  });

  @override
  State<AdvancedLyricsView> createState() => _AdvancedLyricsViewState();
}

class _AdvancedLyricsViewState extends State<AdvancedLyricsView> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _lastActiveIndex = -1;
  bool _userIsScrolling = false;
  DateTime _lastUserScrollTime = DateTime.fromMillisecondsSinceEpoch(0);

  GlobalKey _keyForIndex(int index) {
    final existing = _lineKeys[index];
    if (existing != null) return existing;
    final key = GlobalKey();
    _lineKeys[index] = key;
    _reportLineKeys();
    return key;
  }

  /// Drops cached keys for indices that no longer exist so the map tracks the
  /// current lyric set instead of growing to the largest set ever rendered.
  /// Surviving indices keep their key, preserving `ensureVisible` targeting.
  void _pruneLineKeys(int lineCount) {
    if (_lineKeys.length > lineCount) {
      _lineKeys.removeWhere((index, _) => index >= lineCount);
    }
    _reportLineKeys();
  }

  void _reportLineKeys() {
    final probe = AdvancedLyricsView.debugOnLineKeysChanged;
    if (probe == null) return;
    probe(Map<int, GlobalKey>.unmodifiable(_lineKeys));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final activeIdx = _findActiveIndex(widget.currentPosition);
      if (activeIdx >= 0) {
        _lastActiveIndex = activeIdx;
        _scrollToActiveIndex(activeIdx);
      }
    });
  }

  @override
  void didUpdateWidget(covariant AdvancedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyrics.length != widget.lyrics.length) {
      _pruneLineKeys(widget.lyrics.length);
    }
    final activeIdx = _findActiveIndex(widget.currentPosition);
    if (activeIdx != _lastActiveIndex) {
      _lastActiveIndex = activeIdx;
      _scrollToActiveIndex(activeIdx);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _findActiveIndex(Duration position) {
    if (widget.lyrics.isEmpty) return -1;
    final posMs = position.inMilliseconds;
    int index = -1;
    for (int i = 0; i < widget.lyrics.length; i++) {
      if (widget.lyrics[i].timestamp.inMilliseconds <= posMs) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }

  static const Duration _manualScrollLockDuration = Duration(seconds: 10);

  void _scrollToActiveIndex(int index, {bool force = false}) {
    if (index < 0 || !_scrollController.hasClients) return;
    final now = DateTime.now();
    if (!force &&
        _userIsScrolling &&
        now.difference(_lastUserScrollTime) < _manualScrollLockDuration) {
      return; // Pause auto-scroll while user is manually browsing lyrics
    }
    _userIsScrolling = false;

    final key = _lineKeys[index];
    final currentContext = key?.currentContext;
    if (currentContext != null) {
      Scrollable.ensureVisible(
        currentContext,
        alignment: 0.35,
        duration: context.motionMs(320),
        curve: context.motionCurve(Curves.easeOutCubic),
      );
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final keyAfter = _lineKeys[index];
        final ctx = keyAfter?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.35,
            duration: context.motionMs(320),
            curve: context.motionCurve(Curves.easeOutCubic),
          );
        } else if (_scrollController.hasClients) {
          final targetOffset = (index * 72.0).clamp(
            0.0,
            _scrollController.position.maxScrollExtent,
          );
          if (!PulsrMotion.shouldAnimate(context)) {
            _scrollController.jumpTo(targetOffset);
          } else {
            _scrollController.animateTo(
              targetOffset,
              duration: context.motionMs(320),
              curve: context.motionCurve(Curves.easeOutCubic),
            );
          }
        }
      });
    }
  }

  void _syncToCurrentLine() {
    PulsrHaptics.selectionClick();
    final activeIdx = _findActiveIndex(widget.currentPosition);
    setState(() => _userIsScrolling = false);
    if (activeIdx >= 0) {
      _lastActiveIndex = activeIdx;
      _scrollToActiveIndex(activeIdx, force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activeIdx = _findActiveIndex(widget.currentPosition);
    final posMs = widget.currentPosition.inMilliseconds;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final isInSplit = PlayerSplitViewScope.of(context);

    final Widget listView = NotificationListener<UserScrollNotification>(
      onNotification: (_) {
        _lastUserScrollTime = DateTime.now();
        if (!_userIsScrolling) {
          setState(() => _userIsScrolling = true);
        }
        return false;
      },
      child: ListView.builder(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          vertical: math.max(
            AppSpacing.xxl,
            viewportHeight * (isInSplit ? 0.30 : 0.32),
          ),
          horizontal: isInSplit ? AppSpacing.md : AppSpacing.lg,
        ),
        itemCount: widget.lyrics.length,
        itemBuilder: (context, index) {
          final line = widget.lyrics[index];
          final isActive = index == activeIdx;
          final isPast = index < activeIdx;
          final distance = activeIdx >= 0 ? (index - activeIdx).abs() : 0;

          return KeyedSubtree(
            key: _keyForIndex(index),
            child: _LyricLineWidget(
              line: line,
              positionMs: posMs,
              isActive: isActive,
              isPast: isPast,
              distance: distance,
              activeColor: widget.activeColor,
              palette: p,
              showTranslation: widget.showTranslation,
              replaceOriginalWithTranslation:
                  widget.replaceOriginalWithTranslation,
              onTap: () {
                PulsrHaptics.selectionClick();
                widget.onLineTapped?.call(line.timestamp);
              },
              onLongPress: () {
                widget.onLineLongPressed?.call(index);
              },
            ),
          );
        },
      ),
    );

    final Widget lyricsContent = isInSplit
        ? ShaderMask(
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.fadeStopTransparent,
                  AppColors.fadeStopOpaque,
                  AppColors.fadeStopOpaque,
                  AppColors.fadeStopTransparent,
                ],
                stops: [0.0, 0.08, 0.88, 1.0],
              ).createShader(bounds);
            },
            blendMode: BlendMode.dstIn,
            child: listView,
          )
        : listView;

    return Stack(
      children: [
        lyricsContent,
        if (_userIsScrolling && activeIdx >= 0)
          PositionedDirectional(
            bottom: AppSpacing.md,
            end: isInSplit ? AppSpacing.md : AppSpacing.lg,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('lyrics_sync_pill'),
                borderRadius: AppRadii.full,
                onTap: _syncToCurrentLine,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceContainerHigh.withValues(alpha: 0.92),
                    borderRadius: AppRadii.full,
                    border: Border.all(
                      color: widget.activeColor.withValues(alpha: 0.45),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.my_location_rounded,
                        size: 15,
                        color: widget.activeColor,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Sync',
                        style: TextStyle(
                          color: p.textPrimary,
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
      ],
    );
  }
}

class _LyricLineWidget extends StatelessWidget {
  final LyricsLine line;
  final int positionMs;
  final bool isActive;
  final bool isPast;
  final int distance;
  final Color activeColor;
  final PulsrPalette palette;
  final bool showTranslation;
  final bool replaceOriginalWithTranslation;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _LyricLineWidget({
    required this.line,
    required this.positionMs,
    required this.isActive,
    required this.isPast,
    required this.distance,
    required this.activeColor,
    required this.palette,
    required this.showTranslation,
    required this.replaceOriginalWithTranslation,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isBackground = line.isBackgroundLine;
    final alignEnd = line.alignment == LyricAlignment.end;

    final String displayText = (replaceOriginalWithTranslation &&
            (line.translation != null || line.romanization != null))
        ? (line.translation ?? line.romanization ?? line.text)
        : line.text;

    final String? subText = (!replaceOriginalWithTranslation &&
            showTranslation &&
            (line.translation != null || line.romanization != null))
        ? (line.translation ?? line.romanization)
        : null;

    final alignment = alignEnd ? Alignment.centerRight : Alignment.centerLeft;
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;

    double lineOpacity = 1.0;
    double blur = 0.0;
    if (distance == 0) {
      lineOpacity = 1.0;
      blur = 0.0;
    } else if (distance == 1) {
      lineOpacity = 0.72;
      blur = 0.0;
    } else if (distance == 2) {
      lineOpacity = 0.48;
      blur = !GpuBudget.isGpuSaverActive ? 0.6 : 0.0;
    } else {
      lineOpacity = (0.36 - (distance - 3) * 0.04).clamp(0.20, 0.36);
      blur = !GpuBudget.isGpuSaverActive ? 1.2 : 0.0;
    }

    Widget content = Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (line.words.isNotEmpty &&
            isActive &&
            !replaceOriginalWithTranslation)
          _buildWordLevelKaraokeLine(isBackground, alignEnd)
        else
          _buildStandardLine(displayText, isBackground, textAlign, context),
        if (subText != null && subText.isNotEmpty && subText != displayText)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              subText,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: FontWeight.w500,
                fontStyle: FontStyle.italic,
                color: isActive
                    ? activeColor.withValues(alpha: 0.85)
                    : palette.textTertiary,
              ),
            ),
          ),
      ],
    );

    if (blur > 0.0 && AppBlur.canBlur(context)) {
      final clampedBlur = AppBlur.clampSigma(blur);
      content = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: clampedBlur,
          sigmaY: clampedBlur,
        ),
        child: content,
      );
    }

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: AppRadii.r12All,
      child: AnimatedOpacity(
        duration: context.motionMs(260),
        curve: context.motionCurve(Curves.easeOutCubic),
        opacity: lineOpacity,
        child: AnimatedContainer(
          duration: context.motionMs(260),
          curve: context.motionCurve(Curves.easeOutCubic),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.s8,
            horizontal: AppSpacing.sm,
          ),
          alignment: alignment,
          child: AnimatedScale(
            scale: isActive ? 1.04 : 0.96,
            duration: context.motionMs(260),
            curve: Curves.easeOutCubic,
            alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildStandardLine(String text, bool isBackground, TextAlign textAlign,
      BuildContext context) {
    final isInSplit = PlayerSplitViewScope.of(context);
    final TextStyle baseStyle = TextStyle(
      fontSize: isBackground
          ? (isInSplit ? AppFontSize.title : AppFontSize.subtitle)
          : (isActive
              ? (isInSplit ? AppFontSize.display : AppFontSize.titleMedium)
              : (isInSplit ? AppFontSize.titleLarge : AppFontSize.title)),
      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
      fontStyle: isBackground ? FontStyle.italic : FontStyle.normal,
      height: isInSplit ? 1.40 : 1.35,
      color: isActive
          ? palette.textPrimary
          : (palette.isDark
              ? (isInSplit
                  ? palette.textPrimary.withValues(alpha: 0.46)
                  : palette.textSecondary.withValues(alpha: 0.45))
              : palette.textSecondary.withValues(alpha: 0.65)),
      shadows: (isActive && !palette.isCalmDensity)
          ? [
              Shadow(
                color: activeColor.withValues(alpha: 0.55),
                blurRadius: isInSplit ? 20 : 18,
              ),
            ]
          : null,
    );

    return Text(
      text,
      textAlign: textAlign,
      style: baseStyle,
    );
  }

  Widget _buildWordLevelKaraokeLine(bool isBackground, bool alignEnd) {
    return Wrap(
      alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6.0,
      runSpacing: 4.0,
      children: [
        for (final word in line.words)
          _KaraokeWordView(
            word: word,
            positionMs: positionMs,
            activeColor: activeColor,
            palette: palette,
            isBackground: isBackground,
          ),
      ],
    );
  }
}

class _KaraokeWordView extends StatelessWidget {
  final WordTimestamp word;
  final int positionMs;
  final Color activeColor;
  final PulsrPalette palette;
  final bool isBackground;

  const _KaraokeWordView({
    required this.word,
    required this.positionMs,
    required this.activeColor,
    required this.palette,
    required this.isBackground,
  });

  @override
  Widget build(BuildContext context) {
    final progress = word.progressAt(positionMs);
    final isSung = progress >= 1.0;
    final isSinging = progress > 0.0 && progress < 1.0;

    // Lift calculation: peak lift of -3.5dp when in the middle of being sung
    final double lift = isSinging ? -3.5 * math.sin(progress * math.pi) : 0.0;

    final inactiveColor = isBackground
        ? palette.textTertiary.withValues(alpha: 0.4)
        : palette.textSecondary.withValues(alpha: 0.55);

    final style = TextStyle(
      fontSize: isBackground ? AppFontSize.subtitle : AppFontSize.titleMedium,
      fontWeight: (isSung || isSinging) ? FontWeight.w900 : FontWeight.w600,
      fontStyle: isBackground ? FontStyle.italic : FontStyle.normal,
      color: isSung ? activeColor : inactiveColor,
      shadows: palette.isCalmDensity
          ? null
          : (isSinging
              ? [
                  Shadow(
                    color: activeColor.withValues(alpha: 0.65),
                    blurRadius: 18,
                  ),
                  Shadow(
                    color: activeColor.withValues(alpha: 0.4),
                    blurRadius: 6,
                  ),
                ]
              : (isSung
                  ? [
                      Shadow(
                        color: activeColor.withValues(alpha: 0.3),
                        blurRadius: 8,
                      ),
                    ]
                  : null)),
    );

    Widget child = Text(word.word, style: style);

    if (isSinging) {
      if (GpuBudget.isGpuSaverActive) {
        // Fallback: solid highlight text under GPU budget saving
        child = Text(
          word.word,
          style: style.copyWith(color: activeColor),
        );
      } else {
        // Sub-pixel softened syllable sweep gradient fill (0.08 feather window)
        child = ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) {
            final clampedProgress = progress.clamp(0.0, 1.0);
            final p0 = (clampedProgress - 0.04).clamp(0.0, 1.0);
            final p1 = (clampedProgress + 0.04).clamp(0.0, 1.0);
            return LinearGradient(
              colors: [
                activeColor,
                activeColor,
                inactiveColor,
                inactiveColor,
              ],
              stops: [
                0.0,
                p0,
                p1,
                1.0,
              ],
            ).createShader(bounds);
          },
          child: Text(
            word.word,
            style: style.copyWith(color: AppColors.fadeStopOpaque),
          ),
        );
      }
    }

    final double scale =
        isSinging ? (1.0 + 0.04 * math.sin(progress * math.pi)) : 1.0;
    if (scale != 1.0) {
      child = Transform.scale(
        scale: scale,
        alignment: Alignment.center,
        child: child,
      );
    }
    if (lift != 0.0) {
      child = Transform.translate(
        offset: Offset(0, lift),
        child: child,
      );
    }

    return child;
  }
}
