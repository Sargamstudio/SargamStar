import 'dart:math' as math;
import 'package:flutter/animation.dart';

/// Three clockwise rounds (24 planet steps), followed by the winner offset.
/// Server settlement supplies the winning index before this animation starts.
class StarTreasureSpinController {
  StarTreasureSpinController({required TickerProvider vsync})
      : animation = AnimationController(
          vsync: vsync, duration: const Duration(milliseconds: 3200));

  final AnimationController animation;
  int winningPlanetIndex = 0;
  bool get isAnimating => animation.isAnimating;

  /// Exactly 24 eighth-turns (three complete clockwise revolutions).
  /// Ease-out cubic starts quickly and decelerates continuously to a clean stop.
  double get turns => 24.0 * Curves.easeInOutCubic.transform(
        animation.value.clamp(0.0, 1.0),
      );

  double get rotationRadians => turns * (2 * math.pi / 8);

  Future<void> play(int index) async {
    winningPlanetIndex = index.clamp(0, 7).toInt();
    animation.duration = const Duration(milliseconds: 3200);
    await animation.forward(from: 0);
  }

  void dispose() => animation.dispose();
}
