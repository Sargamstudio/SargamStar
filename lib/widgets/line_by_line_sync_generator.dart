import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/vocal_sync_line.dart';

/// Marks vocal entry and exit from the player's current audio clock.
class LineByLineSyncGenerator extends StatefulWidget {
  const LineByLineSyncGenerator({
    super.key, required this.player, required this.lyrics, required this.onSave,
  });
  final AudioPlayer player;
  final String lyrics;
  final ValueChanged<List<VocalSyncLine>> onSave;

  @override
  State<LineByLineSyncGenerator> createState() => _LineByLineSyncGeneratorState();
}

class _LineByLineSyncGeneratorState extends State<LineByLineSyncGenerator> {
  late List<VocalSyncLine> _lines = VocalSyncLine.fromPlainLyrics(widget.lyrics);

  int get _now => widget.player.position.inMilliseconds;

  void _update(int index, VocalSyncLine Function(VocalSyncLine) change) {
    setState(() => _lines[index] = change(_lines[index]));
  }

  Future<void> _preview(VocalSyncLine line) async {
    if (line.vocalEndMs <= line.vocalStartMs) return;
    final start = (line.vocalStartMs - 1000).clamp(0, 1 << 31).toInt();
    await widget.player.seek(Duration(milliseconds: start));
    await widget.player.play();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      const Expanded(child: Text('LINE-BY-LINE VOCAL SYNC', style: TextStyle(fontWeight: FontWeight.w900))),
      StreamBuilder<PlayerState>(
        stream: widget.player.playerStateStream,
        initialData: widget.player.playerState,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? false;
          return TextButton.icon(
            onPressed: playing ? widget.player.pause : widget.player.play,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            label: Text(playing ? 'Pause' : 'Play'),
          );
        },
      ),
    ])),
    Expanded(child: ListView.builder(
      itemCount: _lines.length,
      itemBuilder: (context, index) {
        final line = _lines[index];
        final valid = line.isValid;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Padding(padding: const EdgeInsets.all(10), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Line ${index + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(line.text.isEmpty ? ' ' : line.text, maxLines: 3, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              if (line.text.trim().isNotEmpty) ...[
                Wrap(spacing: 6, runSpacing: 4, children: [
                  _markButton('Mark vocal start', () => _update(index, (v) => VocalSyncLine(
                    lineIndex: v.lineIndex, text: v.text, vocalStartMs: _now,
                    vocalEndMs: v.vocalEndMs, targetPitchLevel: v.targetPitchLevel))),
                  _markButton('Mark vocal end', () => _update(index, (v) => VocalSyncLine(
                    lineIndex: v.lineIndex, text: v.text, vocalStartMs: v.vocalStartMs,
                    vocalEndMs: _now, targetPitchLevel: v.targetPitchLevel))),
                  _markButton('Preview line', () => _preview(line)),
                ]),
                Text('Start: ${line.vocalStartMs} ms   End: ${line.vocalEndMs} ms',
                  style: TextStyle(fontSize: 11, color: valid ? Colors.green : Colors.black54)),
                Row(children: [
                  IconButton(tooltip: '−50 ms', onPressed: () => _nudge(index, -50),
                    icon: const Icon(Icons.remove_circle_outline, size: 19)),
                  const Text('Fine tune', style: TextStyle(fontSize: 10)),
                  IconButton(tooltip: '+50 ms', onPressed: () => _nudge(index, 50),
                    icon: const Icon(Icons.add_circle_outline, size: 19)),
                  const Spacer(),
                  Text('Pitch ${line.targetPitchLevel.toStringAsFixed(2)}', style: const TextStyle(fontSize: 10)),
                  SizedBox(width: 110, child: Slider(
                    value: line.targetPitchLevel.clamp(0.0, 1.0).toDouble(),
                    onChanged: (value) => _update(index, (v) => v.copyWith(targetPitchLevel: value)),
                  )),
                ]),
              ],
            ],
          )),
        );
      },
    )),
    SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: _lines.isNotEmpty && _lines.every((line) => line.isValid)
          ? () => widget.onSave(List.unmodifiable(_lines)) : null,
        icon: const Icon(Icons.save_rounded), label: const Text('Save exact vocal sync'),
      ),
    ))),
  ]);

  void _nudge(int index, int delta) => _update(index, (v) => v.copyWith(
    vocalStartMs: (v.vocalStartMs + delta).clamp(0, 1 << 31).toInt(),
    vocalEndMs: (v.vocalEndMs + delta).clamp(0, 1 << 31).toInt(),
  ));

  Widget _markButton(String label, VoidCallback onTap) => OutlinedButton(
    onPressed: onTap, child: Text(label, style: const TextStyle(fontSize: 10)),
  );
}
