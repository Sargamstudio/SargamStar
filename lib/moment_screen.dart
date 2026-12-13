import 'dart:async';
import 'package:flutter/material.dart';
import 'widgets/luxury_gift_effect.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/moment_service.dart';

const _pink = Color(0xFFFF4D7D);
const _ink = Color(0xFF242432);
const _muted = Color(0xFF8B8B9A);
const _line = Color(0xFFECECF2);

class MomentScreen extends StatefulWidget {
  const MomentScreen({super.key});
  @override
  State<MomentScreen> createState() => _MomentScreenState();
}

class _MomentScreenState extends State<MomentScreen> {
  int _tab = 1;
  final Set<String> _liked = {};
  final Set<String> _following = {};
  final MomentService _service = MomentService();
  final AudioPlayer _momentPlayer = AudioPlayer();
  String? _activePostId;
  final List<_MomentPost> _posts = [];
  bool _loading = true;
  String _myName = 'Singer';
  Map<String, dynamic>? _momentGiftData;
  Map<String, dynamic>? _momentSideGiftData;
  Timer? _momentGiftTimer;

  @override
  void initState() {
    super.initState();
    _myName = Supabase.instance.client.auth.currentUser?.userMetadata?['display_name'] as String? ?? 'Singer';
    _loadPosts();
  }

