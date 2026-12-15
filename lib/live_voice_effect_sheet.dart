import 'package:flutter/material.dart';

/// StarMaker-style live audio controls shared by Solo and Party singing.
class LiveVoiceEffectSheet extends StatefulWidget {
  const LiveVoiceEffectSheet({
    super.key,
    required this.initialEffect,
    required this.voiceVolume,
    required this.musicVolume,
    required this.pitchShift,
    required this.onEffectChanged,
    required this.onVoiceVolumeChanged,
    required this.onMusicVolumeChanged,
    required this.onPitchShiftChanged,
    this.lyricsSyncOffset = Duration.zero,
    this.onLyricsSyncOffsetChanged,
  });

  final String initialEffect;
  final double voiceVolume;
  final double musicVolume;
  final int pitchShift;
  final ValueChanged<String> onEffectChanged;
  final ValueChanged<double> onVoiceVolumeChanged;
  final ValueChanged<double> onMusicVolumeChanged;
  final ValueChanged<int> onPitchShiftChanged;
  final Duration lyricsSyncOffset;
  final ValueChanged<Duration>? onLyricsSyncOffsetChanged;

  static Future<void> show(
    BuildContext context, {
    required String initialEffect,
    required double voiceVolume,
    required double musicVolume,
    required int pitchShift,
    required ValueChanged<String> onEffectChanged,
    required ValueChanged<double> onVoiceVolumeChanged,
    required ValueChanged<double> onMusicVolumeChanged,
    required ValueChanged<int> onPitchShiftChanged,
    Duration lyricsSyncOffset = Duration.zero,
    ValueChanged<Duration>? onLyricsSyncOffsetChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LiveVoiceEffectSheet(
        initialEffect: initialEffect,
        voiceVolume: voiceVolume,
        musicVolume: musicVolume,
        pitchShift: pitchShift,
        onEffectChanged: onEffectChanged,
        onVoiceVolumeChanged: onVoiceVolumeChanged,
        onMusicVolumeChanged: onMusicVolumeChanged,
        onPitchShiftChanged: onPitchShiftChanged,
        lyricsSyncOffset: lyricsSyncOffset,
        onLyricsSyncOffsetChanged: onLyricsSyncOffsetChanged,
      ),
    );
  }

  @override
  State<LiveVoiceEffectSheet> createState() => _LiveVoiceEffectSheetState();
}

class _LiveVoiceEffectSheetState extends State<LiveVoiceEffectSheet> {
  static const _pink = Color(0xFFFF2E7E);
  static const _gold = Color(0xFFFFD45C);
  late String _effect = widget.initialEffect;
  late double _voice = widget.voiceVolume.clamp(0, 1).toDouble();
  late double _music = widget.musicVolume.clamp(0, 1).toDouble();
  late int _pitch = widget.pitchShift.clamp(-4, 4);
  late Duration _lyricsOffset = widget.lyricsSyncOffset;

