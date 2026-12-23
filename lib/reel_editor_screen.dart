import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

import 'new_reel_publish_screen.dart';

const _editorBg = Color(0xFF0D0D12);
const _editorAccent = Color(0xFF3478F6);

class ReelTextOverlay {
  ReelTextOverlay({required this.text, required this.color, this.x = .5, this.y = .5});
  final String text;
  final Color color;
  double x;
  double y;

  Map<String, dynamic> toJson() => {
    'text': text,
    'color': color.toARGB32(),
    'x': x,
    'y': y,
  };
}

class ReelEditorScreen extends StatefulWidget {
  const ReelEditorScreen({super.key, required this.video, required this.videoBytes});
  final XFile video;
  final Uint8List videoBytes;

  @override
  State<ReelEditorScreen> createState() => _ReelEditorScreenState();
}

class _ReelEditorScreenState extends State<ReelEditorScreen> {
  VideoPlayerController? _video;
  final AudioRecorder _recorder = AudioRecorder();
  AudioPlayer? _audioPreview;
  final List<ReelTextOverlay> _texts = [];
  final List<String> _stickers = [];
  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _subtitleController = TextEditingController();
  Uint8List? _audioBytes;
  String? _audioName;
  Uint8List? _voiceBytes;
  String? _voiceName;
  bool _ready = false;
  bool _recording = false;
  int _tool = 0;
  double _trimStart = 0;
  double _trimEnd = 1;
  double _audioVolume = 1;
  String _effect = 'Original';

  static const _tools = ['Audio', 'Text', 'Voice', 'Captions', 'Stickers'];

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  String _videoMimeType() {
    final name = widget.video.name.toLowerCase();
    if (name.endsWith('.webm')) return 'video/webm';
    if (name.endsWith('.mov')) return 'video/quicktime';
    if (name.endsWith('.m4v')) return 'video/x-m4v';
    if (name.endsWith('.ogv')) return 'video/ogg';
    return 'video/mp4';
  }