  Future<void> _openMomentPlayer(_MomentPost post) async {
    if (post.audioUrl != null && post.audioUrl!.isNotEmpty) { await _togglePostPlayback(post); }
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFF18162B),
      shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(sheet)=>StatefulBuilder(builder:(sheet,refresh)=>SafeArea(child:Padding(
        padding:const EdgeInsets.fromLTRB(20,18,20,26),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Container(width:42,height:4,decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(5))),
          const SizedBox(height:20),
          TweenAnimationBuilder<double>(tween:Tween(begin:0,end:6.28),duration:const Duration(seconds:8),
            builder:(c,a,child)=>Transform.rotate(angle:a,child:child),
            child:Container(width:170,height:170,decoration:BoxDecoration(shape:BoxShape.circle,
              gradient:const RadialGradient(colors:[Color(0xFF51445F),Color(0xFF171323),Color(0xFF050509)],stops:[.12,.13,1]),
              border:Border.all(color:_pink,width:3)),child:const Center(child:CircleAvatar(radius:22,backgroundColor:_pink,child:Icon(Icons.music_note,color:Colors.white))))),
          const SizedBox(height:18),Text(post.song,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),
          Text('Singer · ${post.name}',style:const TextStyle(color:Colors.white60,fontSize:12)),
          const SizedBox(height:18),StreamBuilder<Duration>(stream:_momentPlayer.positionStream,builder:(c,s)=>StreamBuilder<Duration?>(stream:_momentPlayer.durationStream,builder:(c,d){
            final total=d.data??Duration.zero;final pos=s.data??Duration.zero;final value=total.inMilliseconds==0?0.0:(pos.inMilliseconds/total.inMilliseconds).clamp(0.0,1.0);
            return Column(children:[Slider(value:value.toDouble(),onChanged:total.inMilliseconds==0?null:(v)=>_momentPlayer.seek(Duration(milliseconds:(total.inMilliseconds*v).round())),activeColor:_pink,inactiveColor:Colors.white24),Row(children:[Text('${pos.inMinutes}:${(pos.inSeconds%60).toString().padLeft(2,'0')}',style:const TextStyle(color:Colors.white54,fontSize:10)),const Spacer(),Text('${total.inMinutes}:${(total.inSeconds%60).toString().padLeft(2,'0')}',style:const TextStyle(color:Colors.white54,fontSize:10))])]);
          })),
          const SizedBox(height:8),Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
            IconButton(onPressed:()=>_notice('Liked this song.'),icon:const Icon(Icons.favorite_border,color:Colors.white)),
            StreamBuilder<PlayerState>(stream:_momentPlayer.playerStateStream,builder:(c,s)=>IconButton(onPressed:()async{
              if(_momentPlayer.playing){await _momentPlayer.pause();}else{await _togglePostPlayback(post);}refresh((){});
            },icon:Icon(_momentPlayer.playing?Icons.pause_circle_filled:Icons.play_circle_filled,color:_pink,size:48))),
            IconButton(onPressed:(){Navigator.pop(sheet);_comments(post);},icon:const Icon(Icons.comment_outlined,color:Colors.white)),
            IconButton(onPressed:()=>_notice('Duet recording will open when the recording flow is connected.'),icon:const Icon(Icons.people_alt_outlined,color:Colors.white)),
            IconButton(onPressed:(){Navigator.pop(sheet);_gift(post);},icon:const Icon(Icons.card_giftcard,color:_pink)),
          ]),
        ]),
      ))));
  }

  Future<void> _togglePostPlayback(_MomentPost post) async {
    if (post.audioUrl == null || post.audioUrl!.isEmpty) { _notice('This Moment has no audio attached.'); return; }
    try {
      if (_activePostId == post.id && _momentPlayer.playing) {
        await _momentPlayer.pause();
        if (mounted) setState(() => _activePostId = null);
        return;
      }
      await _momentPlayer.stop();
      await _momentPlayer.setUrl(post.audioUrl!);
      if (mounted) setState(() => _activePostId = post.id);
      await _momentPlayer.play();
      if (mounted) setState(() => _activePostId = null);
    } catch (e) { if (mounted) { setState(() => _activePostId = null); _notice('Moment audio could not play: $e'); } }
  }

  @override
  void dispose() { _momentGiftTimer?.cancel(); _momentPlayer.dispose(); super.dispose(); }

  Future<void> _loadPosts() async {
    try {
      // Fetch independent feed data concurrently to reduce first-load delay.
      final results = await Future.wait([
        _service.loadPosts(),
        _service.loadFollowingIds(),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final followingIds = results[1] as Set<String>;
      if (!mounted) return;
      setState(() {
        _following..clear()..addAll(followingIds);
        _posts..clear()..addAll(rows.map(_MomentPost.fromMap));
        _liked..clear()..addAll(rows.where((r) => r['liked_by_me'] == true).map((r) => r['id'] as String));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _notice('Could not load Moments: $e');
    }
  }

  Future<void> _createMoment() async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Create Moment'),
      content: TextField(controller: controller, maxLength: 500, maxLines: 4, decoration: const InputDecoration(hintText: 'Share something with singers...')),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Publish'))],
    ));
    if (result == true) {
      try { await _service.createPost(controller.text, _myName); await _loadPosts(); _notice('Moment published.'); }
      catch (e) { _notice('Moment publish failed: $e'); }
    }
    controller.dispose();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
  }

  Future<void> _comments(_MomentPost post) async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> comments = [];
    try { comments = await _service.loadComments(post.id); }
    catch (e) { _notice('Could not load comments: $e'); }
    if (!mounted) { controller.dispose(); return; }
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => StatefulBuilder(builder: (context, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(sheet).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Comments • ${comments.length}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _ink)),
          const SizedBox(height: 12),
          SizedBox(height: 230, child: comments.isEmpty
            ? const Center(child: Text('No comments yet. Be the first!'))
            : ListView.builder(itemCount: comments.length, itemBuilder: (_, i) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(comments[i]['author_name'] as String? ?? 'Singer'),
                subtitle: Text(comments[i]['body'] as String? ?? ''),
              ))),
          Row(children: [
            Expanded(child: TextField(controller: controller, maxLength: 300, decoration: InputDecoration(counterText: '', hintText: 'Write a comment...', filled: true, fillColor: const Color(0xFFF5F5F8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
            IconButton(onPressed: () async {
              try {
                await _service.addComment(post.id, _myName, controller.text);
                controller.clear();
                comments = await _service.loadComments(post.id);
                refresh(() {});
                await _loadPosts();
              } catch (e) { _notice('Comment failed: $e'); }
            }, icon: const Icon(Icons.send_rounded, color: _pink)),
          ]),
        ]),
      )),
    );
    controller.dispose();
  }

  void _gift(_MomentPost post) {
    showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Send a Gift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _ink)),
          const SizedBox(height: 14),
          Row(children: [
            _giftItem(sheet, post, '🌹', 'Rose', 10),
            _giftItem(sheet, post, '💖', 'Heart', 50),
            _giftItem(sheet, post, '🎤', 'Mic', 100),
            _giftItem(sheet, post, '👑', 'Crown', 500),
          ]),
          const SizedBox(height: 8),
          const Text('Demo gifts only. Coin payments are not connected.', style: TextStyle(color: _muted, fontSize: 10)),
        ]),
      )),
    );
  }

  Widget _giftItem(BuildContext sheet, _MomentPost post, String emoji, String name, int coins) => Expanded(
    child: InkWell(onTap: () async {
      var isOfficialFounder = false;
      try {
        final userId = Supabase.instance.client.auth.currentUser?.id;
        if (userId != null) {
          final role = await Supabase.instance.client.from('user_roles')
              .select('role').eq('user_id', userId).maybeSingle();
          isOfficialFounder = ['admin', 'founder'].contains(role?['role']);
        }
      } catch (_) {}
      if (!sheet.mounted) return;
      Navigator.pop(sheet);
      final sender = _myName;
      if (coins >= 200) {
        setState(() => _momentGiftData = {'sender': sender, 'receiver': post.name, 'giftName': name, 'giftIcon': emoji, 'quantity': 1});
      } else {
        setState(() => _momentSideGiftData = {'message': '$sender sent $emoji $name x1 to ${post.name}', 'combo': 1});
      }
      _momentGiftTimer?.cancel();
      _momentGiftTimer = Timer(Duration(milliseconds: coins >= 200 ? 4000 : 2500), () {
        if (mounted) setState(() { _momentGiftData = null; _momentSideGiftData = null; });
      });
      _notice(isOfficialFounder
          ? '👑 Founder Gift: Boosted Room EXP & Star Rank (No Diamonds generated)'
          : '$name demo gift effect shown. Coin payment is not connected.');
    }, child: Column(children: [Text(emoji, style: const TextStyle(fontSize: 30)), const SizedBox(height: 5), Text(name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 11)), Text('$coins coins', style: const TextStyle(color: _muted, fontSize: 10))])),
  );

  @override
  Widget build(BuildContext context) {
    final visiblePosts = List<_MomentPost>.from(_posts);
    if (_tab == 0) visiblePosts.removeWhere((post) => !_following.contains(post.authorId));
    if (_tab == 1) visiblePosts.sort((a, b) => b.likes.compareTo(a.likes));
    return Stack(fit: StackFit.expand, children: [
      SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 8), child: Row(children: [
        const Text('Moment', style: TextStyle(color: _ink, fontSize: 23, fontWeight: FontWeight.w900)),
        const Spacer(),
        IconButton(onPressed: _createMoment, icon: const Icon(Icons.add_circle_outline_rounded, color: _pink, size: 27)),
        IconButton(onPressed: () => _notice('Moment search is coming with discovery.'), icon: const Icon(Icons.search_rounded, color: _ink)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: List.generate(3, (i) {
        final labels = ['Following', 'Popular', 'Latest'];
        return Expanded(child: InkWell(onTap: () => setState(() => _tab = i), child: Column(children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(labels[i], style: TextStyle(color: _tab == i ? _pink : _muted, fontSize: 14, fontWeight: _tab == i ? FontWeight.w900 : FontWeight.w600))),
          Container(height: 3, decoration: BoxDecoration(color: _tab == i ? _pink : Colors.transparent, borderRadius: BorderRadius.circular(4))),
        ])));
      }))),
      const Divider(height: 1, color: _line),
      Expanded(child: _loading
        ? const Center(child: CircularProgressIndicator(color: _pink))
        : visiblePosts.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.music_note, size: 48, color: _muted), const SizedBox(height: 10), Text(_tab == 0 ? 'Follow singers to see their Moments here.' : 'No Moments yet. Share the first one!'), if (_tab != 0) TextButton.icon(onPressed: _createMoment, icon: const Icon(Icons.add), label: const Text('Create Moment'))]))
          : ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        itemCount: visiblePosts.length,
        itemBuilder: (context, index) {
          final post = visiblePosts[index];
          final id = post.id;
          return _MomentPostCard(
            post: post, liked: _liked.contains(id), following: _following.contains(id), playing: _activePostId == id,
            onFollow: () async { final wasFollowing = _following.contains(post.authorId); try { await _service.toggleFollow(post.authorId, wasFollowing); final ids = await _service.loadFollowingIds(); if (mounted) setState(() { _following..clear()..addAll(ids); }); } catch (e) { _notice('Follow update failed: ' + e.toString()); } },
            onLike: () async { final wasLiked = _liked.contains(id); try { await _service.toggleLike(id, wasLiked); await _loadPosts(); } catch (e) { _notice('Like failed: $e'); } },
            onPlay: () => _openMomentPlayer(post),
            onComment: () => _comments(post), onGift: () => _gift(post),
            onShare: () => _notice('Share link copied (demo).'),
            onDuet: () => _notice('Duet recording will open when the recording flow is connected.'),
          );
        },
      )),
    ])),
      if (_momentGiftData != null)
        Positioned.fill(child: LuxuryGiftEffectOverlay(
          sender: _momentGiftData!['sender'] as String,
          receiver: _momentGiftData!['receiver'] as String,
          giftName: _momentGiftData!['giftName'] as String,
          giftIcon: _momentGiftData!['giftIcon'] as String,
          quantity: _momentGiftData!['quantity'] as int,
        )),
      if (_momentSideGiftData != null)
        Positioned(top: 105, left: 0, right: 0, child: IgnorePointer(child: SideComboGiftBanner(
          message: _momentSideGiftData!['message'] as String,
          combo: _momentSideGiftData!['combo'] as int,
        ))),
    ]);
  }
}

