import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

class ReelEditorData {
  const ReelEditorData({
    required this.video,
    required this.videoBytes,
    required this.overlays,
    required this.stickers,
    required this.subtitle,
    required this.effect,
    required this.trimStartMs,
    required this.trimEndMs,
    required this.audioVolume,
    this.audioBytes,
    this.audioName,
    this.voiceBytes,
    this.voiceName,
  });

  final XFile video;
  final Uint8List videoBytes;
  final Uint8List? audioBytes;
  final String? audioName;
  final Uint8List? voiceBytes;
  final String? voiceName;
  final List<Map<String, dynamic>> overlays;
  final List<String> stickers;
  final String subtitle;
  final String effect;
  final int trimStartMs;
  final int trimEndMs;
  final double audioVolume;
}

class NewReelPublishScreen extends StatefulWidget {
  const NewReelPublishScreen({super.key, required this.editorData});
  final ReelEditorData editorData;

  @override
  State<NewReelPublishScreen> createState() => _NewReelPublishScreenState();
}

class _NewReelPublishScreenState extends State<NewReelPublishScreen> {
  final _db = Supabase.instance.client;
  final _caption = TextEditingController();
  final _location = TextEditingController();
  final _link = TextEditingController();
  VideoPlayerController? _preview;
  XFile? _cover;
  Uint8List? _coverBytes;
  bool _ready = false;
  bool _busy = false;
  String _stage = '';
  List<Map<String, dynamic>> _tagged = [];
  Map<String, dynamic>? _poll;
  Map<String, dynamic>? _product;
  Map<String, dynamic>? _giftGoal;
  String? _prompt;

  @override
  void initState() {
    super.initState();
    _initPreview();
  }

  String _previewMimeType(XFile file) {
    final name = file.name.toLowerCase();
    if (name.endsWith('.webm')) return 'video/webm';
    if (name.endsWith('.mov')) return 'video/quicktime';
    if (name.endsWith('.m4v')) return 'video/x-m4v';
    if (name.endsWith('.ogv')) return 'video/ogg';
    return 'video/mp4';
  }

