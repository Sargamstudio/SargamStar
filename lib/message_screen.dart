import 'dart:async';
import 'package:flutter/material.dart';
import 'services/direct_message_service.dart';
import 'services/notification_service.dart';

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
          return _ChatDemo(r['user_id'] as String, name, r['last'] as String? ?? '', r['time'] as String? ?? '', name.isEmpty ? 'S' : name.substring(0, 1).toUpperCase(), color, r['unread'] as int? ?? 0, false);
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
    Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
      _Shortcut(icon: Icons.notifications_active_rounded, title: 'Notifications', color: const Color(0xFFFF7798), onTap: () => _open(const _NoticePage())),
      _Shortcut(icon: Icons.family_restroom_rounded, title: 'Family Hub', color: const Color(0xFF8B70D6), onTap: () => _open(const FamilyHubScreen())),
      _Shortcut(icon: Icons.emoji_events_rounded, title: 'Official Events', color: const Color(0xFFE7A93C), onTap: () => _open(const _EventsPage())),
    ])),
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
          onTap: () => _open(_DirectChatPage(userId: chat.userId, name: chat.name, initial: chat.initial, color: chat.color)),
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

class FamilyHubScreen extends StatefulWidget {
  const FamilyHubScreen({super.key});
  @override
  State<FamilyHubScreen> createState() => _FamilyHubScreenState();
}

class _FamilyHubScreenState extends State<FamilyHubScreen> {
  final List<String> _messages = ['Welcome to our family! 🎉', 'Let us support each other and sing together.', 'Tonight family karaoke at 8 PM ❤️'];
  final TextEditingController _controller = TextEditingController();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  void _send() { final value = _controller.text.trim(); if (value.isEmpty) return; setState(() { _messages.add('You: $value'); _controller.clear(); }); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F7FB),
    appBar: AppBar(title: const Text('Family Hub', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.white),
    body: ListView(padding: const EdgeInsets.all(15), children: [
      Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6D56B5), Color(0xFFB36AAE)]), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.family_restroom_rounded, color: Colors.white, size: 27), const SizedBox(width: 9), const Expanded(child: Text('Sargam Stars Family', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17))), Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(15)), child: const Text('LEVEL 8', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10)))]),
        const SizedBox(height: 18),
        Row(children: [const Expanded(child: Text('Family EXP', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700))), Text('6,400 / 10,000', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11))]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: const LinearProgressIndicator(value: .64, minHeight: 9, backgroundColor: Colors.white30, color: Color(0xFFFFD166))),
        const SizedBox(height: 7), const Text('3,600 EXP to Family Level 9', style: TextStyle(color: Colors.white70, fontSize: 10)),
      ])),
      const SizedBox(height: 18),
      Row(children: [const Text('Family Members', style: TextStyle(color: _msgInk, fontSize: 16, fontWeight: FontWeight.w900)), const Spacer(), const Text('12 members', style: TextStyle(color: _msgMuted, fontSize: 11))]),
      const SizedBox(height: 8),
      Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: _msgLine)), child: Column(children: List.generate(_familyMembers.length, (i) {
        final m = _familyMembers[i];
        return Column(children: [
          ListTile(dense: true, leading: CircleAvatar(backgroundColor: m.color, child: Text(m.initial, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w900))), title: Text(m.name, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w800, fontSize: 12)), subtitle: Text(m.role, style: const TextStyle(color: _msgMuted, fontSize: 10)), trailing: i == 0 ? const Icon(Icons.workspace_premium_rounded, color: Color(0xFFE7A93C)) : Text('Lv.${m.level}', style: const TextStyle(color: _msgMuted, fontSize: 10))),
          if (i != _familyMembers.length - 1) const Divider(height: 1, indent: 70, color: _msgLine),
        ]);
      }))),
      const SizedBox(height: 18),
      const Text('Family Group Chat', style: TextStyle(color: _msgInk, fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Container(height: 300, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: _msgLine)), child: Column(children: [
        Expanded(child: ListView.builder(itemCount: _messages.length, itemBuilder: (_, i) => Align(alignment: _messages[i].startsWith('You:') ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), constraints: const BoxConstraints(maxWidth: 260), decoration: BoxDecoration(color: _messages[i].startsWith('You:') ? const Color(0xFFFFE7EE) : const Color(0xFFF1F1F6), borderRadius: BorderRadius.circular(13)), child: Text(_messages[i], style: const TextStyle(color: _msgInk, fontSize: 11)))))),
        Row(children: [
          Expanded(child: TextField(controller: _controller, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: 'Message family...', contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10), filled: true, fillColor: const Color(0xFFF5F5F8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
          IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: _msgPink)),
        ]),
      ])),
    ]),
  );
}

