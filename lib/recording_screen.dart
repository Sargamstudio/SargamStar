import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'services/audio_recording_service.dart';
import 'services/audio_file_access.dart';
import 'services/recording_cloud_service.dart';
import 'services/audio_effects_service.dart';
import 'services/audio_pitch_analyzer.dart';
import 'services/lrc_parser.dart';
import 'services/audio_mixer_service.dart';
import 'drafts_screen.dart';
import 'live_voice_effect_sheet.dart';
import 'simple_save_publish_screen.dart';

/// Records the user's real microphone audio locally. Backing-track streaming,
/// camera capture and server publishing require track URLs/backend configuration.
class KaraokeRecordingScreen extends StatefulWidget {
  const KaraokeRecordingScreen({
    super.key,
    String? songTitle,
    String? songName,
    this.artistName = 'SargamStar Artist',
    String? mode,
    bool? isDuet,
    this.musicUrl,
    this.lyricsLrc,
    this.freeStyle = false,
  }) : songTitle = songTitle ?? songName ?? 'Untitled song',
       mode = mode ?? ((isDuet ?? false) ? 'Start Duet (Collab)' : 'Solo');

  final String songTitle;
  final String artistName;
  final String mode;
  final String? musicUrl;
  final String? lyricsLrc;
  final bool freeStyle;
  String get songName => songTitle;
  bool get isDuet => mode != 'Solo';

  @override
  State<KaraokeRecordingScreen> createState() => _KaraokeRecordingScreenState();
}

class _KaraokeRecordingScreenState extends State<KaraokeRecordingScreen> {
  static const Color bg = Color(0xFF101018);
  static const Color panel = Color(0xFF1B1B27);
  static const Color muted = Color(0xFF9A9AAC);

  final ScrollController _lyricsScroll = ScrollController();
  final AudioRecordingService _audio = AudioRecordingService();
  final AudioPlayer _musicPlayer = AudioPlayer();
  Timer? _timer;
  double _music = .55, _score = 0, _voiceVolume = 1;
  String _liveEffect = 'Original';
  int _pitchShift = 0;
  int _seconds = 0;
  String? _recordingError;
  bool _paused = false, _hook = true, _finished = false, _recording = false, _pitchAnalyzed = false;

  late final List<LrcLyricLine> _lyrics;
  int _activeLyricIndex = -1;

