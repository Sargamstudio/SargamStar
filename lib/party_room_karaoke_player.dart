import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'services/lrc_parser.dart';
import 'transparent_synced_lyrics_widget.dart';
import 'services/sargam_singing_engine.dart';
import 'widgets/sargam_pitch_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/song_catalog_service.dart';
import 'live_voice_effect_sheet.dart';
import 'models/vocal_sync_line.dart';
import 'widgets/sargam_pitch_line_control.dart';
import 'widgets/synced_lyrics_sweep.dart';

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
  late final SargamSingingEngine _singingEngine;
  Timer? _scheduledStart;
  StreamSubscription<PlayerState>? _completionSubscription;
  int _loadGeneration = 0;
  bool _finished = false;
  bool _loading = true;
  bool _hasOriginalGuide = false;
  List<dynamic> _pitchMap = const [];
  List<VocalSyncLine> _vocalLines = const [];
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
    _player = AudioPlayer();
    _singingEngine = SargamSingingEngine(master: _player);
    _completionSubscription = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) unawaited(_finishSong());
    });
    _prepareAndPlay();
  }

  @override
  void didUpdateWidget(covariant PartyRoomKaraokePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song['id'] != widget.song['id']) {
      _scheduledStart?.cancel();
      _finished = false;
      unawaited(_resetAndPrepare());
    }
  }

  Future<void> _resetAndPrepare() async {
    _loadGeneration++;
    _hasOriginalGuide = false;
    try { await _player.stop(); } catch (_) {}
    try { await _singingEngine.clearGuide(); } catch (_) {}
    if (mounted) await _prepareAndPlay();
  }

  Future<void> _prepareAndPlay() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() { _loading = true; _error = null; _pitchMap = const []; _vocalLines = const []; _displayLyrics = ''; });
    try {
      final audioPath = widget.song['audio_path'] as String?;
      if (audioPath == null || audioPath.trim().isEmpty) {
        throw StateError('This queue item has no karaoke audio file.');
      }
      final audioUrl = await SongCatalogService().createAudioUrl(audioPath);
      if (!mounted || generation != _loadGeneration) return;
      await _player.stop();
      await _player.setUrl(audioUrl);
      if (!mounted || generation != _loadGeneration) return;
      String? originalPath = widget.song['original_audio_path'] as String?;
      List<dynamic>? pitchData = widget.song['pitch_map'] as List<dynamic>?;
      String lrcText = (widget.song['auto_synced_lrc'] ?? widget.song['lyrics_lrc'] ?? widget.song['lyrics'] ?? '').toString().trim();
      final catalogSongId = widget.song['song_id']?.toString();
      if (catalogSongId != null && catalogSongId.isNotEmpty) {
        final catalog = await Supabase.instance.client.from('song_catalog')
            .select('original_audio_path,pitch_map,auto_synced_lrc,lyrics_lrc,lyrics,vocal_sync_lines')
            .eq('id', catalogSongId).maybeSingle();
        if (!mounted || generation != _loadGeneration) return;
        originalPath ??= catalog?['original_audio_path'] as String?;
        pitchData ??= catalog?['pitch_map'] as List<dynamic>?;
        if (lrcText.isEmpty) lrcText = (catalog?['auto_synced_lrc'] ?? catalog?['lyrics_lrc'] ?? catalog?['lyrics'] ?? '').toString().trim();
        final rawSync = catalog?['vocal_sync_lines'];
        if (rawSync is List) {
          _vocalLines = rawSync.whereType<Map>().map((item) =>
            VocalSyncLine.fromJson(Map<String, dynamic>.from(item))).toList(growable: false);
        }
      }
      _pitchMap = pitchData ?? const [];
      if (originalPath != null && originalPath.isNotEmpty) {
        final originalUrl = await SongCatalogService().createOriginalAudioUrl(originalPath);
        await _singingEngine.loadGuide(originalUrl, pitchData: pitchData);
        if (!mounted || generation != _loadGeneration) return;
        _hasOriginalGuide = true;
      }
      // Never fabricate lyric timestamps from line count or song duration.
      // Plain lyrics remain available as text while the AI worker is processing.
      _displayLyrics = lrcText;
      await _player.setVolume(_musicVolume);

      final scheduledText = widget.song['playback_started_at'] as String?;
      final scheduledAt = scheduledText == null ? DateTime.now().toUtc() : DateTime.parse(scheduledText).toUtc();
      final now = DateTime.now().toUtc();
      final offsetMs = (widget.song['playback_offset_ms'] as num?)?.toInt() ?? 0;
      final elapsedMs = now.difference(scheduledAt).inMilliseconds + offsetMs;

      if (elapsedMs > 0) {
        await _player.seek(Duration(milliseconds: elapsedMs));
        if (!mounted || generation != _loadGeneration) return;
        setState(() => _loading = false);
        await _player.play();
      } else {
        final delay = Duration(milliseconds: -elapsedMs);
        setState(() => _loading = false);
        _scheduledStart = Timer(delay, () async {
          if (!mounted || generation != _loadGeneration) return;
          try { await _player.play(); } catch (error) {
            if (mounted) setState(() => _error = error.toString());
          }
        });
      }
    } catch (error) {
      if (mounted && generation == _loadGeneration) setState(() { _loading = false; _error = error.toString(); });
    }
  }

  Future<void> _toggleOriginal() async {
    await _singingEngine.toggleOriginal();
    if (mounted) setState(() {});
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
    _loadGeneration++;
    _scheduledStart?.cancel();
    _completionSubscription?.cancel();
    _player.dispose();
    _singingEngine.dispose();
    super.dispose();
  }

  Future<void> _finishSong() async {
    if (_finished) return;
    _finished = true;
    _scheduledStart?.cancel();
    try { await _player.stop(); } catch (_) {}
    await _singingEngine.pauseGuide();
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
          if (_hasOriginalGuide) Align(alignment: Alignment.centerLeft, child: TextButton.icon(
            onPressed: _loading ? null : _toggleOriginal,
            icon: const Icon(Icons.mic_rounded, size: 18),
            label: const Text('Original Vocal'),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF78A5)),
          )),
          SargamPitchLineControl(
              player: _player,
              pitchMap: _pitchMap,
              vocalLines: _vocalLines,
            ),
          Expanded(
            child: _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)))
              : _vocalLines.isNotEmpty
                ? SyncedLyricsSweep(
                    player: _player,
                    lines: _vocalLines,
                    initialOffset: _lyricsSyncOffset,
                    onOffsetChanged: (value) => _lyricsSyncOffset = value,
                  )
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
