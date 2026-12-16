import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

/// Lightweight 8-second scrolling reference-pitch lane driven by just_audio.
class SargamPitchBar extends StatelessWidget {
  const SargamPitchBar({
    super.key,
    required this.player,
    required this.pitchMap,
    this.height = 92,
  });

  final AudioPlayer player;
  final List<dynamic> pitchMap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      initialData: player.position,
      builder: (context, snapshot) {
        final positionMs = (snapshot.data ?? Duration.zero).inMilliseconds;
        return Container(
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xCC090B14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: _PitchLanePainter(positionMs: positionMs, points: pitchMap),
            size: Size.infinite,
          ),
        );
      },
    );
  }
}

class _PitchLanePainter extends CustomPainter {
  const _PitchLanePainter({required this.positionMs, required this.points});
  final int positionMs;
  final List<dynamic> points;

  @override
  void paint(Canvas canvas, Size size) {
    const windowMs = 8000.0;
    final leftMs = positionMs - 1800.0;
    final top = Paint()..color = Colors.white.withValues(alpha: .05);
    for (var row = 0; row < 5; row++) {
      final y = size.height * (row + 1) / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), top);
    }

    final bars = Paint()
      ..color = Colors.white.withValues(alpha: .92)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final glow = Paint()
      ..color = const Color(0xFFFFC65C).withValues(alpha: .24)
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    for (final raw in points) {
      if (raw is! Map) continue;
      final t = (raw['t'] as num?)?.toDouble();
      final midi = (raw['m'] as num?)?.toDouble();
      if (t == null || midi == null || t < leftMs || t > leftMs + windowMs) continue;
      final x = ((t - leftMs) / windowMs) * size.width;
      final y = size.height - ((midi - 36) / 48).clamp(0.0, 1.0).toDouble() * size.height;
      final confidence = (raw['c'] as num?)?.toDouble() ?? 1;
      if (confidence < .55) continue;
      final width = (size.width / windowMs * 100).clamp(3.0, 10.0).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x + width, y), glow);
      canvas.drawLine(Offset(x, y), Offset(x + width, y), bars);
    }

    final playheadX = size.width * (1800 / windowMs);
    canvas.drawLine(Offset(playheadX, 0), Offset(playheadX, size.height),
      Paint()..color = const Color(0xFFFF557F)..strokeWidth = 1.8);
    canvas.drawCircle(Offset(playheadX, size.height * .5), 4.5,
      Paint()..color = const Color(0xFFFFD36A));
  }

  @override
  bool shouldRepaint(covariant _PitchLanePainter old) =>
      old.positionMs != positionMs || old.points != points;
}
