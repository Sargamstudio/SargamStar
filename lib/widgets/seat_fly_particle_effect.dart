import 'dart:math' as math;
import 'package:flutter/material.dart';

class SeatFlyParticleEffect extends StatefulWidget {
  const SeatFlyParticleEffect({super.key, this.duration = const Duration(milliseconds: 1050)});
  final Duration duration;
  @override
  State<SeatFlyParticleEffect> createState() => _SeatFlyParticleEffectState();
}

class _SeatFlyParticleEffectState extends State<SeatFlyParticleEffect> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration)..forward();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        painter: _SeatFlyPainter(_controller.value),
        size: Size.infinite,
      ),
    ),
  );
}

class _SeatFlyPainter extends CustomPainter {
  const _SeatFlyPainter(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 13; i++) {
      final t = (progress + i / 13) % 1.0;
      final x = size.width * (.14 + .72 * t);
      final y = size.height * (.78 - .53 * t + math.sin(t * math.pi * 2 + i) * .035);
      paint.color = (i.isEven ? const Color(0xFFFF5B9A) : const Color(0xFFFFD66B)).withValues(alpha: (1 - t) * .95);
      final r = 2.2 + (i % 3);
      if (i % 2 == 0) {
        final path = Path()
          ..moveTo(x, y + r)
          ..cubicTo(x-r*2, y-r, x-r*2, y-r*2, x, y-r*.5)
          ..cubicTo(x+r*2, y-r*2, x+r*2, y-r, x, y+r);
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(Offset(x, y), r, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _SeatFlyPainter oldDelegate) => oldDelegate.progress != progress;
}
