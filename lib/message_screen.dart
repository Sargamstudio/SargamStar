import 'dart:async';
import 'package:flutter/material.dart';
import 'widgets/sargam_ad_banner.dart';
import 'services/direct_message_service.dart';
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

  @override
  void initState() { super.initState(); _loadChats(); }

  Future<void> _loadChats() async {
    try {
      final rows = await _service.loadConversations();
      if (!mounted) return;
      setState(() {
        _chats = rows.map((r) {
          final name = r['name'] as String? ?? 'Sargam Singer';
          final color = Color(0xFFFFD0DC + (name.hashCode.abs() % 3) * 0x000A0A0A);
          return _ChatDemo(r['user_id'] as String, name, r['last'] as String? ?? '', r['time'] as String? ?? '', name.isEmpty ? 'S' : name.substring(0, 1).toUpperCase(), color, r['unread'] as int? ?? 0, false, r['avatar_url'] as String?, (r['vip_level'] as num?)?.toInt() ?? 0, r['has_active_avatar_frame'] == true);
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
            CircleAvatar(radius: 25, backgroundColor: chat.color, child: Text(chat.initial, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w900))),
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
  List<Map<String, dynamic>> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  bool _loading = true;
  bool _sending = false;\n  String? _myAvatarUrl;\n  bool _myHasAvatarFrame = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _subscription = _service.watchMessages(widget.userId).listen((rows) {
      if (mounted) setState(() { _messages = rows; _loading = false; });
    }, onError: (Object error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live chat update failed: ' + error.toString())));
    });
  }
  @override
  void dispose() { _subscription?.cancel(); _controller.dispose(); super.dispose(); }

  Future<void> _loadMyAvatar() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final row = await Supabase.instance.client.from('profiles')
          .select('avatar_url,has_active_avatar_frame').eq('id', uid).maybeSingle();
      if (!mounted || row == null) return;
      setState(() {
        _myAvatarUrl = row['avatar_url'] as String?;
        _myHasAvatarFrame = row['has_active_avatar_frame'] == true;
      });
    } catch (_) {
      // Keep the initials fallback when profile photo loading fails.
    }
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
      backgroundImage: cleanUrl.isEmpty ? null : NetworkImage(cleanUrl),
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

  Future<void> _loadMessages() async {
    try {
      final rows = await _service.loadMessages(widget.userId);
      if (mounted) setState(() { _messages = rows; _loading = false; });
    } catch (e) {
      if (mounted) { setState(() => _loading = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load chat: $e'))); }
    }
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
    backgroundColor: const Color(0xFFF7F7FB),
    appBar: AppBar(backgroundColor: Colors.white, title: InkWell(
      onTap: () => _openUserProfile(widget.userId),
      borderRadius: BorderRadius.circular(24),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _chatAvatar(url: widget.avatarUrl, initial: widget.initial, radius: 18,
          framed: widget.hasActiveAvatarFrame, onTap: () => _openUserProfile(widget.userId)),
        const SizedBox(width: 9),
        Flexible(child: Text(widget.name, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w800, fontSize: 15))),
        if (widget.vipLevel > 0) ...[
          const SizedBox(width: 5),
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFB52E), size: 16),
        ],
      ]),
    )),
    body: Column(children: [
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _messages.isEmpty
        ? const Center(child: Text('No messages yet. Say hello!'))
        : ListView.builder(padding: const EdgeInsets.all(14), itemCount: _messages.length, itemBuilder: (_, i) {
            final message = _messages[i];
            final mine = message['mine'] == true;
            final bubble = Container(
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(maxWidth: 270),
              decoration: BoxDecoration(color: mine ? const Color(0xFFFFE7EE) : Colors.white,
                borderRadius: BorderRadius.circular(14)),
              child: Text(message['body'] as String? ?? '',
                style: const TextStyle(color: _msgInk, fontSize: 12)),
            );
            if (mine) {
              return Align(alignment: Alignment.centerRight,
                child: Padding(padding: const EdgeInsets.only(bottom: 9), child: bubble));
            }
            return Align(alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                  _chatAvatar(url: widget.avatarUrl, initial: widget.initial, radius: 16,
                    framed: widget.hasActiveAvatarFrame, onTap: () => _openUserProfile(widget.userId)),
                  const SizedBox(width: 7),
                  Flexible(child: bubble),
                ]),
              ),
            );
          })),
      SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
        Expanded(child: TextField(controller: _controller, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: 'Type a message...', filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
        IconButton(onPressed: _sending ? null : _send, icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, color: _msgPink)),
      ]))),
    ]),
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