  @override
  void initState() {
    super.initState();
    _lyrics = LrcParser.parse(widget.lyricsLrc ?? '');
    // Drive lyric highlighting from the backing track's real playback clock.
    // A one-second wall clock drifts when audio buffers or the user seeks.
    _musicPlayer.positionStream.listen(_syncLyricsToPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showRecordingSetup();
    });
  }

  Future<void> _showRecordingSetup() async {
    final start = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Ready to sing?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Get the best recording with these quick checks:', style: TextStyle(color: muted, fontSize: 12)),
            SizedBox(height: 16),
            _SetupTip(icon: Icons.headphones_rounded, title: 'Use headphones', detail: 'Helps prevent the music from leaking into your microphone.'),
            SizedBox(height: 12),
            _SetupTip(icon: Icons.mic_rounded, title: 'Allow microphone', detail: 'SargamStar needs mic access to record your voice.'),
            SizedBox(height: 12),
            _SetupTip(icon: Icons.volume_down_rounded, title: 'Keep volume comfortable', detail: 'Set your music volume before you start singing.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel', style: TextStyle(color: muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF4D85), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Start Singing', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (start != true) {
      Navigator.of(context).pop();
      return;
    }
    await _beginRecording();
    if (_recording && mounted) await _startBackingTrack();
  }

  Future<void> _startBackingTrack() async {
    final url = widget.musicUrl;
    if (url == null || url.trim().isEmpty) return;
    try {
      await _musicPlayer.setUrl(url);
      await _musicPlayer.setVolume(_music);
      await _musicPlayer.play();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backing track could not start: $error')));
    }
  }

  Future<void> _beginRecording() async {
    try {
      await _audio.start();
      if (!mounted) return;
      setState(() { _recording = true; _recordingError = null; });
      _startTimer();
    } catch (error) {
      if (!mounted) return;
      setState(() { _recordingError = error.toString(); _recording = false; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_recordingError!)));
    }
  }

  String get _grade => !_pitchAnalyzed ? '—' : _score >= 90 ? 'SSS' : _score >= 80 ? 'SS' : _score >= 70 ? 'S' : _score >= 55 ? 'A' : 'B';
  String get _time => '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
  void _syncLyricsToPosition(Duration position) {
    if (!mounted || _finished) return;
    final nextSeconds = position.inSeconds;
    final activeIndex = LrcParser.activeIndexAt(_lyrics, position);
    if (nextSeconds != _seconds || activeIndex != _activeLyricIndex) {
      setState(() {
        _seconds = nextSeconds;
        _activeLyricIndex = activeIndex;
      });
      if (activeIndex >= 0 && _lyricsScroll.hasClients) {
        final target = (activeIndex * 48.0)
            .clamp(0.0, _lyricsScroll.position.maxScrollExtent);
        _lyricsScroll.animateTo(target,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    // Keep a fallback clock for a voice-only rehearsal without a backing URL.
    // When music exists, positionStream above is the single source of truth.
    if (widget.musicUrl != null && widget.musicUrl!.trim().isNotEmpty) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused || _finished) return;
      if (widget.freeStyle && _seconds >= 539) {
        _seconds = 540;
        unawaited(_finish());
        return;
      }
      _syncLyricsToPosition(Duration(seconds: _seconds + 1));
    });
  }

  Future<void> _togglePause() async {
    try {
      if (!_recording) {
        await _beginRecording();
        if (_recording && mounted) await _startBackingTrack();
      } else if (_paused) {
        await _audio.resume();
        await _musicPlayer.play();
        if (!mounted) return;
        setState(() => _paused = false);
      } else {
        await _audio.pause();
        await _musicPlayer.pause();
        if (!mounted) return;
        setState(() => _paused = true);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Recording control failed: $error')));
    }
  }

  Future<void> _restart() async {
    _timer?.cancel();
    try { if (_recording) await _audio.stop(); } catch (_) {}
    try { await _musicPlayer.seek(Duration.zero); await _musicPlayer.play(); } catch (_) {}
    if (!mounted) return;
    setState(() { _seconds = 0; _activeLyricIndex = -1; _score = 0; _paused = false; _finished = false; _recording = false; });
    if (_lyricsScroll.hasClients) _lyricsScroll.jumpTo(0);
    await _beginRecording();
  }


  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: panel,
      title: const Text('Discard recording?', style: TextStyle(color: Colors.white)),
      content: const Text('Your current recording will be lost.', style: TextStyle(color: muted)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep recording')),
        TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Discard', style: TextStyle(color: Color(0xFFFF6C9D)))),
      ],
    ));
    if (discard == true && mounted) {
      _timer?.cancel();
      try { if (_recording) await _audio.stop(); } catch (_) {}
      try { await _musicPlayer.stop(); } catch (_) {}
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _finish() async {
    if (_finished) return;
    _timer?.cancel();
    await _musicPlayer.stop();
    String? path;
    try { if (_recording) path = await _audio.stop(); } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not finish recording: $error')));
      return;
    }
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No audio was recorded. Please check microphone permission and try again.')));
      return;
    }
    if (!await recordingExists(path)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The recording file could not be found. Please record again.')));
      return;
    }
    double? pitchScore;
    try { pitchScore = await AudioPitchAnalyzer.analyze(path); } catch (_) {}
    if (!mounted) return;
    setState(() { _finished = true; _paused = true; _recording = false; _pitchAnalyzed = pitchScore != null; _score = pitchScore ?? 0; });
    if (!mounted) return;
    var finalPath = path!;
    final effectsService = AudioEffectsService();
    if (effectsService.isSupported) {
      try {
        finalPath = await effectsService.process(
          inputPath: path,
          preset: _liveEffect,
          reverbMix: switch (_liveEffect) {
            'Original' => 0,
            'Studio' => .28,
            'KTV' => .24,
            'Concert' => .52,
            'Hall' => .42,
            'Warm' => .20,
            _ => .25,
          },
          voiceVolume: _voiceVolume,
          pitchShiftSemitones: _pitchShift,
        );
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Selected voice preset could not be rendered: $error')),
          );
        }
        return;
      }
    } else if (_liveEffect != 'Original' || _voiceVolume != 1 || _pitchShift != 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offline voice effects are not available in this browser. The original recording will be kept.')),
        );
      }
    }

    final instrumental = widget.musicUrl;
    if (instrumental != null && instrumental.trim().isNotEmpty) {
      final mixer = AudioMixerService();
      if (mixer.isSupported) {
        try {
          finalPath = await mixer.mix(
            vocalPath: finalPath,
            instrumentalUrl: instrumental,
            voiceVolume: 1,
            musicVolume: _music,
          );
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Backing track could not be mixed; vocal preview will be used: $error')),
            );
          }
        }
      }
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => SimpleSavePublishScreen(
        songName: widget.songName,
        artistName: widget.artistName,
        score: _score,
        grade: _grade,
        duration: _time,
        recordingPath: finalPath,
      ),
    ));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lyricsScroll.dispose();
    _musicPlayer.dispose();
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.songName, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text(widget.mode.toUpperCase(),
                style: const TextStyle(color: muted, fontSize: 9, letterSpacing: 1.2)),
          ],
        ),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: _confirmDiscard),
        actions: [
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: const Color(0xFF30243A), borderRadius: BorderRadius.circular(20)),
            child: Center(child: Text(_hook ? '40s HOOK' : 'FULL SONG',
                style: const TextStyle(color: Color(0xFFFF82B0), fontSize: 10, fontWeight: FontWeight.w900))),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (_recordingError != null)
              Padding(padding: const EdgeInsets.all(12), child: Text(_recordingError!, style: const TextStyle(color: Colors.redAccent))),
            _recordingHeader(),
            Expanded(child: _lyricsPanel()),
            _effectBar(),
            _controls(),
          ],
        ),
      ),
    );
  }

  Widget _recordingHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Container(
          width: 42, height: 42,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFFFF4D85), Color(0xFFFF8A5B)],
            ),
          ),
          child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 23),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.songName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(widget.artistName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 10)),
          ],
        )),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFFF4D85).withValues(alpha: .13),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.fiber_manual_record_rounded,
              color: _recording && !_paused ? const Color(0xFFFF526F) : muted, size: 9),
            const SizedBox(width: 5),
            Text(_time, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ]),
        ),
      ]),
    );
  }

  Widget _lyricsPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: [
          const Text('LYRICS', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const Spacer(),
          _legend(const Color(0xFF58B7FF), 'Part A'),
          const SizedBox(width: 8),
          _legend(const Color(0xFFFF75B5), 'Part B'),
          const SizedBox(width: 8),
          _legend(const Color(0xFFFFD45C), 'Together'),
        ]),
        const SizedBox(height: 10),
        Expanded(child: ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
            stops: [0, .12, .88, 1],
          ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: ListView.builder(
            controller: _lyricsScroll,
            padding: const EdgeInsets.symmetric(vertical: 28),
            itemCount: _lyrics.length,
            itemBuilder: (_, index) {
              final line = _lyrics[index];
              final active = index == _activeLyricIndex;
              return Padding(padding: const EdgeInsets.symmetric(vertical: 11),
                child: Text(line.text, textAlign: TextAlign.center,
                    style: TextStyle(
                      color: active ? const Color(0xFFFFD45C) : const Color(0xFF9A9AAC),
                      fontSize: active ? 22 : 19,
                      fontWeight: FontWeight.w800,
                    )));
            },
          ),
        )),
        if (_lyrics.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Text(
              'Lyrics are not available for this track yet',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
      ]),
    );
  }

  Widget _legend(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(color: muted, fontSize: 8)),
  ]);

  Widget _effectBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('LIVE AUDIO', style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w900)),
          Text(_liveEffect, style: const TextStyle(color: Color(0xFFFF82B0), fontSize: 11, fontWeight: FontWeight.w800)),
        ])),
        OutlinedButton.icon(
          onPressed: () => LiveVoiceEffectSheet.show(
            context,
            initialEffect: _liveEffect,
            voiceVolume: _voiceVolume,
            musicVolume: _music,
            pitchShift: _pitchShift,
            onEffectChanged: (value) => setState(() => _liveEffect = value),
            onVoiceVolumeChanged: (value) => setState(() => _voiceVolume = value),
            onMusicVolumeChanged: (value) {
              setState(() => _music = value);
              _musicPlayer.setVolume(value);
            },
            onPitchShiftChanged: (value) => setState(() => _pitchShift = value),
          ),
          icon: const Icon(Icons.graphic_eq_rounded, size: 17),
          label: const Text('Effect'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFFF6C9D)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        ),
      ]),
    );
  }

  Widget _volumePanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.mic_rounded, color: muted, size: 17),
          const SizedBox(width: 8),
          const Expanded(child: Text('Microphone input is recorded at device level', style: TextStyle(color: muted, fontSize: 10))),
        ]),
        _volumeSlider(Icons.music_note_rounded, 'Music volume', _music, (v) {
          setState(() => _music = v);
          _musicPlayer.setVolume(v);
        }),
      ]),
    );
  }

  Widget _volumeSlider(IconData icon, String label, double value, ValueChanged<double> changed) {
    return Row(children: [
      Icon(icon, color: muted, size: 17),
      const SizedBox(width: 8),
      SizedBox(width: 76, child: Text(label, style: const TextStyle(color: muted, fontSize: 10))),
      Expanded(child: SliderTheme(
        data: SliderTheme.of(context).copyWith(activeTrackColor: const Color(0xFFFF6C9D),
            inactiveTrackColor: Colors.white12, thumbColor: Colors.white, trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6)),
        child: Slider(value: value, onChanged: changed),
      )),
      SizedBox(width: 30, child: Text('${(value * 100).round()}%', textAlign: TextAlign.end,
          style: const TextStyle(color: Colors.white, fontSize: 9))),
    ]);
  }

  Widget _controls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: const BoxDecoration(
        color: Color(0xFF171721),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _action(Icons.restart_alt_rounded, 'Restart', _restart),
            _action(Icons.short_text_rounded, _hook ? '40s Hook' : 'Full song',
              () => setState(() => _hook = !_hook), active: _hook),
            _action(Icons.videocam_outlined, 'Video',
              _captureUnavailable),
          ]),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _roundControl(
                icon: Icons.check_rounded,
                label: 'Finish',
                color: const Color(0xFF343443),
                onTap: _finish,
                size: 48,
              ),
              const SizedBox(width: 28),
              GestureDetector(
                onTap: _togglePause,
                child: Container(
                  width: 76, height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF416C),
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF416C).withValues(alpha: .35),
                        blurRadius: 18, spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    !_recording || _paused ? Icons.mic_rounded : Icons.pause_rounded,
                    color: Colors.white, size: 34,
                  ),
                ),
              ),
              const SizedBox(width: 28),
              _roundControl(
                icon: _paused ? Icons.play_arrow_rounded : Icons.stop_rounded,
                label: _paused ? 'Resume' : 'Pause',
                color: const Color(0xFF343443),
                onTap: _togglePause,
                size: 48,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            !_recording ? 'Tap the microphone to start' : _paused ? 'Recording paused' : 'Recording • sing along',
            style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ]),
      ),
    );
  }

  void _captureUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Video recording is not enabled on this screen yet.')),
    );
  }

  Widget _roundControl({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required double size,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: SizedBox(
        width: 58,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: size, height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 23),
          ),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback tap, {bool active = false}) {
    final color = active ? const Color(0xFFFF77A5) : muted;
    return InkWell(onTap: tap, borderRadius: BorderRadius.circular(12),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Column(children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

class _SetupTip extends StatelessWidget {
  const _SetupTip({required this.icon, required this.title, required this.detail});

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: const Color(0xFFFF6C9D).withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: const Color(0xFFFF82B0), size: 19),
      ),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        const SizedBox(height: 2),
        Text(detail, style: const TextStyle(color: Color(0xFF9A9AAC), fontSize: 10)),
      ])),
    ],
  );
}

