import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'realistic_planet_widget.dart';
import 'star_treasure_profit_engine.dart';

class CenterWinnerPlanetReveal extends StatefulWidget {
  const CenterWinnerPlanetReveal({
    super.key,
    required this.planet,
    required this.multiplier,
    required this.wonCoins,
    required this.visible,
    required this.orbitOffset,
  });

  final TreasurePlanet planet;
  final int multiplier, wonCoins;
  final bool visible;
  final Offset orbitOffset;

  @override
  State<CenterWinnerPlanetReveal> createState() =>
      _CenterWinnerPlanetRevealState();
}

class _CenterWinnerPlanetRevealState extends State<CenterWinnerPlanetReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  @override
  void didUpdateWidget(covariant CenterWinnerPlanetReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _a.forward(from: 0);
    if (!widget.visible && oldWidget.visible) _a.reverse();
  }

  @override
  void initState() {
    super.initState();
    if (widget.visible) _a.value = 1;
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, child) {
            final t = Curves.easeOutBack.transform(_a.value);
            return Opacity(
              opacity: _a.value.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset.lerp(widget.orbitOffset, Offset.zero, t)!,
                child: Transform.scale(
                  scale: .82 + .38 * t,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(190, 190),
                        painter: _GoldenSparklePainter(progress: _a.value),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.rotate(
                            angle: _a.value * math.pi * .18,
                            child: Container(
                              width: 132,
                              height: 132,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const SweepGradient(
                                  colors: [
                                    Color(0x00FFD76B),
                                    Color(0xFFFFD76B),
                                    Color(0xFFFFF4B0),
                                    Color(0xFFFF70C8),
                                    Color(0x00FFD76B),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFFD76B).withOpacity(.48),
                                    blurRadius: 36,
                                    spreadRadius: 12,
                                  ),
                                  BoxShadow(
                                    color: Color(widget.planet.color).withOpacity(.45),
                                    blurRadius: 26,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(12),
                              child: Center(
                                child: RealisticPlanetWidget(
                                  planet: widget.planet,
                                  size: 104,
                                  selected: true,
                                  stake: 0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFFF0A6), Color(0xFFFFD76B), Color(0xFFFFA83D)],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFFD76B).withOpacity(.45),
                                  blurRadius: 14,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: Text(
                              'WIN ${widget.multiplier}x',
                              style: const TextStyle(
                                color: Color(0xFF241044),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (widget.wonCoins > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '+ ${widget.wonCoins} Coins',
                                style: const TextStyle(
                                  color: Color(0xFFFFE6A0),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  shadows: [
                                    Shadow(color: Color(0xFFFFB52E), blurRadius: 10),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class _GoldenSparklePainter extends CustomPainter {
  const _GoldenSparklePainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final fade = (1 - progress * .35).clamp(0.0, 1.0);
    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi * 2 / 24;
      final inner = 62.0 + (i.isEven ? 5 : 0);
      final outer = 78.0 + 9 * math.sin(progress * math.pi + i);
      final start = center + Offset(math.cos(angle), math.sin(angle)) * inner;
      final end = center + Offset(math.cos(angle), math.sin(angle)) * outer;
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = const Color(0xFFFFD76B).withOpacity(fade * .85)
          ..strokeWidth = i.isEven ? 2.0 : 1.1
          ..strokeCap = StrokeCap.round,
      );
      if (i % 3 == 0) {
        final sparkle = center +
            Offset(math.cos(angle), math.sin(angle)) *
                (88 + 5 * math.sin(progress * 5 + i));
        canvas.drawCircle(
          sparkle,
          i.isEven ? 2.5 : 1.7,
          Paint()
            ..color = const Color(0xFFFFF4B0).withOpacity(fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GoldenSparklePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