  static const _presets = <(String, IconData)>[
    ('Original', Icons.mic_none_rounded),
    ('Studio', Icons.graphic_eq_rounded),
    ('KTV', Icons.headphones_rounded),
    ('Concert', Icons.speaker_group_rounded),
    ('Hall', Icons.account_balance_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        decoration: const BoxDecoration(
          color: Color(0xF21B1728),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Color(0x66FF80A8))),
        ),
        child: DefaultTabController(
          length: 2,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 38, height: 4, decoration: BoxDecoration(
              color: Colors.white30, borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 14),
            const Row(children: [
              Expanded(child: Text('AUDIO SETTINGS', style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2))),
              Icon(Icons.graphic_eq_rounded, color: _pink),
            ]),
            const SizedBox(height: 12),
            const TabBar(
              indicatorColor: _pink,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              tabs: [Tab(text: 'Voice Effects'), Tab(text: 'Volume & Key')],
            ),
            SizedBox(
              height: 228,
              child: TabBarView(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: 18),
                  const Text('LIVE PRESETS', style: TextStyle(color: Colors.white60,
                    fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  const SizedBox(height: 14),
                  SizedBox(height: 116, child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _presets.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final preset = _presets[index];
                      final selected = _effect == preset.$1;
                      return InkWell(
                        onTap: () {
                          setState(() => _effect = preset.$1);
                          widget.onEffectChanged(preset.$1);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 94,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: selected ? _pink.withValues(alpha: .18) : Colors.white.withValues(alpha: .045),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: selected ? _gold : Colors.white12,
                              width: selected ? 1.7 : 1),
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(preset.$2, color: selected ? _gold : Colors.white70, size: 27),
                            const SizedBox(height: 9),
                            Text(preset.$1, style: TextStyle(color: Colors.white,
                              fontWeight: selected ? FontWeight.w900 : FontWeight.w600, fontSize: 11)),
                            if (selected) const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Icon(Icons.check_circle, color: _gold, size: 13)),
                          ]),
                        ),
                      );
                    },
                  )),
                  const Text('Preset selection is applied to the active microphone path where supported.',
                    style: TextStyle(color: Colors.white38, fontSize: 9)),
                ]),
                Column(children: [
                  const SizedBox(height: 12),
                  _slider('Voice Volume', Icons.mic_rounded, _voice, (value) {
                    setState(() => _voice = value);
                    widget.onVoiceVolumeChanged(value);
                  }),
                  _slider('Music Volume', Icons.music_note_rounded, _music, (value) {
                    setState(() => _music = value);
                    widget.onMusicVolumeChanged(value);
                  }),
                  const SizedBox(height: 7),
                  Row(children: [
                    const Icon(Icons.tune_rounded, color: Colors.white70, size: 18),
                    const SizedBox(width: 9),
                    const Expanded(child: Text('Key / Pitch', style: TextStyle(color: Colors.white, fontSize: 12))),
                    IconButton(onPressed: _pitch <= -4 ? null : () {
                      setState(() => _pitch--);
                      widget.onPitchShiftChanged(_pitch);
                    }, icon: const Icon(Icons.remove_circle_outline), color: Colors.white),
                    Text(_pitch > 0 ? '+$_pitch' : '$_pitch',
                      style: const TextStyle(color: _gold, fontSize: 14, fontWeight: FontWeight.w900)),
                    IconButton(onPressed: _pitch >= 4 ? null : () {
                      setState(() => _pitch++);
                      widget.onPitchShiftChanged(_pitch);
                    }, icon: const Icon(Icons.add_circle_outline), color: Colors.white),
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Expanded(child: Text('Lyrics Sync', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                    TextButton(onPressed: () {
                      setState(() => _lyricsOffset -= const Duration(milliseconds: 500));
                      widget.onLyricsSyncOffsetChanged?.call(_lyricsOffset);
                    }, child: const Text('−0.5s', style: TextStyle(color: _pink))),
                    TextButton(onPressed: () {
                      setState(() => _lyricsOffset = Duration.zero);
                      widget.onLyricsSyncOffsetChanged?.call(_lyricsOffset);
                    }, child: const Text('Reset', style: TextStyle(color: Colors.white))),
                    TextButton(onPressed: () {
                      setState(() => _lyricsOffset += const Duration(milliseconds: 500));
                      widget.onLyricsSyncOffsetChanged?.call(_lyricsOffset);
                    }, child: const Text('+0.5s', style: TextStyle(color: _pink))),
                  ]),
                ]),
              ]),
            ),
            Align(alignment: Alignment.centerRight, child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('DONE', style: TextStyle(color: _pink, fontWeight: FontWeight.w900)),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _slider(String label, IconData icon, double value, ValueChanged<double> changed) {
    return Row(children: [
      Icon(icon, color: Colors.white70, size: 17),
      const SizedBox(width: 8),
      SizedBox(width: 105, child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11))),
      Expanded(child: Slider(value: value, min: 0, max: 1, onChanged: changed,
        activeColor: _pink, inactiveColor: Colors.white12)),
      SizedBox(width: 34, child: Text('${(value * 100).round()}%',
        textAlign: TextAlign.end, style: const TextStyle(color: Colors.white70, fontSize: 10))),
    ]);
  }
}