  Future<void> _initPreview() async {
    final file = widget.editorData.video;
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(
            Uri.dataFromBytes(
              widget.editorData.videoBytes,
              mimeType: _previewMimeType(file),
            ),
          )
        : VideoPlayerController.file(File(file.path));
    _preview = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted) setState(() => _ready = true);
    } catch (error) {
      if (mounted) _toast('Preview unavailable: $error');
    }
  }

  void _toast(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _editCover() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (image != null) {
      final bytes = await image.readAsBytes();
      if (mounted) setState(() { _cover = image; _coverBytes = bytes; });
    }
  }

  Future<void> _quickInsert(String value) async {
    final current = _caption.text;
    final spacer = current.isEmpty || current.endsWith(' ') ? '' : ' ';
    _caption.text = '$current$spacer$value ';
    _caption.selection = TextSelection.collapsed(offset: _caption.text.length);
  }

  Future<void> _tagPeople() async {
    final search = TextEditingController();
    List<Map<String, dynamic>> results = [];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.viewInsetsOf(sheetContext).bottom + 16),
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * .65,
              child: Column(children: [
                const Text('Tag people', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(
                  controller: search,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search username'),
                  onChanged: (value) async {
                    if (value.trim().isEmpty) {
                      setSheet(() => results = []);
                      return;
                    }
                    try {
                      final data = await _db.from('profiles')
                          .select('id,username,display_name,avatar_url')
                          .or('username.ilike.%${value.trim()}%,display_name.ilike.%${value.trim()}%')
                          .limit(20);
                      setSheet(() => results = (data as List).map((e) => Map<String, dynamic>.from(e)).toList());
                    } catch (error) {
                      _toast('People search failed: $error');
                    }
                  },
                ),
                const SizedBox(height: 8),
                Expanded(child: ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final person = results[index];
                    final selected = _tagged.any((e) => e['id'] == person['id']);
                    final avatar = (person['avatar_url'] ?? '').toString();
                    return ListTile(
                      leading: CircleAvatar(backgroundImage: avatar.isEmpty ? null : NetworkImage(avatar), child: avatar.isEmpty ? const Icon(Icons.person) : null),
                      title: Text((person['display_name'] ?? person['username'] ?? 'Singer').toString()),
                      subtitle: Text('@${person['username'] ?? ''}'),
                      trailing: Icon(selected ? Icons.check_circle : Icons.add_circle_outline, color: selected ? Colors.green : Colors.black54),
                      onTap: () => setSheet(() {
                        if (selected) {
                          _tagged.removeWhere((e) => e['id'] == person['id']);
                        } else {
                          _tagged.add(person);
                        }
                      }),
                    );
                  },
                )),
                Align(alignment: Alignment.centerRight, child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text('Done (${_tagged.length})'),
                )),
              ]),
            ),
          ),
        ),
      ),
    );
    search.dispose();
    if (mounted) setState(() {});
  }

  Future<void> _addPoll() async {
    final question = TextEditingController();
    final first = TextEditingController();
    final second = TextEditingController();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create poll'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: question, decoration: const InputDecoration(labelText: 'Question')),
          TextField(controller: first, decoration: const InputDecoration(labelText: 'Option 1')),
          TextField(controller: second, decoration: const InputDecoration(labelText: 'Option 2')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (question.text.trim().isEmpty || first.text.trim().isEmpty || second.text.trim().isEmpty) return;
            Navigator.pop(context, {'question': question.text.trim(), 'options': [first.text.trim(), second.text.trim()]});
          }, child: const Text('Save')),
        ],
      ),
    );
    question.dispose(); first.dispose(); second.dispose();
    if (result != null) setState(() => _poll = result);
  }

  Future<void> _addPrompt() async {
    final controller = TextEditingController(text: _prompt ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a prompt'),
        content: TextField(controller: controller, maxLength: 140, decoration: const InputDecoration(hintText: 'Ask your viewers a question')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (value != null) setState(() => _prompt = value);
  }

  Future<void> _addProductOrGoal() async {
    final product = TextEditingController(text: (_product?['name'] ?? '').toString());
    final goal = TextEditingController(text: (_giftGoal?['coins'] ?? '').toString());
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Product / gift goal'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: product, decoration: const InputDecoration(labelText: 'Product or item name')),
          TextField(controller: goal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gift goal in coins')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, {
            'product': product.text.trim(),
            'goal': int.tryParse(goal.text.trim()) ?? 0,
          }), child: const Text('Save')),
        ],
      ),
    );
    product.dispose(); goal.dispose();
    if (result != null) {
      setState(() {
        _product = result['product'].toString().isEmpty ? null : {'name': result['product']};
        _giftGoal = (result['goal'] as int) > 0 ? {'coins': result['goal']} : null;
      });
    }
  }

  String _extension(String name, String fallback) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return fallback;
    final ext = name.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{2,8}$').hasMatch(ext) ? ext : fallback;
  }

  String _videoMime(String ext) {
    switch (ext) {
      case 'mov': return 'video/quicktime';
      case 'webm': return 'video/webm';
      case 'mkv': return 'video/x-matroska';
      case 'avi': return 'video/x-msvideo';
      case '3gp': return 'video/3gpp';
      case 'm4v': return 'video/x-m4v';
      default: return 'application/octet-stream';
    }
  }

  Future<String> _uploadBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {
    await _db.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return _db.storage.from(bucket).getPublicUrl(path);
  }

  Future<Map<String, String?>> _uploadAssets() async {
    final user = _db.auth.currentUser!;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final videoName = widget.editorData.video.name;
    final ext = _extension(videoName, 'mp4');
    final videoPath = '${user.id}/video/$stamp.$ext';
    setState(() => _stage = 'Uploading video…');
    final videoUrl = await _uploadBytes(
      bucket: 'reels_videos',
      path: videoPath,
      bytes: widget.editorData.videoBytes,
      contentType: _videoMime(ext),
    );

    String? coverPath;
    String? coverUrl;
    if (_cover != null) {
      setState(() => _stage = 'Uploading cover…');
      coverPath = '${user.id}/$stamp.jpg';
      coverUrl = await _uploadBytes(
        bucket: 'reel_covers',
        path: coverPath,
        bytes: await _cover!.readAsBytes(),
        contentType: 'image/jpeg',
      );
    }

    String? audioPath;
    String? audioUrl;
    if (widget.editorData.audioBytes != null) {
      setState(() => _stage = 'Uploading selected audio…');
      final audioExt = _extension(widget.editorData.audioName ?? 'track.m4a', 'm4a');
      audioPath = '${user.id}/audio/$stamp.$audioExt';
      audioUrl = await _uploadBytes(
        bucket: 'reels_videos',
        path: audioPath,
        bytes: widget.editorData.audioBytes!,
        contentType: audioExt == 'mp3' ? 'audio/mpeg' : 'audio/mp4',
      );
    }

    String? voicePath;
    if (widget.editorData.voiceBytes != null) {
      setState(() => _stage = 'Uploading voiceover…');
      voicePath = '${user.id}/voice/$stamp.m4a';
      await _uploadBytes(
        bucket: 'reels_videos',
        path: voicePath,
        bytes: widget.editorData.voiceBytes!,
        contentType: 'audio/mp4',
      );
    }
    return {
      'video_path': videoPath,
      'video_url': videoUrl,
      'cover_path': coverPath,
      'cover_url': coverUrl,
      'audio_path': audioPath,
      'audio_url': audioUrl,
      'voice_path': voicePath,
    };
  }

  Map<String, dynamic> _editorJson(String? voicePath) => {
    'overlays': widget.editorData.overlays,
    'stickers': widget.editorData.stickers,
    'subtitle': widget.editorData.subtitle,
    'effect': widget.editorData.effect,
    'trim_start_ms': widget.editorData.trimStartMs,
    'trim_end_ms': widget.editorData.trimEndMs,
    'audio_volume': widget.editorData.audioVolume,
    'audio_name': widget.editorData.audioName,
    'voice_name': widget.editorData.voiceName,
    'voice_path': voicePath,
  };

  Future<void> _saveDraft() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      _toast('Please login first.');
      return;
    }
    if (_busy) return;
    setState(() { _busy = true; _stage = 'Saving draft…'; });
    try {
      final assets = await _uploadAssets();
      await _db.from('reel_drafts').insert({
        'user_id': user.id,
        'video_path': assets['video_path'],
        'cover_path': assets['cover_path'],
        'caption': _caption.text.trim(),
        'song_name': widget.editorData.audioName ?? '',
        'audio_path': assets['audio_path'],
        'editor_data': _editorJson(assets['voice_path']),
      });
      _toast('Draft saved.');
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      _toast('Draft save failed: $error');
    } finally {
      if (mounted) setState(() { _busy = false; _stage = ''; });
    }
  }

  Future<void> _share() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      _toast('Please login first.');
      return;
    }
    if (_busy) return;
    setState(() { _busy = true; _stage = 'Preparing your Reel…'; });
    try {
      final assets = await _uploadAssets();
      setState(() => _stage = 'Publishing Reel…');
      final profile = await _db.from('profiles')
          .select('display_name,username,avatar_url')
          .eq('id', user.id)
          .maybeSingle();
      final meta = user.userMetadata ?? {};
      final duration = (_preview?.value.duration.inSeconds ?? 0);
      await _db.from('reels').insert({
        'creator_id': user.id,
        'creator_name': (profile?['display_name'] ?? profile?['username'] ?? meta['display_name'] ?? 'Singer').toString(),
        'creator_avatar': (profile?['avatar_url'] ?? meta['avatar_url'] ?? '').toString(),
        'video_url': assets['video_url'],
        'storage_path': assets['video_path'],
        'cover_url': assets['cover_url'],
        'cover_path': assets['cover_path'],
        'audio_url': assets['audio_url'],
        'caption': _caption.text.trim(),
        'song_name': widget.editorData.audioName ?? 'Original audio',
        'effect_name': widget.editorData.effect,
        'duration_seconds': duration,
        'tagged_people': _tagged.map((e) => e['id'].toString()).toList(),
        'location_name': _location.text.trim().isEmpty ? null : _location.text.trim(),
        'external_link': _link.text.trim().isEmpty ? null : _link.text.trim(),
        'poll_data': _poll,
        'prompt_text': _prompt,
        'product_data': _product,
        'gift_goal': _giftGoal,
        'editor_data': _editorJson(assets['voice_path']),
      });
      if (mounted) {
        _toast('Your Reel is live.');
        Navigator.pop(context, true);
      }
    } catch (error) {
      _toast('Publish failed: $error');
    } finally {
      if (mounted) setState(() { _busy = false; _stage = ''; });
    }
  }

  Widget _row(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: Colors.black87),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: subtitle.isEmpty ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );

  @override
  void dispose() {
    _caption.dispose();
    _location.dispose();
    _link.dispose();
    _preview?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.editorData;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _busy ? null : () => Navigator.pop(context)),
        title: const Text('New reel', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(children: [
        Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          children: [
            Center(child: SizedBox(
              width: 150,
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(fit: StackFit.expand, children: [
                    if (_cover != null)
                      Image.memory(_coverBytes!, fit: BoxFit.cover)
                    else if (_ready && _preview != null)
                      FittedBox(fit: BoxFit.cover, child: SizedBox(
                        width: _preview!.value.size.width,
                        height: _preview!.value.size.height,
                        child: VideoPlayer(_preview!),
                      ))
                    else
                      const ColoredBox(color: Color(0xFFECECF1), child: Center(child: Icon(Icons.video_library))),
                    const Positioned(left: 8, top: 8, child: DecoratedBox(
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.all(Radius.circular(8))),
                      child: Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text('Preview', style: TextStyle(color: Colors.white, fontSize: 11))),
                    )),
                  ]),
                ),
              ),
            )),
            Center(child: TextButton.icon(onPressed: _busy ? null : _editCover, icon: const Icon(Icons.photo), label: const Text('Edit cover'))),
            TextField(
              controller: _caption,
              maxLines: 4,
              maxLength: 2200,
              decoration: const InputDecoration(
                hintText: 'Write a caption and add hashtags…',
                border: InputBorder.none,
                counterText: '',
              ),
            ),
            Wrap(spacing: 8, children: [
              ActionChip(label: const Text('# Hashtags'), onPressed: () => _quickInsert('#SargamStar')),
              ActionChip(label: const Text('= Poll'), onPressed: _addPoll),
              ActionChip(label: const Text('Q Prompt'), onPressed: _addPrompt),
            ]),
            const Divider(height: 24),
            _row(Icons.person_add_alt_1, 'Tag people', _tagged.map((e) => (e['username'] ?? e['display_name'] ?? '').toString()).join(', '), _tagPeople),
            _row(Icons.card_giftcard, 'Add products / gift goal', [
              (_product?['name'] ?? '').toString(),
              _giftGoal == null ? '' : '${_giftGoal!['coins']} coins',
            ].where((e) => e.isNotEmpty).join(' · '), _addProductOrGoal),
            _row(Icons.location_on_outlined, 'Add location', _location.text, () async {
              final value = await _textDialog('Add location', 'City or place', _location.text);
              if (value != null) setState(() => _location.text = value);
            }),
            _row(Icons.link, 'Add link', _link.text, () async {
              final value = await _textDialog('Add link', 'https://…', _link.text);
              if (value != null) setState(() => _link.text = value);
            }),
            if (data.subtitle.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Captions: ${data.subtitle}', style: const TextStyle(color: Colors.black54)),
            ),
            if (_poll != null) Text('Poll: ${_poll!['question']}', style: const TextStyle(color: Colors.black54)),
            if (_prompt != null) Text('Prompt: $_prompt', style: const TextStyle(color: Colors.black54)),
          ],
        )),
        if (_busy) Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Text(_stage, style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ]),
        ),
        SafeArea(top: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: _busy ? null : _saveDraft,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Save draft'),
            )),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(
              onPressed: _busy ? null : _share,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3478F6), padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Share', style: TextStyle(fontWeight: FontWeight.bold)),
            )),
          ]),
        )),
      ]),
    );
  }

  Future<String?> _textDialog(String title, String hint, String initial) async {
    final controller = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    return value;
  }
}
