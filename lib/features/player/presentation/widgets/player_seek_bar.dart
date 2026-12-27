import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/services/waveform_service.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/utils/pulsr_haptics.dart';
import '../../../../core/widgets/pulsr_slider.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../settings/cubit/settings_state.dart';
import '../../cubit/player_cubit.dart';
import '../../cubit/player_state.dart';
import 'waveform_seek_bar.dart';

class PlayerSeekBar extends StatefulWidget {
  /// Position shown by the bar.
  ///
  /// Optional for backwards compatibility: when null (the preferred usage from
  /// the player themes), the bar subscribes to `PlayerCubit` position itself
  /// via a [BlocSelector], so position ticks never rebuild the enclosing
  /// theme. When non-null, the given value is used as before.
  final Duration? position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final Color? activeColor;
  final int? songId;
  final String? filePath;
  final String? semanticLabel;
  final Duration? loopPointA;
  final Duration? loopPointB;

  /// When true (default) a subtle "Up Next" strip renders below the bar so the
  /// next track is visible without opening the queue.
  final bool showUpNext;

  /// Dynamic waveform height to adapt across different screen heights.
  final double? waveformHeight;

  /// Test seam: when set, waveform decoding uses this loader instead of
  /// [WaveformService.instance].
  @visibleForTesting
  static Future<List<double>> Function(int songId, String? filePath)?
      waveformLoaderOverride;

  const PlayerSeekBar({
    super.key,
    this.position,
    required this.duration,
    required this.onSeek,
    this.activeColor,
    this.songId,
    this.filePath,
    this.semanticLabel,
    this.loopPointA,
    this.loopPointB,
    this.showUpNext = true,
    this.waveformHeight,
  });

  @override
  State<PlayerSeekBar> createState() => _PlayerSeekBarState();
}

class _PlayerSeekBarState extends State<PlayerSeekBar> {
  bool _showRemaining = false;
  static const Duration _waveformDebounceDelay = Duration(milliseconds: 160);

  double? _dragValue;
  double? _dragStartValue;
  double? _lastHapticCheckMs;
  bool _tapSeekPending = false;
  double? _tapSeekRatio;
  int? _lastSongId;
  String? _lastFilePath;
  Future<List<double>>? _cachedWaveformFuture;
  int _waveformGeneration = 0;
  Timer? _waveformDebounce;

