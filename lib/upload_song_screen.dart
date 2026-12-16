import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/song_upload_service.dart';

class UploadSongScreen extends StatefulWidget {
  const UploadSongScreen({super.key});
  @override
  State<UploadSongScreen> createState() => _UploadSongScreenState();
}

class _UploadSongScreenState extends State<UploadSongScreen> {
  static const _pink = Color(0xFFFF557F);
  final _title = TextEditingController();
  final _singer = TextEditingController();
  final _lyrics = TextEditingController();
  final _player = AudioPlayer();
  final _service = SongUploadService();
  Uint8List? _coverBytes;
  String? _coverName;
  Uint8List? _audioBytes;\n  String? _audioName;\n  Uint8List? _originalAudioBytes;\n  String? _originalAudioName;\n  int? _durationSeconds;
  String _category = 'Hindi';
  bool _busy = false;
  String _stage = '';
  final _categories = const ['Hindi', 'Bollywood', 'Punjabi', 'Regional Indian', 'Freestyle / Instrumental', 'Other'];

  String get _uploaderName {
    final user = Supabase.instance.client.auth.currentUser;
    final meta = user?.userMetadata ?? const <String, dynamic>{};
    return (meta['display_name'] ?? meta['full_name'] ?? meta['name'] ??
        user?.email?.split('@').first ?? 'Sargam Singer').toString();
  }