class _MomentPost {
  const _MomentPost({required this.id, required this.authorId, required this.name, required this.handle, required this.song, required this.artist, required this.grade, required this.level, required this.wealth, required this.likes, required this.comments, required this.avatar, required this.color, required this.caption, required this.audioUrl, required this.videoUrl});
  factory _MomentPost.fromMap(Map<String, dynamic> row) {
    final name = row['author_name'] as String? ?? 'Singer';
    final palette = [const Color(0xFFFFB4C8), const Color(0xFFB8C9FF), const Color(0xFFFFD6A5)];
    final color = palette[name.hashCode.abs() % palette.length];
    return _MomentPost(id: row['id'] as String, authorId: row['user_id'] as String, name: name, handle: '@singer', song: row['song_title'] as String? ?? 'Sargam Moment', artist: 'SargamStar', grade: row['score'] == null ? 'NEW' : '${row['score']}/100', level: 1, wealth: 1, likes: row['likes_count'] as int? ?? 0, comments: row['comments_count'] as int? ?? 0, avatar: name.isEmpty ? 'S' : name.substring(0, 1).toUpperCase(), color: color, caption: row['caption'] as String? ?? '', audioUrl: row['audio_url'] as String?, videoUrl: row['video_url'] as String?);
  }
  final String id, authorId;
  final String name, handle, song, artist, grade, avatar, caption;
  final String? audioUrl, videoUrl;
  final int level, wealth, likes, comments;
  final Color color;
}

