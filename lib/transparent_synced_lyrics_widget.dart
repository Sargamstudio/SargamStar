import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/lrc_parser.dart';

/// Transparent lyrics driven only by just_audio's playback position stream.
class TransparentSyncedLyricsWidget extends StatefulWidget {
  const TransparentSyncedLyricsWidget({
    super.key,
    required this.player,
    required this.lyrics,
    this.showSyncControls = true,
    this.onOffsetChanged,
    this.syncOffset = Duration.zero,
  });
  final AudioPlayer player;
  final String lyrics;
  final bool showSyncControls;
  final ValueChanged<Duration>? onOffsetChanged;
  final Duration syncOffset;

  @override
  State<TransparentSyncedLyricsWidget> createState() => _TransparentSyncedLyricsWidgetState();
}

class _TransparentSyncedLyricsWidgetState extends State<TransparentSyncedLyricsWidget> {
  final ScrollController _scroll = ScrollController();
  late final Stream<Duration> _positionStream;
  late List<LrcLyricLine> _lines;
  Duration _offset = Duration.zero;
  int _active = -1;

  @override
  void initState() {
    super.initState();
    _lines = LrcParser.parse(widget.lyrics);
    _positionStream = widget.player.createPositionStream(minPeriod: const Duration(milliseconds: 50), maxPeriod: const Duration(milliseconds: 100));
  }

  @override
  void didUpdateWidget(covariant TransparentSyncedLyricsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyrics != widget.lyrics) {
      _lines = LrcParser.parse(widget.lyrics);
      _active = -1;
    }
  }

  void _changeOffset(Duration value) {
    setState(() => _offset = value);
    widget.onOffsetChanged?.call(value);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_lines.isEmpty) {
      final plainLyrics = widget.lyrics.trim();
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: plainLyrics.isNotEmpty
              ? SingleChildScrollView(
                  child: Text(plainLyrics,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 18,
                      height: 1.8, fontWeight: FontWeight.w600)),
                )
              : StreamBuilder<Duration>(
                  stream: _positionStream,
                  initialData: widget.player.position,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? Duration.zero;
                    final total = widget.player.duration ?? Duration.zero;
                    String clock(Duration d) =>
                        '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
                    return Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.graphic_eq_rounded,
                        color: Color(0xFFFF829F), size: 34),
                      const SizedBox(height: 12),
                      const Text('♪ Instrumental',
                        style: TextStyle(color: Colors.white, fontSize: 20,
                          fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      Text('${clock(position)} / ${clock(total)} • Follow the beat',
                        style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    ]);
                  },
                ),
        ),
      );
    }
    return Column(children: [
      Expanded(child: StreamBuilder<Duration>(
        stream: _positionStream,
        initialData: widget.player.position,
        builder: (context, snapshot) {
          final position = (snapshot.data ?? Duration.zero) + widget.syncOffset + _offset;
          final active = LrcParser.activeIndexAt(_lines, position);
          if (active != _active) {
            _active = active;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!_scroll.hasClients || active < 0) return;
              final target = (active * 38.0 - 60.0).clamp(0.0, _scroll.position.maxScrollExtent);
              _scroll.animateTo(target, duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
            });
          }
          return ListView.builder(
            controller: _scroll,
            physics: const NeverScrollableScrollPhysics(),
            itemExtent: 38,
            itemCount: _lines.length,
            itemBuilder: (context, index) => Center(child: Text(
              _lines[index].text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: index == active ? Colors.white : Colors.white.withValues(alpha: .48),
                fontSize: index == active ? 19 : 14,
                fontWeight: index == active ? FontWeight.w900 : FontWeight.w500,
                shadows: index == active ? const [Shadow(color: Colors.black54, blurRadius: 5)] : null,
              ),
            )),
          );
        },
      )),
      if (widget.showSyncControls)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _syncButton('−0.5s', () => _changeOffset(_offset - const Duration(milliseconds: 500))),
          TextButton(onPressed: () => _changeOffset(Duration.zero),
            child: const Text('Reset', style: TextStyle(color: Colors.white))),
          _syncButton('+0.5s', () => _changeOffset(_offset + const Duration(milliseconds: 500))),
        ]),
    ]);
  }

  Widget _syncButton(String label, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    child: Text(label, style: const TextStyle(color: Color(0xFFFF2E7E), fontWeight: FontWeight.w900)),
  );
}
