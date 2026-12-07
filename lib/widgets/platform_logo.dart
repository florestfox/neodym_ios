import 'package:material_ui/material_ui.dart';

/// Supported music streaming platforms rendered with crisp vector brand marks.
enum MusicPlatformBrand {
  all,
  youtubeMusic,
  spotify,
  appleMusic,
  deezer,
  soundCloud,
}

/// Resolution-independent vector logo badge for music platforms:
/// - **YouTube Music**: crimson red circle + concentric white ring + white play triangle
/// - **Spotify**: green circle + 3 curved black acoustic soundwave arcs
/// - **Apple Music**: pink-to-coral gradient squircle + crisp white beamed eighth notes
/// - **Deezer**: vibrant purple squircle + 4 stepped white equalizer bar columns
/// - **SoundCloud**: orange gradient squircle + white vertical wave bars & cloud mark
class MusicPlatformLogo extends StatelessWidget {
  const MusicPlatformLogo({
    super.key,
    required this.brand,
    this.size = 16,
    this.fallbackAccent,
  });

  final MusicPlatformBrand brand;
  final double size;
  final Color? fallbackAccent;

  @override
  Widget build(BuildContext context) {
    if (brand == MusicPlatformBrand.all) {
      return Icon(
        Icons.public_rounded,
        size: size,
        color: fallbackAccent ?? Colors.white,
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _PlatformBrandPainter(brand),
        ),
      ),
    );
  }
}

class _PlatformBrandPainter extends CustomPainter {
  const _PlatformBrandPainter(this.brand);

  final MusicPlatformBrand brand;

  @override
  void paint(Canvas canvas, Size size) {
    switch (brand) {
      case MusicPlatformBrand.youtubeMusic:
        _paintYouTubeMusic(canvas, size);
      case MusicPlatformBrand.spotify:
        _paintSpotify(canvas, size);
      case MusicPlatformBrand.appleMusic:
        _paintAppleMusic(canvas, size);
      case MusicPlatformBrand.deezer:
        _paintDeezer(canvas, size);
      case MusicPlatformBrand.soundCloud:
        _paintSoundCloud(canvas, size);
      case MusicPlatformBrand.all:
        break;
    }
  }

  void _paintYouTubeMusic(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final r = w * 0.5;

    // Crimson red outer disc
    canvas.drawCircle(
      center,
      r,
      Paint()..color = const Color(0xFFFF0033),
    );

    // Concentric white inner ring
    canvas.drawCircle(
      center,
      r * 0.62,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.075).clamp(1.0, 3.0),
    );

