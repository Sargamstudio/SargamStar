import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'widgets/sargam_ad_banner.dart';
import 'services/direct_message_service.dart';
import 'global_gift_box.dart';
import 'sargam_social_messaging_addons.dart';
import 'services/notification_service.dart';
import 'community_screens.dart';
import 'user_profile_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _msgPink = Color(0xFFFF4D7D);
const _msgInk = Color(0xFF242432);
const _msgMuted = Color(0xFF8B8B9A);
const _msgLine = Color(0xFFECECF2);

class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key});
  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  final DirectMessageService _service = DirectMessageService();
  List<_ChatDemo> _chats = [];
  bool _loadingChats = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadChats();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadChats());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadChats() async {
    try {
      final rows = await _service.loadConversations();
      if (!mounted) return;
      setState(() {
        _chats = rows.map((r) {
          final name = r['name'] as String? ?? 'Sargam Singer';
          final color = Color(0xFFFFD0DC + (name.hashCode.abs() % 3) * 0x000A0A0A);
          return _ChatDemo(r['user_id'] as String, name, r['last'] as String? ?? '', r['time'] as String? ?? '', name.isEmpty ? 'S' : name.substring(0, 1).toUpperCase(), color, r['unread'] as int? ?? 0, r['online'] == true, r['avatar_url'] as String?, (r['vip_level'] as num?)?.toInt() ?? 0, r['has_active_avatar_frame'] == true);
        }).toList();
        _loadingChats = false;
      });
    } catch (e) {
      if (mounted) { setState(() => _loadingChats = false); _notice('Could not load messages: $e'); }
    }
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  void _notice(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 14), child: Row(children: [
      const Text('Message', style: TextStyle(color: _msgInk, fontSize: 23, fontWeight: FontWeight.w900)),
      const Spacer(),
      IconButton(onPressed: () => _notice('New message search will be connected to user discovery.'), icon: const Icon(Icons.edit_square, color: _msgInk)),
    ])),
    const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: SargamUserSearchBar()),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
      _Shortcut(icon: Icons.notifications_active_rounded, title: 'Notifications', color: const Color(0xFFFF7798), onTap: () => _open(const _NoticePage())),
      _Shortcut(icon: Icons.family_restroom_rounded, title: 'Family Hub', color: const Color(0xFF8B70D6), onTap: () => _open(const FamilyHubScreen())),
      _Shortcut(icon: Icons.emoji_events_rounded, title: 'Official Events', color: const Color(0xFFE7A93C), onTap: () => _open(const OfficialEventsScreen())),
    ])),
    const SargamAdBanner(adUnitId: 'ca-app-pub-9915425221287241/7417534868'),
    const Padding(padding: EdgeInsets.fromLTRB(18, 18, 18, 8), child: Row(children: [
      Text('Direct Messages', style: TextStyle(color: _msgInk, fontSize: 16, fontWeight: FontWeight.w900)),
      Spacer(),
      Text('All chats', style: TextStyle(color: _msgMuted, fontSize: 11)),
    ])),
    Expanded(child: ListView.separated(
      itemCount: _loadingChats ? 1 : _chats.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 78, color: _msgLine),
      itemBuilder: (context, index) {
        if (_loadingChats) return const ListTile(title: Text('Loading messages...'));
        final chat = _chats[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          leading: Stack(children: [
            CircleAvatar(radius: 25, backgroundColor: chat.color,
              backgroundImage: (chat.avatarUrl?.trim().isNotEmpty ?? false) ? CachedNetworkImageProvider(chat.avatarUrl!.trim(), maxWidth: 150, maxHeight: 150) : null,
              child: (chat.avatarUrl?.trim().isNotEmpty ?? false) ? null : Text(chat.initial, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w900))),
            if (chat.online) const Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 6, backgroundColor: Colors.white, child: CircleAvatar(radius: 4, backgroundColor: Color(0xFF35B779)))),
          ]),
          title: Row(children: [Expanded(child: Text(chat.name, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w800, fontSize: 13))), Text(chat.time, style: const TextStyle(color: _msgMuted, fontSize: 10))]),
          subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Row(children: [
            Expanded(child: Text(chat.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _msgMuted, fontSize: 11))),
            if (chat.unread > 0) Container(width: 18, height: 18, alignment: Alignment.center, decoration: const BoxDecoration(color: _msgPink, shape: BoxShape.circle), child: Text('${chat.unread}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900))),
          ])),
          onTap: () => _open(DirectChatScreen(userId: chat.userId, name: chat.name, initial: chat.initial, color: chat.color, avatarUrl: chat.avatarUrl, vipLevel: chat.vipLevel, hasActiveAvatarFrame: chat.hasActiveAvatarFrame)),
        );
      },
    )),
  ]));
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.color, required this.onTap});
  final IconData icon; final String title; final Color color; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(15), child: Container(
    margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 3),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: _msgLine)),
    child: Column(children: [
      Container(width: 43, height: 43, decoration: BoxDecoration(color: color.withValues(alpha: .13), shape: BoxShape.circle), child: Icon(icon, color: color, size: 22)),
      const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(color: _msgInk, fontSize: 10, fontWeight: FontWeight.w800)),
    ]),
  )));
}

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({super.key, required this.userId, required this.name, required this.initial, required this.color, this.avatarUrl, this.vipLevel = 0, this.hasActiveAvatarFrame = false});
  final String userId, name, initial;
  final Color color;
  final String? avatarUrl;
  final int vipLevel;
  final bool hasActiveAvatarFrame;
  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}