  @override
  void dispose() {
    _title.dispose();
    _singer.dispose();
    _lyrics.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 86, maxWidth: 1200);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() { _coverBytes = bytes; _coverName = file.name; });
  }

  Future<void> _pickOriginalAudio() async {\n    final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['mp3', 'm4a'], withData: true);\n    if (result == null || result.files.isEmpty) return;\n    final file = result.files.single;\n    final bytes = file.bytes;\n    if (bytes == null || bytes.isEmpty || file.size > 100 * 1024 * 1024) { _notice('Original vocal file must be readable and under 100 MB.'); return; }\n    if (!mounted) return;\n    setState(() { _originalAudioBytes = bytes; _originalAudioName = file.name; });\n  }\n\n  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'm4a'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      _notice('Audio file could not be read. Please choose it again.');
      return;
    }
    if (file.size > 100 * 1024 * 1024) {
      _notice('Audio file must be smaller than 100 MB.');
      return;
    }
    try {
      await _player.stop();
      // On Android/iOS, play the picked file directly. A data: URI can be
      // rejected by ExoPlayer and leaves just_audio without duration metadata.
      // On web, file_picker provides bytes but no local filesystem path.
      final Duration? loadedDuration;
      if (kIsWeb && file.path != null && file.path!.isNotEmpty) {
        // file_picker may return a browser blob URL. Treat it as a URL,
        // not a filesystem path; decode any percent-encoded scheme first.
        final rawPath = file.path!;
        final blobUrl = rawPath.startsWith('blob%3A')
            ? Uri.decodeComponent(rawPath)
            : rawPath;
        loadedDuration = await _player.setAudioSource(
          AudioSource.uri(Uri.parse(blobUrl)),
        );
      } else if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
        loadedDuration = await _player.setFilePath(file.path!);
      } else {
        loadedDuration = await _player.setAudioSource(AudioSource.uri(
          Uri.dataFromBytes(
            bytes,
            mimeType: file.extension?.toLowerCase() == 'mp3'
                ? 'audio/mpeg'
                : 'audio/mp4',
          ),
        ));
      }
      final duration = loadedDuration ?? _player.duration;
      if (duration == null || duration.inSeconds < 1) {
        throw StateError('Audio duration could not be read. Please choose a valid MP3 or M4A file.');
      }
      if (!mounted) return;
      setState(() {
        _audioBytes = bytes;
        _audioName = file.name;
        _durationSeconds = duration.inSeconds;
      });
    } catch (e) {
      _notice('Audio preview could not be opened: $e');
    }
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _upload() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) { _notice('Upload karne ke liye pehle sign in karein.'); return; }
    if (_title.text.trim().isEmpty || _singer.text.trim().isEmpty || _audioBytes == null || _audioName == null || _durationSeconds == null) {
      _notice('Song title, singer name aur audio file select karein.');
      return;
    }
    setState(() { _busy = true; _stage = 'Preparing upload…'; });
    try {
      await _player.stop();
      final result = await _service.upload(
        title: _title.text,
        singer: _singer.text,
        category: _category,
        audioBytes: _audioBytes!,
        audioFileName: _audioName!,
        durationSeconds: _durationSeconds!,
        uploaderName: _uploaderName,
        lyrics: _lyrics.text,\n        originalAudioBytes: _originalAudioBytes,\n        originalAudioFileName: _originalAudioName,\n        coverBytes: _coverBytes,
        coverFileName: _coverName,
        onStage: (stage) { if (mounted) setState(() => _stage = stage); },
      );
      if (!mounted) return;
      _notice('Song uploaded successfully! Sing Tab aur Party Room mein live dikhna chahiye.');
      Navigator.of(context).pop(result.songId);
    } catch (e) {
      _notice('Upload failed: $e');
    } finally {
      if (mounted) setState(() { _busy = false; _stage = ''; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final userId = user?.id ?? 'Not signed in';
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(title: const Text('Upload Song', style: TextStyle(fontWeight: FontWeight.w900))),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: InkWell(
            onTap: _busy ? null : _pickCover,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 116, height: 116,
              decoration: BoxDecoration(color: const Color(0xFFFFE7EE), borderRadius: BorderRadius.circular(18)),
              clipBehavior: Clip.antiAlias,
              child: _coverBytes == null
                  ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.music_note_rounded, size: 42, color: _pink),
                      SizedBox(height: 4), Text('Add Cover', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    ])
                  : Image.memory(_coverBytes!, fit: BoxFit.cover),
            ),
          )),
          const SizedBox(height: 20),
          _field('Song Title', _title, hint: 'Enter song name'),
          const SizedBox(height: 12),
          _field('Singer Name', _singer, hint: 'Enter singer / artist name'),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _category,
            decoration: _decoration('Category / Language'),
            items: _categories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: _busy ? null : (v) { if (v != null) setState(() => _category = v); },
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickAudio,
            icon: const Icon(Icons.audio_file_rounded),
            label: Text(_audioName ?? 'Choose MP3 / M4A audio'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), foregroundColor: _pink),
          ),
          if (_audioBytes != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text(_audioName!, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('${_durationSeconds ?? 0}s', style: const TextStyle(color: Colors.black54)),
            ]),
          ],
          const SizedBox(height: 10),\n          OutlinedButton.icon(\n            onPressed: _busy ? null : _pickOriginalAudio,\n            icon: const Icon(Icons.mic_rounded),\n            label: Text(_originalAudioName ?? 'Optional: Original Vocal Track (MP3 / M4A)'),\n            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: _pink),\n          ),\n          if (_originalAudioName != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text('AI alignment source: $_originalAudioName', style: const TextStyle(fontSize: 11, color: Colors.black54))),\n          const SizedBox(height: 12),\n          TextField(\n            controller: _lyrics,
            minLines: 4,
            maxLines: 8,
            decoration: _decoration('Plain Lyrics (Optional)').copyWith(hintText: 'Paste normal lyrics here. No timestamps needed — AI will align them to the original vocal after upload.'),
          ),
          const SizedBox(height: 8),\n          const Text('Plain lyrics alignment is queued automatically. Exact pitch maps require the Original Vocal track; without it, the worker can only analyze the supplied audio and may reject unreliable results.', style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4)),\n          const SizedBox(height: 14),\n          Container(\n            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.account_circle_outlined, color: _pink),
              const SizedBox(width: 8),
              Expanded(child: Text('Uploading as: $_uploaderName\nID: $userId',
                style: const TextStyle(fontSize: 12, height: 1.5, fontWeight: FontWeight.w600))),
            ]),
          ),
          const SizedBox(height: 18),
          if (_busy) ...[
            const LinearProgressIndicator(minHeight: 4, color: _pink),
            const SizedBox(height: 8),
            Text(_stage, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 12)),
            const SizedBox(height: 8),
          ],
          FilledButton.icon(
            onPressed: _busy ? null : _upload,
            icon: const Icon(Icons.cloud_upload_rounded),
            label: Text(_busy ? 'Uploading…' : 'Upload Song'),
            style: FilledButton.styleFrom(backgroundColor: _pink, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52)),
          ),
        ],
      )),
    );
  }

  Widget _field(String label, TextEditingController controller, {required String hint}) =>
      TextField(controller: controller, textCapitalization: TextCapitalization.sentences,
        decoration: _decoration(label).copyWith(hintText: hint));

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label, filled: true, fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
  );
}
