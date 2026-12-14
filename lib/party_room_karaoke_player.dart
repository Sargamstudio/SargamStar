import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/lrc_parser.dart';
import 'services/song_catalog_service.dart';
import 'live_voice_effect_sheet.dart';

/// Plays a room queue item at its server-scheduled UTC start time and follows
/// its LRC lyrics using the actual audio playback position.
class PartyRoomKaraokePlayer extends StatefulWidget {
  const PartyRoomKaraokePlayer({
    super.key,
    required this.song,
    this.canManageSong = false,
    this.onFinish,
    this.onCut,
    this.initialVoiceEffect = 'Original',
    this.onVoiceEffectChanged,
    this.onVoiceVolumeChanged,
  });

  final Map<String, dynamic> song;
  final bool canManageSong;
  final VoidCallback? onFinish;
  final VoidCallback? onCut;
  final String initialVoiceEffect;
  final ValueChanged<String>? onVoiceEffectChanged;
  final ValueChanged<double>? onVoiceVolumeChanged;

  @override
  State<PartyRoomKaraokePlayer> createState() => _PartyRoomKaraokePlayerState();
}

class _PartyRoomKaraokePlayerState extends State<PartyRoomKaraokePlayer> {
  late final AudioPlayer _player;
  final ScrollController _lyricScroll = ScrollController();
  StreamSubscription<Duration>? _positionSubscription;
  Timer? _scheduledStart;
  List<LrcLyricLine> _lyrics = const [];
  int _activeLine = -1;
  bool _loading = true;
  late String _voiceEffect = widget.initialVoiceEffect;
  double _voiceVolume = 1.0;
  double _musicVolume = .8;
  int _pitchShift = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _positionSubscription = _player.positionStream.listen(_syncLyrics);
    _prepareAndPlay();
  }

  @override
  void didUpdateWidget(covariant PartyRoomKaraokePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song['id'] != widget.song['id']) {
      _scheduledStart?.cancel();
      _player.stop();
      _activeLine = -1;
      _prepareAndPlay();
    }
  }

  Future<void> _prepareAndPlay() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final audioPath = widget.song['audio_path'] as String?;
      if (audioPath == null || audioPath.trim().isEmpty) {
        throw StateError('This queue item has no karaoke audio file.');
      }
      final audioUrl = await SongCatalogService().createAudioUrl(audioPath);
      if (!mounted) return;
      _lyrics = LrcParser.parse(widget.song['lyrics_lrc'] as String? ?? '');
      await _player.setUrl(audioUrl);
      await _player.setVolume(_musicVolume);

      final scheduledText = widget.song['playback_started_at'] as String?;
      final scheduledAt = scheduledText == null ? DateTime.now().toUtc() : DateTime.parse(scheduledText).toUtc();
      final now = DateTime.now().toUtc();
      final offsetMs = (widget.song['playback_offset_ms'] as num?)?.toInt() ?? 0;
      final elapsedMs = now.difference(scheduledAt).inMilliseconds + offsetMs;

      if (elapsedMs > 0) {
        await _player.seek(Duration(milliseconds: elapsedMs));
        if (!mounted) return;
        setState(() => _loading = false);
        await _player.play();
      } else {
        final delay = Duration(milliseconds: -elapsedMs);
        setState(() => _loading = false);
        _scheduledStart = Timer(delay, () async {
          if (!mounted) return;
          try { await _player.play(); } catch (error) {
            if (mounted) setState(() => _error = error.toString());
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = error.toString(); });
    }
  }

  void _syncLyrics(Duration position) {
    if (!mounted || _lyrics.isEmpty) return;
    final active = LrcParser.activeIndexAt(_lyrics, position);
    if (active != _activeLine) {
      setState(() => _activeLine = active);
      if (active >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_lyricScroll.hasClients) return;
          final target = (active * 24.0 - 24.0)
              .clamp(0.0, _lyricScroll.position.maxScrollExtent);
          _lyricScroll.animateTo(target,
            duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        });
      }
    }
  }

  Future<void> _openAudioSettings() async {
    await LiveVoiceEffectSheet.show(
      context,
      initialEffect: _voiceEffect,
      voiceVolume: _voiceVolume,
      musicVolume: _musicVolume,
      pitchShift: _pitchShift,
      onEffectChanged: (effect) {
        setState(() => _voiceEffect = effect);
        widget.onVoiceEffectChanged?.call(effect);
      },
      onVoiceVolumeChanged: (value) {
        setState(() => _voiceVolume = value);
        widget.onVoiceVolumeChanged?.call(value);
      },
      onMusicVolumeChanged: (value) {
        setState(() => _musicVolume = value);
        _player.setVolume(value);
      },
      onPitchShiftChanged: (value) => setState(() => _pitchShift = value),
    );
  }

  @override
  void dispose() {
    _scheduledStart?.cancel();
    _positionSubscription?.cancel();
    _lyricScroll.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeText = _activeLine >= 0 && _activeLine < _lyrics.length
        ? _lyrics[_activeLine].text
        : (_lyrics.isEmpty ? 'Lyrics are not available for this track' : '♪');
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
      decoration: BoxDecoration(
        color: const Color(0xEE171326),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0x66FF557F)),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF7CA0), size: 17),
          const SizedBox(width: 7),
          Expanded(child: Text(widget.song['title'] as String? ?? 'Karaoke',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900))),
          Text(widget.song['requester_name'] as String? ?? 'Singer',
            style: const TextStyle(color: Colors.white60, fontSize: 9)),
          const SizedBox(width: 6),
          if (_loading) const SizedBox(width: 13, height: 13,
            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFF7CA0)))
          else const Icon(Icons.volume_up_rounded, color: Color(0xFF66E5B3), size: 15),
        ]),
        const SizedBox(height: 7),
        if (_error != null)
          Text(_error!, textAlign: TextAlign.center, maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFFF9BAF), fontSize: 10))
        else if (_lyrics.isEmpty)
          Text(activeText, textAlign: TextAlign.center, maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFFFD6E3), fontSize: 12, fontWeight: FontWeight.w800))
        else
          SizedBox(height: 58, child: ListView.builder(
            controller: _lyricScroll,
            physics: const NeverScrollableScrollPhysics(),
            itemExtent: 24,
            itemCount: _lyrics.length,
            itemBuilder: (context, index) => Center(child: Text(
              _lyrics[index].text,
              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(
                color: index == _activeLine ? const Color(0xFFFFD6E3) : Colors.white38,
                fontSize: index == _activeLine ? 14 : 10,
                fontWeight: index == _activeLine ? FontWeight.w900 : FontWeight.w500,
              ),
            )),
          )),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.center,
          child: OutlinedButton.icon(
            onPressed: _loading || _error != null ? null : _openAudioSettings,
            icon: const Icon(Icons.graphic_eq_rounded, size: 16),
            label: Text('Effect · $_voiceEffect'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFFF7CA0)),
              backgroundColor: const Color(0x22FF557F),
              minimumSize: const Size(130, 34),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            ),
          ),
        ),
        const SizedBox(height: 3),
        StreamBuilder<Duration>(
          stream: _player.positionStream,
          builder: (context, snapshot) {
            final duration = _player.duration ?? Duration.zero;
            final position = snapshot.data ?? Duration.zero;
            final value = duration.inMilliseconds <= 0 ? 0.0 :
              (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
            return LinearProgressIndicator(value: value, minHeight: 2,
              backgroundColor: Colors.white12, color: const Color(0xFFFF668F));
          },
        ),
        if (widget.canManageSong) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: widget.onFinish,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 14),
              label: const Text('Finish', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF70E5B3),
                side: const BorderSide(color: Color(0x6670E5B3)),
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: widget.onCut,
              icon: const Icon(Icons.content_cut_rounded, size: 14),
              label: const Text('Cut', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFF8CA8),
                side: const BorderSide(color: Color(0x66FF8CA8)),
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            )),
          ]),
        ],
      ]),
    );
  }
}