  Future<void> _initVideo() async {
    // On web, picker blob URLs can expire between selection and preview.
    // Use the byte snapshot captured by ReelsScreen instead.
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(
            Uri.dataFromBytes(widget.videoBytes, mimeType: _videoMimeType()),
          )
        : VideoPlayerController.file(File(widget.video.path));
    _video = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _trimEnd = controller.value.duration.inMilliseconds.toDouble();
      });
    } catch (error) {
      if (mounted) _toast('Video preview error: $error');
    }
  }

  void _toast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  ColorFilter _filterFor(String name) {
    switch (name) {
      case 'Warm':
        return const ColorFilter.matrix([1.12,0,0,0,8, 0,1.02,0,0,2, 0,0,.88,0,0, 0,0,0,1,0]);
      case 'Cool':
        return const ColorFilter.matrix([.92,0,0,0,0, 0,1.02,0,0,2, 0,0,1.15,0,8, 0,0,0,1,0]);
      case 'Mono':
        return const ColorFilter.matrix([.2126,.7152,.0722,0,0, .2126,.7152,.0722,0,0, .2126,.7152,.0722,0,0, 0,0,0,1,0]);
      case 'Dream':
        return const ColorFilter.matrix([1.08,.04,.02,0,8, .02,1.04,.04,0,5, .05,.04,1.12,0,10, 0,0,0,1,0]);
      case 'Vintage':
        return const ColorFilter.matrix([.90,.10,.02,0,8, .05,.86,.06,0,5, .02,.08,.72,0,0, 0,0,0,1,0]);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
  }

  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, withData: true);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    if (file.bytes == null) {
      _toast('Audio file could not be read. Please choose another file.');
      return;
    }
    setState(() {
      _audioBytes = file.bytes;
      _audioName = file.name;
    });
    if (file.path != null) {
      try {
        _audioPreview ??= AudioPlayer();
        await _audioPreview!.setFilePath(file.path!);
        await _audioPreview!.setVolume(_audioVolume);
        await _audioPreview!.play();
      } catch (error) {
        _toast('Track selected; preview unavailable: $error');
      }
    }
  }

  Future<void> _addText() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF20202A),
        title: const Text('Add text', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'Type something', hintStyle: TextStyle(color: Colors.white54)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty) return;
    setState(() => _texts.add(ReelTextOverlay(text: value, color: Colors.white)));
  }

  Future<void> _addCaption() async {
    final controller = TextEditingController(text: _subtitleController.text);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF20202A),
        title: const Text('Caption / subtitle', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'Enter your lyrics or subtitle', hintStyle: TextStyle(color: Colors.white54)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (value != null) setState(() => _subtitleController.text = value);
  }

  Future<void> _toggleVoiceRecording() async {
    if (kIsWeb) {
      _toast('Voice recording is available in the Android app.');
      return;
    }
    if (_recording) {
      final path = await _recorder.stop();
      if (path != null) {
        final bytes = await File(path).readAsBytes();
        setState(() {
          _voiceBytes = bytes;
          _voiceName = p.basename(path);
          _recording = false;
        });
      } else {
        setState(() => _recording = false);
      }
      return;
    }
    if (!await _recorder.hasPermission()) {
      _toast('Microphone permission is required for voiceover.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final path = p.join(dir.path, 'sargam_voiceover_${DateTime.now().millisecondsSinceEpoch}.m4a');
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    setState(() => _recording = true);
  }

  Future<void> _trim() async {
    final duration = _video?.value.duration.inMilliseconds.toDouble() ?? 0;
    if (duration <= 0) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF20202A),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select clip range', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              RangeSlider(
                min: 0,
                max: duration,
                values: RangeValues(_trimStart.clamp(0, duration).toDouble(), _trimEnd.clamp(0, duration).toDouble()),
                onChanged: (range) => setSheet(() {
                  _trimStart = range.start;
                  _trimEnd = range.end;
                }),
              ),
              Text('${(_trimStart / 1000).toStringAsFixed(1)}s — ${(_trimEnd / 1000).toStringAsFixed(1)}s',
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () {
                    _video?.seekTo(Duration(milliseconds: _trimStart.round()));
                    Navigator.pop(context);
                    setState(() {});
                  },
                  child: const Text('Apply range'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _next() async {
    final video = _video;
    if (video == null || !_ready) {
      _toast('Please wait for the video preview.');
      return;
    }
    await video.pause();
    final data = ReelEditorData(
      video: widget.video,
      videoBytes: widget.videoBytes,
      audioBytes: _audioBytes,
      audioName: _audioName,
      voiceBytes: _voiceBytes,
      voiceName: _voiceName,
      overlays: _texts.map((e) => e.toJson()).toList(),
      stickers: List<String>.from(_stickers),
      subtitle: _subtitleController.text.trim(),
      effect: _effect,
      trimStartMs: _trimStart.round(),
      trimEndMs: _trimEnd.round(),
      audioVolume: _audioVolume,
    );
    final posted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => NewReelPublishScreen(editorData: data)),
    );
    if (posted == true && mounted) Navigator.pop(context, true);
    if (mounted && posted != true) _video?.play();
  }

  Widget _toolPanel() {
    switch (_tool) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Choose an audio file', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
            TextButton(onPressed: _pickAudio, child: const Text('Browse')),
          ]),
          Text(_audioName ?? 'No track selected', style: const TextStyle(color: Colors.white70)),
          Row(children: [
            const Text('Volume', style: TextStyle(color: Colors.white70)),
            Expanded(child: Slider(value: _audioVolume, onChanged: (v) { setState(() => _audioVolume = v); _audioPreview?.setVolume(v); })),
            Text('${(_audioVolume * 100).round()}%', style: const TextStyle(color: Colors.white70)),
          ]),
        ]);
      case 1:
        return Row(children: [
          Expanded(child: Text(_texts.isEmpty ? 'Add text to your video' : '${_texts.length} text overlay(s) — drag them on the preview', style: const TextStyle(color: Colors.white70))),
          IconButton(onPressed: _addText, icon: const Icon(Icons.add_circle, color: Colors.white)),
        ]);
      case 2:
        return Row(children: [
          Expanded(child: Text(_recording ? 'Recording voiceover…' : (_voiceName ?? 'Record your voice over the video'), style: const TextStyle(color: Colors.white70))),
          IconButton(onPressed: _toggleVoiceRecording, icon: Icon(_recording ? Icons.stop_circle : Icons.mic, color: _recording ? Colors.redAccent : Colors.white, size: 30)),
        ]);
      case 3:
        return Row(children: [
          Expanded(child: Text(_subtitleController.text.isEmpty ? 'Add lyrics or subtitles' : _subtitleController.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70))),
          IconButton(onPressed: _addCaption, icon: const Icon(Icons.subtitles, color: Colors.white)),
        ]);
      default:
        return Wrap(
          spacing: 8,
          children: ['✨', '❤️', '🎤', '🎶', '🌟', '🔥', '💫']
              .map((emoji) => ActionChip(
                    label: Text(emoji, style: const TextStyle(fontSize: 20)),
                    onPressed: () => setState(() => _stickers.add(emoji)),
                  ))
              .toList(),
        );
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    _subtitleController.dispose();
    _video?.dispose();
    _audioPreview?.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: _editorBg,
      appBar: AppBar(
        backgroundColor: _editorBg,
        foregroundColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: const Text('Edit reel', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Column(children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(fit: StackFit.expand, children: [
                  if (_ready && _video != null)
                    GestureDetector(
                      onTap: () => setState(() => _video!.value.isPlaying ? _video!.pause() : _video!.play()),
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _video!.value.size.width,
                          height: _video!.value.size.height,
                          child: ColorFiltered(
                            colorFilter: _filterFor(_effect),
                            child: VideoPlayer(_video!),
                          ),
                        ),
                      ),
                    )
                  else
                    const Center(child: CircularProgressIndicator(color: _editorAccent)),
                  ..._texts.map((overlay) => Positioned(
                    left: (overlay.x * size.width).clamp(0, size.width - 120),
                    top: (overlay.y * size.height).clamp(0, size.height - 70),
                    child: GestureDetector(
                      onPanUpdate: (details) => setState(() {
                        overlay.x = (overlay.x + details.delta.dx / size.width).clamp(0, 1).toDouble();
                        overlay.y = (overlay.y + details.delta.dy / size.height).clamp(0, 1).toDouble();
                      }),
                      onLongPress: () => setState(() => _texts.remove(overlay)),
                      child: Text(overlay.text, style: TextStyle(color: overlay.color, fontSize: 22, fontWeight: FontWeight.bold, shadows: const [Shadow(color: Colors.black, blurRadius: 5)])),
                    ),
                  )),
                  ..._stickers.asMap().entries.map((entry) => Positioned(
                    right: 12,
                    top: 18.0 + entry.key * 42,
                    child: Text(entry.value, style: const TextStyle(fontSize: 30)),
                  )),
                  if (_subtitleController.text.isNotEmpty)
                    Positioned(left: 12, right: 12, bottom: 24, child: Text(_subtitleController.text,
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold, backgroundColor: Colors.black54))),
                ]),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: ['Original', 'Warm', 'Cool', 'Mono', 'Dream', 'Vintage']
                .map((name) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(name),
                        selected: _effect == name,
                        onSelected: (_) => setState(() => _effect = name),
                        selectedColor: _editorAccent,
                        backgroundColor: const Color(0xFF252530),
                        labelStyle: TextStyle(color: _effect == name ? Colors.white : Colors.white70),
                      ),
                    ))
                .toList(),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          decoration: const BoxDecoration(color: Color(0xFF17171F), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 10),
            Row(children: List.generate(_tools.length, (i) => Expanded(child: InkWell(
              onTap: () => setState(() => _tool = i),
              child: Column(children: [
                Icon([Icons.music_note, Icons.text_fields, Icons.mic, Icons.closed_caption, Icons.emoji_emotions][i], color: _tool == i ? _editorAccent : Colors.white70),
                const SizedBox(height: 4),
                Text(_tools[i], style: TextStyle(color: _tool == i ? _editorAccent : Colors.white70, fontSize: 11, fontWeight: _tool == i ? FontWeight.bold : FontWeight.normal)),
              ]),
            )))),
            const SizedBox(height: 10),
            SizedBox(height: 88, child: SingleChildScrollView(child: _toolPanel())),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: _trim,
                icon: const Icon(Icons.content_cut),
                label: const Text('Edit video'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), padding: const EdgeInsets.symmetric(vertical: 13)),
              )),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(backgroundColor: _editorAccent, padding: const EdgeInsets.symmetric(vertical: 13)),
                child: const Text('Next →', style: TextStyle(fontWeight: FontWeight.bold)),
              )),
            ]),
          ]),
        ),
      ]),
    );
  }
}
