import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

/// Classic scrolling pitch lane. [liveMidiPitch] may be fed by
/// LivePitchDetector; when null/unavailable, a quiet visual fallback cursor runs.
class SargamPitchOverlay extends StatefulWidget {
  const SargamPitchOverlay({
    super.key,
    required this.player,
    required this.pitchMap,
    this.liveMidiPitch,
    this.height = 88,
  });

  final AudioPlayer player;
  final List<dynamic> pitchMap;
  final ValueListenable<double?>? liveMidiPitch;
  final double height;

  @override
  State<SargamPitchOverlay> createState() => _SargamPitchOverlayState();
}

class _SargamPitchOverlayState extends State<SargamPitchOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fallback = AnimationController(
    vsync: this, duration: const Duration(seconds: 3),
  )..repeat();

  late final Stream<Duration> _clock = widget.player.createPositionStream(
    minPeriod: const Duration(milliseconds: 16),
    maxPeriod: const Duration(milliseconds: 50),
  );

  @override
  void dispose() {
    _fallback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: widget.height,
    margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xDD080D19),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: Colors.white12),
    ),
    child: StreamBuilder<Duration>(
      stream: _clock,
      initialData: widget.player.position,
      builder: (context, snapshot) => AnimatedBuilder(
        animation: _fallback,
        builder: (context, _) {
          final fallbackMidi = 60 + math.sin(_fallback.value * math.pi * 2) * 3;
          return ValueListenableBuilder<double?>(
            valueListenable: widget.liveMidiPitch ?? _NullPitchListenable.instance,
            builder: (context, live, _) => CustomPaint(
              size: Size.infinite,
              painter: _PitchOverlayPainter(
                positionMs: (snapshot.data ?? Duration.zero).inMilliseconds,
                points: widget.pitchMap,
                liveMidi: live ?? fallbackMidi,
                hasLivePitch: live != null,
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _NullPitchListenable extends ValueNotifier<double?> {
  _NullPitchListenable._() : super(null);
  static final instance = _NullPitchListenable._();
}

class _PitchOverlayPainter extends CustomPainter {
  const _PitchOverlayPainter({
    required this.positionMs, required this.points,
    required this.liveMidi, required this.hasLivePitch,
  });
  final int positionMs;
  final List<dynamic> points;
  final double liveMidi;
  final bool hasLivePitch;

  @override
  void paint(Canvas canvas, Size size) {
    const windowMs = 8000.0;
    const playheadX = 0.28;
    final centerX = size.width * playheadX;
    final grid = Paint()..color = Colors.white.withValues(alpha: .07)..strokeWidth = 1;
    for (var i = 1; i < 6; i++) {
      final y = size.height * i / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final glow = Paint()..color = const Color(0xFF32D9FF).withValues(alpha: .30)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final cyan = Paint()..color = const Color(0xFF48DFFF);
    final hitGlow = Paint()..color = const Color(0xFFFFC64A).withValues(alpha: .5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final gold = Paint()..color = const Color(0xFFFFD05A);

    double yForMidi(double midi) =>
      size.height - ((midi - 36) / 48).clamp(0.0, 1.0) * size.height;

    for (final raw in points) {
      if (raw is! Map) continue;
      final t = (raw['t'] as num?)?.toDouble();
      final midi = (raw['m'] as num?)?.toDouble();
      if (t == null || midi == null) continue;
      final relative = t - positionMs;
      if (relative < -windowMs * playheadX || relative > windowMs * (1 - playheadX)) continue;
      final x = centerX + relative / windowMs * size.width;
      final y = yForMidi(midi);
      final hit = hasLivePitch && (midi - liveMidi).abs() <= 0.65 && relative.abs() < 90;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y), width: 12, height: 7),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, hit ? hitGlow : glow);
      canvas.drawRRect(rect, hit ? gold : cyan);
      if (hit) {
        canvas.drawCircle(Offset(x, y - 7), 1.8, Paint()..color = Colors.white);
      }
    }

    canvas.drawLine(Offset(centerX, 0), Offset(centerX, size.height),
      Paint()..color = Colors.white.withValues(alpha: .9)..strokeWidth = 1.7);
    final cursorY = yForMidi(liveMidi);
    canvas.drawCircle(Offset(centerX, cursorY), 10,
      Paint()..color = const Color(0xFF37DFFF).withValues(alpha: .22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawCircle(Offset(centerX, cursorY), 5,
      Paint()..color = hasLivePitch ? const Color(0xFFFFD05A) : const Color(0xFF56DFFF));
    canvas.drawCircle(Offset(centerX - 1.4, cursorY - 1.5), 1.5,
      Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PitchOverlayPainter old) =>
    old.positionMs != positionMs || old.points != points ||
    old.liveMidi != liveMidi || old.hasLivePitch != hasLivePitch;
}