  void _checkHapticBoundaries(
      double oldVal, double newVal, BuildContext context) {
    final markers = <double>[];
    if (widget.loopPointA != null) {
      markers.add(widget.loopPointA!.inMilliseconds.toDouble());
    }
    if (widget.loopPointB != null) {
      markers.add(widget.loopPointB!.inMilliseconds.toDouble());
    }
    try {
      final cubit = context.read<PlayerCubit>();
      for (final seg in cubit.sponsorBlockSegments) {
        markers.add(seg.start.inMilliseconds.toDouble());
        markers.add(seg.end.inMilliseconds.toDouble());
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed(
          '_PlayerSeekBarState._checkHapticBoundaries', e, st);
    }

    final minV = math.min(oldVal, newVal);
    final maxV = math.max(oldVal, newVal);
    for (final marker in markers) {
      if (marker > minV && marker <= maxV) {
        PulsrHaptics.light();
        break;
      }
    }
  }

  @override
  void dispose() {
    _waveformDebounce?.cancel();
    _waveformDebounce = null;
    super.dispose();
  }

  /// Debounces the decode so rapid browsing does not start a decode per track,
  /// and drops any late result whose song has since been replaced.
  Future<List<double>> _requestWaveform(
      int songId, String? filePath, int generation) {
    final completer = Completer<List<double>>();
    _waveformDebounce?.cancel();
    _waveformDebounce = Timer(_waveformDebounceDelay, () async {
      _waveformDebounce = null;
      if (generation != _waveformGeneration) {
        completer.complete(const <double>[]);
        return;
      }
      try {
        final loader = PlayerSeekBar.waveformLoaderOverride;
        final samples = loader != null
            ? await loader(songId, filePath)
            : await WaveformService.instance
                .getWaveform(songId: songId, filePath: filePath);
        completer.complete(
            generation == _waveformGeneration ? samples : const <double>[]);
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });
    return completer.future;
  }

  @override
  void didUpdateWidget(PlayerSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songId != widget.songId ||
        oldWidget.filePath != widget.filePath) {
      _dragValue = null;
      _tapSeekPending = false;
      _tapSeekRatio = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final songId =
        context.select<PlayerCubit, int?>((c) => c.state.currentSong?.id);
    final songPath =
        context.select<PlayerCubit, String?>((c) => c.state.currentSong?.path);
    final waveformEnabled = context
        .select<SettingsCubit, bool>((c) => c.state.waveformSeekBarEnabled);
    final sliderStyle = context.select<SettingsCubit, PlayerSliderStyle>(
      (c) => c.state.playerSliderStyle,
    );
    final isBuffering =
        context.select<PlayerCubit, bool>((c) => c.state.isBuffering);

    final effectiveSongId = widget.songId ?? songId;
    final effectiveFilePath = widget.filePath ?? songPath;

    double crossfadeSec = 0.0;
    try {
      crossfadeSec = context.select<SettingsCubit, double>(
        (c) => c.state.crossfadeSeconds,
      );
    } on ProviderNotFoundException {
      // M-2: Only catch missing-provider failures, not all exceptions.
      final fallback =
          getIt.isRegistered<SettingsCubit>() ? getIt<SettingsCubit>() : null;
      crossfadeSec = fallback?.state.crossfadeSeconds ?? 0.0;
    }

    if (_lastSongId != effectiveSongId || _lastFilePath != effectiveFilePath) {
      _lastSongId = effectiveSongId;
      _lastFilePath = effectiveFilePath;
      _dragValue = null;
      _tapSeekPending = false;
      _tapSeekRatio = null;
      _cachedWaveformFuture = null;
      _waveformGeneration++;
      _waveformDebounce?.cancel();
      _waveformDebounce = null;
    }

    final Widget seekWidget;
    // An explicit capsule/wavy/minimal style wins over the waveform toggle;
    // enabling the waveform through the settings action already normalizes the
    // style back to [PlayerSliderStyle.normal].
    final showWaveform = waveformEnabled &&
        sliderStyle == PlayerSliderStyle.normal &&
        effectiveSongId != null;
    if (showWaveform) {
      final instantSamples = WaveformService.instance.getInstantWaveform(
        songId: effectiveSongId,
        filePath: effectiveFilePath,
      );

      _cachedWaveformFuture ??= _requestWaveform(
          effectiveSongId, effectiveFilePath, _waveformGeneration);

      seekWidget = FutureBuilder<List<double>>(
        key: ValueKey(effectiveSongId),
        initialData: instantSamples,
        future: _cachedWaveformFuture,
        builder: (context, snapshot) {
          final samples = (snapshot.hasData && snapshot.data!.isNotEmpty)
              ? snapshot.data!
              : instantSamples;

          if (samples.isNotEmpty) {
            return _withPosition((position) => WaveformSeekBar(
                  position: position,
                  duration: widget.duration,
                  onSeek: widget.onSeek,
                  samples: samples,
                  enabled: !isBuffering,
                  activeColor: widget.activeColor ?? context.palette.accent,
                  height: widget.waveformHeight ?? 44.0,
                  semanticLabel: widget.semanticLabel,
                  loopPointA: widget.loopPointA,
                  loopPointB: widget.loopPointB,
                  crossfadeDuration: crossfadeSec > 0
                      ? Duration(milliseconds: (crossfadeSec * 1000).round())
                      : null,
                ));
          }
          if (snapshot.hasError) {
            ErrorLogger.log(
              'Waveform calculation failed for song $effectiveSongId',
              error: snapshot.error,
              stackTrace: snapshot.stackTrace,
              category: 'WaveformSeekBar',
            );
          }
          // Accurate fallback while waveform is computing or on failure
          return _buildStandardSeekBar(context, crossfadeSec, !isBuffering);
        },
      );
    } else {
      seekWidget = _buildStandardSeekBar(context, crossfadeSec, !isBuffering);
    }

    return _withUpNext(seekWidget);
  }

  /// Adds the "Up Next" strip below the seek bar (shared by every theme).
  Widget _withUpNext(Widget seek) {
    if (!widget.showUpNext) return seek;
    final nextTrackInfo = context.select<PlayerCubit,
        ({String title, String? artist, bool isRepeatOne})?>((c) {
      final q = c.state.queue;
      final i = c.state.currentIndex;
      final repeat = c.state.repeatMode;
      if (repeat == PlayerRepeatMode.one) {
        final song = (i >= 0 && i < q.length) ? q[i] : c.state.currentSong;
        if (song == null || song.title.isEmpty) return null;
        return (title: song.title, artist: song.artist, isRepeatOne: true);
      }
      if (i >= 0 && i + 1 < q.length) {
        final song = q[i + 1];
        if (song.title.isEmpty) return null;
        return (title: song.title, artist: song.artist, isRepeatOne: false);
      }
      if (repeat == PlayerRepeatMode.all && q.isNotEmpty) {
        final song = q[0];
        if (song.title.isEmpty) return null;
        return (title: song.title, artist: song.artist, isRepeatOne: false);
      }
      return null;
    });
    if (nextTrackInfo == null) return seek;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [seek, _upNextRow(context, nextTrackInfo)],
    );
  }

  Widget _upNextRow(
    BuildContext context,
    ({String title, String? artist, bool isRepeatOne}) nextTrackInfo,
  ) {
    final p = context.palette;
    final cubit = context.read<PlayerCubit>();
    final displayText = (nextTrackInfo.artist != null &&
            nextTrackInfo.artist!.isNotEmpty &&
            !nextTrackInfo.title
                .toLowerCase()
                .contains(nextTrackInfo.artist!.toLowerCase()))
        ? '${nextTrackInfo.artist} • ${nextTrackInfo.title}'
        : nextTrackInfo.title;

    final isCompact =
        widget.waveformHeight != null && widget.waveformHeight! < 38.0;

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.lg,
        end: AppSpacing.lg,
        top: isCompact ? 3.0 : AppSpacing.xs,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          PulsrHaptics.selectionClick();
          cubit.toggleQueueVisibility();
        },
        child: Container(
          // The strip opens the queue; keep a 48dp touch target even when the
          // visual row is compact.
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xs,
            isCompact ? 3.0 : AppSpacing.xxs,
            AppSpacing.s8,
            isCompact ? 3.0 : AppSpacing.xxs,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [
                Color.alphaBlend(
                  (widget.activeColor ?? p.accent)
                      .withValues(alpha: p.isDark ? 0.12 : 0.08),
                  p.surfaceContainerHigh.withValues(alpha: 0.72),
                ),
                p.surfaceContainer.withValues(alpha: 0.50),
              ],
            ),
            borderRadius: AppRadii.r12All,
            border: Border.all(
              color: (widget.activeColor ?? p.accent).withValues(alpha: 0.22),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s6,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color:
                      (widget.activeColor ?? p.accent).withValues(alpha: 0.16),
                  borderRadius: AppRadii.r6All,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      nextTrackInfo.isRepeatOne
                          ? Icons.repeat_one_rounded
                          : Icons.skip_next_rounded,
                      size: 13,
                      color: (widget.activeColor ?? p.accent),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      nextTrackInfo.isRepeatOne
                          ? context.l10n.repeatOne
                          : context.l10n.upNext,
                      style: TextStyle(
                        color: (widget.activeColor ?? p.accent),
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w800,
                        letterSpacing: AppTracking.overline,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  displayText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Icon(
                Icons.queue_music_rounded,
                size: 14,
                color: p.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// When no position was passed in (preferred path), narrow the position
  /// subscription to this subtree so per-tick rebuilds stop at the seek bar.
  Widget _withPosition(Widget Function(Duration position) build) {
    final provided = widget.position;
    if (provided != null) return build(provided);
    return _PlayerPositionScope(builder: build);
  }

  Widget _buildStandardSeekBar(BuildContext context,
      [double crossfadeSec = 0.0, bool enabled = true]) {
    bool isPlaying = false;
    try {
      isPlaying = context.select<PlayerCubit, bool>((c) => c.state.isPlaying);
    } on ProviderNotFoundException {
      // M-2: Only catch missing-provider failures, not all exceptions.
      final fallback =
          getIt.isRegistered<PlayerCubit>() ? getIt<PlayerCubit>() : null;
      isPlaying = fallback?.state.isPlaying ?? false;
    }
    final sliderStyle = context.select<SettingsCubit, PlayerSliderStyle>(
      (c) => c.state.playerSliderStyle,
    );
    return _withPosition((position) {
      final p = context.palette;
      final double maxDuration = widget.duration.inMilliseconds.toDouble();
      final double currentPos = position.inMilliseconds.toDouble();
      final double effectiveValue = (_dragValue ?? currentPos)
          .clamp(0.0, maxDuration > 0 ? maxDuration : 1.0);
      final isDragging = _dragValue != null;
      final currentDuration =
          isDragging ? Duration(milliseconds: _dragValue!.round()) : position;
      final valueLabel =
          '${Formatters.formatDuration(currentDuration)} / ${Formatters.formatDuration(widget.duration)}';
      final semanticLabel = widget.semanticLabel ?? context.l10n.seekLabel;

      Duration clampDuration(Duration d) {
        if (d < Duration.zero) return Duration.zero;
        if (d > widget.duration) return widget.duration;
        return d;
      }

      String labelFor(Duration d) =>
          '${Formatters.formatDuration(d)} / ${Formatters.formatDuration(widget.duration)}';
      final increasedLabel = labelFor(
          clampDuration(currentDuration + const Duration(seconds: 10)));
      final decreasedLabel = labelFor(
          clampDuration(currentDuration - const Duration(seconds: 10)));

      return Directionality(
        textDirection: Directionality.of(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Modern wavy gesture-driven scrubber with interactive magnification & floating pill
              LayoutBuilder(
                builder: (context, constraints) {
                  final trackWidth = constraints.maxWidth;
                  final ratio = maxDuration > 0
                      ? (effectiveValue / maxDuration).clamp(0.0, 1.0)
                      : 0.0;
                  final deltaMs =
                      (_dragStartValue != null && _dragValue != null)
                          ? (_dragValue! - _dragStartValue!).round()
                          : 0;
                  final deltaStr = deltaMs == 0
                      ? '±0:00'
                      : '${deltaMs > 0 ? '+' : '-'}${Formatters.formatDuration(Duration(milliseconds: deltaMs.abs()))}';

                  return Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Semantics(
                        slider: true,
                        label: semanticLabel,
                        // The child PulsrSlider publishes its own slider node
                        // with a percentage value; without this exclusion the
                        // same control appeared twice (time and percent) and
                        // both increase handlers seeked 10s.
                        excludeSemantics: true,
                        value: valueLabel,
                        increasedValue: increasedLabel,
                        decreasedValue: decreasedLabel,
                        onIncrease: enabled
                            ? () => widget.onSeek(clampDuration(
                                currentDuration + const Duration(seconds: 10)))
                            : null,
                        onDecrease: enabled
                            ? () => widget.onSeek(clampDuration(
                                currentDuration - const Duration(seconds: 10)))
                            : null,
                        child: AnimatedContainer(
                          duration: context.motionMs(200),
                          curve: context.motionCurve(PulsrMotion.enter),
                          height: isDragging ? 43.2 : 32.0,
                          child: RepaintBoundary(
                            child: PulsrSlider(
                              value: effectiveValue,
                              min: 0.0,
                              max: maxDuration > 0 ? maxDuration : 1.0,
                              height: isDragging ? 43.2 : 32.0,
                              semanticLabel: semanticLabel,
                              semanticFormatterCallback: (val) =>
                                  labelFor(Duration(milliseconds: val.round())),
                              activeColor: (widget.activeColor ?? p.accent),
                              inactiveColor: p.isDark
                                  ? (sliderStyle == PlayerSliderStyle.capsule
                                      ? p.textPrimary.withValues(alpha: 0.22)
                                      : p.borderStrong)
                                  : (sliderStyle == PlayerSliderStyle.capsule
                                      ? p.textPrimary.withValues(alpha: 0.16)
                                      : p.textPrimary.withValues(alpha: 0.20)),
                              sliderStyle: sliderStyle,
                              isWavy: sliderStyle == PlayerSliderStyle.wavy,
                              animateWave: isPlaying && enabled,
                              onChangeStart: enabled
                                  ? (val) {
                                      PulsrHaptics.selectionClick();
                                      _tapSeekPending = true;
                                      _tapSeekRatio = val.clamp(
                                          0.0, maxDuration.toDouble());
                                      _dragStartValue = _tapSeekRatio;
                                      _lastHapticCheckMs = _tapSeekRatio;
                                      setState(
                                          () => _dragValue = _tapSeekRatio);
                                    }
                                  : null,
                              onChanged: enabled
                                  ? (val) {
                                      final clampedVal = val.clamp(
                                          0.0, maxDuration.toDouble());
                                      if (_tapSeekRatio != null &&
                                          (clampedVal - _tapSeekRatio!).abs() >
                                              200) {
                                        _tapSeekPending = false;
                                      }
                                      if (_lastHapticCheckMs != null) {
                                        if ((clampedVal == 0.0 &&
                                                _lastHapticCheckMs! > 0.0) ||
                                            (clampedVal == maxDuration &&
                                                _lastHapticCheckMs! <
                                                    maxDuration)) {
                                          PulsrHaptics.selectionClick();
                                        }
                                        _checkHapticBoundaries(
                                            _lastHapticCheckMs!,
                                            clampedVal,
                                            context);
                                      }
                                      _lastHapticCheckMs = clampedVal;
                                      setState(() => _dragValue = clampedVal);
                                    }
                                  : (_) {},
                              onChangeEnd: enabled
                                  ? (val) {
                                      final target = (_tapSeekPending &&
                                              _tapSeekRatio != null)
                                          ? _tapSeekRatio!.clamp(
                                              0.0, maxDuration.toDouble())
                                          : val.clamp(
                                              0.0, maxDuration.toDouble());
                                      widget.onSeek(Duration(
                                          milliseconds: target.round()));
                                      setState(() {
                                        _dragValue = null;
                                        _dragStartValue = null;
                                        _lastHapticCheckMs = null;
                                        _tapSeekPending = false;
                                        _tapSeekRatio = null;
                                      });
                                    }
                                  : null,
                              onChangeCancel: enabled
                                  ? () {
                                      setState(() {
                                        _dragValue = null;
                                        _dragStartValue = null;
                                        _lastHapticCheckMs = null;
                                        _tapSeekPending = false;
                                        _tapSeekRatio = null;
                                      });
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      // Floating dual-tone timestamp pill above thumb while dragging
                      if (isDragging &&
                          trackWidth > 70 &&
                          sliderStyle != PlayerSliderStyle.capsule)
                        PositionedDirectional(
                          top: -36,
                          start: (ratio * trackWidth - 54).clamp(
                              0.0, (trackWidth - 108).clamp(0.0, trackWidth)),
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: isDragging ? 1.0 : 0.0,
                              duration: context.motionMs(120),
                              child: AnimatedScale(
                                scale: isDragging ? 1.0 : 0.85,
                                duration: context.motionMs(120),
                                curve: Curves.easeOutBack,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.s8,
                                    vertical: AppSpacing.s4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.surfaceContainerHighest,
                                    borderRadius: AppRadii.r12All,
                                    border: Border.all(
                                      color: (widget.activeColor ?? p.accent)
                                          .withValues(alpha: 0.45),
                                      width: 1.0,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.24),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '${Formatters.formatDuration(currentDuration)} ($deltaStr)',
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: AppFontSize.caption,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xxs),
              // Timestamps & Crossfade Pill
              RepaintBoundary(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: context.motionMs(120),
                      style: TextStyle(
                        color: isDragging
                            ? (widget.activeColor ?? p.accent)
                            : p.textSecondary,
                        fontSize: AppFontSize.label,
                        fontWeight:
                            isDragging ? FontWeight.w700 : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        letterSpacing: AppTracking.label,
                      ),
                      child: Text(Formatters.formatDuration(currentDuration)),
                    ),
                    if (crossfadeSec > 0 &&
                        widget.duration.inSeconds > (crossfadeSec * 2))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.10),
                          borderRadius: AppRadii.r8All,
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.22),
                            width: 0.75,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 11,
                              color: p.accent.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Text(
                              '${crossfadeSec.toStringAsFixed(crossfadeSec.truncateToDouble() == crossfadeSec ? 0 : 1)}s ${context.l10n.browseCrossfade}',
                              style: TextStyle(
                                color: p.accent.withValues(alpha: 0.85),
                                fontSize: AppFontSize.caption,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          setState(() => _showRemaining = !_showRemaining),
                      // Text-only tap target: give it a 48dp box without moving
                      // the timestamp visually.
                      child: Container(
                        height: 48,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          _showRemaining
                              ? (widget.duration > currentDuration
                                  ? '-${Formatters.formatDuration(widget.duration - currentDuration)}'
                                  : '0:00')
                              : Formatters.formatDuration(widget.duration),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: AppFontSize.label,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            letterSpacing: AppTracking.label,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _PlayerPositionScope extends StatelessWidget {
  final Widget Function(Duration position) builder;
  const _PlayerPositionScope({required this.builder});

  @override
  Widget build(BuildContext context) {
    final active = TickerMode.valuesOf(context).enabled;
    Duration position;
    try {
      // When NowPlayingScreen is covered by a modal sheet (TickerMode off),
      // avoid subscribing to 10Hz position ticks so the cached RepaintBoundary
      // behind the sheet stays static instead of invalidating every 100ms.
      position = active
          ? context.select<PlayerCubit, Duration>((c) => c.state.position)
          : context.read<PlayerCubit>().state.position;
    } on ProviderNotFoundException {
      // M-2: Only catch missing-provider failures, not all exceptions.
      final fallback =
          getIt.isRegistered<PlayerCubit>() ? getIt<PlayerCubit>() : null;
      position = fallback?.state.position ?? Duration.zero;
    }
    return builder(position);
  }
}
