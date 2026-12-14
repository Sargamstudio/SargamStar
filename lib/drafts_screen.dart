import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/audio_recording_service.dart';
import 'services/audio_file_access.dart';
import 'services/recording_cloud_service.dart';

class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key});

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  final AudioPlayer _player = AudioPlayer();
  List<LocalRecordingDraft> _drafts = const [];
  List<Map<String, dynamic>> _cloudDrafts = const [];
  String? _playingId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDrafts();
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && mounted) {
        setState(() => _playingId = null);
      }
    });
  }

  Future<void> _loadDrafts() async {
    try {
      final drafts = await LocalRecordingDrafts.load();
      var cloudDrafts = <Map<String, dynamic>>[];
      if (Supabase.instance.client.auth.currentUser != null) {
        try {
          cloudDrafts = await RecordingCloudService().loadMyRecordings();
        } catch (error) {
          if (mounted) _message('Cloud recordings could not load: $error');
        }
      }
      if (mounted) setState(() {
        _drafts = drafts;
        _cloudDrafts = cloudDrafts;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() => _loading = false);
      if (mounted) _message('Could not load drafts: $error');
    }
  }

  Future<void> _togglePlayback(LocalRecordingDraft draft) async {
    try {
      if (_playingId == draft.id && _player.playing) {
        await _player.pause();
        if (mounted) setState(() => _playingId = null);
        return;
      }
      if (!await recordingExists(draft.path)) {
        _message('This draft audio is no longer available on this device.');
        return;
      }
      await playRecordingFile(_player, draft.path);
      if (mounted) setState(() => _playingId = draft.id);
      await _player.play();
      if (mounted) setState(() => _playingId = null);
    } catch (error) {
      if (mounted) setState(() => _playingId = null);
      _message('Could not play this draft: $error');
    }
  }

  Future<void> _toggleCloudPlayback(Map<String, dynamic> row) async {
    final id = 'cloud:${row['id']}';
    try {
      if (_playingId == id && _player.playing) {
        await _player.pause();
        if (mounted) setState(() => _playingId = null);
        return;
      }
      final url = await RecordingCloudService().createPlaybackUrl(row['audio_path'] as String);
      await _player.setUrl(url);
      if (mounted) setState(() => _playingId = id);
      await _player.play();
      if (mounted) setState(() => _playingId = null);
    } catch (error) {
      if (mounted) setState(() => _playingId = null);
      _message('Could not play cloud recording: $error');
    }
  }

  Future<void> _deleteCloudDraft(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete cloud recording?'),
        content: Text('Delete “${row['title'] ?? 'My recording'}” from your account?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (_playingId == 'cloud:${row['id']}') {
        await _player.stop();
        _playingId = null;
      }
      await RecordingCloudService().deleteRecording(row);
      await _loadDrafts();
      _message('Cloud recording deleted.');
    } catch (error) {
      _message('Could not delete cloud recording: $error');
    }
  }

  Widget _cloudDraftTile(Map<String, dynamic> row) {
    final id = 'cloud:${row['id']}';
    final seconds = row['duration_seconds'] as int? ?? 0;
    final duration = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final created = DateTime.tryParse(row['created_at'] as String? ?? '');
    return _draftCard(
      title: row['title'] as String? ?? 'My recording',
      subtitle: 'Cloud • $duration',
      date: created == null ? 'Saved to your account' : _dateLabel(created),
      playing: _playingId == id,
      onPlay: () => _toggleCloudPlayback(row),
      onDelete: () => _deleteCloudDraft(row),
    );
  }

  Widget _localDraftTile(LocalRecordingDraft draft) => _draftCard(
    title: draft.songName,
    subtitle: '${draft.artistName} • ${draft.duration}',
    date: _dateLabel(draft.createdAt),
    playing: _playingId == draft.id,
    onPlay: () => _togglePlayback(draft),
    onDelete: () => _deleteDraft(draft),
  );

  Widget _draftCard({
    required String title,
    required String subtitle,
    required String date,
    required bool playing,
    required VoidCallback onPlay,
    required VoidCallback onDelete,
  }) {
    const muted = Color(0xFF9A9AAC);
    const panel = Color(0xFF1B1B27);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
      child: Row(children: [
        Container(
          width: 46, height: 46,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFF4D85), Color(0xFFFF8A5B)])),
          child: const Icon(Icons.music_note_rounded, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 3),
          Text(date, style: const TextStyle(color: muted, fontSize: 9)),
        ])),
        IconButton(tooltip: playing ? 'Pause' : 'Play', onPressed: onPlay,
          icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill, color: const Color(0xFFFF79A7), size: 30)),
        IconButton(tooltip: 'Delete', onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded, color: muted)),
      ]),
    );
  }

  Future<void> _deleteDraft(LocalRecordingDraft draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete draft?'),
        content: Text('Delete the recording for “${draft.songName}”?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (_playingId == draft.id) {
        await _player.stop();
        _playingId = null;
      }
      await LocalRecordingDrafts.delete(draft.id);
      await _loadDrafts();
      _message('Draft deleted.');
    } catch (error) {
      _message('Could not delete draft: $error');
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF101018);
    const panel = Color(0xFF1B1B27);
    const muted = Color(0xFF9A9AAC);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: Colors.white,
        title: const Text('My Drafts', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _drafts.isEmpty && _cloudDrafts.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.library_music_outlined, color: muted, size: 52),
                    SizedBox(height: 12),
                    Text('No saved drafts yet', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    SizedBox(height: 5),
                    Text('Save a recording from Voice Editor to see it here.', style: TextStyle(color: muted, fontSize: 12)),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_cloudDrafts.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text('CLOUD RECORDINGS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
                      ),
                      for (final row in _cloudDrafts) ...[
                        _cloudDraftTile(row),
                        const SizedBox(height: 10),
                      ],
                    ],
                    if (_drafts.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(top: 8, bottom: 10),
                        child: Text('THIS DEVICE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
                      ),
                      for (final draft in _drafts) ...[
                        _localDraftTile(draft),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
    );
  }

  String _dateLabel(DateTime date) {
    if (date.millisecondsSinceEpoch == 0) return 'Saved recording';
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} • $hour:$minute';
  }
}
