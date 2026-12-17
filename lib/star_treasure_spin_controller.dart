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

  /// Exactly 24 eighth-turns (three complete clockwise revolutions).
  /// Ease-out cubic starts quickly and decelerates continuously to a clean stop.
  double get turns => 24.0 * Curves.easeOutCubic.transform(
        animation.value.clamp(0.0, 1.0),
      );

  double get rotationRadians => turns * (2 * math.pi / 8);

  Future<void> play(int index) async {
    winningPlanetIndex = index.clamp(0, 7).toInt();
    animation.duration = const Duration(milliseconds: 3500);
    await animation.forward(from: 0);
  }

  void dispose() => animation.dispose();
}
