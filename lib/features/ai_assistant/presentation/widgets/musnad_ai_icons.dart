import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/musnad_colors.dart';

/// Custom monoline heritage emblem for MUSNAD AI.
/// Exact vector mirror of `assets/images/brand/musnad_ai_mark.svg`
/// (24x24 viewBox, 1.75 stroke weight, round caps/joins — zero AI stars,
/// zero robot faces, zero emojis).
///
/// Combines:
///  1. Open circular temple halo echoing MUSNAD's primary logo.
///  2. Stepped Sabaean plinth base.
///  3. Symmetrical sanctuary portal (Old South Arabian Ba/gate motif).
///  4. Carved diamond keystone seal centered cleanly above the portal.
class MusnadAiEmblemIcon extends StatelessWidget {
  const MusnadAiEmblemIcon({
    super.key,
    this.size = 24,
    this.color = MusnadColors.antiqueGold,
    this.strokeWidth = 1.75,
  });

  final double size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SabaeanSealPainter(color, strokeWidth),
    );
  }
}

class _SabaeanSealPainter extends CustomPainter {
  _SabaeanSealPainter(this.color, this.strokeWidth);
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. Open circular temple halo (center 12,12 radius 8.8; 146°..394°)
    canvas.drawArc(
      Rect.fromCircle(center: Offset(12 * s, 12 * s), radius: 8.8 * s),
      146 * math.pi / 180,
      248 * math.pi / 180,
      false,
      paint,
    );

    // 2. Stepped Sabaean plinth base
    canvas.drawLine(Offset(5.0 * s, 19.2 * s), Offset(19.0 * s, 19.2 * s), paint);

    // 3. Symmetrical sanctuary portal (Ba/gate motif)
    final portal = Path()
      ..moveTo(8.2 * s, 19.2 * s)
      ..lineTo(8.2 * s, 13.4 * s)
      ..lineTo(15.8 * s, 13.4 * s)
      ..lineTo(15.8 * s, 19.2 * s);
    canvas.drawPath(portal, paint);

    // 4. Carved South Arabian diamond keystone seal
    final keystone = Path()
      ..moveTo(12.0 * s, 6.0 * s)
      ..lineTo(14.9 * s, 8.9 * s)
      ..lineTo(12.0 * s, 11.8 * s)
      ..lineTo(9.1 * s, 8.9 * s)
      ..close();
    canvas.drawPath(keystone, paint);
  }

  @override
  bool shouldRepaint(covariant _SabaeanSealPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Companion monoline viewfinder glyph in the exact same 24x24, 1.75 stroke system.
class VisualScanVectorIcon extends StatelessWidget {
  const VisualScanVectorIcon({
    super.key,
    this.size = 24,
    this.color = MusnadColors.sabaeanRed,
    this.strokeWidth = 1.75,
  });

  final double size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ViewfinderPortalPainter(color, strokeWidth),
    );
  }
}

class _ViewfinderPortalPainter extends CustomPainter {
  _ViewfinderPortalPainter(this.color, this.strokeWidth);
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 4 museum viewfinder corners
    final frame = Path()
      ..moveTo(3.5 * s, 8.5 * s)..lineTo(3.5 * s, 3.5 * s)..lineTo(8.5 * s, 3.5 * s)
      ..moveTo(15.5 * s, 3.5 * s)..lineTo(20.5 * s, 3.5 * s)..lineTo(20.5 * s, 8.5 * s)
      ..moveTo(3.5 * s, 15.5 * s)..lineTo(3.5 * s, 20.5 * s)..lineTo(8.5 * s, 20.5 * s)
      ..moveTo(15.5 * s, 20.5 * s)..lineTo(20.5 * s, 20.5 * s)..lineTo(20.5 * s, 15.5 * s);
    canvas.drawPath(frame, p);

    // Matching carved sanctuary portal inside the frame
    final inner = Path()
      ..moveTo(7.5 * s, 16.5 * s)
      ..lineTo(16.5 * s, 16.5 * s)
      ..moveTo(9.2 * s, 16.5 * s)
      ..lineTo(9.2 * s, 11.2 * s)
      ..lineTo(14.8 * s, 11.2 * s)
      ..lineTo(14.8 * s, 16.5 * s)
      ..moveTo(12.0 * s, 7.2 * s)
      ..lineTo(13.6 * s, 8.8 * s)
      ..lineTo(12.0 * s, 10.4 * s)
      ..lineTo(10.4 * s, 8.8 * s)
      ..close();
    canvas.drawPath(inner, p);
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPortalPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
