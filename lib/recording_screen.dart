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
  }) : songTitle = songTitle ?? songName ?? 'Untitled song',
       mode = mode ?? ((isDuet ?? false) ? 'Start Duet (Collab)' : 'Solo');

  final String songTitle;
  final String artistName;
  final String mode;
  final String? musicUrl;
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
  double _music = .55, _score = 0;
  int _seconds = 0;
  String? _recordingError;
  bool _paused = false, _hook = true, _finished = false, _recording = false, _pitchAnalyzed = false;

  final List<_LyricLine> _lyrics = const [
    _LyricLine('दिल की राहों में', _Part.a),
    _LyricLine('तेरा ही नाम है', _Part.b),
    _LyricLine('हम दोनों का ये', _Part.together),
    _LyricLine('एक नया अरमान है', _Part.together),
    _LyricLine('चाँदनी रातों में', _Part.a),
    _LyricLine('सपनों की बातें हैं', _Part.b),
    _LyricLine('साथ चलें हम यूँ', _Part.together),
    _LyricLine('मंज़िलें पास हैं', _Part.together),
  ];

  @override
  void initState() {
    super.initState();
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
  Color get _gradeColor => _grade == 'SSS'
      ? const Color(0xFFFFD45C)
      : _grade == 'SS'
          ? const Color(0xFFFF8B67)
          : _grade == 'S'
              ? const Color(0xFF72D8B5)
              : const Color(0xFF73B7FF);

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused || _finished) return;
      setState(() {
        _seconds++;
      });
      if (_lyricsScroll.hasClients && _seconds % 4 == 0) {
        final max = _lyricsScroll.position.maxScrollExtent;
        if (max > 0) {
          final next = (_seconds ~/ 4 * 42).toDouble();
          _lyricsScroll.animateTo(next > max ? 0 : next,
              duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
        }
      }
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
    setState(() { _seconds = 0; _score = 0; _paused = false; _finished = false; _recording = false; });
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
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => VoiceEditorScreen(
        songName: widget.songName,
        artistName: widget.artistName,
        score: _score,
        grade: _grade,
        duration: _time,
        recordingPath: path!,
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
            _scorePanel(),
            Expanded(child: _lyricsPanel()),
            _volumePanel(),
            _controls(),
          ],
        ),
      ),
    );
  }

  Widget _scorePanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .06))),
      child: Row(
        children: [
          SizedBox(
            width: 62, height: 62,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(width: 58, height: 58,
                child: CircularProgressIndicator(value: _score / 100, strokeWidth: 5,
                    backgroundColor: Colors.white12, valueColor: AlwaysStoppedAnimation<Color>(_gradeColor))),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(_pitchAnalyzed ? _score.round().toString() : '--', style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                const Text('SCORE', style: TextStyle(color: muted, fontSize: 7)),
              ]),
            ]),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('PITCH STABILITY • ESTIMATE ONLY', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(_grade, style: TextStyle(color: _gradeColor, fontSize: 27, height: 1, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Row(children: ['A', 'S', 'SS', 'SSS'].map((g) {
              final active = g == _grade;
              return Expanded(child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: active ? _gradeColor.withValues(alpha: .2) : Colors.white.withValues(alpha: .05),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: active ? _gradeColor : Colors.transparent),
                ),
                child: Text(g, textAlign: TextAlign.center,
                    style: TextStyle(color: active ? _gradeColor : muted, fontSize: 9, fontWeight: FontWeight.w900)),
              ));
            }).toList()),
          ])),
          const SizedBox(width: 8),
          Column(children: [
            const Icon(Icons.fiber_manual_record, color: Color(0xFFFF526F), size: 9),
            const SizedBox(height: 3),
            Text(_time, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ]),
        ],
      ),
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
              final color = line.part == _Part.a ? const Color(0xFF58B7FF)
                  : line.part == _Part.b ? const Color(0xFFFF75B5) : const Color(0xFFFFD45C);
              return Padding(padding: const EdgeInsets.symmetric(vertical: 11),
                child: Text(line.text, textAlign: TextAlign.center,
                    style: TextStyle(color: color, fontSize: 21, fontWeight: FontWeight.w800)));
            },
          ),
        )),
        const Text('Lyrics preview • sample lines', style: TextStyle(color: muted, fontSize: 9)),
      ]),
    );
  }

  Widget _legend(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(color: muted, fontSize: 8)),
  ]);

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
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(color: Color(0xFF171721), border: Border(top: BorderSide(color: Colors.white10))),
      child: SafeArea(top: false, child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _action(Icons.videocam_off, 'Camera unavailable',
              () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Camera recording is not enabled in this build yet.')))),
          _action(Icons.short_text_rounded, _hook ? 'Hook: On' : 'Full song',
              () => setState(() => _hook = !_hook), active: _hook),
          _action(Icons.restart_alt_rounded, 'Restart', _restart),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: _togglePause,
            icon: Icon(!_recording ? Icons.mic_rounded : _paused ? Icons.play_arrow : Icons.pause),
            label: Text(!_recording ? 'Start' : _paused ? 'Resume' : 'Pause'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(vertical: 13)),
          )),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: ElevatedButton.icon(
            onPressed: _finish,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Finish'),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF4D85), foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13), textStyle: const TextStyle(fontWeight: FontWeight.w900)),
          )),
        ]),
      ])),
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

enum _Part { a, b, together }

class _LyricLine {
  const _LyricLine(this.text, this.part);
  final String text;
  final _Part part;
}

/// Local audio preview and draft saving are supported. Effects remain UI
/// settings until a DSP processing engine and cloud publishing backend are added.
class VoiceEditorScreen extends StatefulWidget {
  const VoiceEditorScreen({
    super.key,
    required this.songName,
    required this.artistName,
    required this.score,
    required this.grade,
    required this.duration,
    required this.recordingPath,
  });

  final String songName;
  final String artistName;
  final double score;
  final String grade;
  final String duration;
  final String recordingPath;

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
          title: const Text('Voice Editor', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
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
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('VOICE EFFECTS', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 5),
        const Text('All voice effects are FREE. No Gold Coins or Silver Coins are charged.', style: TextStyle(color: Color(0xFF71D6A5), fontSize: 11, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(_effectsService.isSupported ? 'Choose a sound style, apply it, then preview your recording.' : 'Offline effects are supported in the Android app; web preview keeps the original audio.', style: const TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 13),
        SizedBox(
          height: 94,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: effects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final name = effects[index];
              final selected = _effect == name;
              return InkWell(
                onTap: _processing ? null : () => setState(() => _effect = name),
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 62,
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected ? const Color(0xFFFF5C91).withValues(alpha: .22) : const Color(0xFF292938),
                          border: Border.all(
                            color: selected ? const Color(0xFFFF5C91) : Colors.white12,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Icon(_effectIcon(name), color: selected ? const Color(0xFFFF82B0) : Colors.white70, size: 23),
                      ),
                      const SizedBox(height: 7),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: selected ? Colors.white : muted, fontSize: 9, fontWeight: selected ? FontWeight.w900 : FontWeight.w600)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  IconData _effectIcon(String name) {
    switch (name) {
      case 'None': return Icons.mic_none_rounded;
      case 'Custom': return Icons.tune_rounded;
      case 'Studio': return Icons.music_note_rounded;
      case 'Karaoke': return Icons.graphic_eq_rounded;
      case 'Superstar': return Icons.auto_awesome_rounded;
      case 'Gig': return Icons.mic_external_on_rounded;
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
