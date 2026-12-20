import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:just_audio/just_audio.dart';
import '../models/vocal_sync_line.dart';

/// Classic scrolling pitch lane. [liveMidiPitch] may be fed by
/// LivePitchDetector; when null/unavailable, a quiet visual fallback cursor runs.
class SargamPitchOverlay extends StatefulWidget {
  const SargamPitchOverlay({
    super.key,
    required this.player,
    required this.pitchMap,
    this.vocalLines = const [],
    this.liveMidiPitch,
    this.height = 88,
  });
  final AudioPlayer player;
  final List<dynamic> pitchMap;
  final List<VocalSyncLine> vocalLines;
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
  void dispose() { _fallback.dispose(); super.dispose(); }

  String _grade(int positionMs, double? liveMidi) {
    if (liveMidi == null) return '—';
    double? target;
    for (final line in widget.vocalLines) {
      if (positionMs >= line.vocalStartMs && positionMs < line.vocalEndMs) {
        target = 36 + 48 * line.targetPitchLevel;
        break;
      }
    }
    if (target == null) {
      for (final raw in widget.pitchMap) {
        if (raw is Map && raw['t'] is num && raw['m'] is num &&
            ((raw['t'] as num).toDouble() - positionMs).abs() <= 100) {
          target = (raw['m'] as num).toDouble();
          break;
        }
      }
    }
    if (target == null) return '—';
    final cents = (liveMidi - target).abs() * 100;
    if (cents <= 25) return 'A++';
    if (cents <= 50) return 'A+';
    if (cents <= 90) return 'A';
    if (cents <= 140) return 'B';
    if (cents <= 220) return 'C';
    return 'D';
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
            builder: (context, live, _) {
              final positionMs = (snapshot.data ?? Duration.zero).inMilliseconds;
              return Stack(children: [
                Positioned.fill(child: CustomPaint(
                  painter: _PitchOverlayPainter(
                    positionMs: positionMs, points: widget.pitchMap,
                    vocalLines: widget.vocalLines,
                    liveMidi: live ?? fallbackMidi, hasLivePitch: live != null,
                    fallbackPhaseMs: (_fallback.value * 1800).round(),
                  ),
                )),
                Positioned(top: 5, right: 7, child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xCC111827),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(_grade(positionMs, live),
                      style: const TextStyle(color: Color(0xFFFFD05A), fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                )),
              ]);
            },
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
    required this.positionMs, required this.points, required this.vocalLines,
    required this.liveMidi, required this.hasLivePitch, required this.fallbackPhaseMs,
  });
  final int positionMs;
  final List<dynamic> points;
  final List<VocalSyncLine> vocalLines;
  final double liveMidi;
  final bool hasLivePitch;
  final int fallbackPhaseMs;

  @override
  void paint(Canvas canvas, Size size) {
    const windowMs = 8000.0;
    const playheadX = 0.15;
    final centerX = size.width * playheadX;
    final grid = Paint()..color = Colors.white.withValues(alpha: .07)..strokeWidth = 1;
    for (var i = 1; i < 6; i++) {
      final y = size.height * i / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    double yForMidi(double midi) =>
      size.height - ((midi - 36) / 48).clamp(0.0, 1.0).toDouble() * size.height;

    final pink = Paint()..color = const Color(0xFFFF4D9D);
    final glow = Paint()..color = const Color(0xFFFF2E93).withValues(alpha: .34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final gold = Paint()..color = const Color(0xFFFFD05A);
    final hitGlow = Paint()..color = const Color(0xFFFFC64A).withValues(alpha: .5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    for (final line in vocalLines) {
      final left = centerX + (line.vocalStartMs - positionMs) / windowMs * size.width;
      final right = centerX + (line.vocalEndMs - positionMs) / windowMs * size.width;
      if (right < 0 || left > size.width || right <= left) continue;
      final y = yForMidi(36 + 48 * line.targetPitchLevel);
      final hit = hasLivePitch && positionMs >= line.vocalStartMs &&
        positionMs < line.vocalEndMs && (liveMidi - (36 + 48 * line.targetPitchLevel)).abs() <= .65;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left.clamp(0.0, size.width).toDouble(), y - 3.5,
          right.clamp(0.0, size.width).toDouble(), y + 3.5),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, hit ? hitGlow : glow);
      canvas.drawRRect(rect, hit ? gold : pink);
    }

    if (vocalLines.isEmpty) {
      for (final raw in points) {
        if (raw is! Map) continue;
        final t = (raw['t'] as num?)?.toDouble();
        final midi = (raw['m'] as num?)?.toDouble();
        if (t == null || midi == null) continue;
        final relative = t - positionMs;
        if (relative < -windowMs * playheadX || relative > windowMs * (1 - playheadX)) continue;
        final x = centerX + relative / windowMs * size.width;
        final y = yForMidi(midi);
        final hit = hasLivePitch && (midi - liveMidi).abs() <= .65 && relative.abs() < 90;
        final rect = RRect.fromRectAndRadius(Rect.fromCenter(
          center: Offset(x, y), width: 12, height: 7), const Radius.circular(4));
        canvas.drawRRect(rect, hit ? hitGlow : glow);
        canvas.drawRRect(rect, hit ? gold : pink);
      }
    }

    // If a song has no analysed pitch map yet, keep the classic moving
    // pink note lane visible as a visual guide. These demo notes are NOT
    // used for pitch scoring; scoring remains unavailable until real pitch
    // targets and a microphone pitch are both present.
    if (vocalLines.isEmpty && points.isEmpty) {
      const demoNotes = <List<double>>[
        [520, 60], [1450, 65], [2350, 62], [3250, 67],
        [4200, 64], [5150, 69], [6200, 66], [7100, 63],
      ];
      final visualPosition = positionMs + fallbackPhaseMs;
      for (final note in demoNotes) {
        final relative = note[0] - visualPosition;
        if (relative < -windowMs * playheadX ||
            relative > windowMs * (1 - playheadX)) continue;
        final x = centerX + relative / windowMs * size.width;
        final y = yForMidi(note[1]);
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: size.width * .105, height: 7),
          const Radius.circular(5),
        );
        canvas.drawRRect(rect, glow);
        canvas.drawRRect(rect, pink);
      }
    }

    canvas.drawLine(Offset(centerX, 0), Offset(centerX, size.height),
      Paint()..color = Colors.white.withValues(alpha: .9)..strokeWidth = 1.7);
    final cursorY = yForMidi(liveMidi);
    canvas.drawCircle(Offset(centerX, cursorY), 10,
      Paint()..color = const Color(0xFFFF4D9D).withValues(alpha: .24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawCircle(Offset(centerX, cursorY), 5,
      Paint()..color = hasLivePitch ? const Color(0xFFFFD05A) : const Color(0xFFFF78B7));
    canvas.drawCircle(Offset(centerX - 1.4, cursorY - 1.5), 1.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PitchOverlayPainter old) =>
    old.positionMs != positionMs || old.points != points ||
    old.vocalLines != vocalLines || old.liveMidi != liveMidi ||
    old.hasLivePitch != hasLivePitch ||
    old.fallbackPhaseMs != fallbackPhaseMs;
}
