part of 'audio_visualizer.dart';

// --- PAINTER 1: BAR VISUALIZER ---
class _BarVisualizerPainter extends CustomPainter {
  static const int _maxCachedPaints = 24;
  static final Map<int, Paint> _paintCache = <int, Paint>{};

  final List<double> data;
  final Color color;
  final int generation;

  _BarVisualizerPainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  static Paint _paintFor(Color color, Size size) {
    final key = Object.hash(color, size.width, size.height);
    if (_paintCache.length > _maxCachedPaints) _paintCache.clear();
    return _paintCache.putIfAbsent(
      key,
      () => Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.95),
            color.withValues(alpha: 0.35),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final count = data.length;
    final gap = 3.0;
    final totalGap = gap * (count - 1);
    final barWidth = ((size.width - totalGap) / count).clamp(3.0, 14.0);
    final totalWidth = count * barWidth + totalGap;
    final startX = (size.width - totalWidth) / 2;

    final paint = _paintFor(color, size);

    for (int i = 0; i < count; i++) {
      final x = startX + i * (barWidth + gap);
      final magnitude = data[i].clamp(0.12, 1.0);
      final barHeight = (magnitude * size.height).clamp(6.0, size.height);
      final y = size.height - barHeight;

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 2: WAVE VISUALIZER ---
class _WaveVisualizerPainter extends CustomPainter {
  static const int _maxCachedPaints = 24;
  static final Map<int, ({Paint fill, Paint line})> _paintCache =
      <int, ({Paint fill, Paint line})>{};
  // Paint calls are synchronous on the UI thread, so reusing the path buffers
  // across frames avoids a per-frame allocation without observable aliasing.
  static final Path _path = Path();
  static final Path _fillPath = Path();

  final List<double> data;
  final Color color;
  final int generation;

  _WaveVisualizerPainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  static ({Paint fill, Paint line}) _paintsFor(Color color, Size size) {
    final key = Object.hash(color, size.width, size.height);
    if (_paintCache.length > _maxCachedPaints) _paintCache.clear();
    return _paintCache.putIfAbsent(
      key,
      () => (
        fill: Paint()
          ..style = PaintingStyle.fill
          ..shader = LinearGradient(
            colors: [
              color.withValues(alpha: 0.35),
              color.withValues(alpha: 0.0),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
        line: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round
          ..color = color,
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    final count = data.length;
    final stepX = size.width / (count - 1);

    final path = _path..reset();
    final fillPath = _fillPath..reset();

    final points = <Offset>[];
    final midY = size.height / 2;

    for (int i = 0; i < count; i++) {
      final x = i * stepX;
      final waveOffset = (data[i] - 0.5) * (size.height * 0.8);
      final y = (midY + waveOffset).clamp(4.0, size.height - 4.0);
      points.add(Offset(x, y));
    }

    path.moveTo(points[0].dx, points[0].dy);
    fillPath.moveTo(0, size.height);
    fillPath.lineTo(points[0].dx, points[0].dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
      fillPath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final paints = _paintsFor(color, size);
    canvas.drawPath(fillPath, paints.fill);
    canvas.drawPath(path, paints.line);
  }

  @override
  bool shouldRepaint(covariant _WaveVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 3: CIRCULAR VISUALIZER ---
class _CircularVisualizerPainter extends CustomPainter {
  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;

  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;

  final List<double> data;
  final Color color;
  final int generation;

  _CircularVisualizerPainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final minDim = math.min(size.width, size.height);
    final baseRadius = minDim * 0.28;
    final maxBarLength = minDim * 0.22;

    final count = data.length;
    final angleStep = (2 * math.pi) / count;

    _ringPaint.color = color.withValues(alpha: 0.4);
    canvas.drawCircle(center, baseRadius, _ringPaint);

    for (int i = 0; i < count; i++) {
      final angle = i * angleStep - (math.pi / 2);
      final magnitude = data[i].clamp(0.05, 1.0);
      final barLength = magnitude * maxBarLength;

      final startX = center.dx + baseRadius * math.cos(angle);
      final startY = center.dy + baseRadius * math.sin(angle);
      final endX = center.dx + (baseRadius + barLength) * math.cos(angle);
      final endY = center.dy + (baseRadius + barLength) * math.sin(angle);

      _paint.color =
          color.withValues(alpha: (0.4 + magnitude * 0.6).clamp(0.0, 1.0));
      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CircularVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 4: PARTICLES VISUALIZER ---
class _ParticlesVisualizerPainter extends CustomPainter {
  static final Paint _paint = Paint()..style = PaintingStyle.fill;

  final List<double> data;
  final Color color;
  final int generation;

  _ParticlesVisualizerPainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);

    for (int i = 0; i < data.length; i++) {
      final angle = (i / data.length) * 2 * math.pi;
      final mag = data[i].clamp(0.1, 1.0);
      final dist = (size.width / 3.0) * mag;
      final x = center.dx + dist * math.cos(angle);
      final y = center.dy + dist * math.sin(angle);

      _paint.color = color.withValues(alpha: mag * 0.8);
      canvas.drawCircle(Offset(x, y), 3.0 + mag * 4.0, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlesVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 5: 3D TERRAIN VISUALIZER ---
class _Terrain3DVisualizerPainter extends CustomPainter {
  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  final List<double> data;
  final Color color;
  final int generation;

  _Terrain3DVisualizerPainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    _paint.color = color.withValues(alpha: 0.6);

    final rows = 5;
    for (int r = 0; r < rows; r++) {
      final path = Path();
      final rowY = size.height * 0.4 + (r * 14.0);
      final stepX = size.width / (data.length - 1);

      for (int i = 0; i < data.length; i++) {
        final x = i * stepX;
        final h = data[i] * 35.0 * (1.0 - (r * 0.15));
        final y = rowY - h;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Terrain3DVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 6: ALBUM ART REACTIVE ---
class _AlbumArtReactivePainter extends CustomPainter {
  static const MaskFilter _glowBlurFilter =
      MaskFilter.blur(BlurStyle.normal, 24);
  static final Paint _glowPaint = Paint();

  final List<double> data;
  final Color color;
  final int generation;

  _AlbumArtReactivePainter({
    required this.data,
    required this.color,
    this.generation = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final bassMag =
        (data.take(4).fold<double>(0, (s, e) => s + e) / 4.0).clamp(0.0, 1.0);

    _glowPaint
      ..color = color.withValues(alpha: (bassMag * 0.4).clamp(0.0, 0.6))
      ..maskFilter = GpuBudget.isGpuSaverActive ? null : _glowBlurFilter;

    canvas.drawCircle(
        center, (size.width / 4) * (1.0 + bassMag * 0.2), _glowPaint);
  }

  @override
  bool shouldRepaint(covariant _AlbumArtReactivePainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 7: CUSTOM JSON VISUALIZER ---
//
// Renders a user-authored JSON preset (`VisualizerPreset`): shape family,
// colors, bar count, rotation, glow, sensitivity and mirror. This replaces the
// previous label-only implementation that never parsed any JSON.
class _CustomJsonVisualizerPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  final VisualizerPreset preset;
  final int generation;

  _CustomJsonVisualizerPainter({
    required this.data,
    required this.color,
    required this.preset,
    this.generation = 0,
  });

  double _sample(double t) {
    if (data.isEmpty) return 0.0;
    final n = data.length;
    final x = t.clamp(0.0, 1.0) * (n - 1);
    final i = x.floor();
    final j = (i + 1).clamp(0, n - 1);
    final f = x - i;
    return (data[i] * (1 - f) + data[j] * f).clamp(0.0, 1.0);
  }

  double _valueAt(int i, int count) {
    if (preset.mirror) {
      final half = (count / 2).ceil();
      final src = i < half ? i : (count - 1 - i);
      return _sample(src / (half - 1).clamp(1, count));
    }
    return _sample(i / (count - 1).clamp(1, count));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final primary = Color(preset.primaryColor);
    final secondary = Color(preset.secondaryColor);
    if (preset.backgroundColor != 0) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = Color(preset.backgroundColor));
    }

    final count = preset.barCount;
    final t = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final rot = preset.rotationSpeed * t * 2 * math.pi;

    switch (preset.shape) {
      case VisualizerShape.bars:
        _paintBars(canvas, size, count, primary, secondary);
        break;
      case VisualizerShape.wave:
        _paintWave(canvas, size, count, primary, secondary);
        break;
      case VisualizerShape.radial:
        _paintRadial(canvas, size, count, primary, secondary, rot);
        break;
      case VisualizerShape.particles:
        _paintParticles(canvas, size, count, primary, secondary, t);
        break;
      case VisualizerShape.lissajous:
        _paintLissajous(canvas, size, count, primary, secondary, t);
        break;
    }
  }

  void _paintBars(
      Canvas canvas, Size size, int count, Color primary, Color secondary) {
    const gap = 2.0;
    final barW = ((size.width - gap * (count - 1)) / count).clamp(1.5, 16.0);
    final totalW = count * barW + gap * (count - 1);
    final startX = (size.width - totalW) / 2;
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [primary, secondary],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    for (var i = 0; i < count; i++) {
      final v = (_valueAt(i, count) * preset.sensitivity).clamp(0.0, 1.0);
      final h = (v * size.height).clamp(2.0, size.height);
      final x = startX + i * (barW + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, barW, h),
          Radius.circular(barW / 2),
        ),
        paint,
      );
    }
  }

  void _paintWave(
      Canvas canvas, Size size, int count, Color primary, Color secondary) {
    final midY = size.height / 2;
    final path = Path();
    final fill = Path()..moveTo(0, size.height);
    for (var i = 0; i < count; i++) {
      final x = size.width * (i / (count - 1).clamp(1, count));
      final v = (_valueAt(i, count) * preset.sensitivity).clamp(0.0, 1.0);
      final y = midY - (v - 0.5) * size.height * 0.9;
      if (i == 0) {
        path.moveTo(x, y);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          colors: [
            primary.withValues(alpha: 0.5),
            secondary.withValues(alpha: 0)
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 + preset.glow * 3
        ..strokeCap = StrokeCap.round
        ..color = primary,
    );
  }

  void _paintRadial(Canvas canvas, Size size, int count, Color primary,
      Color secondary, double rot) {
    final center = Offset(size.width / 2, size.height / 2);
    final base = size.shortestSide * 0.22;
    final maxLen = size.shortestSide * 0.26;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final angle = i / count * 2 * math.pi + rot;
      final v = (_valueAt(i, count) * preset.sensitivity).clamp(0.0, 1.0);
      final len = v * maxLen;
      final start = center + Offset(math.cos(angle), math.sin(angle)) * base;
      final end =
          center + Offset(math.cos(angle), math.sin(angle)) * (base + len);
      paint
        ..color = Color.lerp(primary, secondary, v)!.withValues(alpha: 0.85)
        ..strokeWidth = 2.0 + preset.glow * 3;
      canvas.drawLine(start, end, paint);
    }
  }

  void _paintParticles(Canvas canvas, Size size, int count, Color primary,
      Color secondary, double t) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < count; i++) {
      final v = (_valueAt(i, count) * preset.sensitivity).clamp(0.0, 1.0);
      final angle = i / count * 2 * math.pi + t * 0.5;
      final dist = size.shortestSide * 0.5 * math.pow(v, 1.3).toDouble();
      final p = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      paint.color = Color.lerp(primary, secondary, v)!
          .withValues(alpha: (0.25 + v * 0.65).clamp(0.0, 1.0));
      canvas.drawCircle(p, 1.5 + v * 4.0, paint);
    }
  }

  void _paintLissajous(Canvas canvas, Size size, int count, Color primary,
      Color secondary, double t) {
    final a = _sample(0.1) * preset.sensitivity + 1.0;
    final b = _sample(0.4) * preset.sensitivity + 2.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.4;
    final path = Path();
    final steps = math.max(count * 4, 64);
    for (var i = 0; i <= steps; i++) {
      final p = i / steps * 2 * math.pi;
      final x = center.dx + radius * math.sin(a * p + t);
      final y = center.dy + radius * math.sin(b * p + t * 0.5);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 + preset.glow * 3
        ..shader = LinearGradient(
          colors: [primary, secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _CustomJsonVisualizerPainter oldDelegate) =>
      oldDelegate.generation != generation ||
      oldDelegate.color != color ||
      oldDelegate.preset != preset ||
      !listEquals(oldDelegate.data, data);
}

// --- PAINTER 8: MILKDROP PRESET VISUALIZER ---
// Delegated to MilkdropRenderer in visualizer/milkdrop_renderer.dart