    // Centered white right-pointing play triangle
    final tri = Path()
      ..moveTo(w * 0.43, h * 0.34)
      ..lineTo(w * 0.67, h * 0.50)
      ..lineTo(w * 0.43, h * 0.66)
      ..close();
    canvas.drawPath(tri, Paint()..color = Colors.white);
  }

  void _paintSpotify(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // Spotify green outer disc
    canvas.drawCircle(
      center,
      w * 0.5,
      Paint()..color = const Color(0xFF1ED760),
    );

    // Three gently right-tilted dark acoustic arcs
    final wavePaint = Paint()
      ..color = const Color(0xFF0A0D0E)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Top widest arc
    wavePaint.strokeWidth = (w * 0.105).clamp(1.2, 3.4);
    final arc1 = Path()
      ..moveTo(w * 0.22, h * 0.39)
      ..quadraticBezierTo(w * 0.52, h * 0.29, w * 0.79, h * 0.43);
    canvas.drawPath(arc1, wavePaint);

    // Middle arc
    wavePaint.strokeWidth = (w * 0.090).clamp(1.0, 2.9);
    final arc2 = Path()
      ..moveTo(w * 0.26, h * 0.54)
      ..quadraticBezierTo(w * 0.52, h * 0.46, w * 0.74, h * 0.58);
    canvas.drawPath(arc2, wavePaint);

    // Bottom shortest arc
    wavePaint.strokeWidth = (w * 0.078).clamp(0.9, 2.5);
    final arc3 = Path()
      ..moveTo(w * 0.30, h * 0.68)
      ..quadraticBezierTo(w * 0.51, h * 0.62, w * 0.69, h * 0.71);
    canvas.drawPath(arc3, wavePaint);
  }

  void _paintAppleMusic(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.24));

    // Official pink-to-coral gradient squircle
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFA57C1),
          Color(0xFFFA2D48),
          Color(0xFFFC3C44),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, bgPaint);

    final white = Paint()..color = Colors.white;

    // Top ascending thick beam
    final beam = Path()
      ..moveTo(w * 0.38, h * 0.26)
      ..lineTo(w * 0.75, h * 0.19)
      ..lineTo(w * 0.75, h * 0.31)
      ..lineTo(w * 0.38, h * 0.38)
      ..close();
    canvas.drawPath(beam, white);

    // Two vertical stems
    final stemWidth = (w * 0.085).clamp(1.1, 3.0);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.38, h * 0.29, stemWidth, h * 0.44),
      white,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.75 - stemWidth, h * 0.22, stemWidth, h * 0.44),
      white,
    );

    // Left & right oval note heads
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.34, h * 0.73),
        width: w * 0.23,
        height: h * 0.17,
      ),
      white,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.67, h * 0.66),
        width: w * 0.23,
        height: h * 0.17,
      ),
      white,
    );
  }

  void _paintDeezer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.24));

    // Vibrant Deezer purple squircle
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB85CFF), Color(0xFF8E24F5)],
        ).createShader(rect),
    );

    // 4 stepped white equalizer bar columns (classic Deezer spectrum silhouette)
    final barPaint = Paint()..color = Colors.white;
    const colBars = <int>[2, 4, 3, 5];
    final colWidth = w * 0.145;
    final colGap = w * 0.042;
    final totalW = colBars.length * colWidth + (colBars.length - 1) * colGap;
    final startX = (w - totalW) / 2;
    final segH = h * 0.082;
    final segGap = h * 0.040;
    final baseY = h * 0.79;

    for (var c = 0; c < colBars.length; c++) {
      final x = startX + c * (colWidth + colGap);
      for (var s = 0; s < colBars[c]; s++) {
        final y = baseY - (s + 1) * segH - s * segGap;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, colWidth, segH),
            Radius.circular(w * 0.025),
          ),
          barPaint,
        );
      }
    }
  }

  void _paintSoundCloud(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.24));

    // Official SoundCloud orange gradient squircle
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF7700), Color(0xFFFF3A00)],
        ).createShader(rect),
    );

    final white = Paint()..color = Colors.white;
    final baseY = h * 0.70;

    // 4 vertical soundwave bars on the left
    final barSpecs = <(double x, double topY)>[
      (w * 0.15, h * 0.56),
      (w * 0.24, h * 0.48),
      (w * 0.33, h * 0.42),
      (w * 0.42, h * 0.46),
    ];
    final barW = (w * 0.055).clamp(1.0, 2.6);
    for (final spec in barSpecs) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(spec.$1, spec.$2, spec.$1 + barW, baseY),
          Radius.circular(barW / 2),
        ),
        white,
      );
    }

    // Right-side SoundCloud cloud silhouette with flat bottom baseline
    final cloud = Path()
      ..moveTo(w * 0.50, baseY)
      ..lineTo(w * 0.50, h * 0.34)
      ..cubicTo(w * 0.62, h * 0.28, w * 0.74, h * 0.36, w * 0.74, h * 0.49)
      ..cubicTo(w * 0.83, h * 0.48, w * 0.88, h * 0.54, w * 0.88, h * 0.60)
      ..cubicTo(w * 0.88, h * 0.66, w * 0.83, baseY, w * 0.76, baseY)
      ..close();
    canvas.drawPath(cloud, white);
  }

  @override
  bool shouldRepaint(covariant _PlatformBrandPainter oldDelegate) =>
      oldDelegate.brand != brand;
}
