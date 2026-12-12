import 'package:flutter/material.dart';

const _pink = Color(0xFFFF4D7D);
const _orange = Color(0xFFFF8A5B);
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
  final Set<int> _liked = {};
  final Set<int> _following = {};
  final Set<int> _playing = {};
  final List<_MomentPost> _posts = const [
    _MomentPost(name: 'Aarohi Sharma', handle: '@aarohi_voice', song: 'Kesariya', artist: 'Arijit Singh', grade: 'SS', level: 28, wealth: 6, likes: 1280, comments: 86, avatar: 'A', color: Color(0xFFFFB4C8), caption: 'A little music for your day ✨'),
    _MomentPost(name: 'Rahul Verma', handle: '@rahul_sings', song: 'Heeriye', artist: 'Jasleen Royal', grade: 'S+', level: 19, wealth: 3, likes: 864, comments: 42, avatar: 'R', color: Color(0xFFB8C9FF), caption: 'Trying this beautiful melody.'),
    _MomentPost(name: 'Meera Joshi', handle: '@meera_music', song: 'Tum Hi Ho', artist: 'Arijit Singh', grade: 'SSS', level: 42, wealth: 12, likes: 3520, comments: 214, avatar: 'M', color: Color(0xFFFFD6A5), caption: 'Dedicated to all music lovers ❤️'),
  ];

  void _notice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
  }

  void _comments(_MomentPost post) {
    final controller = TextEditingController();
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(sheet).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Comments • ${post.comments}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _ink)),
          const SizedBox(height: 16),
          const ListTile(contentPadding: EdgeInsets.zero, leading: CircleAvatar(child: Text('S')), title: Text('SargamStar User'), subtitle: Text('Beautiful voice! Keep singing ❤️')),
          const ListTile(contentPadding: EdgeInsets.zero, leading: CircleAvatar(child: Text('P')), title: Text('Priya'), subtitle: Text('Loved this performance ✨')),
          Row(children: [
            Expanded(child: TextField(controller: controller, decoration: InputDecoration(hintText: 'Write a comment...', filled: true, fillColor: const Color(0xFFF5F5F8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
            IconButton(onPressed: () { if (controller.text.trim().isNotEmpty) { Navigator.pop(sheet); _notice('Comment added locally.'); } }, icon: const Icon(Icons.send_rounded, color: _pink)),
          ]),
        ]),
      ),
    ).whenComplete(controller.dispose);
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
            _giftItem(sheet, '🌹', 'Rose', '10'),
            _giftItem(sheet, '💖', 'Heart', '50'),
            _giftItem(sheet, '🎤', 'Mic', '100'),
            _giftItem(sheet, '👑', 'Crown', '500'),
          ]),
          const SizedBox(height: 8),
          const Text('Demo gifts only. Coin payments are not connected.', style: TextStyle(color: _muted, fontSize: 10)),
        ]),
      )),
    );
  }

  Widget _giftItem(BuildContext sheet, String emoji, String name, String coins) => Expanded(
    child: InkWell(onTap: () { Navigator.pop(sheet); _notice('$name gift sent locally to the creator.'); },
      child: Column(children: [Text(emoji, style: const TextStyle(fontSize: 30)), const SizedBox(height: 5), Text(name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 11)), Text('$coins coins', style: const TextStyle(color: _muted, fontSize: 10))])),
  );

  @override
  Widget build(BuildContext context) {
    final order = _tab == 0 ? [1, 0, 2] : _tab == 1 ? [2, 0, 1] : [0, 1, 2];
    return SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 8), child: Row(children: [
        const Text('Moment', style: TextStyle(color: _ink, fontSize: 23, fontWeight: FontWeight.w900)),
        const Spacer(),
        IconButton(onPressed: () => _notice('Create Moment will be connected with uploads.'), icon: const Icon(Icons.add_circle_outline_rounded, color: _pink, size: 27)),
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
      Expanded(child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        itemCount: order.length,
        itemBuilder: (context, index) {
          final id = order[index]; final post = _posts[id];
          return _MomentPostCard(
            post: post, liked: _liked.contains(id), following: _following.contains(id), playing: _playing.contains(id),
            onFollow: () => setState(() { if (!_following.add(id)) _following.remove(id); }),
            onLike: () => setState(() { if (!_liked.add(id)) _liked.remove(id); }),
            onPlay: () => setState(() { if (!_playing.add(id)) _playing.remove(id); }),
            onComment: () => _comments(post), onGift: () => _gift(post),
            onShare: () => _notice('Share link copied (demo).'),
            onDuet: () => _notice('Duet recording will open when the recording flow is connected.'),
          );
        },
      )),
    ]));
  }
}

class _MomentPost {
  const _MomentPost({required this.name, required this.handle, required this.song, required this.artist, required this.grade, required this.level, required this.wealth, required this.likes, required this.comments, required this.avatar, required this.color, required this.caption});
  final String name, handle, song, artist, grade, avatar, caption;
  final int level, wealth, likes, comments;
  final Color color;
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
