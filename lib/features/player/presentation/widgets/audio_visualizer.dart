// lib/features/player/presentation/widgets/audio_visualizer.dart
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/channels.dart';
import '../../../../core/motion/pulsr_motion.dart';
import '../../../../core/constants/app_blur.dart';
import '../../../../core/performance/gpu_budget.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../data/visualizer/milkdrop_preset_store.dart';
import '../../../../data/visualizer/visualizer_preset_store.dart';
import '../../../../domain/models/milkdrop_preset.dart';
import '../../../../domain/models/visualizer_preset.dart';
import 'visualizer/milkdrop_renderer.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

part 'audio_visualizer_painters.dart';

enum VisualizerStyle {
  off,
  bar,
  wave,
  circular,
  particles,
  terrain3D,
  albumArtReactive,
  custom,
  milkdrop,
}

class AudioVisualizer extends StatefulWidget {
  final VisualizerStyle style;
  final Color? color;
  final double width;
  final double height;
  final bool isPlaying;
  final int? audioSessionId;
  final int? trackSeed;
  final int? trackId;
  final String? trackPath;
  final MilkdropPreset? milkdropPreset;
  final VisualizerPreset? customPreset;
  final VoidCallback? onPermissionDenied;
  final bool preferSimulated;
  final bool transparentBackground;

  const AudioVisualizer({
    super.key,
    this.style = VisualizerStyle.bar,
    this.color,
    this.width = double.infinity,
    this.height = double.infinity,
    this.isPlaying = true,
    this.audioSessionId,
    this.trackSeed,
    this.trackId,
    this.trackPath,
    this.milkdropPreset,
    this.customPreset,
    this.onPermissionDenied,
    this.preferSimulated = false,
    this.transparentBackground = false,
  });

  /// Deterministic per-track seed (defect 16-05): prefers explicit trackSeed,
  /// then stable hash of trackId/trackPath, then session id. Never shares one
  /// constant across different tracks.
  static int resolveSeed({
    int? trackSeed,
    int? trackId,
    String? trackPath,
    int? audioSessionId,
  }) {
    if (trackSeed != null) return trackSeed;
    if (trackId != null) return Object.hash(trackId, 'pulsr_visualizer_seed');
    if (trackPath != null && trackPath.isNotEmpty) {
      return Object.hash(trackPath, 'pulsr_visualizer_seed');
    }
    if (audioSessionId != null) return audioSessionId;
    return 0;
  }

  static bool? _isTestingOverride;

  /// Pre-warms the MilkDrop GPU fragment program in the background.
  static Future<void> prewarmShader() => AudioVisualizerState.prewarmShader();

  @visibleForTesting
  static set isTestingOverride(bool? value) => _isTestingOverride = value;

