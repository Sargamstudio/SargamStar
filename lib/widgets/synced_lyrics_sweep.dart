import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/vocal_sync_line.dart';

/// Millisecond lyric renderer driven by just_audio's position clock.
/// It does not create a timer and preserves lyric text exactly.
class SyncedLyricsSweep extends StatefulWidget {
  const SyncedLyricsSweep({
    super.key,
    required this.player,
    required this.lines,
    this.initialOffset = Duration.zero,
    this.onOffsetChanged,
  });
  final AudioPlayer player;
  final List<VocalSyncLine> lines;
  final Duration initialOffset;
  final ValueChanged<Duration>? onOffsetChanged;

  @override
  State<SyncedLyricsSweep> createState() => _SyncedLyricsSweepState();
}

class _SyncedLyricsSweepState extends State<SyncedLyricsSweep> {
  final ScrollController _scroll = ScrollController();
  late final Stream<Duration> _clock = widget.player.createPositionStream(
    minPeriod: const Duration(milliseconds: 16),
    maxPeriod: const Duration(milliseconds: 50),
  );
  late Duration _offset = widget.initialOffset;
  int _lastActive = -2;

  @override
  void didUpdateWidget(covariant SyncedLyricsSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialOffset != widget.initialOffset) _offset = widget.initialOffset;
  }

  int _activeAt(int ms) {
    for (var i = 0; i < widget.lines.length; i++) {
      final line = widget.lines[i];
      if (line.vocalEndMs > line.vocalStartMs &&
          ms >= line.vocalStartMs && ms < line.vocalEndMs) return i;
    }
    return -1;
  }

  void _setOffset(int delta) {
    setState(() => _offset += Duration(milliseconds: delta));
    widget.onOffsetChanged?.call(_offset);
  }

  @override
  void dispose() { _scroll.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    Expanded(child: StreamBuilder<Duration>(
      stream: _clock,
      initialData: widget.player.position,
      builder: (context, snapshot) {
        final ms = ((snapshot.data ?? Duration.zero) + _offset).inMilliseconds;
        final active = _activeAt(ms);
        if (active != _lastActive) {
          _lastActive = active;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scroll.hasClients || active < 0) return;
            final target = (active * 52.0 - 90.0).clamp(0.0, _scroll.position.maxScrollExtent);
            _scroll.animateTo(target, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
          });
        }
        final first = widget.lines.isEmpty ? null : widget.lines.first;
        final countdown = first == null ? 0 : first.vocalStartMs - ms;
        final countdownValue = countdown > 0 && countdown <= 3000
          ? ((countdown + 999) ~/ 1000) : 0;
        return Stack(children: [
          ListView.builder(
            controller: _scroll,
            itemExtent: 52,
            padding: const EdgeInsets.symmetric(vertical: 60),
            itemCount: widget.lines.length,
            itemBuilder: (context, index) {
              final line = widget.lines[index];
              final isActive = index == active;
              final progress = isActive
                ? ((ms - line.vocalStartMs) / (line.vocalEndMs - line.vocalStartMs)).clamp(0.0, 1.0)
                : 0.0;
              final color = isActive ? Colors.white : Colors.white.withValues(alpha: .34);
              return Center(child: SizedBox(
                height: 44,
                width: double.infinity,
                child: CustomPaint(
                  painter: _SweepTextPainter(text: line.text, progress: progress,
                    baseColor: color, fillColor: const Color(0xFFFFD45C),
                    fontSize: isActive ? 21 : 16, weight: isActive ? FontWeight.w900 : FontWeight.w600),
                ),
              ));
            },
          ),
          if (countdownValue > 0)
            Positioned(top: 4, left: 0, right: 0, child: Center(
              child: Text('$countdownValue  •  •  •',
                style: const TextStyle(color: Color(0xFFFFD45C), fontWeight: FontWeight.w900, letterSpacing: 2)),
            )),
        ]);
      },
    )),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _offsetButton('−0.1s', () => _setOffset(-100)),
      TextButton(onPressed: () => _setOffset(0 - _offset.inMilliseconds),
        child: const Text('SYNC', style: TextStyle(color: Colors.white70, fontSize: 10))),
      _offsetButton('+0.1s', () => _setOffset(100)),
    ]),
  ]);

  Widget _offsetButton(String text, VoidCallback onTap) => TextButton(
    onPressed: onTap,
    child: Text(text, style: const TextStyle(color: Color(0xFFFF82B0), fontWeight: FontWeight.w800)),
  );
}

class _SweepTextPainter extends CustomPainter {
  const _SweepTextPainter({required this.text, required this.progress,
    required this.baseColor, required this.fillColor, required this.fontSize, required this.weight});
  final String text;
  final double progress;
  final Color baseColor;
  final Color fillColor;
  final double fontSize;
  final FontWeight weight;

  @override
  void paint(Canvas canvas, Size size) {
    final style = TextStyle(fontSize: fontSize, fontWeight: weight);
    final base = TextPainter(text: TextSpan(text: text, style: style.copyWith(color: baseColor)),
      textDirection: TextDirection.ltr, textAlign: TextAlign.center, maxLines: 1, ellipsis: '…')
      ..layout(maxWidth: size.width);
    final filled = TextPainter(text: TextSpan(text: text, style: style.copyWith(color: fillColor)),
      textDirection: TextDirection.ltr, textAlign: TextAlign.center, maxLines: 1, ellipsis: '…')
      ..layout(maxWidth: size.width);
    final dx = (size.width - base.width) / 2;
    final dy = (size.height - base.height) / 2;
    base.paint(canvas, Offset(dx, dy));
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    filled.paint(canvas, Offset(dx, dy));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SweepTextPainter old) =>
    old.text != text || old.progress != progress || old.baseColor != baseColor ||
    old.fillColor != fillColor || old.fontSize != fontSize || old.weight != weight;
}
