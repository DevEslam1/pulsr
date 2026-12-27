// lib/features/player/presentation/widgets/canvas_backdrop.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/constants/app_blur.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_toast.dart';
import '../../../../data/db/app_database.dart';
import '../../../../services/canvas/canvas_repository.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../settings/cubit/settings_state.dart';

import '../../../../core/utils/pulsr_haptics.dart';

/// Looped video backdrop for Spotify Canvas, Apple Music motion artwork,
/// and Tidal video covers.
///
/// Features:
/// - Smooth video loop via [VideoPlayerController] (muted audio).
/// - 400ms fade-in transition when ready, keeping album art underneath.
/// - Synchronizes play/pause state with playback transport.
/// - Dual placement: full-screen blurred ambient backdrop or inside album art card.
class CanvasBackdrop extends StatefulWidget {
  final SongsTableData? song;
  final bool isPlaying;
  final bool isBackdropMode;
  final Widget? fallbackArtwork;
  final BorderRadius? borderRadius;
  final double blurSigma;
  final CanvasRepository? repository;
  @visibleForTesting
  final VideoPlayerController Function(CanvasArtwork)? controllerFactory;

  const CanvasBackdrop({
    super.key,
    required this.song,
    required this.isPlaying,
    this.isBackdropMode = false,
    this.fallbackArtwork,
    this.borderRadius,
    this.blurSigma = 28.0,
    this.repository,
    this.controllerFactory,
  });

  @override
  State<CanvasBackdrop> createState() => _CanvasBackdropState();
}

