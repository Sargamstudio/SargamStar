import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/song_upload_service.dart';
import 'services/auto_lyrics_sync_service.dart';
import 'models/vocal_sync_line.dart';
import 'widgets/line_by_line_sync_generator.dart';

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
  Uint8List? _audioBytes;
  String? _audioName;
  Uint8List? _originalAudioBytes;
  String? _originalAudioName;
  int? _durationSeconds;
  String _category = 'Hindi';
  bool _busy = false;
  List<VocalSyncLine> _vocalSyncLines = const [];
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

  Future<void> _pickOriginalAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['mp3', 'm4a'], withData: true);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty || file.size > 100 * 1024 * 1024) { _notice('Original vocal file must be readable and under 100 MB.'); return; }
    if (!mounted) return;
    setState(() { _originalAudioBytes = bytes; _originalAudioName = file.name; });
  }

  Future<void> _pickAudio() async {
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

  Future<void> _openVocalSyncEditor() async {
    final lyrics = _lyrics.text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (lyrics.trim().isEmpty || _audioBytes == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .82,
        child: LineByLineSyncGenerator(
          player: _player,
          lyrics: lyrics,
          onSave: (lines) {
            setState(() => _vocalSyncLines = lines);
            Navigator.of(sheetContext).pop();
            _notice('Exact vocal timings saved. They will be stored with this song.');
          },
        ),
      ),
    );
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
        lyrics: _lyrics.text,
        vocalSyncLines: _vocalSyncLines,
        originalAudioBytes: _originalAudioBytes,
        originalAudioFileName: _originalAudioName,
        coverBytes: _coverBytes,
        coverFileName: _coverName,
        onStage: (stage) { if (mounted) setState(() => _stage = stage); },
      );
      if (!mounted) return;
      final rawLyrics = _lyrics.text.replaceAll('\\r\\n', '\\n').replaceAll('\\r', '\\n').trim();
      final generatedLrc = AutoLyricsSyncService().generateLrc(
        rawLyrics, Duration(seconds: _durationSeconds!));
      if (rawLyrics.isEmpty) {
        await _service.completeSync(songId: result.songId, lrc: '', offsetSeconds: 0);
        if (!mounted) return;
        _notice('Song published to Songbook.');
        Navigator.of(context).pop(result.songId);
        return;
      }
      var offset = 0.0;
      final publish = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Verify Lyrics Sync'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Estimated line timing is ready. Preview it and adjust the offset before publishing. This is a pacing estimate, not automatic vocal-source separation.'),
                const SizedBox(height: 12),
                Text('Fine-tune: ${offset >= 0 ? '+' : ''}${offset.toStringAsFixed(1)}s',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: _pink)),
                Slider(
                  value: offset, min: -2, max: 2, divisions: 40,
                  activeColor: _pink,
                  onChanged: (value) => setDialogState(() => offset = value),
                ),
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFF5F3F7), borderRadius: BorderRadius.circular(10)),
                  child: SingleChildScrollView(child: Text(
                    generatedLrc.split('\\n').take(6).join('\\n'),
                    style: const TextStyle(fontSize: 12, height: 1.6))),
                ),
              ]),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Save Lyrics for Later'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: FilledButton.styleFrom(backgroundColor: _pink),
                child: const Text('Verify & Publish'),
              ),
            ],
          ),
        ),
      );
      if (publish == true) {
        await _service.completeSync(
          songId: result.songId, lrc: generatedLrc, offsetSeconds: offset);
        if (!mounted) return;
        _notice('Lyrics sync verified. Song is now visible in Songbook.');
        Navigator.of(context).pop(result.songId);
      } else {
        if (!mounted) return;
        _notice('Song uploaded and is available in the Songbook. Lyrics can be synced later.');
        Navigator.of(context).pop(result.songId);
      }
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
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickOriginalAudio,
            icon: const Icon(Icons.mic_rounded),
            label: Text(_originalAudioName ?? 'Optional: Original Vocal Track (MP3 / M4A)'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: _pink),
          ),
          if (_originalAudioName != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text('AI alignment source: $_originalAudioName', style: const TextStyle(fontSize: 11, color: Colors.black54))),
          const SizedBox(height: 12),
          TextField(
            controller: _lyrics,
            minLines: 4,
            maxLines: 8,
            decoration: _decoration('Plain Lyrics (Optional)').copyWith(hintText: 'Paste normal lyrics here. No timestamps needed — AI will align them to the original vocal after upload.'),
          ),
          const SizedBox(height: 8),
          if (_audioBytes != null && _lyrics.text.trim().isNotEmpty)
            OutlinedButton.icon(
              onPressed: _busy ? null : _openVocalSyncEditor,
              icon: const Icon(Icons.graphic_eq_rounded),
              label: Text(_vocalSyncLines.isEmpty
                ? 'Mark exact vocal line timings (optional)'
                : 'Edit synced lyric line timings'),
              style: OutlinedButton.styleFrom(foregroundColor: _pink),
            ),
          const Text('Plain lyrics alignment is queued automatically. Exact pitch maps require the Original Vocal track; without it, the worker can only analyze the supplied audio and may reject unreliable results.', style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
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
