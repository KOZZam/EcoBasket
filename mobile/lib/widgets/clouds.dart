import 'package:flutter/material.dart';

/// A cartoon cloud made of overlapping circles, as on the Home screen.
class Cloud extends StatelessWidget {
  const Cloud({super.key, required this.color, this.child});

  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _CloudPainter(color),
        child: child,
      );
}

class _CloudPainter extends CustomPainter {
  _CloudPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()..color = color;
    // Puffs as (centre x, centre y, radius), relative to the size.
    const puffs = [
      (0.18, 0.66, 0.20),
      (0.36, 0.42, 0.27),
      (0.62, 0.34, 0.33),
      (0.84, 0.60, 0.22),
      (0.50, 0.70, 0.30),
    ];
    for (final (x, y, r) in puffs) {
      canvas.drawCircle(Offset(x * w, y * h), r * h * 1.25, paint);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
          0.06 * w, 0.62 * h, 0.96 * w, h, Radius.circular(0.38 * h)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.color != color;
}
