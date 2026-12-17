import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animated premium profile cover. Use only when one of the four trusted
/// server-controlled flags is true. Do not let users edit these flags.
class GalaxyCoverBackground extends StatefulWidget {
  const GalaxyCoverBackground({
    super.key,
    required this.isDeveloper,
    required this.isOfficial,
    required this.hasTrendingSong,
    required this.isTopSpender,
    this.height = 220,
    this.child,
  });
  final bool isDeveloper, isOfficial, hasTrendingSong, isTopSpender;
  final double height;
  final Widget? child;

  String? get title {
    if (isDeveloper) return '👑 App Developer';
    if (isOfficial) return '✓ Official';
    if (isTopSpender) return '💎 Top Spender';
    if (hasTrendingSong) return '🔥 Trending Star';
    return null;
  }

  @override
  State<GalaxyCoverBackground> createState() => _GalaxyCoverBackgroundState();
}

class _GalaxyCoverBackgroundState extends State<GalaxyCoverBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: RepaintBoundary(child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => CustomPaint(
          painter: _GalaxyPainter(_controller.value, official: widget.isOfficial && !widget.isDeveloper),
          child: Stack(children: [
            if (title != null)
              Positioned(
                top: 12, right: 12,
                child: _GalaxyStatusPill(title: title, developer: widget.isDeveloper),
              ),
            if (widget.child != null)
              Positioned.fill(child: Align(
                alignment: Alignment.bottomLeft,
                child: widget.child!,
              )),
          ]),
        ),
      )),
    );
  }
}

class _GalaxyStatusPill extends StatelessWidget {
  const _GalaxyStatusPill({required this.title, required this.developer});
  final String title;
  final bool developer;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xCC17102E),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: developer ? const Color(0xFFFFD36B) : const Color(0xFF65DDF7), width: 1),
      boxShadow: const [BoxShadow(color: Color(0x664A2D87), blurRadius: 12)],
    ),
    child: Text(title, style: TextStyle(
      color: developer ? const Color(0xFFFFE5A0) : Colors.white,
      fontSize: 10, fontWeight: FontWeight.w800,
      shadows: const [Shadow(color: Colors.black87, blurRadius: 5)],
    )),
  );
}

class _GalaxyPainter extends CustomPainter {
  _GalaxyPainter(this.phase, {this.official = false});
  final double phase;
  final bool official;
  static final List<Offset> _stars = List.generate(110, (i) {
    // Fixed pseudo-random distribution: no flicker caused by rebuilding.
    final x = ((i * 73 + 19) % 997) / 997.0;
    final y = ((i * 193 + 41) % 991) / 991.0;
    return Offset(x, y);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: official
        ? const [Color(0xFF020B20), Color(0xFF062653), Color(0xFF0B4A78), Color(0xFF101A3F)]
        : const [Color(0xFF03020D), Color(0xFF120836), Color(0xFF290D59), Color(0xFF091D4A)],
      stops: const [0, .34, .68, 1],
    ).createShader(rect);
    canvas.drawRect(rect, base);

    // Layered, diagonal nebula clouds with soft radial glow.
    void nebula(Offset center, double radius, Color color, double alpha) {
      final p = Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * .34),
          color.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: center, radius: radius))
        ..blendMode = BlendMode.screen;
      canvas.drawCircle(center, radius, p);
    }
    nebula(Offset(size.width * .48, size.height * .52), size.width * .62, official ? const Color(0xFF167BFF) : const Color(0xFFB02CFF), .46);
    nebula(Offset(size.width * .72, size.height * .30), size.width * .38, official ? const Color(0xFF20D9FF) : const Color(0xFF18CFF5), .32);
    nebula(Offset(size.width * .25, size.height * .72), size.width * .42, official ? const Color(0xFFFFD45C) : const Color(0xFFFF3B9D), .25);
    nebula(Offset(size.width * .56, size.height * .80), size.width * .30, official ? const Color(0xFFFFF0A6) : const Color(0xFFFFC45A), .13);

    final band = Path()
      ..moveTo(-size.width * .1, size.height * .85)
      ..cubicTo(size.width * .24, size.height * .18, size.width * .56, size.height * .12, size.width * 1.1, -size.height * .08);
    for (final entry in [
      (official ? const Color(0xFF287CFF) : const Color(0xFF8B42FF), 32.0, .18),
      (official ? const Color(0xFF45E4FF) : const Color(0xFF25D8F5), 16.0, .15),
      (official ? const Color(0xFFFFD76A) : const Color(0xFFFF4CBA), 7.0, .20),
    ]) {
      final p = Paint()..style = PaintingStyle.stroke..strokeWidth = entry.$2
        ..strokeCap = StrokeCap.round
        ..color = entry.$1.withValues(alpha: entry.$3)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, entry.$2 * .72)
        ..blendMode = BlendMode.screen;
      canvas.drawPath(band, p);
    }

    for (var i = 0; i < _stars.length; i++) {
      final point = _stars[i];
      final x = point.dx * size.width;
      final y = point.dy * size.height;
      final twinkle = .35 + .65 * ((math.sin(phase * math.pi * 2 * (1 + i % 5) + i) + 1) / 2);
      final radius = i % 17 == 0 ? 1.8 : (i % 5 == 0 ? 1.05 : .48);
      final color = official
          ? (i % 13 == 0 ? const Color(0xFFFFD76A) : (i % 3 == 0 ? const Color(0xFF8DEBFF) : Colors.white))
          : (i % 13 == 0 ? const Color(0xFFFFE6AC) : (i % 3 == 0 ? const Color(0xFF9FEAFF) : Colors.white));
      final glow = Paint()..color = color.withValues(alpha: .12 * twinkle)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(Offset(x, y), radius * 3.4, glow);
      final dot = Paint()..color = color.withValues(alpha: twinkle);
      canvas.drawCircle(Offset(x, y), radius * (.78 + .22 * twinkle), dot);
      if (i % 17 == 0) {
        final flare = Paint()..color = color.withValues(alpha: .7 * twinkle)
          ..strokeWidth = .7;
        canvas.drawLine(Offset(x - 4, y), Offset(x + 4, y), flare);
        canvas.drawLine(Offset(x, y - 4), Offset(x, y + 4), flare);
      }
    }

    // A shooting star appears once each loop and sweeps across the upper half.
    final sweep = (phase * 1.45) % 1.0;
    if (sweep < .16) {
      final t = sweep / .16;
      final start = Offset(size.width * (.08 + .95 * t), size.height * (.08 + .30 * t));
      final end = start - Offset(30, 13);
      final p = Paint()..shader = LinearGradient(colors: [
        Colors.white.withValues(alpha: .0), Colors.white.withValues(alpha: .9),
      ]).createShader(Rect.fromPoints(end, start))..strokeWidth = 1.5..strokeCap = StrokeCap.round;
      canvas.drawLine(end, start, p);
    }

    final vignette = Paint()..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Colors.transparent, Color(0x22000000), Color(0xDD05030D)],
      stops: [0, .48, 1],
    ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  @override
  bool shouldRepaint(covariant _GalaxyPainter oldDelegate) => oldDelegate.phase != phase || oldDelegate.official != official;
}
