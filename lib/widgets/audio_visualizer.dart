import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/theme_settings.dart';
import 'package:neodym/services/theme_settings_service.dart';

/// Animated audio visualizer rendered on the Now Playing screen supporting:
/// - [VisualizerStyle.glowingWave]
/// - [VisualizerStyle.spectrumBars]
/// - [VisualizerStyle.circularPulse]
class NeodymAudioVisualizer extends StatefulWidget {
  const NeodymAudioVisualizer({
    super.key,
    required this.style,
    required this.isPlaying,
    this.height = 54,
  });

  final VisualizerStyle style;
  final bool isPlaying;
  final double height;

  @override
  State<NeodymAudioVisualizer> createState() => _NeodymAudioVisualizerState();
}

class _NeodymAudioVisualizerState extends State<NeodymAudioVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant NeodymAudioVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = NeodymThemeScope.paletteOf(context);

    return RepaintBoundary(
      child: ClipRect(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _VisualizerPainter(
                  style: widget.style,
                  phase: _controller.value * 2 * math.pi,
                  amplitude: widget.isPlaying ? 1.0 : 0.18,
                  primary: palette.primary,
                  secondary: palette.secondary,
                  tertiary: palette.tertiary,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VisualizerPainter extends CustomPainter {
  const _VisualizerPainter({
    required this.style,
    required this.phase,
    required this.amplitude,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final VisualizerStyle style;
  final double phase;
  final double amplitude;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case VisualizerStyle.glowingWave:
        _paintGlowingWave(canvas, size);
      case VisualizerStyle.spectrumBars:
        _paintSpectrumBars(canvas, size);
      case VisualizerStyle.circularPulse:
        _paintCircularPulse(canvas, size);
    }
  }

  void _paintGlowingWave(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final colors = [primary, secondary, tertiary];
    final freqs = [1.8, 2.5, 3.3];
    final speeds = [1.0, -1.4, 2.0];

    for (var layer = 0; layer < 3; layer++) {
      final path = Path();
      final maxAmp = (size.height * (0.36 - layer * 0.06)) * amplitude;
      for (var x = 0.0; x <= size.width; x += 3) {
        final norm = x / size.width;
        final envelope = math.sin(norm * math.pi);
        final y =
            centerY +
            math.sin(norm * math.pi * 2 * freqs[layer] + phase * speeds[layer]) *
                maxAmp *
                envelope;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5 - layer
        ..color = colors[layer].withValues(alpha: 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.drawPath(path, glowPaint);

      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 - layer * 0.35
        ..strokeCap = StrokeCap.round
        ..color = colors[layer].withValues(alpha: 0.88 - layer * 0.16);
      canvas.drawPath(path, linePaint);
    }
  }

  void _paintSpectrumBars(Canvas canvas, Size size) {
    const barCount = 26;
    final slotWidth = size.width / barCount;
    final barWidth = (slotWidth * 0.56).clamp(3.0, 9.0);
    final shader = LinearGradient(
      colors: [primary, secondary, tertiary],
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
    ).createShader(Offset.zero & size);

    final paint = Paint()..shader = shader;
    final glowPaint = Paint()
      ..shader = shader
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    for (var i = 0; i < barCount; i++) {
      final norm = i / (barCount - 1);
      final bell = 0.35 + 0.65 * math.sin(norm * math.pi);
      final wave1 = (math.sin(phase * 2 + i * 0.55) + 1) / 2;
      final wave2 = (math.cos(phase * 3 - i * 0.85) + 1) / 2;
      final energy = ((wave1 * 0.6 + wave2 * 0.4) * bell * amplitude).clamp(
        0.1,
        1.0,
      );

      final h = math.max(4.0, size.height * energy);
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final top = (size.height - h) / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, h),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, glowPaint);
      canvas.drawRRect(rect, paint);
    }
  }

  void _paintCircularPulse(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) * 0.46;

    // Subtle symmetric harmonic pulse nodes flanking the central rings
    for (final side in const [-1.0, 1.0]) {
      for (var step = 1; step <= 3; step++) {
        final offsetX = center.dx + side * (maxRadius * (1.25 + step * 1.15));
        if (offsetX < 10 || offsetX > size.width - 10) continue;
        final wave = (math.sin(phase * 2 - step * 0.9) + 1) / 2;
        final nodeRadius =
            maxRadius * (0.14 + 0.22 * wave * amplitude) * (1.0 - step * 0.16);
        final nodeColor = Color.lerp(primary, secondary, step / 3.5)!;
        final nodeRing = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = nodeColor.withValues(alpha: (0.25 + 0.35 * wave));
        canvas.drawCircle(
          Offset(offsetX, center.dy),
          nodeRadius * 1.65,
          nodeRing,
        );
        final nodeCore = Paint()
          ..color = nodeColor.withValues(alpha: 0.45 + 0.45 * wave);
        canvas.drawCircle(Offset(offsetX, center.dy), nodeRadius * 0.72, nodeCore);
      }
    }

    // Expanding translucent concentric rings cleanly bounded inside strip height
    for (var i = 0; i < 4; i++) {
      final progress = ((phase / (2 * math.pi)) + i * 0.25) % 1.0;
      final r = maxRadius * (0.26 + progress * 0.72 * (0.4 + 0.6 * amplitude));
      final opacity = (1.0 - progress) * 0.65;
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..color = Color.lerp(primary, secondary, progress)!.withValues(
          alpha: opacity,
        );
      canvas.drawCircle(center, r, ringPaint);
    }

    // Center pulsing neon orb
    final pulse = 0.72 + 0.28 * math.sin(phase * 2) * amplitude;
    final coreRadius = maxRadius * 0.42 * pulse;
    final glowPaint = Paint()
      ..color = primary.withValues(alpha: 0.38)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    canvas.drawCircle(center, coreRadius * 1.35, glowPaint);

    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white, primary, secondary],
      ).createShader(Rect.fromCircle(center: center, radius: coreRadius));
    canvas.drawCircle(center, coreRadius, corePaint);
  }

  @override
  bool shouldRepaint(covariant _VisualizerPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.style != style ||
        oldDelegate.amplitude != amplitude ||
        oldDelegate.primary != primary;
  }
}