class _DirectChatScreenState extends State<DirectChatScreen> {
  final DirectMessageService _service = DirectMessageService();
  final TextEditingController _controller = TextEditingController();
  final ImagePicker _mediaPicker = ImagePicker();
  List<Map<String, dynamic>> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  bool _loading = true;
  bool _sending = false;
  bool _isFollowing = false;
  bool _followsMe = false;
  bool _followBusy = false;
  String? _myAvatarUrl;
  String _myInitial = 'S';
  late String _recipientName = widget.name;
  String? _recipientAvatarUrl;
  late int _recipientVipLevel = widget.vipLevel;
  StreamSubscription<List<Map<String, dynamic>>>? _recipientProfileSubscription;

  @override
  void initState() {
    super.initState();
    _recipientAvatarUrl = widget.avatarUrl;
    _loadMessages();
    _loadHeaderState();
    _subscription = _service.watchMessages(widget.userId).listen((rows) {
      if (mounted) setState(() { _messages = rows; _loading = false; });
    }, onError: (Object error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live chat update failed: ' + error.toString())));
    });
    _recipientProfileSubscription = Supabase.instance.client
        .from('profiles').stream(primaryKey: ['id']).eq('id', widget.userId)
        .listen((rows) {
      if (!mounted || rows.isEmpty) return;
      final profile = rows.first;
      setState(() {
        final savedName = profile['display_name']?.toString().trim() ?? '';
        if (savedName.isNotEmpty) _recipientName = savedName;
        final savedAvatar = profile['avatar_url']?.toString().trim() ?? '';
        _recipientAvatarUrl = savedAvatar.isEmpty ? null : savedAvatar;
        _recipientVipLevel = (profile['vip_level'] as num?)?.toInt() ?? 0;
      });
    });
  }
  @override
  void dispose() {
    _subscription?.cancel();
    _recipientProfileSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openUserProfile(String userId) {
    if (userId.trim().isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => UserProfileScreen(userId: userId),
    ));
  }