class VoiceEditorScreen extends StatefulWidget {
  const VoiceEditorScreen({
    super.key,
    required this.songName,
    required this.artistName,
    required this.score,
    required this.grade,
    required this.duration,
    required this.recordingPath,
    this.instrumentalUrl,
  });

  final String songName;
  final String artistName;
  final double score;
  final String grade;
  final String duration;
  final String recordingPath;
  final String? instrumentalUrl;

  @override
  State<VoiceEditorScreen> createState() => _VoiceEditorScreenState();
}

class _VoiceEditorScreenState extends State<VoiceEditorScreen> {
  static const Color bg = Color(0xFF101018);
  static const Color panel = Color(0xFF1B1B27);
  static const Color muted = Color(0xFF9A9AAC);
  static const List<String> effects = ['None', 'Custom', 'Studio', 'Karaoke', 'Superstar', 'Gig', 'Party', 'Pop'];

  String _effect = 'None';
  double _reverb = .35;
  double _sync = 0;
  double _voiceVolume = 1;
  double _denoise = 0;
  double _eqTone = .5;
  final AudioPlayer _previewPlayer = AudioPlayer();
  bool _previewing = false;
  bool _saving = false;
  bool _processing = false;
  bool _mixing = false;
  double _musicVolume = .55;
  late String _activeRecordingPath;
  final AudioEffectsService _effectsService = AudioEffectsService();
  bool _uploaded = false;
  XFile? _videoClip;

