import 'dart:math' as math;
import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';

/// Drives the selector through exactly three clockwise revolutions plus the
/// final index offset. The server remains authoritative for the winning index.
class StarTreasureSpinController {
  StarTreasureSpinController({required TickerProvider vsync})
      : animation = AnimationController(
          vsync: vsync, duration: const Duration(milliseconds: 3500));

  final AnimationController animation;
  int winningPlanetIndex = 0;
  bool get isAnimating => animation.isAnimating;
  double get turns => animation.value * (3.0 + winningPlanetIndex / 8.0);
  double get rotationRadians => turns * 2 * math.pi;

  Future<void> play(int index) async {
    winningPlanetIndex = index.clamp(0, 7);
    animation.duration = const Duration(milliseconds: 3500);
    await animation.forward(from: 0);
  }

  void dispose() => animation.dispose();
}
