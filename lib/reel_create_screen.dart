import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _accent = Color(0xFFFF2E55);

String _videoMime(String ext, String? supplied) {
  if (supplied != null && supplied.startsWith('video/')) return supplied;
  switch (ext) {
    case 'mp4': case 'm4v': return 'video/mp4';
    case 'mov': case 'qt': return 'video/quicktime';
    case 'webm': return 'video/webm';
    case 'mkv': return 'video/x-matroska';
    case 'avi': return 'video/x-msvideo';
    case '3gp': case '3gpp': return 'video/3gpp';
    case '3g2': return 'video/3gpp2';
    case 'mpg': case 'mpeg': case 'mpe': return 'video/mpeg';
    case 'ts': case 'm2ts': case 'mts': return 'video/mp2t';
    case 'flv': return 'video/x-flv';
    case 'wmv': return 'video/x-ms-wmv';
    case 'ogv': return 'video/ogg';
    case 'mxf': return 'application/mxf';
    default: return 'application/octet-stream';
  }
}

class ReelCreateScreen extends StatefulWidget {
  const ReelCreateScreen({super.key, required this.video});
  final XFile video;
  @override
  State<ReelCreateScreen> createState() => _ReelCreateScreenState();
}

class _ReelCreateScreenState extends State<ReelCreateScreen> {
  final _db = Supabase.instance.client;
  final _caption = TextEditingController();
  final _song = TextEditingController();
  VideoPlayerController? _player;
  bool _ready = false, _posting = false, _choosingSong = false;
  String? _previewError;
  PlatformFile? _audioFile;
  String _effect = 'Original';
  final _effects = const ['Original', 'Warm', 'Cool', 'Mono', 'Dream', 'Vintage'];

  @override
  void initState() { super.initState(); _initPreview(); }