  @override
  void initState() {
    super.initState();
    _activeRecordingPath = widget.recordingPath;
  }

  Color get _gradeColor => widget.grade == 'SSS' ? const Color(0xFFFFD45C)
      : widget.grade == 'SS' ? const Color(0xFFFF8B67)
      : widget.grade == 'S' ? const Color(0xFF72D8B5) : const Color(0xFF73B7FF);

  Future<void> _togglePreview() async {
    try {
      if (_previewing) {
        await _previewPlayer.pause();
        if (mounted) setState(() => _previewing = false);
      } else {
        await playRecordingFile(_previewPlayer, _activeRecordingPath);
        if (mounted) setState(() => _previewing = true);
        unawaited(_previewPlayer.play().whenComplete(() {
          if (mounted) setState(() => _previewing = false);
        }));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Audio preview failed: $error')));
    }
  }

  Future<void> _applySelectedEffect() async {
    if (_processing || (_effect == 'None' && _reverb <= 0.001 && _voiceVolume == 1 && _sync == 0 && _denoise <= 0.001 && (_eqTone - .5).abs() <= 0.01)) return;
    if (!_effectsService.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice effects are available in the Android app.')),
      );
      return;
    }
    setState(() => _processing = true);
    try {
      final processed = await _effectsService.process(
        inputPath: widget.recordingPath,
        preset: _effect,
        reverbMix: _reverb,
        voiceVolume: _voiceVolume,
        syncMs: _sync,
        denoiseStrength: _denoise,
        eqTone: _eqTone,
      );
      if (!mounted) return;
      setState(() => _activeRecordingPath = processed);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice effect applied. Preview the processed recording.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not apply voice effect: $error')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _mixWithBackingTrack() async {
    final url = widget.instrumentalUrl;
    if (url == null || url.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No licensed backing track is attached to this song yet.')),
      );
      return;
    }
    final mixer = AudioMixerService();
    if (!mixer.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Offline mixing is currently available in the Android app.')),
      );
      return;
    }
    if (_mixing || _processing) return;
    setState(() => _mixing = true);
    try {
      await _previewPlayer.stop();
      final mixed = await mixer.mix(
        vocalPath: _activeRecordingPath,
        instrumentalUrl: url,
        voiceVolume: _voiceVolume,
        musicVolume: _musicVolume,
        vocalOffsetMs: _sync,
      );
      if (!mounted) return;
      setState(() {
        _activeRecordingPath = mixed;
        _previewing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vocal and backing track mixed. Play the result to check it.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mixing failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _mixing = false);
    }
  }