  Widget _chatAvatar({required String? url, required String initial,
      required double radius, required bool framed, required VoidCallback onTap}) {
    final cleanUrl = url?.trim() ?? '';
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: widget.color,
      backgroundImage: cleanUrl.isEmpty ? null : CachedNetworkImageProvider(cleanUrl, maxWidth: 150, maxHeight: 150),
      child: cleanUrl.isEmpty ? Text(initial.isEmpty ? 'S' : initial[0].toUpperCase(),
        style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w900)) : null,
    );
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: framed
        ? Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(shape: BoxShape.circle,
              gradient: SweepGradient(colors: [Color(0xFFFFE7A0), Color(0xFFB77B20), Color(0xFFFFF0B5), Color(0xFFB77B20), Color(0xFFFFE7A0)])),
            child: avatar,
          )
        : avatar,
    );
  }


  Future<void> _loadHeaderState() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final values = await Future.wait<dynamic>([
        client.from('profiles').select('avatar_url,display_name,sid').eq('id', uid).maybeSingle(),
        client.from('singer_follows').select('follower_id').eq('follower_id', uid).eq('following_id', widget.userId).maybeSingle(),
        client.from('singer_follows').select('follower_id').eq('follower_id', widget.userId).eq('following_id', uid).maybeSingle(),
      ]);
      final me = values[0] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        _myAvatarUrl = me?['avatar_url'] as String?;
        final mine = (me?['display_name'] ?? 'S').toString();
        _myInitial = mine.isEmpty ? 'S' : mine[0].toUpperCase();
        _isFollowing = values[1] != null;
        _followsMe = values[2] != null;
      });
    } catch (_) {}
  }

  Future<void> _toggleFollow() async {
    if (_followBusy) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid == widget.userId) return;
    final previous = _isFollowing;
    final next = !previous;
    // Paint the follow state immediately; revert only if the server write fails.
    setState(() { _isFollowing = next; _followBusy = true; });
    try {
      final table = Supabase.instance.client.from('singer_follows');
      if (next) {
        await table.upsert({'follower_id': uid, 'following_id': widget.userId},
          onConflict: 'follower_id,following_id', ignoreDuplicates: true);
      } else {
        await table.delete().eq('follower_id', uid).eq('following_id', widget.userId);
      }
      await _loadHeaderState();
    } catch (e) {
      if (mounted) {
        setState(() => _isFollowing = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Follow update failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _chatMenu(String action) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    if (action == 'block') {
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Block this user?'),
        content: const Text('They will no longer be able to send you direct messages.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Block'))],
      ));
      if (ok == true) {
        try {
          await client.from('user_blocks').upsert({'blocker_id': uid, 'blocked_id': widget.userId},
            onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User blocked.')));
        } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Block failed: $e'))); }
      }
    } else if (action == 'report') {
      final reason = await showDialog<String>(context: context, builder: (ctx) {
        String selected = 'Harassment or bullying';
        return StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Report user'),
          content: DropdownButtonFormField<String>(
            value: selected,
            items: const ['Harassment or bullying','Spam or scam','Inappropriate content','Impersonation','Other']
              .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) setDialog(() => selected = v); }),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Submit report'))],
        ));
      });
      if (reason != null) {
        try {
          await client.from('content_reports').insert({'reporter_id': uid, 'reported_user_id': widget.userId,
            'reason': reason, 'details': 'Reported from direct message screen', 'status': 'pending'});
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted. Thank you.')));
        } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Report failed: $e'))); }
      }
    } else if (action == 'clear') {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Per-user chat clearing is not enabled yet; no messages were deleted.')));
    }
  }

  String _timeLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final h = date.hour.toString().padLeft(2, '0');
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _loadMessages() async {
    try {
      final rows = await _service.loadMessages(widget.userId);
      if (mounted) setState(() { _messages = rows; _loading = false; });
    } catch (e) {
      if (mounted) { setState(() => _loading = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load chat: $e'))); }
    }
  }

  Future<void> _pickAndSendMedia({required bool video}) async {
    if (_sending) return;
    try {
      final file = video
          ? await _mediaPicker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 1))
          : await _mediaPicker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 2048);
      if (file == null) return;
      if (video) {
        final controller = kIsWeb
            ? VideoPlayerController.networkUrl(Uri.parse(file.path))
            : VideoPlayerController.file(File(file.path));
        try {
          await controller.initialize();
          if (controller.value.duration > const Duration(minutes: 1)) {
            throw StateError('Video 1 minute se chhota hona chahiye.');
          }
        } finally {
          await controller.dispose();
        }
      }
      setState(() => _sending = true);
      await _service.sendMediaMessage(widget.userId, file, isVideo: video);
      await _loadMessages();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Media send nahi hua: \${e.toString().replaceFirst('StateError: ', '')}')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendDirectGift() async {
    if (_sending) return;
    await showStarMakerGiftBox(context,
      recipientId: widget.userId,
      recipientName: _recipientName,
      contextType: 'direct_message',
      contextId: widget.userId);
    if (mounted) await _loadMessages();
  }

  Future<void> _send() async {
    final value = _controller.text.trim();
    if (value.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _service.sendMessage(widget.userId, value);
      _controller.clear();
      await _loadMessages();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message failed: $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6F8),
    appBar: AppBar(
      backgroundColor: Colors.white,
      leading: const BackButton(color: _msgInk),
      titleSpacing: 0,
      title: InkWell(
        onTap: () => _openUserProfile(widget.userId),
        borderRadius: BorderRadius.circular(24),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _chatAvatar(url: _recipientAvatarUrl, initial: _recipientName, radius: 19,
            framed: widget.hasActiveAvatarFrame, onTap: () => _openUserProfile(widget.userId)),
          const SizedBox(width: 8),
          Flexible(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_recipientName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _recipientVipLevel > 0 ? const Color(0xFFFF4B5C) : _msgInk,
                fontWeight: FontWeight.w800, fontSize: 14)),
            const Text('Sargam Star ID', style: TextStyle(color: _msgMuted, fontSize: 9)),
          ])),
        ]),
      ),
      actions: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 9),
          child: OutlinedButton(
            onPressed: _followBusy ? null : _toggleFollow,
            style: OutlinedButton.styleFrom(
              backgroundColor: _isFollowing ? Colors.white : const Color(0xFFFF4B5C),
              foregroundColor: _isFollowing ? _msgInk : Colors.white,
              side: BorderSide(color: _isFollowing ? const Color(0xFFD9D9DE) : const Color(0xFFFF4B5C)),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 30),
              shape: const StadiumBorder(),
            ),
            child: _followBusy
              ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.5))
              : Text(_isFollowing ? (_followsMe ? 'Friends' : 'Following') : '+ Follow',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
          )),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: _msgInk),
          onSelected: _chatMenu,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'report', child: Text('Report')),
            PopupMenuItem(value: 'block', child: Text('Block')),
            PopupMenuItem(value: 'clear', child: Text('Clear Chat')),
          ],
        ),
      ],
    ),
    body: Column(children: [
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _messages.isEmpty
        ? const Center(child: Text('No messages yet. Say hello!'))
        : ListView.builder(padding: const EdgeInsets.all(14), cacheExtent: 500, itemCount: _messages.length, itemBuilder: (_, i) {
            final message = _messages[i];
            final mine = message['mine'] == true;
            final bubble = Container(
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(maxWidth: 270),
              decoration: BoxDecoration(color: mine ? const Color(0xFFFFDCE5) : Colors.white,
                borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (message['message_type'] == 'image' && (message['media_url'] as String?)?.isNotEmpty == true)
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(
                    message['media_url'] as String, width: 220, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Text('Photo unavailable'))),
                if (message['message_type'] == 'video' && (message['media_url'] as String?)?.isNotEmpty == true)
                  _DirectChatVideo(url: message['media_url'] as String),
                if (message['message_type'] == 'gift')
                  Container(width: 205, padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD36B), Color(0xFFFF8DAB)]), borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.card_giftcard_rounded, color: Color(0xFF54253B), size: 27),
                      const SizedBox(width: 9),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('GIFT RECEIVED', style: TextStyle(color: Color(0xFF54253B), fontSize: 9, fontWeight: FontWeight.w900)),
                        Text(message['body'] as String? ?? 'Gift', style: const TextStyle(color: Color(0xFF54253B), fontSize: 12, fontWeight: FontWeight.w800)),
                      ])),
                    ])),
                if ((message['message_type'] ?? 'text') == 'text' || message['message_type'] == null)
                  Text(message['body'] as String? ?? '', style: const TextStyle(color: _msgInk, fontSize: 12)),
                const SizedBox(height: 3),
                Text(_timeLabel(message['created_at']), style: const TextStyle(color: _msgMuted, fontSize: 8)),
              ]),
            );
            if (mine) {
              return Align(alignment: Alignment.centerRight,
                child: Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(
                  mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Flexible(child: bubble), const SizedBox(width: 7),
                    _chatAvatar(url: _myAvatarUrl, initial: _myInitial, radius: 15,
                      framed: false, onTap: () => _openUserProfile(Supabase.instance.client.auth.currentUser?.id ?? '')),
                  ])));
            }
            return Align(alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                  _chatAvatar(url: _recipientAvatarUrl, initial: _recipientName, radius: 15,
                    framed: widget.hasActiveAvatarFrame, onTap: () => _openUserProfile(widget.userId)),
                  const SizedBox(width: 7),
                  Flexible(child: bubble),
                ]),
              ),
            );
          })),
      SafeArea(top: false, child: Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(8, 8, 8, 8), child: Row(children: [
        IconButton(onPressed: () { final v = _controller.text; _controller.text = '$v🙂'; }, icon: const Icon(Icons.emoji_emotions_outlined, color: _msgMuted)),
        Expanded(child: TextField(controller: _controller, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: 'Type a message...', filled: true, fillColor: const Color(0xFFF1F2F4), contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
        IconButton(tooltip: 'Photo', onPressed: _sending ? null : () => _pickAndSendMedia(video: false), icon: const Icon(Icons.photo_outlined, color: _msgMuted)),
        IconButton(tooltip: 'Video (max 1 minute)', onPressed: _sending ? null : () => _pickAndSendMedia(video: true), icon: const Icon(Icons.videocam_outlined, color: _msgMuted)),
        IconButton(tooltip: 'Send gift', onPressed: _sending ? null : _sendDirectGift, icon: const Icon(Icons.card_giftcard_outlined, color: _msgPink)),
        TextButton(onPressed: _sending ? null : _send, child: const Text('Send', style: TextStyle(color: _msgPink, fontWeight: FontWeight.w800))),
      ]))),
    ]),
  );
}


