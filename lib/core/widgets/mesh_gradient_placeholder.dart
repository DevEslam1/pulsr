// lib/core/widgets/mesh_gradient_placeholder.dart
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_typography.dart';

/// {@category DesignSystem}
/// Dynamic, deterministic, editorial seeded mesh-gradient artwork placeholder.
///
/// Incorporates a frosted luminous monogram medallion or category glyph,
/// seeded by song title/artist/id, providing vibrant and deliberate artwork
/// placeholders even before album art is cached or backfilled.
class MeshGradientPlaceholder extends StatelessWidget {
  final double size;
  final double borderRadius;
  final IconData? icon;
  final int? seed;
  final String? title;
  final String? artist;

  const MeshGradientPlaceholder({
    super.key,
    this.size = 56.0,
    this.borderRadius = 12.0,
    this.icon,
    this.seed,
    this.title,
    this.artist,
  });

  /// Computes a stable 32-bit integer seed from track metadata.
  static int computeSeed({int? seed, String? title, String? artist}) {
    var h = (seed ?? 0).abs();
    if (title != null && title.isNotEmpty) {
      for (var i = 0; i < title.length; i++) {
        h = ((h * 31) + title.codeUnitAt(i)) & 0x7FFFFFFF;
      }
    }
    if (artist != null && artist.isNotEmpty) {
      for (var i = 0; i < artist.length; i++) {
        h = ((h * 37) + artist.codeUnitAt(i)) & 0x7FFFFFFF;
      }
    }
    return h == 0 ? 42 : h;
  }