  @visibleForTesting
  static bool get isTesting {
    if (_isTestingOverride != null) return _isTestingOverride!;
    if (const bool.fromEnvironment('FLUTTER_TEST')) return true;
    try {
      if (!kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true') {
        return true;
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed('AudioVisualizer.isTesting', e, st);
    }
    return WidgetsBinding.instance is! WidgetsFlutterBinding;
  }

  @override
  State<AudioVisualizer> createState() => AudioVisualizerState();
}

class AudioVisualizerState extends State<AudioVisualizer>
    with WidgetsBindingObserver {
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // The native visualizer tap is process-global. Ref-count claims so one
  // widget disposing (theme swap, navigation) cannot stop the stream another
  // instance is still rendering.
  static int _nativeSessionRefs = 0;
  bool _claimedNativeSession = false;

  /// Acquires one reference on the process-global native visualizer session.
  static void acquireNativeVisualizerSession() {
    _nativeSessionRefs++;
  }

  /// Releases one reference on the process-global native visualizer session
  /// and tears down the native visualizer tap when the last claimant exits.
  static void releaseNativeVisualizerSession({required bool isAndroid}) {
    _nativeSessionRefs = math.max(0, _nativeSessionRefs - 1);
    if (_nativeSessionRefs == 0 && isAndroid) {
      _methodChannel.invokeMethod('releaseVisualizer').catchError((_) {});
    }
  }

  static const MethodChannel _methodChannel =
      MethodChannel(PulsrChannels.visualizer);
  static const EventChannel _eventChannel =
      EventChannel(PulsrChannels.visualizerStream);

  StreamSubscription? _subscription;
  Timer? _tickTimer;
  bool _isAppActive = true;
  bool _hasActiveSession = false;

  static const int _numBands = 32;
  final List<double> _currentData = List.filled(_numBands, 0.0);
  final List<double> _targetData = List.filled(_numBands, 0.0);
  // Snapshot recycled for the next notification: emitting the previously
  // dropped snapshot avoids a `List.from` allocation on every tick.
  List<double> _spareDataSnapshot = List.filled(_numBands, 0.0);
  int _snapshotGeneration = 0;
  late final ValueNotifier<List<double>> _dataNotifier;
  DateTime _lastNativeDataTime = DateTime.fromMillisecondsSinceEpoch(0);
  // Monotonic phase clock for the simulated visualizer. A wall-clock jump
  // (NTP/timezone change) must not make the synthetic waves stutter.
  final Stopwatch _simClock = Stopwatch()..start();
  MilkdropPreset _milkPreset = MilkdropPresetLibrary.defaultPreset;
  VisualizerPreset _customPreset = VisualizerPreset.fallback;
  ui.FragmentShader? _milkShader;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dataNotifier = ValueNotifier<List<double>>(List.from(_currentData));

    if (widget.style == VisualizerStyle.milkdrop) {
      _loadMilkPreset();
      _loadMilkShader();
    } else if (widget.style == VisualizerStyle.custom) {
      _loadCustomPreset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.valuesOf(context).enabled;
    // Cosmetic audio-reactive animation: stop entirely under Reduce Motion or when invisible
    if (!isVisible || !context.motionEnabled) {
      _stopAnimation();
      return;
    }
    // Motion decisions must not read MediaQuery during initState.
    if (widget.isPlaying && widget.style != VisualizerStyle.off) {
      _startAnimation();
      _initVisualizer();
    } else {
      _stopAnimation();
    }
  }

  /// Loads the GPU Milkdrop warp shader. Falls back to the Canvas painter if the
  /// runtime effect is unavailable on this platform/build.
  /// Honest degradation (defect 16-01): [_shaderFailed] is surfaced to the UI
  /// so a silent style swap never claims to be MilkDrop.
  bool _shaderFailed = false;

  static ui.FragmentProgram? _cachedMilkProgram;

  /// Pre-warms the GPU Milkdrop fragment program in the background so opening
  /// the visualizer incurs 0 runtime shader compilation latency.
  static Future<void> prewarmShader() async {
    if (_cachedMilkProgram != null) return;
    try {
      _cachedMilkProgram =
          await ui.FragmentProgram.fromAsset('shaders/milkdrop.frag');
    } catch (_) {
      // Ignored: best-effort prewarm. If unsupported, the visualizer gracefully
      // falls back to the high-fidelity Canvas approximation.
    }
  }

  /// True when the GPU shader path is unavailable and the Canvas fallback is
  /// rendering. Exposed for tests / UI badge.
  bool get isFallbackActive => _shaderFailed || _milkShader == null;
  Future<void> _loadMilkShader() async {
    if (_milkShader != null) return;
    try {
      final program = _cachedMilkProgram ??
          await ui.FragmentProgram.fromAsset('shaders/milkdrop.frag');
      _cachedMilkProgram ??= program;
      final shader = program.fragmentShader();
      if (!mounted) {
        shader.dispose();
        _shaderFailed = true;
        return;
      }
      setState(() {
        _milkShader = shader;
        _shaderFailed = false;
      });
    } catch (e, st) {
      ErrorLogger.log('Visualizer shader failed; using Canvas fallback',
          error: e, stackTrace: st, category: 'Visualizer');
      if (mounted) setState(() => _shaderFailed = true);
    }
  }

  Future<void> _loadMilkPreset() async {
    try {
      final preset = await MilkdropPresetStore().load();
      if (mounted) setState(() => _milkPreset = preset);
    } catch (e, st) {
      ErrorLogger.log('Visualizer preset load failed',
          error: e, stackTrace: st, category: 'Visualizer');
    }
  }

  Future<void> _loadCustomPreset() async {
    try {
      final preset = await VisualizerPresetStore().load();
      if (mounted) setState(() => _customPreset = preset);
    } catch (e, st) {
      ErrorLogger.log('Visualizer custom preset load failed',
          error: e, stackTrace: st, category: 'Visualizer');
    }
  }

  bool get _isTesting => AudioVisualizer.isTesting;

  void _startAnimation() {
    if (!context.motionEnabled || _isTesting) {
      _stopAnimation();
      return;
    }
    _tickTimer ??= Timer.periodic(
      const Duration(milliseconds: 33),
      (_) => _onTick(),
    );
  }

  void _stopAnimation() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppActive = true;
      if (widget.isPlaying && widget.style != VisualizerStyle.off) {
        _startAnimation();
        _restartNativeStream();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _isAppActive = false;
      _stopAnimation();
      _stopNativeStream();
    }
  }