class _DirectChatVideo extends StatefulWidget {
  const _DirectChatVideo({required this.url});
  final String url;
  @override
  State<_DirectChatVideo> createState() => _DirectChatVideoState();
}
class _DirectChatVideoState extends State<_DirectChatVideo> {
  late final VideoPlayerController _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  @override
  void initState() { super.initState(); _controller.initialize().then((_) { if (mounted) setState(() {}); }); }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () { if (!_controller.value.isInitialized) return; setState(() {
      _controller.value.isPlaying ? _controller.pause() : _controller.play();
    }); },
    child: Container(width: 220, height: 145, decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias, child: Stack(fit: StackFit.expand, children: [
        if (_controller.value.isInitialized) FittedBox(fit: BoxFit.cover,
          child: SizedBox(width: _controller.value.size.width, height: _controller.value.size.height, child: VideoPlayer(_controller))),
        Center(child: Icon(_controller.value.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
          color: Colors.white, size: 48)),
      ])),
  );
}

class _NoticePage extends StatefulWidget {
  const _NoticePage();
  @override
  State<_NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<_NoticePage> {
  final NotificationService _service = NotificationService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final rows = await _service.loadNotifications();
      if (mounted) setState(() { _items = rows; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _icon(String type) {
    if (type.contains('like')) return Icons.favorite;
    if (type.contains('follow')) return Icons.person_add;
    if (type.contains('gift')) return Icons.card_giftcard;
    if (type.contains('message')) return Icons.mail;
    return Icons.notifications;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _items.isEmpty
        ? const Center(child: Text('No notifications yet.'))
        : RefreshIndicator(onRefresh: _load, child: ListView.separated(
            itemCount: _items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = _items[index];
              final type = item['notification_type'] as String? ?? '';
              final read = item['read_at'] != null;
              return ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFFFFEDF2), child: Icon(_icon(type), color: _msgPink)),
                title: Text(item['actor_name'] as String? ?? 'SargamStar', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(item['message'] as String? ?? type),
                trailing: read ? null : const Icon(Icons.circle, color: _msgPink, size: 9),
                onTap: read ? null : () async {
                  try {
                    await _service.markRead(item['id'] as String);
                    if (mounted) setState(() => item['read_at'] = DateTime.now().toIso8601String());
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not mark notification read: ' + e.toString())));
                  }
                },
              );
            },
          )),
  );
}

class _ChatDemo {
  const _ChatDemo(this.userId, this.name, this.last, this.time, this.initial, this.color, this.unread, this.online, this.avatarUrl, this.vipLevel, this.hasActiveAvatarFrame);
  final String userId, name, last, time, initial;
  final Color color;
  final int unread;
  final bool online;
  final String? avatarUrl;
  final int vipLevel;
  final bool hasActiveAvatarFrame;
}