class _MomentVideoPreview extends StatefulWidget {
  const _MomentVideoPreview({required this.url});
  final String url;

  @override
  State<_MomentVideoPreview> createState() => _MomentVideoPreviewState();
}

class _MomentVideoPreviewState extends State<_MomentVideoPreview> {
  late final VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) async { await _controller.setVolume(0); if (mounted) setState(() {}); })
        .catchError((_) { if (mounted) setState(() => _failed = true); });
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    if (!_controller.value.isInitialized) {
      return const SizedBox(height: 180, child: Center(child: CircularProgressIndicator()));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_controller),
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller,
              builder: (context, value, child) => IconButton.filled(
                onPressed: () => value.isPlaying ? _controller.pause() : _controller.play(),
                icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MomentPostCard extends StatelessWidget {
  const _MomentPostCard({required this.post, required this.liked, required this.following, required this.playing, required this.onFollow, required this.onLike, required this.onPlay, required this.onComment, required this.onGift, required this.onShare, required this.onDuet});
  final _MomentPost post;
  final bool liked, following, playing;
  final VoidCallback onFollow, onLike, onPlay, onComment, onGift, onShare, onDuet;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _line), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .035), blurRadius: 12, offset: const Offset(0, 4))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(13, 13, 10, 10), child: Row(children: [
        CircleAvatar(radius: 23, backgroundColor: post.color, child: Text(post.avatar, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 18))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(post.name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 13)),
          Text(post.handle, style: const TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 4),
          Wrap(spacing: 5, children: [
            _levelBadge('LV.${post.level}', const Color(0xFF6C63D9)),
            _levelBadge('WEALTH ${post.wealth}', const Color(0xFFE4A52B)),
          ]),
        ])),
        OutlinedButton(onPressed: onFollow, style: OutlinedButton.styleFrom(foregroundColor: following ? _muted : _pink, side: BorderSide(color: following ? _line : _pink), padding: const EdgeInsets.symmetric(horizontal: 13), minimumSize: const Size(0, 32), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))), child: Text(following ? 'Following' : 'Follow', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
        IconButton(onPressed: () {}, icon: const Icon(Icons.more_horiz_rounded, color: _muted)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(post.caption, style: const TextStyle(color: _ink, fontSize: 12))),
      const SizedBox(height: 10),
      InkWell(onTap: onPlay, child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF35243F), Color(0xFF5A3552)]), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(12)), child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(post.song, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
            Text(post.artist, style: const TextStyle(color: Colors.white70, fontSize: 10)),
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: playing ? .62 : .18, minHeight: 3, backgroundColor: Colors.white24, color: const Color(0xFFFFA8C2))),
          ])),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFFFD166), borderRadius: BorderRadius.circular(15)), child: Text(post.grade, style: const TextStyle(color: Color(0xFF553500), fontWeight: FontWeight.w900, fontSize: 12))),
        ]),
      )),
      if (post.videoUrl != null && post.videoUrl!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: _MomentVideoPreview(url: post.videoUrl!),
        ),
      Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 4), child: Row(children: [
        _action(Icons.favorite_rounded, liked ? _pink : _muted, liked ? 'Liked' : 'Like', onLike),
        _action(Icons.mode_comment_outlined, _muted, 'Comment', onComment),
        _action(Icons.card_giftcard_rounded, _muted, 'Gift', onGift),
        _action(Icons.share_outlined, _muted, 'Share', onShare),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: SizedBox(width: double.infinity, height: 38, child: OutlinedButton.icon(onPressed: onDuet, icon: const Icon(Icons.multitrack_audio_rounded, size: 17), label: const Text('Duet with this song'), style: OutlinedButton.styleFrom(foregroundColor: _pink, side: const BorderSide(color: Color(0xFFFFC5D5)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))))),
    ]),
  );

  Widget _levelBadge(String label, Color color) => Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(5)), child: Text(label, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w900)));

  Widget _action(IconData icon, Color color, String label, VoidCallback onTap) => Expanded(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Column(children: [Icon(icon, color: color, size: 19), const SizedBox(height: 3), Text(label, style: const TextStyle(color: _muted, fontSize: 9, fontWeight: FontWeight.w600))]))));
}
