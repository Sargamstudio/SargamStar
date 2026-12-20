import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/audio_recording_service.dart';
import 'services/live_pitch_detector.dart';
import 'services/audio_file_access.dart';
import 'services/audio_effects_service.dart';
import 'services/audio_pitch_analyzer.dart';
import 'services/lrc_parser.dart';
import 'services/sargam_singing_engine.dart';
import 'widgets/sargam_pitch_bar.dart';
import 'widgets/sargam_pitch_line_control.dart';
import 'services/audio_mixer_service.dart';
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
    this.originalAudioUrl,
    this.pitchMap = const [],
    this.lyricsLrc,
    this.freeStyle = false,
  }) : songTitle = songTitle ?? songName ?? 'Untitled song',
       mode = mode ?? ((isDuet ?? false) ? 'Start Duet (Collab)' : 'Solo');

  final String songTitle;
  final String artistName;
  final String mode;
  final String? musicUrl;
  final String? originalAudioUrl;
  final List<dynamic> pitchMap;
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
  final LivePitchDetector _livePitchDetector = const LivePitchDetector();
  final ValueNotifier<double?> _liveMidiPitch = ValueNotifier<double?>(null);
  StreamSubscription<Uint8List>? _pitchSubscription;
  final AudioPlayer _musicPlayer = AudioPlayer();
  late final SargamSingingEngine _singingEngine = SargamSingingEngine(master: _musicPlayer);
  Timer? _timer;
  double _music = .55, _score = 0, _voiceVolume = 1;
  String _liveEffect = 'Original';
  int _pitchShift = 0;
  int _seconds = 0;
  String? _recordingError;
  bool _paused = false, _hook = true, _finished = false, _recording = false, _pitchAnalyzed = false, _pitchVisible = true;

  late List<LrcLyricLine> _lyrics;
  int _activeLyricIndex = -1;

  @override
  void initState() {
    super.initState();
    _lyrics = LrcParser.parse(widget.lyricsLrc ?? '');
    // Consume PCM frames from the same recorder that saves the WAV file.
    // Web currently supplies an empty stream and keeps the visual fallback.
    _pitchSubscription = _audio.pcmStream.listen((frame) {
      _liveMidiPitch.value = _livePitchDetector.detectMidi(frame, sampleRate: 48000);
    }, onError: (_) => _liveMidiPitch.value = null);
    // Drive lyric highlighting from the backing track's real playback clock.
    // A one-second wall clock drifts when audio buffers or the user seeks.
    _musicPlayer.createPositionStream(minPeriod: const Duration(milliseconds: 50), maxPeriod: const Duration(milliseconds: 100)).listen(_syncLyricsToPosition);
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
      await _singingEngine.loadGuide(widget.originalAudioUrl, pitchData: widget.pitchMap);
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

  String get _grade => !_pitchAnalyzed ? '—' : _score >= 95 ? 'A++' : _score >= 90 ? 'A+' : _score >= 82 ? 'A' : _score >= 74 ? 'B' : _score >= 65 ? 'C' : _score >= 50 ? 'D' : 'D';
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

  Future<void> _toggleOriginal() async {
    await _singingEngine.toggleOriginal();
    if (mounted) setState(() {});
  }

  Future<void> _togglePause() async {
    try {
      if (!_recording) {
        await _beginRecording();
        if (_recording && mounted) await _startBackingTrack();
      } else if (_paused) {
        await _audio.resume();
        await _musicPlayer.play();
        await _singingEngine.resumeGuide();
        if (!mounted) return;
        setState(() => _paused = false);
      } else {
        await _audio.pause();
        await _musicPlayer.pause();
        await _singingEngine.pauseGuide();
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
    await _singingEngine.pauseGuide();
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
    try { pitchScore = await AudioPitchAnalyzer.analyze(path, referencePitchMap: widget.pitchMap); } catch (_) {}
    if (!mounted) return;
    setState(() { _finished = true; _paused = true; _recording = false; _pitchAnalyzed = pitchScore != null; _score = pitchScore ?? 0; });
    if (!mounted) return;
    var finalPath = path;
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
    // The browser recorder owns its MediaRecorder blob URL and may revoke it
    // when this screen is disposed. Copy the bytes into an app-owned Blob URL
    // before navigating, so preview/publish remain valid after recorder.dispose().
    if (finalPath.startsWith('blob:')) {
      try {
        final recordingBytes = await readRecordingBytes(finalPath);
        finalPath = await createRecordingFromBytes(recordingBytes);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not preserve browser recording for publishing: $error')),
          );
        }
        return;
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
    _singingEngine.dispose();
    _pitchSubscription?.cancel();
    _liveMidiPitch.dispose();
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF17131B).withValues(alpha: .72),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: _confirmDiscard,
        ),
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.music_note_rounded, color: Color(0xFFFF7C9D), size: 18),
          const SizedBox(width: 6),
          Flexible(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.songName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            Text(widget.artistName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 9)),
          ])),
        ]),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            color: const Color(0xFF211B29),
            onSelected: (value) async {
              switch (value) {
                case 'key_down':
                  setState(() => _pitchShift = (_pitchShift - 1).clamp(-4, 4).toInt());
                  break;
                case 'key_up':
                  setState(() => _pitchShift = (_pitchShift + 1).clamp(-4, 4).toInt());
                  break;
                case 'original':
                  await _toggleOriginal();
                  break;
                case 'hook':
                  setState(() => _hook = !_hook);
                  if (_hook && _seconds >= 40) await _finish();
                  break;
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(enabled: false,
                child: Text('Vocal key: ${_pitchShift >= 0 ? '+' : ''}$_pitchShift',
                  style: const TextStyle(color: Color(0xFFFF91AD), fontWeight: FontWeight.w800))),
              const PopupMenuItem(value: 'key_down', child: Text('Key −')),
              const PopupMenuItem(value: 'key_up', child: Text('Key +')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'original', child: Text('Toggle original vocal')),
              PopupMenuItem(value: 'hook',
                child: Text(_hook ? 'Turn off 40s Hook' : 'Turn on 40s Hook')),
            ],
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF33231F), Color(0xFF401B2B), Color(0xFF101018), Color(0xFF18131E)],
        )),
        child: SafeArea(
        top: false,
        child: Column(
          children: [
            if (_recordingError != null)
              Padding(padding: const EdgeInsets.all(12), child: Text(_recordingError!, style: const TextStyle(color: Colors.redAccent))),
            _pitchBar(),
            _recordingHeader(),
            Expanded(child: _lyricsPanel()),
            _controls(),
          ],
        ),
      ),
      ),
    );
  }

  Widget _pitchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: Column(children: [
        Row(children: [
          Text('${_score.round()} Points', style: const TextStyle(color: Color(0xFFFF7CA6), fontWeight: FontWeight.w900, fontSize: 12)),
          const Spacer(),
          Text(_grade, style: const TextStyle(color: Color(0xFFFFD45C), fontWeight: FontWeight.w900, fontSize: 14)),
        ]),
        SargamPitchLineControl(player: _musicPlayer, pitchMap: widget.pitchMap,
          liveMidiPitch: _liveMidiPitch, height: 78, showToggle: false),
      ]),
    );
  }

  Widget _recordingHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 3, 16, 6),
      child: Row(children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(
          color: _recording && !_paused ? const Color(0xFFFF4D6D) : Colors.white38,
          shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Text('$_time', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
        const Spacer(),
        Text(widget.artistName, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ]),
    );
  }

  Widget _lyricsPanel() {
    if (_lyrics.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF829F), size: 34),
          const SizedBox(height: 12),
          Text(widget.songName, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('Instrumental • follow the beat and sing',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
        ]),
      ));
    }
    return ShaderMask(
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
        stops: [0, .16, .84, 1],
      ).createShader(rect),
      blendMode: BlendMode.dstIn,
      child: ListView.builder(
        controller: _lyricsScroll,
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
        itemCount: _lyrics.length,
        itemBuilder: (_, index) {
          final active = index == _activeLyricIndex;
          return Padding(padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_lyrics[index].text, textAlign: TextAlign.center,
              style: TextStyle(
                color: active ? const Color(0xFFFF4D6D) : Colors.white.withValues(alpha: .45),
                fontSize: active ? 23 : 17,
                fontWeight: active ? FontWeight.w900 : FontWeight.w600,
              )));
        },
      ),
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

  Widget _controls() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _roundControl(icon: Icons.headphones_rounded, label: 'Monitor',
            color: const Color(0xFF292431), onTap: _toggleOriginal, size: 44),
          _roundControl(icon: Icons.tune_rounded, label: 'Effects',
            color: const Color(0xFF292431), onTap: () => LiveVoiceEffectSheet.show(
              context, initialEffect: _liveEffect, voiceVolume: _voiceVolume,
              musicVolume: _music, pitchShift: _pitchShift,
              onEffectChanged: (v) => setState(() => _liveEffect = v),
              onVoiceVolumeChanged: (v) => setState(() => _voiceVolume = v),
              onMusicVolumeChanged: (v) { setState(() => _music = v); _musicPlayer.setVolume(v); },
              onPitchShiftChanged: (v) => setState(() => _pitchShift = v),
            ), size: 44),
          GestureDetector(onTap: _togglePause, child: Container(
            width: 56, height: 56,
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: const Color(0xFFFF4D6D),
              boxShadow: [BoxShadow(color: const Color(0xFFFF4D6D).withValues(alpha: .3), blurRadius: 16)]),
            child: Icon(_recording && !_paused ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white, size: 30))),
          _roundControl(icon: Icons.refresh_rounded, label: 'Restart',
            color: const Color(0xFF292431), onTap: _restart, size: 44),
          _roundControl(icon: Icons.check_rounded, label: 'Finish',
            color: const Color(0xFF292431), onTap: _finish, size: 44),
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