  @override
  void didUpdateWidget(covariant AudioVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferSimulated != widget.preferSimulated) {
      if (widget.preferSimulated) {
        _stopNativeStream();
      } else {
        _restartNativeStream();
      }
    } else if (oldWidget.audioSessionId != widget.audioSessionId) {
      _restartNativeStream();
    }
    if (oldWidget.style != widget.style &&
        widget.style == VisualizerStyle.milkdrop) {
      _loadMilkPreset();
      _loadMilkShader();
    }
    if (oldWidget.style != widget.style &&
        widget.style == VisualizerStyle.custom) {
      _loadCustomPreset();
    }
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.style != widget.style) {
      if (widget.isPlaying && widget.style != VisualizerStyle.off) {
        _startAnimation();
        _restartNativeStream();
      } else {
        _stopNativeStream();
        if (widget.style == VisualizerStyle.off) {
          _stopAnimation();
          _clearData();
        } else {
          // Allow smooth decay to baseline on pause
          for (int i = 0; i < _numBands; i++) {
            _targetData[i] = 0.0;
          }
          if (_isDecayedToBaseline()) {
            _stopAnimation();
          } else {
            _startAnimation();
          }
        }
      }
    }
  }

  void _clearData() {
    for (int i = 0; i < _numBands; i++) {
      _currentData[i] = 0.0;
      _targetData[i] = 0.0;
    }
    _snapshotGeneration++;
    _dataNotifier.value = List.from(_currentData);
  }

  Future<void> _initVisualizer() async {
    if (!_isAndroid || widget.style == VisualizerStyle.off) return;
    try {
      _subscribeToStream();
    } catch (e, st) {
      ErrorLogger.log('Failed to init visualizer',
          error: e, stackTrace: st, category: 'Visualizer');
    }
  }

  void _subscribeToStream() {
    _subscription?.cancel();
    _subscription = null;
    if (widget.preferSimulated) {
      if (_claimedNativeSession) {
        _claimedNativeSession = false;
        releaseNativeVisualizerSession(isAndroid: _isAndroid);
      }
      if (mounted) setState(() => _hasActiveSession = false);
      return;
    }
    final sessionId = widget.audioSessionId ?? 0;
    if (sessionId <= 0) {
      if (_claimedNativeSession) {
        _claimedNativeSession = false;
        releaseNativeVisualizerSession(isAndroid: _isAndroid);
      }
      if (mounted) setState(() => _hasActiveSession = false);
      return;
    }
    _methodChannel.invokeMethod(
        'setAudioSessionId', {'audioSessionId': sessionId}).then((_) {
      if (mounted) setState(() => _hasActiveSession = true);
    }).catchError((dynamic error) {
      if (_isPermissionError(error)) {
        widget.onPermissionDenied?.call();
      }
      if (mounted) setState(() => _hasActiveSession = false);
    });

    if (!_claimedNativeSession) {
      _claimedNativeSession = true;
      acquireNativeVisualizerSession();
    }
    _subscription = _eventChannel.receiveBroadcastStream().listen(
      (dynamic event) {
        if (event is List) {
          _lastNativeDataTime = DateTime.now();
          final len = math.min(event.length, _numBands);
          for (int i = 0; i < len; i++) {
            final raw = event[i];
            if (raw is num && raw.isFinite) {
              _targetData[i] = raw.toDouble().clamp(0.0, 1.0);
            }
          }
        }
      },
      onError: (dynamic error) {
        if (_isPermissionError(error)) {
          widget.onPermissionDenied?.call();
        }
        _stopNativeStream();
        if (mounted) setState(() => _hasActiveSession = false);
      },
    );
  }

  bool _isPermissionError(Object? error) {
    if (error == null) return false;
    final msg = error.toString().toLowerCase();
    if (msg.contains('permission') || msg.contains('security')) return true;
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      return code.contains('permission') ||
          code.contains('security') ||
          code.contains('denied');
    }
    return false;
  }

  void _restartNativeStream() {
    _stopNativeStream();
    if (_isAndroid &&
        !widget.preferSimulated &&
        widget.style != VisualizerStyle.off &&
        widget.isPlaying) {
      _subscribeToStream();
    }
  }

  void _stopNativeStream() {
    _subscription?.cancel();
    _subscription = null;
    if (_claimedNativeSession) {
      _claimedNativeSession = false;
      releaseNativeVisualizerSession(isAndroid: _isAndroid);
    }
  }

  bool _isDecayedToBaseline() {
    for (int i = 0; i < _numBands; i++) {
      if (_currentData[i] > 0.001 || _targetData[i] > 0.001) {
        return false;
      }
    }
    return true;
  }

  @visibleForTesting
  bool get isDecayedToBaseline => _isDecayedToBaseline();

  @visibleForTesting
  void onTickForTesting() {
    _onTick();
  }

  @visibleForTesting
  List<double> get currentDataForTesting => List.unmodifiable(_currentData);

  @visibleForTesting
  ValueListenable<List<double>> get dataListenableForTesting => _dataNotifier;

  @visibleForTesting
  void setBarDataForTesting(int index, double val) {
    _currentData[index] = val;
    _snapshotGeneration++;
    _dataNotifier.value = List.from(_currentData);
  }

  void _onTick() {
    if (!mounted ||
        !context.motionEnabled ||
        !TickerMode.valuesOf(context).enabled ||
        !_isAppActive) {
      return;
    }

    if (!widget.isPlaying) {
      if (_isDecayedToBaseline()) {
        _stopAnimation();
        return;
      }
      for (int i = 0; i < _numBands; i++) {
        _targetData[i] = 0.0;
      }
    } else {
      final now = DateTime.now();
      final staleMs = now.difference(_lastNativeDataTime).inMilliseconds;
      final isStale = widget.preferSimulated || staleMs > 250;

      if (isStale && widget.style != VisualizerStyle.off) {
        if (!widget.preferSimulated &&
            _isAndroid &&
            _lastNativeDataTime.millisecondsSinceEpoch > 0 &&
            staleMs > 1500) {
          // Native stream stopped delivering samples; decay to zero to avoid misleading synthetic animation
          for (int i = 0; i < _numBands; i++) {
            _targetData[i] = 0.0;
          }
        } else {
          final t = _simClock.elapsedMilliseconds / 1000.0;
          final seed = AudioVisualizer.resolveSeed(
            trackSeed: widget.trackSeed,
            trackId: widget.trackId,
            trackPath: widget.trackPath,
            audioSessionId: widget.audioSessionId,
          );
          final seedOffset = (seed.abs() % 100) / 100.0;
          for (int i = 0; i < _numBands; i++) {
            final phase = i * 0.25 + seedOffset;
            final wave1 = math.sin(t * (3.5 + (seed.abs() % 4) * 0.1) + phase);
            final wave2 =
                math.cos(t * (2.1 + (seed.abs() % 3) * 0.1) + phase * 1.5);
            final sim = ((wave1 + wave2) / 4.0 + 0.35).clamp(0.05, 0.85);
            _targetData[i] = sim;
          }
        }
      }
    }

    const attackCoeff = 0.45;
    const decayCoeff = 0.18;
    bool hasChanged = false;

    for (int i = 0; i < _numBands; i++) {
      final target = _targetData[i];
      final current = _currentData[i];
      final coeff = target > current ? attackCoeff : decayCoeff;
      final next = current + (target - current) * coeff;

      if ((next - current).abs() > 0.001) {
        _currentData[i] = next <= 0.001 ? 0.0 : next;
        hasChanged = true;
      } else if (current > 0.0 && target == 0.0) {
        _currentData[i] = 0.0;
        hasChanged = true;
      }
    }

    if (hasChanged) {
      // Two alternating preallocated snapshots: the one the listeners currently
      // hold becomes the spare as soon as it is replaced, so no per-tick
      // allocation is needed and every emission still has a fresh identity.
      final emit = _spareDataSnapshot;
      for (int i = 0; i < _numBands; i++) {
        emit[i] = _currentData[i];
      }
      _spareDataSnapshot = _dataNotifier.value;
      _snapshotGeneration++;
      _dataNotifier.value = emit;
    }

    if (!widget.isPlaying && _isDecayedToBaseline()) {
      _stopAnimation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAnimation();
    _stopNativeStream();
    _dataNotifier.dispose();
    _milkShader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == VisualizerStyle.off) {
      return const SizedBox.shrink();
    }

    final p = context.palette;
    final activeColor = widget.color ?? p.accent;

    return ExcludeSemantics(
      child: ListenableBuilder(
        listenable: AppBlur.blurListenable,
        builder: (context, _) {
          final isGpuSaver = GpuBudget.isGpuSaverActive;
          // GPU budget mode: heavy GPU styles fall back to cheap bars.
          final effectiveStyle = isGpuSaver &&
                  (widget.style == VisualizerStyle.milkdrop ||
                      widget.style == VisualizerStyle.terrain3D ||
                      widget.style == VisualizerStyle.particles ||
                      widget.style == VisualizerStyle.albumArtReactive)
              ? VisualizerStyle.bar
              : widget.style;

          return LayoutBuilder(
            builder: (context, constraints) {
              // Resolve finite extents so an unbounded parent (e.g. a list item)
              // never leaves the ClipRect/CustomPaint without a size.
              final double resolvedWidth = widget.width.isFinite
                  ? widget.width
                  : (constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : 300.0);
              final double resolvedHeight = widget.height.isFinite
                  ? widget.height
                  : (constraints.maxHeight.isFinite
                      ? constraints.maxHeight
                      : 160.0);
              return Stack(
                children: [
                  SizedBox(
                    width: resolvedWidth,
                    height: resolvedHeight,
                    child: ClipRect(
                      child: ValueListenableBuilder<List<double>>(
                        valueListenable: _dataNotifier,
                        builder: (context, data, _) {
                          final gen = _snapshotGeneration;
                          return RepaintBoundary(
                            child: CustomPaint(
                              size: Size(resolvedWidth, resolvedHeight),
                              painter: switch (effectiveStyle) {
                                VisualizerStyle.bar => _BarVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.wave => _WaveVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.circular =>
                                  _CircularVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.particles =>
                                  _ParticlesVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.terrain3D =>
                                  _Terrain3DVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.albumArtReactive =>
                                  _AlbumArtReactivePainter(
                                    data: data,
                                    color: activeColor,
                                    generation: gen,
                                  ),
                                VisualizerStyle.custom =>
                                  _CustomJsonVisualizerPainter(
                                    data: data,
                                    color: activeColor,
                                    preset:
                                        widget.customPreset ?? _customPreset,
                                    generation: gen,
                                  ),
                                VisualizerStyle.milkdrop =>
                                  (_milkShader != null)
                                      ? MilkdropGpuPainter(
                                          shader: _milkShader!,
                                          data: data,
                                          color: activeColor,
                                          preset: widget.milkdropPreset ??
                                              _milkPreset,
                                          transparentBackground:
                                              widget.transparentBackground,
                                          generation: gen,
                                          elapsedSeconds:
                                              _simClock.elapsedMicroseconds /
                                                  1000000.0,
                                        )
                                      : MilkdropCanvasPainter(
                                          data: data,
                                          color: activeColor,
                                          preset: widget.milkdropPreset ??
                                              _milkPreset,
                                          transparentBackground:
                                              widget.transparentBackground,
                                          generation: gen,
                                          elapsedSeconds:
                                              _simClock.elapsedMicroseconds /
                                                  1000000.0,
                                        ),
                                VisualizerStyle.off => null,
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  // Honest degradation (16-01): when the MilkDrop GPU shader failed to
                  // compile, the Canvas painter above is NOT MilkDrop — say so instead
                  // of letting the user believe they are seeing it.
                  if (effectiveStyle == VisualizerStyle.milkdrop &&
                      isFallbackActive)
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.surfaceContainer.withValues(alpha: 0.85),
                          borderRadius: AppRadii.r8All,
                          border: Border.all(
                            color: p.warning.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: AppSpacing.xxs),
                          child: Text(
                            context.l10n.visualizerCpuFallbackBadge,
                            style: TextStyle(
                              color: p.warning,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (widget.style != VisualizerStyle.off &&
                      _isAndroid &&
                      widget.isPlaying &&
                      !widget.preferSimulated &&
                      !_hasActiveSession &&
                      (widget.audioSessionId == null ||
                          widget.audioSessionId! <= 0))
                    PositionedDirectional(
                      bottom: 6,
                      start: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.surfaceContainer.withValues(alpha: 0.85),
                          borderRadius: AppRadii.r8All,
                          border: Border.all(
                            color: p.hairline,
                            width: 0.8,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: AppSpacing.xxs),
                          child: Text(
                            context.l10n.visualizerSimulationNotice,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
