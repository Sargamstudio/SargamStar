import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/audio_file_access.dart';
import 'services/audio_recording_service.dart';
import 'services/recording_cloud_service.dart';
import 'drafts_screen.dart';

/// Minimal post-recording destination: preview, local draft, or publish.
class SimpleSavePublishScreen extends StatefulWidget {
  const SimpleSavePublishScreen({
    super.key,
    required this.songName,
    required this.artistName,
    required this.duration,
    required this.recordingPath,
    required this.score,
    required this.grade,
  });

  final String songName;
  final String artistName;
  final String duration;
  final String recordingPath;
  final double score;
  final String grade;

  @override
  State<SimpleSavePublishScreen> createState() => _SimpleSavePublishScreenState();
}

class _SimpleSavePublishScreenState extends State<SimpleSavePublishScreen> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  bool _busy = false;
  bool _published = false;

  Future<void> _togglePreview() async {
    try {
      if (_playing) {
        await _player.pause();
        if (mounted) setState(() => _playing = false);
      } else {
        await playRecordingFile(_player, widget.recordingPath);
        if (!mounted) return;
        setState(() => _playing = true);
        unawaited(_player.play().whenComplete(() {
          if (mounted) setState(() => _playing = false);
        }));
      }
    } catch (error) {
      if (mounted) _message('Preview failed: $error');
    }
  }

  Future<void> _saveDraft() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await LocalRecordingDrafts.save(
        path: widget.recordingPath,
        songName: widget.songName,
        artistName: widget.artistName,
        duration: widget.duration,
      );
      if (mounted) {
        _message('Recording saved to drafts on this phone.');
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const DraftsScreen(),
        ));
      }
    } catch (error) {
      if (mounted) _message('Draft save failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    if (_busy || _published) return;
    final controller = TextEditingController(text: 'Singing ${widget.songName} on SargamStar!');
    final caption = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B27),
        title: const Text('Publish to Moment', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          maxLength: 500,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'Write a caption'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Publish')),
        ],
      ),
    );
    controller.dispose();
    if (caption == null || caption.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final recording = await RecordingCloudService().publish(
        localPath: widget.recordingPath,
        title: widget.songName,
        duration: widget.duration,
      );
      final user = Supabase.instance.client.auth.currentUser;
      await RecordingCloudService().publishAsMoment(
        recordingId: recording['id'] as String,
        caption: caption,
        authorName: user?.userMetadata?['display_name'] as String?
          ?? user?.email?.split('@').first ?? 'Singer',
        score: widget.score.round(),
      );
      if (mounted) {
        setState(() => _published = true);
        _message('Moment published successfully.');
      }
    } catch (error) {
      if (mounted) _message('Publish failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  void dispose() {
    _player.dispose();
    // Release the app-owned browser Blob URL only after preview/publish screen exits.
    if (widget.recordingPath.startsWith('blob:')) {
      unawaited(deleteRecordingFile(widget.recordingPath));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101018),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101018),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Recording Preview', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1B27),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x55FF4D83)),
            ),
            child: Column(children: [
              const Icon(Icons.music_note_rounded, color: Color(0xFFFF79A7), size: 42),
              const SizedBox(height: 12),
              Text(widget.songName, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
              Text('${widget.artistName} • ${widget.duration}',
                style: const TextStyle(color: Colors.white60, fontSize: 11)),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _togglePreview,
                icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(_playing ? 'Pause Preview' : 'Play Preview'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4D83),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _busy ? null : _saveDraft,
            icon: const Icon(Icons.save_alt_rounded),
            label: const Text('Save to Drafts'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white30), minimumSize: const Size(0, 48)),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy || _published ? null : _publish,
            icon: _busy ? const SizedBox(width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.publish_rounded),
            label: Text(_published ? 'Published' : 'Publish'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF4D83),
              foregroundColor: Colors.white, minimumSize: const Size(0, 50)),
          ),
          const Spacer(),
        ]),
      )),
    );
  }
}
