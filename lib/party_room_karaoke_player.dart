import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/lrc_parser.dart';
import 'transparent_synced_lyrics_widget.dart';
import 'services/auto_lyrics_sync_service.dart';
import 'services/sargam_singing_engine.dart';\nimport 'services/sargam_singing_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  late final AudioPlayer _player;\n  late final SargamSingingEngine _singingEngine;\n  Timer? _scheduledStart;
  bool _loading = true;
  String _displayLyrics = '';
  late String _voiceEffect = widget.initialVoiceEffect;
  double _voiceVolume = 1.0;
  double _musicVolume = .8;
  int _pitchShift = 0;
  Duration _lyricsSyncOffset = Duration.zero;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();\n    _singingEngine = SargamSingingEngine(master: _player);\n    _prepareAndPlay();
  }

  @override
  void didUpdateWidget(covariant PartyRoomKaraokePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song['id'] != widget.song['id']) {
      _scheduledStart?.cancel();
      _player.stop();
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
      await _player.setUrl(audioUrl);\n      final originalPath = widget.song['original_audio_path'] as String?;\n      if (originalPath != null && originalPath.isNotEmpty) {\n        final originalUrl = await SongCatalogService().createOriginalAudioUrl(originalPath);\n        await _singingEngine.loadGuide(originalUrl, pitchData: widget.song['pitch_map'] as List<dynamic>?);\n      }\n      final rawLyrics = AutoLyricsSyncService.readLyrics(widget.song);
      var lrcText = (widget.song['auto_synced_lrc'] ?? widget.song['lyrics_lrc'] ?? '').toString().trim();
      // Never fabricate lyric timestamps from line count or song duration.
      // Plain lyrics remain available as text while the AI worker is processing.
      if (LrcParser.parse(lrcText).isEmpty) lrcText = '';
      _displayLyrics = lrcText;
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
      lyricsSyncOffset: _lyricsSyncOffset,
      onLyricsSyncOffsetChanged: (value) => setState(() => _lyricsSyncOffset = value),
    );
  }

  @override
  void dispose() {
    _scheduledStart?.cancel();
    _player.dispose();
    _singingEngine.dispose();\n    _singingEngine.dispose();\n    super.dispose();
  }

  Future<void> _finishSong() async {
    _scheduledStart?.cancel();
    try { await _player.stop(); } catch (_) {}
    if (mounted) widget.onFinish?.call();
  }

  String _remainingTime(Duration position) {
    final duration = _player.duration ?? Duration.zero;
    final remaining = (duration - position).isNegative ? Duration.zero : duration - position;
    final minutes = remaining.inMinutes.toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (widget.canManageSong)
                TextButton(
                  onPressed: _loading ? null : _finishSong,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Finish', style: TextStyle(
                    color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                )
              else
                const SizedBox(width: 54),
              StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, snapshot) => Text(
                  _remainingTime(snapshot.data ?? Duration.zero),
                  style: const TextStyle(color: Colors.white, fontSize: 15,
                    fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),\n          Align(alignment: Alignment.centerLeft, child: TextButton.icon(\n            onPressed: _loading ? null : () => _singingEngine.toggleOriginal(),\n            icon: const Icon(Icons.mic_rounded, size: 18),\n            label: const Text('Original Vocal'),\n            style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF78A5)),\n          )),\n          Expanded(\n            child: _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)))
              : TransparentSyncedLyricsWidget(
                  player: _player,
                  lyrics: _displayLyrics,
                  showSyncControls: false,
                  syncOffset: _lyricsSyncOffset,
                ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Material(
              color: const Color(0xFFFF2E7E),
              shape: const CircleBorder(),
              elevation: 6,
              shadowColor: const Color(0x99FF2E7E),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _loading || _error != null ? null : _openAudioSettings,
                child: const SizedBox(
                  width: 46,
                  height: 46,
                  child: Icon(Icons.tune_rounded, color: Colors.white, size: 23),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