  Future<void> _captureVideoClip() async {
    try {
      final clip = await ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: const Duration(seconds: 40));
      if (clip != null && mounted) {
        setState(() => _videoClip = clip);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Camera clip added. It will be attached to your Moment post.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Camera capture failed: $error')));
    }
  }

  Future<void> _saveCloudDraft() async {
    if (_saving) return;
    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save a private cloud draft.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await RecordingCloudService().publish(
        localPath: _activeRecordingPath,
        title: widget.songName,
        duration: widget.duration,
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Private cloud recording saved. You can open it from My Drafts.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cloud draft save failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publishRecording() async {
    if (_saving || _uploaded) return;
    final captionController = TextEditingController(text: 'Singing ${widget.songName} on SargamStar!');
    final caption = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Publish to Moment', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: captionController,
          maxLength: 500,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Write a caption...',
            hintStyle: TextStyle(color: muted),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, captionController.text.trim()), child: const Text('Publish')),
        ],
      ),
    );
    captionController.dispose();
    if (caption == null || caption.trim().isEmpty || !mounted) return;
    setState(() => _saving = true);
    try {
      final recording = await RecordingCloudService().publish(
        localPath: _activeRecordingPath,
        title: widget.songName,
        duration: widget.duration,
      );
      String? videoPath;
      if (_videoClip != null) videoPath = await RecordingCloudService().uploadMomentVideo(_videoClip!);
      final user = Supabase.instance.client.auth.currentUser;
      final result = await RecordingCloudService().publishAsMoment(
        recordingId: recording['id'] as String,
        caption: caption,
        authorName: user?.userMetadata?['display_name'] as String? ?? user?.email?.split('@').first ?? 'Singer',
        score: widget.score.round(),
        videoPath: videoPath,
      );
      if (mounted) {
        setState(() => _uploaded = true);
        final exp = result['exp_awarded'] as int? ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(exp > 0
              ? 'Moment published successfully! +$exp EXP added.'
              : 'Moment published successfully! EXP was already claimed for this recording.')),
        );
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moment publish failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveDraft() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await LocalRecordingDrafts.save(path: _activeRecordingPath, songName: widget.songName, artistName: widget.artistName, duration: widget.duration);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recording draft saved on this phone.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Draft save failed: $error')));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  void dispose() { _previewPlayer.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(backgroundColor: bg, foregroundColor: Colors.white, elevation: 0,
          title: const Text('Voice Editor', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          actions: [IconButton(
            tooltip: 'My Drafts',
            icon: const Icon(Icons.library_music_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DraftsScreen()),
            ),
          )]),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
          _scoreCard(),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _captureVideoClip,
            icon: Icon(_videoClip == null ? Icons.videocam_rounded : Icons.check_circle_rounded),
            label: Text(_videoClip == null ? 'Record a 40-second camera clip' : 'Camera clip attached'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
          ),
          const SizedBox(height: 12),
          _effectsPanel(),
          const SizedBox(height: 16),
          _adjustmentPanel(),
          const SizedBox(height: 12),
          _mixingPanel(),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _saving || _processing || _mixing ? null : _saveCloudDraft,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Save private cloud draft'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white30),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.music_note_rounded, color: Color(0xFFFF79A7)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.songName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                Text('${widget.artistName} • ${widget.duration}', style: const TextStyle(color: muted, fontSize: 10)),
              ])),
              IconButton(onPressed: _togglePreview, icon: Icon(_previewing ? Icons.pause_circle_filled : Icons.play_circle_fill), color: const Color(0xFFFF79A7), iconSize: 30),
            ]),
          ),
        ])),
        _publishButtons(),
      ])),
    );
  }

  Widget _scoreCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF38213E), Color(0xFF20243B)],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _gradeColor.withValues(alpha: .35)),
      ),
      child: Column(children: [
        const Text('YOUR VOCAL PERFORMANCE', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Text(widget.grade, style: TextStyle(color: _gradeColor, fontSize: 48, height: 1, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text(widget.grade == '—' ? 'Not scored' : '${widget.score.toInt()} / 100', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
          value: widget.score / 100, minHeight: 7, backgroundColor: Colors.white12,
          valueColor: AlwaysStoppedAnimation<Color>(_gradeColor))),
        const SizedBox(height: 9),
        Text('Recording duration  ${widget.duration}', style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ]),
    );
  }

  Widget _effectsPanel() {
    const tiles = <String, List<Color>>{
      'None': [Color(0xFF3B414D), Color(0xFF171B25)],
      'Custom': [Color(0xFFB84BCB), Color(0xFF42245F)],
      'Studio': [Color(0xFF45B7C9), Color(0xFF1D3A62)],
      'Karaoke': [Color(0xFFB64AE4), Color(0xFF38206C)],
      'Superstar': [Color(0xFFFF925C), Color(0xFF682C45)],
      'Gig': [Color(0xFFFFD27A), Color(0xFF5C3D2E)],
      'Party': [Color(0xFF6E5CFF), Color(0xFF27236E)],
      'Pop': [Color(0xFFFF6E9D), Color(0xFF612A63)],
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 14),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('VOICE EFFECTS', style: TextStyle(
          color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900,
          letterSpacing: 1,
        )),
        const SizedBox(height: 5),
        const Text(
          'All 8 voice effects are FREE — no Gold or Silver Coins.',
          style: TextStyle(color: Color(0xFF71D6A5), fontSize: 10, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: effects.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 14,
            crossAxisSpacing: 8,
            childAspectRatio: .78,
          ),
          itemBuilder: (context, index) {
            final name = effects[index];
            final selected = _effect == name;
            final colors = tiles[name]!;
            return InkWell(
              onTap: _processing ? null : () => setState(() => _effect = name),
              borderRadius: BorderRadius.circular(12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    border: Border.all(
                      color: selected ? const Color(0xFFFF5C91) : Colors.white12,
                      width: selected ? 2.5 : 1,
                    ),
                    boxShadow: selected ? [
                      BoxShadow(
                        color: const Color(0xFFFF5C91).withValues(alpha: .25),
                        blurRadius: 10,
                      ),
                    ] : null,
                  ),
                  child: Stack(children: [
                    Positioned(
                      right: -9, top: -12,
                      child: Icon(_effectIcon(name), size: 58, color: Colors.white.withValues(alpha: .10)),
                    ),
                    Center(child: Icon(_effectIcon(name), color: Colors.white, size: 30)),
                    if (selected)
                      const Positioned(
                        right: 3, top: 3,
                        child: Icon(Icons.check_circle, color: Colors.white, size: 14),
                      ),
                  ]),
                ),
                const SizedBox(height: 6),
                Text(name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? Colors.white : muted,
                    fontSize: 8.5,
                    letterSpacing: .35,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  )),
              ]),
            );
          },
        ),
      ]),
    );
  }

  IconData _effectIcon(String name) {
    switch (name) {
      case 'None': return Icons.remove_rounded;
      case 'Custom': return Icons.auto_awesome_rounded;
      case 'Studio': return Icons.piano_rounded;
      case 'Karaoke': return Icons.mic_external_on_rounded;
      case 'Superstar': return Icons.star_rounded;
      case 'Gig': return Icons.graphic_eq_rounded;
      case 'Party': return Icons.celebration_rounded;
      case 'Pop': return Icons.album_rounded;
      default: return Icons.graphic_eq_rounded;
    }
  }

  Widget _adjustmentPanel() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('FINE TUNE', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.waves_rounded, color: muted, size: 18),
          const SizedBox(width: 8),
          const Expanded(child: Text('Reverb / Echo', style: TextStyle(color: Colors.white, fontSize: 11))),
          Text('${(_reverb * 100).round()}%', style: const TextStyle(color: muted, fontSize: 10)),
        ]),
        Slider(value: _reverb, onChanged: _processing ? null : (value) => setState(() => _reverb = value),
            activeColor: const Color(0xFFFF6C9D), inactiveColor: Colors.white12),
        const SizedBox(height: 5),
        Row(children: [
          const Icon(Icons.sync_rounded, color: muted, size: 18),
          const SizedBox(width: 8),
          const Expanded(child: Text('Vocal Sync', style: TextStyle(color: Colors.white, fontSize: 11))),
          Text('${_sync >= 0 ? '+' : ''}${_sync.round()} ms', style: const TextStyle(color: muted, fontSize: 10)),
        ]),
        Slider(value: _sync, min: -200, max: 200, divisions: 80,
            onChanged: (value) => setState(() => _sync = value),
            activeColor: const Color(0xFFFF6C9D), inactiveColor: Colors.white12),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('-200 ms', style: TextStyle(color: muted, fontSize: 9)),
          Text('0', style: TextStyle(color: muted, fontSize: 9)),
          Text('+200 ms', style: TextStyle(color: muted, fontSize: 9)),
        ]),
        _editorSlider(Icons.mic, 'Voice volume', _voiceVolume, (v) => setState(() => _voiceVolume = v)),
        _editorSlider(Icons.graphic_eq_rounded, 'Denoise', _denoise, (v) => setState(() => _denoise = v)),
        _eqToneSlider(),
        const Padding(padding: EdgeInsets.only(top: 4), child: Text('Music mix becomes available when a licensed backing track is loaded for this song.', style: TextStyle(color: muted, fontSize: 10))),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: _processing ? null : _applySelectedEffect,
          icon: _processing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_fix_high_rounded),
          label: Text(_processing ? 'Processing audio…' : 'Apply voice effect'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF4D85), foregroundColor: Colors.white),
        )),
      ]),
    );
  }

  Widget _editorSlider(IconData icon, String label, double value, ValueChanged<double> onChanged) {
    return Row(children: [
      Icon(icon, color: muted, size: 17), const SizedBox(width: 8),
      SizedBox(width: 104, child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11))),
      Expanded(child: Slider(value: value, onChanged: onChanged, activeColor: const Color(0xFFFF6C9D), inactiveColor: Colors.white12)),
      SizedBox(width: 34, child: Text('${(value * 100).round()}%', textAlign: TextAlign.end, style: const TextStyle(color: muted, fontSize: 10))),
    ]);
  }

  Widget _eqToneSlider() {
    final gain = (_eqTone - 0.5) * 12;
    final label = gain > 0.05 ? '+${gain.toStringAsFixed(1)} dB' : gain < -0.05 ? '${gain.toStringAsFixed(1)} dB' : '0 dB';
    return Row(children: [
      const Icon(Icons.equalizer_rounded, color: muted, size: 17),
      const SizedBox(width: 8),
      const SizedBox(width: 104, child: Text('EQ tone', style: TextStyle(color: Colors.white, fontSize: 11))),
      Expanded(child: Slider(
        value: _eqTone,
        onChanged: _processing ? null : (value) => setState(() => _eqTone = value),
        activeColor: const Color(0xFFFF6C9D),
        inactiveColor: Colors.white12,
      )),
      SizedBox(width: 44, child: Text(label, textAlign: TextAlign.end, style: const TextStyle(color: muted, fontSize: 9))),
    ]);
  }

  Widget _mixingPanel() {
    final hasTrack = widget.instrumentalUrl != null &&
        widget.instrumentalUrl!.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('BACKING TRACK MIX', style: TextStyle(
          color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1,
        )),
        const SizedBox(height: 5),
        Text(
          hasTrack
              ? 'Balance your vocal and instrumental before saving or posting.'
              : 'No licensed instrumental URL is attached to this song yet.',
          style: const TextStyle(color: muted, fontSize: 10),
        ),
        if (hasTrack) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.music_note_rounded, color: muted, size: 17),
            const SizedBox(width: 8),
            const SizedBox(width: 76, child: Text('Music volume', style: TextStyle(color: muted, fontSize: 10))),
            Expanded(child: Slider(
              value: _musicVolume,
              onChanged: (value) => setState(() => _musicVolume = value),
              activeColor: const Color(0xFFFF6C9D),
            )),
            SizedBox(width: 30, child: Text('${(_musicVolume * 100).round()}%',
              textAlign: TextAlign.end, style: const TextStyle(color: Colors.white, fontSize: 9))),
          ]),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _mixing || _processing ? null : _mixWithBackingTrack,
              icon: _mixing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.graphic_eq_rounded),
              label: Text(_mixing ? 'Mixing audio…' : 'Mix vocal + instrumental'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4D85),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _publishButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(color: Color(0xFF171721), border: Border(top: BorderSide(color: Colors.white10))),
      child: SafeArea(top: false, child: Row(children: [
        Expanded(child: OutlinedButton.icon(
          onPressed: _saving || _processing ? null : _saveDraft,
          icon: const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Saving…' : 'Save Draft'),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white30),
              padding: const EdgeInsets.symmetric(vertical: 14)),
        )),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton.icon(
          onPressed: _saving || _processing || _uploaded ? null : _publishRecording,
          icon: Icon(_uploaded ? Icons.cloud_done : Icons.cloud_upload_outlined),
          label: Text(_uploaded ? 'Saved' : _saving ? 'Posting…' : 'Post'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF4D85), foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w900)),
        )),
      ])),
    );
  }
}
