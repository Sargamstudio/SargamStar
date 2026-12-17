import 'dart:math' as math;
import 'package:flutter/animation.dart';

/// Three clockwise rounds (24 planet steps), followed by the winner offset.
/// Server settlement supplies the winning index before this animation starts.
class StarTreasureSpinController {
  StarTreasureSpinController({required TickerProvider vsync})
      : animation = AnimationController(
          vsync: vsync, duration: const Duration(milliseconds: 3500));

  final AnimationController animation;
  int winningPlanetIndex = 0;
  bool get isAnimating => animation.isAnimating;

  // 8 fast steps (45ms), 8 steady steps (75ms), then 8 progressively
  // slower steps. The durations are normalized to the 3.5s total.
  static const List<int> _stepMs = <int>[
    45,45,45,45,45,45,45,45,
    75,75,75,75,75,75,75,75,
    120,150,180,220,260,310,380,520,
  ];
  static const int _baseTotal = 0; // computed from the immutable step list

  double get turns {
    final raw = animation.value.clamp(0.0, 1.0);
    final elapsed = raw * 3500.0;
    var cursor = 0.0;
    var completed = 0;
    for (final ms in _stepMs) {
      final duration = ms * (3500.0 / _stepMs.fold<int>(0, (a,b)=>a+b));
      if (elapsed < cursor + duration) {
        final partial = ((elapsed - cursor) / duration).clamp(0.0, 1.0);
        return completed + partial;
      }
      cursor += duration;
      completed++;
    }
    return 24.0 + winningPlanetIndex / 8.0;
  }

  double get rotationRadians =>
      (turns + (animation.isCompleted ? winningPlanetIndex / 8.0 : 0.0)) *
      2 * math.pi;

  Future<void> play(int index) async {
    winningPlanetIndex = index.clamp(0, 7);
    animation.duration = const Duration(milliseconds: 3500);
    await animation.forward(from: 0);
  }

  void dispose() => animation.dispose();
}