  Future<void> _initPreview() async {
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(widget.video.path))
        : VideoPlayerController.file(File(widget.video.path));
    _player = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() { _ready = true; _previewError = null; });
    } catch (e) {
      debugPrint('Reel preview unsupported: $e');
      if (mounted) setState(() {
        _previewError = 'This video format cannot be previewed on this browser. You can still publish it; try an MP4 (H.264) video for best compatibility.';
      });
      await controller.dispose();
      if (identical(_player, controller)) _player = null;
    }
  }

  ColorFilter _filter(String name) {
    switch (name) {
      case 'Warm': return const ColorFilter.matrix([1.12,0,0,0,8, 0,1.02,0,0,2, 0,0,.88,0,0, 0,0,0,1,0]);
      case 'Cool': return const ColorFilter.matrix([.92,0,0,0,0, 0,1.02,0,0,2, 0,0,1.15,0,8, 0,0,0,1,0]);
      case 'Mono': return const ColorFilter.matrix([.2126,.7152,.0722,0,0, .2126,.7152,.0722,0,0, .2126,.7152,.0722,0,0, 0,0,0,1,0]);
      case 'Dream': return const ColorFilter.matrix([1.08,.04,.02,0,8, .02,1.04,.04,0,5, .05,.04,1.12,0,10, 0,0,0,1,0]);
      case 'Vintage': return const ColorFilter.matrix([.90,.10,.02,0,8, .05,.86,.06,0,5, .02,.08,.72,0,0, 0,0,0,1,0]);
      default: return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _chooseSong() async {
    if (_choosingSong) return;
    setState(() => _choosingSong = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio, allowMultiple: false, withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.bytes == null || file.bytes!.isEmpty) {
        _message('Audio file could not be read. Please choose another song.');
        return;
      }
      final ext = (file.extension ?? '').toLowerCase();
      if (!['mp3','m4a','aac','wav','ogg','opus','flac'].contains(ext)) {
        _message('Choose MP3, M4A, AAC, WAV, OGG or FLAC audio.');
        return;
      }
      setState(() {
        _audioFile = file;
        if (_song.text.trim().isEmpty) _song.text = file.name.replaceFirst(RegExp(r'\\.[^.]+$'), '');
      });
    } catch (e) {
      _message('Could not select audio: $e');
    } finally {
      if (mounted) setState(() => _choosingSong = false);
    }
  }

  Future<void> _publish() async {
    final user = _db.auth.currentUser;
    if (user == null) { _message('Login first'); return; }
    if (_posting) return;
    setState(() => _posting = true);
    String? videoPath, audioPath;
    try {
      final ext = widget.video.name.contains('.')
          ? widget.video.name.split('.').last.toLowerCase()
          : 'mp4';
      final safeExt = RegExp(r'^[a-z0-9]{2,8}$').hasMatch(ext) ? ext : 'mp4';
      videoPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$safeExt';
      final mime = _videoMime(safeExt, widget.video.mimeType);
      await _db.storage.from('reels').uploadBinary(
        videoPath,
        await widget.video.readAsBytes(),
        fileOptions: FileOptions(contentType: mime, upsert: false),
      );

      String? audioUrl;
      if (_audioFile != null) {
        final file = _audioFile!;
        final audioExt = (file.extension ?? 'mp3').toLowerCase();
        audioPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$audioExt';
        final audioMime = switch (audioExt) {
          'm4a' => 'audio/mp4', 'aac' => 'audio/aac', 'wav' => 'audio/wav',
          'ogg' || 'opus' => 'audio/ogg', 'flac' => 'audio/flac', _ => 'audio/mpeg',
        };
        await _db.storage.from('reel-audio').uploadBinary(
          audioPath, file.bytes!,
          fileOptions: FileOptions(contentType: audioMime, upsert: false),
        );
        audioUrl = _db.storage.from('reel-audio').getPublicUrl(audioPath);
      }

      final profile = await _db.from('profiles')
          .select('display_name,avatar_url').eq('id', user.id).maybeSingle();
      final meta = user.userMetadata ?? {};
      await _db.from('reels').insert({
        'creator_id': user.id,
        'creator_name': (profile?['display_name'] ?? meta['display_name'] ??
          meta['full_name'] ?? user.email?.split('@').first ?? 'Singer').toString(),
        'creator_avatar': (profile?['avatar_url'] ?? meta['avatar_url'] ?? '').toString(),
        'video_url': _db.storage.from('reels').getPublicUrl(videoPath),
        'caption': _caption.text.trim(),
        'song_name': _song.text.trim(),
        'audio_url': audioUrl,
        'effect_name': _effect,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _message('Reel upload failed: $e');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  void dispose() {
    _caption.dispose(); _song.dispose(); _player?.dispose(); super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: const Text('New Reel', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [TextButton(
          onPressed: _posting ? null : _publish,
          child: _posting
            ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:_accent))
            : const Text('Share',style:TextStyle(color:_accent,fontWeight:FontWeight.bold,fontSize:16)),
        )],
      ),
      body: Column(children: [
        Expanded(child: Stack(fit:StackFit.expand,children:[
          if (_ready && _player != null)
            GestureDetector(
              onTap: () { final p=_player!; setState(() => p.value.isPlaying ? p.pause() : p.play()); },
              child: Center(child:AspectRatio(
                aspectRatio:_player!.value.aspectRatio,
                child:ColorFiltered(colorFilter:_filter(_effect),child:VideoPlayer(_player!)),
              )),
            )
          else Center(child:Padding(
            padding:const EdgeInsets.all(28),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              Icon(_previewError==null?Icons.video_library_outlined:Icons.info_outline,color:Colors.white70,size:44),
              const SizedBox(height:12),
              Text(_previewError??'Preparing video preview…',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70)),
              if(_previewError!=null)const SizedBox(height:8),
              if(_previewError!=null)const Text('You can still publish this video.',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
              if(_previewError==null)const Padding(padding:EdgeInsets.only(top:16),child:CircularProgressIndicator(color:_accent)),
            ]),
          )),
          Positioned(left:14,top:14,child:Container(
            padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),
            decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(20)),
            child:const Text('Preview your Reel',style:TextStyle(color:Colors.white,fontSize:12)),
          )),
          if(_ready)Positioned(bottom:14,left:0,right:0,child:Center(
            child:IconButton.filledTonal(
              onPressed:()=>setState(()=>_player!.value.isPlaying?_player!.pause():_player!.play()),
              icon:Icon((_player?.value.isPlaying??false)?Icons.pause:Icons.play_arrow),
            ),
          )),
        ])),
        Container(
          padding:const EdgeInsets.fromLTRB(14,12,14,18),
          decoration:const BoxDecoration(color:Color(0xFF111116),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
            const Text('Effects',style:TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold)),
            const SizedBox(height:10),
            SizedBox(height:76,child:ListView.separated(
              scrollDirection:Axis.horizontal,itemCount:_effects.length,
              separatorBuilder:(_,__)=>const SizedBox(width:10),
              itemBuilder:(context,index){
                final name=_effects[index], selected=name==_effect;
                return GestureDetector(onTap:()=>setState(()=>_effect=name),child:Column(children:[
                  Container(width:54,height:54,decoration:BoxDecoration(shape:BoxShape.circle,color:const Color(0xFF292932),border:Border.all(color:selected?_accent:Colors.white24,width:selected?2:1)),
                    child:Center(child:Icon(name=='Original'?Icons.filter_none:name=='Mono'?Icons.filter_b_and_w:name=='Warm'?Icons.wb_sunny:name=='Cool'?Icons.ac_unit:name=='Dream'?Icons.auto_awesome:Icons.photo_filter,color:Colors.white))),
                  const SizedBox(height:5),
                  Text(name,style:TextStyle(color:selected?_accent:Colors.white70,fontSize:11,fontWeight:selected?FontWeight.bold:FontWeight.normal)),
                ]));
              },
            )),
            const SizedBox(height:8),
            Row(children:[
              const Expanded(child:Text('Add song',style:TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold))),
              TextButton.icon(onPressed:_choosingSong?null:_chooseSong,icon:_choosingSong?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.library_music,color:_accent),label:const Text('Choose audio',style:TextStyle(color:_accent))),
            ]),
            if(_audioFile!=null)Row(children:[
              const Icon(Icons.music_note,color:_accent,size:18),const SizedBox(width:8),
              Expanded(child:Text(_audioFile!.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70))),
              IconButton(onPressed:()=>setState(()=>_audioFile=null),icon:const Icon(Icons.close,color:Colors.white70)),
            ]),
            TextField(controller:_song,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(prefixIcon:Icon(Icons.edit_note,color:_accent),hintText:'Song title (optional)',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
            TextField(controller:_caption,maxLength:150,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(counterStyle:TextStyle(color:Colors.white38),hintText:'Write a caption…',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
          ]),
        ),
      ]),
    );
  }
}
).hasMatch(ext) ? ext : 'mp4';
      videoPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$safeExt';
      final mime = _videoMime(safeExt, widget.video.mimeType);
      await _db.storage.from('reels').uploadBinary(
        videoPath, await widget.video.readAsBytes(),
        fileOptions: FileOptions(contentType: mime, upsert: false),
      );

      String? audioUrl;
      if (_audioFile != null) {
        final file = _audioFile!;
        final audioExt = (file.extension ?? 'mp3').toLowerCase();
        audioPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$audioExt';
        final audioMime = switch (audioExt) {
          'm4a' => 'audio/mp4', 'aac' => 'audio/aac', 'wav' => 'audio/wav',
          'ogg' || 'opus' => 'audio/ogg', 'flac' => 'audio/flac', _ => 'audio/mpeg',
        };
        await _db.storage.from('reel-audio').uploadBinary(
          audioPath, file.bytes!,
          fileOptions: FileOptions(contentType: audioMime, upsert: false),
        );
        audioUrl = _db.storage.from('reel-audio').getPublicUrl(audioPath);
      }

      final profile = await _db.from('profiles')
          .select('display_name,avatar_url').eq('id', user.id).maybeSingle();
      final meta = user.userMetadata ?? {};
      await _db.from('reels').insert({
        'creator_id': user.id,
        'creator_name': (profile?['display_name'] ?? meta['display_name'] ??
          meta['full_name'] ?? user.email?.split('@').first ?? 'Singer').toString(),
        'creator_avatar': (profile?['avatar_url'] ?? meta['avatar_url'] ?? '').toString(),
        'video_url': _db.storage.from('reels').getPublicUrl(videoPath),
        'caption': _caption.text.trim(),
        'song_name': _song.text.trim(),
        'audio_url': audioUrl,
        'effect_name': _effect,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _message('Reel upload failed: $e');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  void dispose() {
    _caption.dispose(); _song.dispose(); _player?.dispose(); super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: const Text('New Reel', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [TextButton(
          onPressed: _posting ? null : _publish,
          child: _posting
            ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:_accent))
            : const Text('Share',style:TextStyle(color:_accent,fontWeight:FontWeight.bold,fontSize:16)),
        )],
      ),
      body: Column(children: [
        Expanded(child: Stack(fit:StackFit.expand,children:[
          if (_ready && _player != null)
            GestureDetector(
              onTap: () { final p=_player!; setState(() => p.value.isPlaying ? p.pause() : p.play()); },
              child: Center(child:AspectRatio(
                aspectRatio:_player!.value.aspectRatio,
                child:ColorFiltered(colorFilter:_filter(_effect),child:VideoPlayer(_player!)),
              )),
            )
          else Center(child:Padding(
            padding:const EdgeInsets.all(28),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              Icon(_previewError==null?Icons.video_library_outlined:Icons.info_outline,color:Colors.white70,size:44),
              const SizedBox(height:12),
              Text(_previewError??'Preparing video preview…',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70)),
              if(_previewError!=null)const SizedBox(height:8),
              if(_previewError!=null)const Text('You can still publish this video.',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
              if(_previewError==null)const Padding(padding:EdgeInsets.only(top:16),child:CircularProgressIndicator(color:_accent)),
            ]),
          )),
          Positioned(left:14,top:14,child:Container(
            padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),
            decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(20)),
            child:const Text('Preview your Reel',style:TextStyle(color:Colors.white,fontSize:12)),
          )),
          if(_ready)Positioned(bottom:14,left:0,right:0,child:Center(
            child:IconButton.filledTonal(
              onPressed:()=>setState(()=>_player!.value.isPlaying?_player!.pause():_player!.play()),
              icon:Icon((_player?.value.isPlaying??false)?Icons.pause:Icons.play_arrow),
            ),
          )),
        ])),
        Container(
          padding:const EdgeInsets.fromLTRB(14,12,14,18),
          decoration:const BoxDecoration(color:Color(0xFF111116),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
            const Text('Effects',style:TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold)),
            const SizedBox(height:10),
            SizedBox(height:76,child:ListView.separated(
              scrollDirection:Axis.horizontal,itemCount:_effects.length,
              separatorBuilder:(_,__)=>const SizedBox(width:10),
              itemBuilder:(context,index){
                final name=_effects[index], selected=name==_effect;
                return GestureDetector(onTap:()=>setState(()=>_effect=name),child:Column(children:[
                  Container(width:54,height:54,decoration:BoxDecoration(shape:BoxShape.circle,color:const Color(0xFF292932),border:Border.all(color:selected?_accent:Colors.white24,width:selected?2:1)),
                    child:Center(child:Icon(name=='Original'?Icons.filter_none:name=='Mono'?Icons.filter_b_and_w:name=='Warm'?Icons.wb_sunny:name=='Cool'?Icons.ac_unit:name=='Dream'?Icons.auto_awesome:Icons.photo_filter,color:Colors.white))),
                  const SizedBox(height:5),
                  Text(name,style:TextStyle(color:selected?_accent:Colors.white70,fontSize:11,fontWeight:selected?FontWeight.bold:FontWeight.normal)),
                ]));
              },
            )),
            const SizedBox(height:8),
            Row(children:[
              const Expanded(child:Text('Add song',style:TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold))),
              TextButton.icon(onPressed:_choosingSong?null:_chooseSong,icon:_choosingSong?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.library_music,color:_accent),label:const Text('Choose audio',style:TextStyle(color:_accent))),
            ]),
            if(_audioFile!=null)Row(children:[
              const Icon(Icons.music_note,color:_accent,size:18),const SizedBox(width:8),
              Expanded(child:Text(_audioFile!.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70))),
              IconButton(onPressed:()=>setState(()=>_audioFile=null),icon:const Icon(Icons.close,color:Colors.white70)),
            ]),
            TextField(controller:_song,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(prefixIcon:Icon(Icons.edit_note,color:_accent),hintText:'Song title (optional)',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
            TextField(controller:_caption,maxLength:150,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(counterStyle:TextStyle(color:Colors.white38),hintText:'Write a caption…',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
          ]),
        ),
      ]),
    );
  }
}
