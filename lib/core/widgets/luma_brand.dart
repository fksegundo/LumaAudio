import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/luma_theme.dart';

/// Custom vector brand mark for LumaAudio (matches LumaPlay's prism ring
/// with sculpted luminous audio waveform bars inside).
class LumaAudioLogoMark extends StatelessWidget {
  final double size;

  const LumaAudioLogoMark({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LumaAudioLogoPainter(),
    );
  }
}

class _LumaAudioLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // Luminous halo
    final haloPaint = Paint()
      ..color = LumaColors.accent.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, w * 0.48, haloPaint);

    // Asymmetric prism arc ring
    final stroke = w * 0.095;
    final pad = stroke * 1.1;
    final rect = Rect.fromLTWH(pad, pad, w - pad * 2, h - pad * 2);
    final ringPaint = Paint()
      ..shader = const LinearGradient(
        colors: [LumaColors.indigo, LumaColors.accent, LumaColors.cyan],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 1.42, false, ringPaint);

    // Accent spark dot
    final dotPaint = Paint()..color = LumaColors.cyan;
    canvas.drawCircle(Offset(w * 0.17, h * 0.63), w * 0.052, dotPaint);

    // 3 sculpted audio waveform bars
    final barPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Colors.white, Color(0xFFBAE6FD)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(w * 0.3, h * 0.25, w * 0.4, h * 0.5))
      ..style = PaintingStyle.fill;

    final barWidth = w * 0.085;
    final radius = Radius.circular(barWidth / 2);

    final bars = <(double xFrac, double heightFrac)>[
      (0.36, 0.24),
      (0.50, 0.40),
      (0.64, 0.28),
    ];

    for (final (xFrac, hFrac) in bars) {
      final barH = h * hFrac;
      final barRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * xFrac, center.dy),
          width: barWidth,
          height: barH,
        ),
        radius,
      );
      canvas.drawRRect(barRect, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LumaAudioWordmark extends StatelessWidget {
  final double iconSize;
  final double fontSize;

  const LumaAudioWordmark({
    super.key,
    this.iconSize = 28,
    this.fontSize = 19,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LumaAudioLogoMark(size: iconSize),
        const SizedBox(width: 9),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Luma',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: fontSize,
                  letterSpacing: -0.4,
                ),
              ),
              TextSpan(
                text: 'Audio',
                style: TextStyle(
                  color: LumaColors.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: fontSize,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