  /// Extracts 1 or 2 subtle track initials from title and artist.
  static String extractInitials({String? title, String? artist}) {
    String clean(String s) {
      var text = s.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), '').trim();
      text = text.replaceAll(
          RegExp(r'^[^\w\u0600-\u06FF]+|[^\w\u0600-\u06FF]+$'), '');
      return text;
    }

    final cleanTitle = clean(title ?? '');
    final cleanArtist = clean(artist ?? '');

    final titleWords =
        cleanTitle.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

    if (titleWords.isEmpty) {
      if (cleanArtist.isNotEmpty) {
        final artistWords = cleanArtist
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();
        if (artistWords.length >= 2) {
          final first = artistWords[0].characters.first;
          final second = artistWords[1].characters.first;
          return '$first$second'.toUpperCase();
        } else if (artistWords.isNotEmpty) {
          final word = artistWords[0];
          return word.substring(0, math.min(2, word.length)).toUpperCase();
        }
      }
      return '';
    }

    if (titleWords.length >= 2) {
      final first = titleWords[0].characters.first;
      final second = titleWords[1].characters.first;
      return '$first$second'.toUpperCase();
    } else {
      final word = titleWords[0];
      return (word.length >= 2 ? word.substring(0, 2) : word).toUpperCase();
    }
  }

  static final RegExp _arabicChars = RegExp(r'[\u0600-\u06FF]');

  /// Curated low-saturation studio tint hues (zero raw hex literals).
  /// Produces calm, editorial dark-glass surfaces with a whisper of colour
  /// instead of loud neon rainbow squares.
  static const List<_MeshPaletteSpec> _paletteSpecs = [
    // 0: Cool Slate & Steel Blue
    _MeshPaletteSpec(
      bg: (224, 0.16, 0.11),
      primary: (218, 0.45, 0.56),
      secondary: (198, 0.40, 0.52),
      tertiary: (215, 0.50, 0.72),
    ),
    // 1: Obsidian & Soft Rose
    _MeshPaletteSpec(
      bg: (342, 0.14, 0.11),
      primary: (345, 0.48, 0.56),
      secondary: (325, 0.36, 0.50),
      tertiary: (348, 0.55, 0.74),
    ),
    // 2: Deep Graphite & Champagne Gold
    _MeshPaletteSpec(
      bg: (34, 0.14, 0.11),
      primary: (38, 0.46, 0.54),
      secondary: (26, 0.42, 0.48),
      tertiary: (42, 0.52, 0.72),
    ),
    // 3: Midnight Indigo & Muted Violet
    _MeshPaletteSpec(
      bg: (256, 0.16, 0.11),
      primary: (258, 0.44, 0.58),
      secondary: (232, 0.40, 0.52),
      tertiary: (262, 0.52, 0.75),
    ),
    // 4: Charcoal & Muted Sage Teal
    _MeshPaletteSpec(
      bg: (174, 0.15, 0.10),
      primary: (172, 0.40, 0.48),
      secondary: (192, 0.38, 0.48),
      tertiary: (170, 0.44, 0.68),
    ),
    // 5: Warm Espresso & Copper
    _MeshPaletteSpec(
      bg: (20, 0.15, 0.11),
      primary: (22, 0.48, 0.52),
      secondary: (10, 0.40, 0.48),
      tertiary: (28, 0.54, 0.70),
    ),
    // 6: Deep Plum & Mauve
    _MeshPaletteSpec(
      bg: (292, 0.14, 0.11),
      primary: (294, 0.38, 0.54),
      secondary: (322, 0.36, 0.50),
      tertiary: (296, 0.46, 0.72),
    ),
    // 7: Smoked Navy & Ice Blue
    _MeshPaletteSpec(
      bg: (208, 0.16, 0.11),
      primary: (204, 0.48, 0.54),
      secondary: (222, 0.38, 0.50),
      tertiary: (202, 0.54, 0.74),
    ),
  ];

  static final List<_MeshPalette> _palettes = [
    for (final spec in _paletteSpecs) spec.resolve(),
  ];

  static const List<IconData> _categoryGlyphs = [
    Icons.music_note_rounded,
    Icons.graphic_eq_rounded,
    Icons.album_rounded,
    Icons.headphones_rounded,
    Icons.waves_rounded,
    Icons.audiotrack_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasTightW = constraints.hasTightWidth;
        final hasTightH = constraints.hasTightHeight;
        final isBounded = size.isFinite && size > 0;

        final double effectiveWidth = hasTightW
            ? constraints.maxWidth
            : (isBounded
                ? size
                : (constraints.maxWidth.isFinite && constraints.maxWidth > 0
                    ? constraints.maxWidth
                    : 56.0));

        final double effectiveHeight = hasTightH
            ? constraints.maxHeight
            : (isBounded
                ? size
                : (constraints.maxHeight.isFinite && constraints.maxHeight > 0
                    ? constraints.maxHeight
                    : 56.0));

        final double effectiveSize = math.min(effectiveWidth, effectiveHeight);
        final double effectiveRadius =
            borderRadius.isFinite ? borderRadius : 12.0;

        final effectiveSeed = computeSeed(
          seed: seed,
          title: title,
          artist: artist,
        );

        final palette = _palettes[effectiveSeed % _palettes.length];
        final initials = extractInitials(title: title, artist: artist);
        final bool showInitials = icon == null && initials.isNotEmpty;
        final isDark = Theme.of(context).brightness == Brightness.dark;

        final iconSize = (effectiveSize * 0.42).clamp(16.0, 52.0);
        final computedFontSize = (effectiveSize * 0.30).clamp(12.0, 40.0);
        final isArabic = _arabicChars.hasMatch(initials);
        final bool isCardSize = effectiveSize >= 72.0;
        final glyphColor = isDark
            ? Color.lerp(AppColors.specularAt(0.76), palette.tertiary, 0.35)!
            : Color.lerp(const Color(0xFF2B2E38), palette.primary, 0.35)!;

        Widget centerContent;
        if (icon != null) {
          centerContent = Icon(
            icon,
            color: glyphColor,
            size: iconSize,
          );
        } else if (showInitials) {
          centerContent = Text(
            initials,
            style: TextStyle(
              color: glyphColor,
              fontSize: computedFontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: isArabic ? AppTracking.none : AppTracking.overline,
              height: 1.0,
            ),
          );
        } else {
          final glyph = _categoryGlyphs[effectiveSeed % _categoryGlyphs.length];
          centerContent = Icon(
            glyph,
            color: glyphColor,
            size: iconSize,
          );
        }

        return ClipRRect(
          borderRadius: AppRadii.circular(effectiveRadius),
          child: SizedBox(
            width: effectiveWidth,
            height: effectiveHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _MeshGradientPainter(
                    palette: palette,
                    seed: effectiveSeed,
                    showEditorialRings: isCardSize,
                    isDark: isDark,
                  ),
                ),
                Center(
                  child: ExcludeSemantics(child: centerContent),
                ),
                // Ultra-subtle hairline edge so dark tiles separate cleanly
                // from OLED surfaces without looking boxed.
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.circular(effectiveRadius),
                    border: Border.all(
                      color: isDark
                          ? AppColors.specularAt(0.07)
                          : AppColors.scrimAt(0.06),
                      width: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MeshPaletteSpec {
  final (double, double, double) bg;
  final (double, double, double) primary;
  final (double, double, double) secondary;
  final (double, double, double) tertiary;

  const _MeshPaletteSpec({
    required this.bg,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  static Color _hsl((double, double, double) t) =>
      HSLColor.fromAHSL(1.0, t.$1, t.$2, t.$3).toColor();

  _MeshPalette resolve() => _MeshPalette(
        background: _hsl(bg),
        primary: _hsl(primary),
        secondary: _hsl(secondary),
        tertiary: _hsl(tertiary),
      );
}

class _MeshPalette {
  final Color background;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  const _MeshPalette({
    required this.background,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });
}

class _MeshGradientPainter extends CustomPainter {
  final _MeshPalette palette;
  final int seed;
  final bool showEditorialRings;
  final bool isDark;

  _MeshGradientPainter({
    required this.palette,
    required this.seed,
    required this.showEditorialRings,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // 1. Calm dark studio / light neutral base
    final baseColor = isDark ? palette.background : const Color(0xFFECEEF3);
    canvas.drawRect(rect, Paint()..color = baseColor);

    // 2. Subtle top-left-to-bottom-right tonal elevation gradient
    final linearPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                AppColors.specularAt(0.05),
                AppColors.fadeStopTransparent,
                AppColors.scrimAt(0.28),
              ]
            : [
                Colors.white.withValues(alpha: 0.55),
                AppColors.fadeStopTransparent,
                AppColors.scrimAt(0.04),
              ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, linearPaint);

    // 3. Whisper-soft deterministic ambient tint (never neon or loud)
    final s = seed.abs();
    final p1 = Offset(
      w * (0.18 + (s % 25) / 100.0),
      h * (0.16 + ((s >> 2) % 25) / 100.0),
    );
    final p2 = Offset(
      w * (0.82 - ((s >> 4) % 25) / 100.0),
      h * (0.84 - ((s >> 6) % 25) / 100.0),
    );

    final blob1 = Paint()
      ..shader = RadialGradient(
        center: Alignment((p1.dx / w) * 2 - 1, (p1.dy / h) * 2 - 1),
        radius: 0.95,
        colors: [
          palette.primary.withValues(alpha: isDark ? 0.24 : 0.14),
          palette.primary.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, blob1);

    final blob2 = Paint()
      ..shader = RadialGradient(
        center: Alignment((p2.dx / w) * 2 - 1, (p2.dy / h) * 2 - 1),
        radius: 0.85,
        colors: [
          palette.secondary.withValues(alpha: isDark ? 0.16 : 0.10),
          palette.secondary.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, blob2);

    // 4. Delicate vinyl-groove rings on larger card/hero placeholders
    if (showEditorialRings) {
      final center = Offset(w * 0.5, h * 0.5);
      final minDim = math.min(w, h);
      final groovePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = isDark
            ? AppColors.specularAt(0.06)
            : AppColors.scrimAt(0.05);
      canvas.drawCircle(center, minDim * 0.34, groovePaint);
      canvas.drawCircle(center, minDim * 0.44, groovePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MeshGradientPainter oldDelegate) {
    return oldDelegate.seed != seed ||
        oldDelegate.palette != palette ||
        oldDelegate.showEditorialRings != showEditorialRings ||
        oldDelegate.isDark != isDark;
  }
}