class _DirectChatPage extends StatefulWidget {
  const _DirectChatPage({required this.userId, required this.name, required this.initial, required this.color});
  final String userId, name, initial;
  final Color color;
  @override
  State<_DirectChatPage> createState() => _DirectChatPageState();
}
class _DirectChatPageState extends State<_DirectChatPage> {
  final DirectMessageService _service = DirectMessageService();
  final TextEditingController _controller = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  bool _loading = true;
  bool _sending = false;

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
    appBar: AppBar(backgroundColor: Colors.white, title: Row(children: [CircleAvatar(backgroundColor: widget.color, child: Text(widget.initial, style: const TextStyle(color: _msgInk))), const SizedBox(width: 9), Text(widget.name, style: const TextStyle(color: _msgInk, fontWeight: FontWeight.w800, fontSize: 15))])),
    body: Column(children: [
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _messages.isEmpty
        ? const Center(child: Text('No messages yet. Say hello!'))
        : ListView.builder(padding: const EdgeInsets.all(14), itemCount: _messages.length, itemBuilder: (_, i) {
            final message = _messages[i];
            final mine = message['mine'] == true;
            return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(12), constraints: const BoxConstraints(maxWidth: 270), decoration: BoxDecoration(color: mine ? const Color(0xFFFFE7EE) : Colors.white, borderRadius: BorderRadius.circular(14)), child: Text(message['body'] as String? ?? '', style: const TextStyle(color: _msgInk, fontSize: 12))));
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

class _EventsPage extends StatelessWidget {
  const _EventsPage();
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Official Events')), body: ListView(padding: const EdgeInsets.all(15), children: const [
    _EventTile(icon: Icons.mic, title: 'Open Mic Challenge', detail: 'Share your best live performance.'),
    _EventTile(icon: Icons.favorite, title: 'Duet Festival', detail: 'Find a partner and sing together.'),
    _EventTile(icon: Icons.emoji_events, title: 'Weekly Star Contest', detail: 'Earn points and climb the leaderboard.'),
  ]));
}
class _EventTile extends StatelessWidget {
  const _EventTile({required this.icon, required this.title, required this.detail});
  final IconData icon; final String title, detail;
  @override
  Widget build(BuildContext context) => Card(color: Colors.white, child: ListTile(leading: Icon(icon, color: _msgPink), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(detail), trailing: const Icon(Icons.chevron_right)));
}

class _ChatDemo {
  const _ChatDemo(this.userId, this.name, this.last, this.time, this.initial, this.color, this.unread, this.online);
  final String userId, name, last, time, initial; final Color color; final int unread; final bool online;
}
class _FamilyMember {
  const _FamilyMember(this.name, this.role, this.initial, this.color, this.level);
  final String name, role, initial; final Color color; final int level;
}
const _familyMembers = [
  _FamilyMember('Aarohi Sharma', 'Family Leader', 'A', Color(0xFFFFD0DC), 35),
  _FamilyMember('Rahul Verma', 'Co-Leader', 'R', Color(0xFFD6DFFF), 28),
  _FamilyMember('Meera Joshi', 'Elder', 'M', Color(0xFFFFE0B8), 22),
  _FamilyMember('Vikram Singh', 'Member', 'V', Color(0xFFD1F0E2), 18),
  _FamilyMember('Priya Das', 'Member', 'P', Color(0xFFE8D8FF), 16),
];