class _CanvasBackdropState extends State<CanvasBackdrop>
    with WidgetsBindingObserver {
  CanvasRepository get _repository =>
      widget.repository ?? CanvasRepository.instance;

  VideoPlayerController? _controller;
  CanvasArtwork? _canvas;
  CanvasArtwork? get canvas => _canvas;
  bool _isRendered = false;
  int? _resolvedSongId;
  bool _canvasEnabled = true;
  int _loadGeneration = 0;
  bool _isAppActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _canvasEnabled = _readCanvasEnabled();
    if (_canvasEnabled) {
      _resolveAndLoad(widget.song);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = _readCanvasEnabled();
    if (enabled != _canvasEnabled) {
      _canvasEnabled = enabled;
      if (enabled) {
        _resolveAndLoad(widget.song);
      } else {
        _stopCanvas();
      }
      return;
    }
    _syncPlayState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppActive = true;
      _syncPlayState();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _isAppActive = false;
      _syncPlayState();
    }
  }

  @override
  void didUpdateWidget(CanvasBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.song?.id != oldWidget.song?.id) {
      if (_canvasEnabled) {
        _resolveAndLoad(widget.song);
      } else {
        _resolvedSongId = widget.song?.id;
        _loadGeneration++;
      }
    } else if (widget.isPlaying != oldWidget.isPlaying) {
      _syncPlayState();
    }
  }

  /// Canvas video resolution is expensive (network + decoder), so it must not
  /// run while the user has Canvas disabled — the video would decode behind an
  /// invisible opacity layer for the whole session.
  bool _readCanvasEnabled() {
    try {
      return context.read<SettingsCubit>().state.canvasEnabled;
    } catch (_) {
      return true;
    }
  }

  void _stopCanvas() {
    _canvasEnabled = false;
    _loadGeneration++;
    _resolvedSongId = widget.song?.id;
    _disposeController();
    if (!mounted) return;
    setState(() {
      _canvas = null;
      _isRendered = false;
    });
  }

  void _syncPlayState() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final isVisible = mounted ? TickerMode.valuesOf(context).enabled : false;
    final shouldPlay = widget.isPlaying && _isAppActive && isVisible;
    if (shouldPlay) {
      if (!controller.value.isPlaying) controller.play();
    } else {
      if (controller.value.isPlaying) controller.pause();
    }
  }

  Future<void> _resolveAndLoad(SongsTableData? song) async {
    final songId = song?.id;
    final generation = ++_loadGeneration;
    _resolvedSongId = songId;

    await _disposeController();
    if (!mounted || generation != _loadGeneration) return;

    setState(() {
      _canvas = null;
      _isRendered = false;
    });

    if (song == null) return;

    // Fast check from memory cache
    CanvasArtwork? artwork = _repository.cached(song);
    artwork ??= await _repository.canvasFor(song);

    if (!mounted ||
        generation != _loadGeneration ||
        _resolvedSongId != songId) {
      return;
    }

    if (artwork != null) {
      setState(() => _canvas = artwork);
      await _initializeController(artwork, songId, generation);
    }
  }

  Future<void> _initializeController(
    CanvasArtwork canvas,
    int? songId,
    int generation,
  ) async {
    VideoPlayerController? controller;
    try {
      if (widget.controllerFactory != null) {
        controller = widget.controllerFactory!(canvas);
      } else {
        final local = canvas.localFilePath;
        if (local != null && File(local).existsSync()) {
          controller = VideoPlayerController.file(File(local));
        } else {
          controller =
              VideoPlayerController.networkUrl(Uri.parse(canvas.videoUrl));
        }
      }

      await controller.initialize();
      await controller.setLooping(true);
      await controller
          .setVolume(0.0); // Never emit sound to avoid interrupting music

      if (!mounted ||
          generation != _loadGeneration ||
          _resolvedSongId != songId) {
        await controller.dispose();
        return;
      }

      _controller = controller;

      final isVisible = mounted ? TickerMode.valuesOf(context).enabled : false;
      if (widget.isPlaying && _isAppActive && isVisible) {
        await controller.play();
      }

      if (!mounted || generation != _loadGeneration) {
        return;
      }

      setState(() => _isRendered = true);
    } catch (e, st) {
      // AUDIT-FIX (P2-13): Dispose locally created controller if initialize() or
      // any subsequent await throws so native player handles do not leak.
      if (identical(_controller, controller)) {
        _controller = null;
      }
      if (controller != null) {
        try {
          await controller.dispose();
        } catch (disposeErr, disposeSt) {
          ErrorLogger.log(
              'Failed to dispose Canvas VideoPlayerController after init error',
              error: disposeErr,
              stackTrace: disposeSt,
              category: 'CanvasBackdrop');
        }
      }
      ErrorLogger.log('Canvas VideoPlayerController initialization failed',
          error: e, stackTrace: st, category: 'CanvasBackdrop');
      if (mounted && generation == _loadGeneration) {
        setState(() => _isRendered = false);
      }
    }
  }

  Future<void> _disposeController() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      try {
        await controller.pause();
        await controller.dispose();
      } catch (e, st) {
        ErrorLogger.log('Failed to pause/dispose Canvas VideoPlayerController',
            error: e, stackTrace: st, category: 'CanvasBackdrop');
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool canvasEnabled = true;
    try {
      canvasEnabled = context.select<SettingsCubit, bool>(
        (c) => c.state.canvasEnabled,
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to select canvasEnabled from SettingsCubit',
          error: e, stackTrace: st, category: 'CanvasBackdrop');
    }

    final showVideo = canvasEnabled &&
        _controller != null &&
        _controller!.value.isInitialized &&
        _isRendered;

    final child = widget.isBackdropMode
        ? _buildFullScreenBackdrop(showVideo)
        : _buildCardContent(showVideo);

    SettingsCubit? settingsCubit;
    try {
      settingsCubit = context.read<SettingsCubit>();
    } catch (e, st) {
      ErrorLogger.log('Failed to read SettingsCubit in CanvasBackdrop',
          error: e, stackTrace: st, category: 'CanvasBackdrop');
    }

    if (settingsCubit == null) {
      return child;
    }

    return BlocListener<SettingsCubit, SettingsState>(
      bloc: settingsCubit,
      listenWhen: (prev, curr) => prev.canvasEnabled != curr.canvasEnabled,
      listener: (context, state) {
        _canvasEnabled = state.canvasEnabled;
        if (!state.canvasEnabled) {
          _stopCanvas();
        } else {
          _resolveAndLoad(widget.song);
        }
      },
      child: child,
    );
  }

  Widget _buildFullScreenBackdrop(bool showVideo) {
    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Underlying fallback artwork / placeholder
          if (widget.fallbackArtwork != null) widget.fallbackArtwork!,

          // 400ms smooth fade-in video layer with ambient blur.
          // The video is rasterised at 1/6 resolution and scaled back up before
          // compositing, cutting the per-frame blur cost by ~36x while still
          // reading as a soft ambient wash.
          if (_controller != null && _controller!.value.isInitialized)
            AnimatedOpacity(
              opacity: showVideo ? 1.0 : 0.0,
              duration: context.motionMs(400),
              curve: Curves.easeInOut,
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const downscale = 6.0;
                    final rawSigma = AppBlur.canBlur(context)
                        ? AppBlur.clampSigma(widget.blurSigma)
                        : AppBlur.none;
                    final videoWidth = _controller!.value.size.width > 0
                        ? _controller!.value.size.width
                        : 720.0;
                    final videoHeight = _controller!.value.size.height > 0
                        ? _controller!.value.size.height
                        : 1280.0;
                    Widget buildVideoBox() => FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: videoWidth,
                            height: videoHeight,
                            child: VideoPlayer(_controller!),
                          ),
                        );
                    final hasFiniteBounds = constraints.maxWidth.isFinite &&
                        constraints.maxHeight.isFinite &&
                        constraints.maxWidth > 0 &&
                        constraints.maxHeight > 0;
                    if (rawSigma <= 0 || !hasFiniteBounds) {
                      return SizedBox(
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        child: buildVideoBox(),
                      );
                    }
                    final smallWidth =
                        math.max(1.0, constraints.maxWidth / downscale);
                    final smallHeight =
                        math.max(1.0, constraints.maxHeight / downscale);
                    final effectiveSigma =
                        AppBlur.clampSigma(widget.blurSigma / downscale);
                    return RepaintBoundary(
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        child: FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: effectiveSigma,
                              sigmaY: effectiveSigma,
                            ),
                            child: SizedBox(
                              width: smallWidth,
                              height: smallHeight,
                              child: buildVideoBox(),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          // Ambient dark vignette scrim so text and controls remain crisp
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.40),
                  Colors.black.withValues(alpha: 0.60),
                  Colors.black.withValues(alpha: 0.82),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.50, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardContent(bool showVideo) {
    final radius = widget.borderRadius ?? AppRadii.r28All;

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Underneath fallback artwork placeholder
          if (widget.fallbackArtwork != null) widget.fallbackArtwork!,

          // 2. 400ms smooth fade-in looped video
          if (_controller != null && _controller!.value.isInitialized)
            AnimatedOpacity(
              opacity: showVideo ? 1.0 : 0.0,
              duration: context.motionMs(400),
              curve: Curves.easeInOut,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _controller!.value.size.width > 0
                      ? _controller!.value.size.width
                      : 720,
                  height: _controller!.value.size.height > 0
                      ? _controller!.value.size.height
                      : 720,
                  child: VideoPlayer(_controller!),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact chip / button for Now Playing to toggle Canvas playback on/off.
class CanvasToggleChip extends StatelessWidget {
  final Color activeColor;
  final bool compact;

  const CanvasToggleChip({
    super.key,
    required this.activeColor,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isCanvasEnabled = context.select<SettingsCubit, bool>(
      (c) => c.state.canvasEnabled,
    );
    final inactiveBg =
        p.surfaceContainerHigh.withValues(alpha: p.isDark ? 0.50 : 0.72);
    final inactiveBorder = p.hairline;
    final inactiveFg = p.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          PulsrHaptics.selectionClick();
          final next = !isCanvasEnabled;
          context.read<SettingsCubit>().toggleCanvasEnabled(next);
          PulsrToast.show(
            context,
            message:
                next ? context.l10n.canvasEnabled : context.l10n.canvasDisabled,
            icon: next
                ? Icons.motion_photos_on_rounded
                : Icons.motion_photos_off_rounded,
          );
        },
        borderRadius: AppRadii.r20All,
        child: AnimatedContainer(
          duration: context.motionMs(260),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 3 : 5,
          ),
          decoration: BoxDecoration(
            color: isCanvasEnabled
                ? activeColor.withValues(alpha: 0.18)
                : inactiveBg,
            borderRadius: AppRadii.r20All,
            border: Border.all(
              color: isCanvasEnabled
                  ? activeColor.withValues(alpha: 0.50)
                  : inactiveBorder,
              width: 1.0,
            ),
            boxShadow: isCanvasEnabled
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isCanvasEnabled
                    ? Icons.motion_photos_on_rounded
                    : Icons.motion_photos_off_rounded,
                size: compact ? 13 : 15,
                color: isCanvasEnabled ? activeColor : inactiveFg,
              ),
              const SizedBox(width: 4),
              Text(
                'CANVAS',
                style: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: isCanvasEnabled ? activeColor : inactiveFg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
