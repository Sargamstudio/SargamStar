import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/lrc_parser.dart';
import 'services/auto_lyrics_sync_service.dart';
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
  Duration _lyricsSyncOffset = Duration.zero;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _positionSubscription = _player.createPositionStream(minPeriod: const Duration(milliseconds: 50), maxPeriod: const Duration(milliseconds: 100)).listen(_syncLyrics);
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
      await _player.setUrl(audioUrl);
      final rawLyrics = AutoLyricsSyncService.readLyrics(widget.song);
      var lrcText = (widget.song['auto_synced_lrc'] ?? widget.song['lyrics_lrc'] ?? '').toString().trim();
      if (lrcText.isEmpty || LrcParser.parse(lrcText).isEmpty) {
        lrcText = AutoLyricsSyncService().generateLrc(rawLyrics, _player.duration ?? Duration(seconds: (widget.song['duration_seconds'] as num?)?.toInt() ?? 180));
        final queueId = widget.song['id']?.toString();
        if (lrcText.isNotEmpty && queueId != null && queueId.isNotEmpty) {
          try { await Supabase.instance.client.from('party_room_songs').update({'auto_synced_lrc': lrcText, 'lyrics_lrc': lrcText}).eq('id', queueId); } catch (_) {}
        }
      }
      _lyrics = LrcParser.parse(lrcText);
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
    final adjustedPosition = position + _lyricsSyncOffset;
    final active = LrcParser.activeIndexAt(_lyrics, adjustedPosition);
    if (active != _activeLine) {
      setState(() => _activeLine = active);
      if (active >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_lyricScroll.hasClients) return;
          final target = (active * 32.0 - 64.0)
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
      lyricsSyncOffset: _lyricsSyncOffset,
      onLyricsSyncOffsetChanged: (value) => setState(() { _lyricsSyncOffset = value; _syncLyrics(_player.position); }),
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
          const SizedBox(height: 12),
          Expanded(
            child: _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)))
              : _lyrics.isEmpty
                ? const SizedBox.shrink()
                : ListView.builder(
                    controller: _lyricScroll,
                    physics: const NeverScrollableScrollPhysics(),
                    itemExtent: 32,
                    itemCount: _lyrics.length,
                    itemBuilder: (context, index) => Center(
                      child: Text(
                        _lyrics[index].text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: index == _activeLine
                            ? Colors.white
                            : Colors.white.withValues(alpha: .48),
                          fontSize: index == _activeLine ? 19 : 14,
                          fontWeight: index == _activeLine ? FontWeight.w900 : FontWeight.w500,
                          shadows: index == _activeLine
                            ? const [Shadow(color: Colors.black54, blurRadius: 5)]
                            : null,
                        ),
                      ),
                    ),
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
