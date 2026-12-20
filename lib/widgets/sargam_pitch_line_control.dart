import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:just_audio/just_audio.dart';
import '../models/vocal_sync_line.dart';
import 'sargam_pitch_overlay.dart';

/// Drop-in top control row with an animated Pitch Line show/hide toggle.
class SargamPitchLineControl extends StatefulWidget {
  const SargamPitchLineControl({
    super.key,
    required this.player,
    required this.pitchMap,
    this.vocalLines = const [],
    this.liveMidiPitch,
    this.height = 88,
    this.showToggle = true,
  });
  final AudioPlayer player;
  final List<dynamic> pitchMap;
  final List<VocalSyncLine> vocalLines;
  final ValueListenable<double?>? liveMidiPitch;
  final double height;
  final bool showToggle;

  @override
  State<SargamPitchLineControl> createState() => _SargamPitchLineControlState();
}

class _SargamPitchLineControlState extends State<SargamPitchLineControl> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    if (widget.showToggle) Align(alignment: Alignment.centerRight, child: IconButton(
      tooltip: _visible ? 'Hide pitch line' : 'Show pitch line',
      visualDensity: VisualDensity.compact,
      onPressed: () => setState(() => _visible = !_visible),
      icon: Icon(Icons.graphic_eq_rounded,
        color: _visible ? const Color(0xFF48DFFF) : Colors.white54),
    )),
    AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: _visible ? 1 : 0,
        child: _visible
          ? SargamPitchOverlay(
              player: widget.player, pitchMap: widget.pitchMap,
              vocalLines: widget.vocalLines, liveMidiPitch: widget.liveMidiPitch,
              height: widget.height,
            )
          : const SizedBox(height: 0, width: double.infinity),
      ),
    ),
  ]);
}
