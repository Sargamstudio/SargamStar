import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _accent = Color(0xFFFF2E55);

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
  bool _ready = false, _posting = false;
  String _effect = 'Original';
  final _effects = const ['Original', 'Warm', 'Cool', 'Mono', 'Dream', 'Vintage'];

  @override
  void initState() {
    super.initState();
    _initPreview();
  }

  Future<void> _initPreview() async {
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(widget.video.path))
        : VideoPlayerController.file(File(widget.video.path));
    _player = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) _message('Video preview could not be opened: $e');
    }
  }

  ColorFilter _filter(String name) {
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

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _publish() async {
    final user = _db.auth.currentUser;
    if (user == null) { _message('Login first'); return; }
    if (_posting) return;
    setState(() => _posting = true);
    try {
      final ext = widget.video.name.contains('.')
          ? widget.video.name.split('.').last.toLowerCase() : 'mp4';
      final safeExt = ['mp4','mov','webm'].contains(ext) ? ext : 'mp4';
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$safeExt';
      final mime = safeExt == 'mov' ? 'video/quicktime' : safeExt == 'webm' ? 'video/webm' : 'video/mp4';
      await _db.storage.from('reels').uploadBinary(
        path, await widget.video.readAsBytes(),
        fileOptions: FileOptions(contentType: mime),
      );
      final profile = await _db.from('profiles')
          .select('display_name,avatar_url').eq('id', user.id).maybeSingle();
      final meta = user.userMetadata ?? {};
      await _db.from('reels').insert({
        'creator_id': user.id,
        'creator_name': (profile?['display_name'] ?? meta['display_name'] ??
          meta['full_name'] ?? user.email?.split('@').first ?? 'Singer').toString(),
        'creator_avatar': (profile?['avatar_url'] ?? meta['avatar_url'] ?? '').toString(),
        'video_url': _db.storage.from('reels').getPublicUrl(path),
        'caption': _caption.text.trim(),
        'song_name': _song.text.trim(),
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
    _caption.dispose();
    _song.dispose();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('New Reel', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: _posting ? null : _publish,
            child: _posting
              ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:_accent))
              : const Text('Share',style:TextStyle(color:_accent,fontWeight:FontWeight.bold,fontSize:16)),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Stack(fit:StackFit.expand,children:[
            if (_ready && _player != null)
              GestureDetector(
                onTap: () { final p=_player!; setState(() => p.value.isPlaying ? p.pause() : p.play()); },
                child: Center(child:AspectRatio(
                  aspectRatio:_player!.value.aspectRatio,
                  child:ColorFiltered(colorFilter:_filter(_effect),child:VideoPlayer(_player!)),
                )),
              )
            else const Center(child:CircularProgressIndicator(color:_accent)),
            Positioned(left:14,top:14,child:Container(
              padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),
              decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(20)),
              child:const Text('Preview your Reel',style:TextStyle(color:Colors.white,fontSize:12)),
            )),
            Positioned(bottom:14,left:0,right:0,child:Center(
              child:IconButton.filledTonal(
                onPressed:()=>setState(()=>_player!.value.isPlaying?_player!.pause():_player!.play()),
                icon:Icon((_player?.value.isPlaying??false)?Icons.pause:Icons.play_arrow),
              ),
            )),
          ]),
        ),
        Container(
          padding:const EdgeInsets.fromLTRB(14,12,14,18),
          decoration:const BoxDecoration(color:Color(0xFF111116),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Effects',style:TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold)),
            const SizedBox(height:10),
            SizedBox(height:76,child:ListView.separated(
              scrollDirection:Axis.horizontal,itemCount:_effects.length,
              separatorBuilder:(_,__)=>const SizedBox(width:10),
              itemBuilder:(context,index){
                final name=_effects[index], selected=name==_effect;
                return GestureDetector(onTap:()=>setState(()=>_effect=name),child:Column(children:[
                  Container(width:54,height:54,decoration:BoxDecoration(
                    shape:BoxShape.circle,color:const Color(0xFF292932),
                    border:Border.all(color:selected?_accent:Colors.white24,width:selected?2:1),
                  ),child:Center(child:Icon(name=='Original'?Icons.filter_none:name=='Mono'?Icons.filter_b_and_w:name=='Warm'?Icons.wb_sunny:name=='Cool'?Icons.ac_unit:name=='Dream'?Icons.auto_awesome:Icons.photo_filter,color:Colors.white))),
                  const SizedBox(height:5),
                  Text(name,style:TextStyle(color:selected?_accent:Colors.white70,fontSize:11,fontWeight:selected?FontWeight.bold:FontWeight.normal)),
                ]));
              },
            )),
            const SizedBox(height:6),
            TextField(controller:_caption,maxLength:150,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(counterStyle:TextStyle(color:Colors.white38),hintText:'Write a caption…',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
            TextField(controller:_song,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(prefixIcon:Icon(Icons.music_note,color:_accent),hintText:'Add song / audio name (optional)',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Colors.white24)),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:_accent)))),
          ]),
        ),
      ]),
    );
  }
}
