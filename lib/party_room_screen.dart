import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/party_service.dart';
import 'services/party_voice_service.dart';

const Color _partyBg = Color(0xFF101018);
const Color _partyPanel = Color(0xFF1C1C29);
const Color _partyPink = Color(0xFFFF4D83);

InputDecoration _partyInputDecoration(String hint) => InputDecoration(
  hintText: hint,
  hintStyle: const TextStyle(color: Colors.white38),
  filled: true,
  fillColor: Colors.black26,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
);

class PartyRoomInfo {
  PartyRoomInfo({required this.id, String? dbId, required this.name, required this.host, this.hostUserId = '', required this.online, required this.level, required this.tags}) : dbId = dbId ?? id;
  final String id;
  final String dbId;
  final String hostUserId;
  final String name;
  final String host;
  final int online;
  final int level;
  final String tags;
}

/// Party discovery. Rooms are local sample data until the realtime backend is connected.
class PartyDiscoveryScreen extends StatefulWidget {
  const PartyDiscoveryScreen({super.key});
  @override
  State<PartyDiscoveryScreen> createState() => _PartyDiscoveryScreenState();
}

class _PartyDiscoveryScreenState extends State<PartyDiscoveryScreen> {
  int _tab = 0;
  final PartyService _service = PartyService();
  final List<PartyRoomInfo> _rooms = [];
  bool _loadingRooms = true;
  Set<String> _followingIds = <String>{};

  @override
  void initState() { super.initState(); _loadRooms(); }

  Future<void> _loadRooms() async {
    try {
      final results = await Future.wait([_service.loadOpenRooms(), _service.loadFollowingIds()]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final following = results[1] as Set<String>;
      if (!mounted) return;
      setState(() {
        _followingIds = following;
        _rooms.clear();
        for (final r in rows) {
          final hostId = r['host_id'] as String? ?? '';
          _rooms.add(PartyRoomInfo(id: r['room_code'] as String? ?? '', dbId: r['id'] as String, name: r['room_name'] as String? ?? 'Sargam Party', host: hostId.length > 6 ? hostId.substring(0, 6) : 'Singer', hostUserId: hostId, online: r['online_count'] as int? ?? 0, level: r['room_level'] as int? ?? 1, tags: r['room_language'] as String? ?? 'Open mic'));
        }
        _loadingRooms = false;
      });
    } catch (e) {
      if (mounted) { setState(() => _loadingRooms = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load rooms: ' + e.toString()))); }
    }
  }

  List<PartyRoomInfo> get _visibleRooms {
    if (_tab == 1) return _rooms.where((r) => _followingIds.contains(r.hostUserId)).toList();
    if (_tab == 2) return [..._rooms]..sort((a, b) => b.online.compareTo(a.online));
    if (_tab == 3) {
      final myId = Supabase.instance.client.auth.currentUser?.id;
      return _rooms.where((r) => r.hostUserId == myId).toList();
    }
    return _rooms;
  }

  Future<void> _createRoom() async {
    final name = TextEditingController();
    bool privateRoom = false;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _partyPanel,
          title: const Text('Create Party Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 32, style: const TextStyle(color: Colors.white), decoration: _partyInputDecoration('Room name')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: privateRoom, activeColor: _partyPink, title: const Text('Followers only', style: TextStyle(color: Colors.white)), onChanged: (v) => setDialogState(() => privateRoom = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white),
              onPressed: () { if (name.text.trim().isNotEmpty) Navigator.pop(dialogContext, {'name': name.text.trim(), 'private': privateRoom}); },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (!mounted || result == null) return;
    try {
      final row = await _service.createRoom(result['name'] as String, roomLevel: 1, followersOnly: result['private'] == true);
      final room = PartyRoomInfo(id: row['room_code'] as String, dbId: row['id'] as String, name: row['room_name'] as String, host: 'You', hostUserId: Supabase.instance.client.auth.currentUser?.id ?? '', online: 1, level: row['room_level'] as int? ?? 1, tags: result['private'] == true ? 'Followers only • Open mic' : 'Open mic');
      if (!mounted) return;
      setState(() => _rooms.insert(0, room));
      _openRoom(room);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Room creation failed: ' + e.toString())));
    }
  }

  void _openRoom(PartyRoomInfo room) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LivePartyRoomScreen(room: room)));
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _visibleRooms;
    return Theme(
      data: ThemeData.dark().copyWith(scaffoldBackgroundColor: _partyBg, colorScheme: const ColorScheme.dark(primary: _partyPink, surface: _partyPanel)),
      child: Scaffold(
        backgroundColor: _partyBg,
        body: SafeArea(child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            child: Row(children: [
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Party', style: TextStyle(fontSize: 27, color: Colors.white, fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Meet people • Sing together • Have fun', style: TextStyle(color: Colors.white54, fontSize: 11)),
              ])),
              IconButton(onPressed: _createRoom, icon: const Icon(Icons.add_circle, color: _partyPink, size: 31), tooltip: 'Create Room'),
            ]),
          ),
          SizedBox(height: 46, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            children: List.generate(4, (i) {
              const labels = ['Popular', 'Following', 'Active', 'My Room'];
              final selected = _tab == i;
              return GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 19),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: selected ? _partyPink : _partyPanel, borderRadius: BorderRadius.circular(22)),
                  child: Text(labels[i], style: TextStyle(color: selected ? Colors.white : Colors.white70, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, fontSize: 12)),
                ),
              );
            }),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 9),
            child: Row(children: [
              const Text('Active Rooms', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('${rooms.length} rooms', style: const TextStyle(color: Colors.white38, fontSize: 11)),
            ]),
          ),
          Expanded(child: _loadingRooms
            ? const Center(child: CircularProgressIndicator(color: _partyPink))
            : rooms.isEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.meeting_room_outlined, color: Colors.white30, size: 54),
                const SizedBox(height: 12),
                const Text('No rooms here yet', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                TextButton(onPressed: _createRoom, child: const Text('Create your room')),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
                itemCount: rooms.length,
                itemBuilder: (context, i) => _PartyRoomCard(room: rooms[i], onTap: () => _openRoom(rooms[i])),
              ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: SizedBox(width: double.infinity, height: 49, child: ElevatedButton.icon(
              onPressed: _createRoom,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Room', style: TextStyle(fontWeight: FontWeight.w900)),
              style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
            )),
          ),
        ])),
      ),
    );
  }
}

class _PartyRoomCard extends StatelessWidget {
  const _PartyRoomCard({required this.room, required this.onTap});
  final PartyRoomInfo room;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    color: _partyPanel,
    margin: const EdgeInsets.only(bottom: 11),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
    child: InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
        Container(width: 61, height: 61, decoration: BoxDecoration(gradient: const LinearGradient(colors: [_partyPink, Color(0xFF8B5CF6)]), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 31)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 5),
          Text('Host: ${room.host}  •  Lv.${room.level}', style: const TextStyle(color: Colors.white60, fontSize: 10)),
          const SizedBox(height: 6),
          Text(room.tags, style: const TextStyle(color: Colors.white38, fontSize: 10)),
        ])),
        const SizedBox(width: 7),
        Column(children: [
          const Icon(Icons.people_alt_rounded, color: Color(0xFFFF719B), size: 17),
          const SizedBox(height: 3),
          Text('${room.online}', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          const Icon(Icons.chevron_right_rounded, color: Colors.white38),
        ]),
      ])),
    ),
  );
}

class LivePartyRoomScreen extends StatefulWidget {
  const LivePartyRoomScreen({super.key, required this.room});
  final PartyRoomInfo room;
  @override
  State<LivePartyRoomScreen> createState() => _LivePartyRoomScreenState();
}

class _LivePartyRoomScreenState extends State<LivePartyRoomScreen> {
  late final List<_PartySeat?> _seats;
  final TextEditingController _chatController = TextEditingController();
  final PartyService _partyService = PartyService();
  final PartyVoiceService _voiceService = PartyVoiceService();
  final List<_ChatLine> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _messageSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _songSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _seatSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _memberSubscription;
  Timer? _presenceTimer;
  int _liveOnlineCount = 0;
  final List<String> _songQueue = <String>[];
  bool _micOn = false;
  bool _roomLocked = false;
  bool _stagePlaying = true;
  int _roomExp = 680;
  int _roomLevel = 12;
  int _selectedSeat = -1;
  int _stageIndex = 0;

  static const List<String> _scores = ['A', 'A+', 'S', 'SS', 'SSS'];
  static const List<String> _lyrics = ['Rang jo lagyo re...', 'Tere sang yaara...', 'Tu jo mila toh...', 'Dil se re, dil se re...'];

  @override
  void initState() {
    super.initState();
    _roomLevel = widget.room.level;
    _seats = List<_PartySeat?>.filled(8, null);
    _connectRoom();
  }

  Future<void> _connectRoom() async {
    try {
      await _partyService.joinRoom(widget.room.dbId);
      _presenceTimer?.cancel();
      _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
        try { await _partyService.touchRoomPresence(widget.room.dbId); } catch (_) {}
      });
      final roomStats = await _partyService.loadRoomStats(widget.room.dbId);
      final initial = await _partyService.loadMessages(widget.room.dbId);
      final queuedSongs = await _partyService.loadSongQueue(widget.room.dbId);
      final initialSeats = await _partyService.loadSeats(widget.room.dbId);
      final initialMembers = await _partyService.loadRoomMembers(widget.room.dbId);
      if (mounted) setState(() {
        _roomLevel = roomStats['level'] ?? 1;
        _roomExp = roomStats['points'] ?? 0;
        _liveOnlineCount = initialMembers.length;
        _applySeatRows(initialSeats);
        _messages.clear();
        _messages.addAll(initial.map((r) => _ChatLine(r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', false)));
        _songQueue..clear()..addAll(queuedSongs.map((r) => r['title'] as String? ?? 'Song'));
      });
      _songSubscription = _partyService.watchSongQueue(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() { _songQueue..clear()..addAll(rows.map((r) => r['title'] as String? ?? 'Song')); });
      }, onError: (Object error) { if (mounted) _info('Song queue update failed: ' + error.toString()); });
      _memberSubscription = _partyService.watchRoomMembers(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() => _liveOnlineCount = rows.length);
      }, onError: (Object error) { if (mounted) _info('Online count update failed: ' + error.toString()); });
      _seatSubscription = _partyService.watchSeats(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() => _applySeatRows(rows));
      }, onError: (Object error) { if (mounted) _info('Mic seat update failed: ' + error.toString()); });

      _messageSubscription = _partyService.watchMessages(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() {
          _messages.clear();
          _messages.addAll(rows.map((r) => _ChatLine(r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', false)));
        });
      }, onError: (Object error) { if (mounted) _info('Live chat update failed: ' + error.toString()); });
      try {
        await _voiceService.connect(widget.room.dbId);
      } catch (voiceError) {
        if (mounted) _info('Voice is not configured yet: ' + voiceError.toString());
      }
    } catch (e) { if (mounted) _info('Could not join party room: ' + e.toString()); }
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _songSubscription?.cancel();
    _seatSubscription?.cancel();
    _memberSubscription?.cancel();
    _presenceTimer?.cancel();
    _partyService.leaveRoom(widget.room.dbId);
    _voiceService.disconnect();
    _chatController.dispose();
    super.dispose();
  }

  int get _onlineCount => _liveOnlineCount;
  double get _levelProgress => (_roomExp % 1000) / 1000;

  void _info(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  Future<void> _togglePartyMic() async {
    if (_selectedSeat < 0) { _info('Take a mic seat first.'); return; }
    final enable = !_micOn;
    try {
      if (enable) {
        await _voiceService.connect(widget.room.dbId);
        await _voiceService.setMicrophoneEnabled(true);
      } else {
        await _voiceService.setMicrophoneEnabled(false);
      }
      await _partyService.setSeatMuted(widget.room.dbId, !enable);
      if (!mounted) return;
      setState(() {
        _micOn = enable;
        final seat = _seats[_selectedSeat]!;
        _seats[_selectedSeat] = seat.copyWith(muted: !enable);
      });
      _info(enable ? 'Live voice connected. Your microphone is on.' : 'Your microphone is muted.');
    } catch (e) {
      if (mounted) _info('Live voice could not connect: ' + e.toString());
    }
  }

  void _showLevelTasks() {
    final remaining = 1000 - (_roomExp % 1000);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 28), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
        const SizedBox(height: 18),
        const Text('Room Level & Daily Tasks', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 18),
        Row(children: [
          _levelBadge(),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Level $_roomLevel  →  Level ${_roomLevel + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text('$_roomExp / 1000 EXP  •  $remaining EXP remaining', style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ])),
        ]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _levelProgress, minHeight: 9, backgroundColor: Colors.white12, color: _partyPink)),
        const SizedBox(height: 22),
        const Text('Daily Tasks', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 10),
        _task(Icons.card_giftcard_rounded, 'Receive 5 gifts', '2 / 5', '+100 EXP'),
        _task(Icons.mic_rounded, 'Sing for 20 minutes', '12 / 20 min', '+150 EXP'),
        _task(Icons.people_alt_rounded, 'Invite 10 friends', '4 / 10', '+100 EXP'),
        _task(Icons.chat_bubble_outline_rounded, 'Send 30 chat messages', '18 / 30', '+50 EXP'),
        const SizedBox(height: 8),
        const Text('Demo progress: task completion syncs after the room server is connected.', style: TextStyle(color: Colors.white38, fontSize: 10)),
      ])),
    );
  }

  Widget _task(IconData icon, String title, String progress, String reward) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(children: [
      CircleAvatar(radius: 17, backgroundColor: Colors.white10, child: Icon(icon, color: _partyPink, size: 17)),
      const SizedBox(width: 10),
      Expanded(child: Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12))),
      Text(progress, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      const SizedBox(width: 9),
      Text(reward, style: const TextStyle(color: Color(0xFFFFD166), fontWeight: FontWeight.w800, fontSize: 10)),
    ]),
  );

  Widget _levelBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFC857), Color(0xFFFF8A3D)]), borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.workspace_premium_rounded, color: Color(0xFF4B2500), size: 18),
      const SizedBox(width: 4),
      Text('Lv.$_roomLevel', style: const TextStyle(color: Color(0xFF4B2500), fontWeight: FontWeight.w900, fontSize: 13)),
    ]),
  );

  Future<void> _takeSeat(int index) async {
    final current = _seats[index];
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (current != null) {
      if (current.userId == userId) {
        try {
          await _voiceService.setMicrophoneEnabled(false);
          await _voiceService.disconnect();
          await _partyService.leaveSeat(widget.room.dbId);
          if (mounted) setState(() { _selectedSeat = -1; _micOn = false; });
          _addSystemMessage('You left mic seat ${index + 1}.');
        } catch (e) { _info('Could not leave mic seat: ${e.toString()}'); }
      } else {
        _info('${current.name} is already on this seat.');
      }
      return;
    }
    if (_roomLocked) { _info('Room seats are locked by the host.'); return; }
    if (_seats.any((seat) => seat?.userId == userId)) {
      _info('You already have a mic seat.');
      return;
    }
    try {
      await _partyService.joinSeat(widget.room.dbId, index + 1);
      if (!mounted) return;
      setState(() { _selectedSeat = index; _micOn = false; });
      _addSystemMessage('You joined mic seat ${index + 1}.');
    } catch (e) {
      _info('This mic seat is no longer available: ${e.toString()}');
      try {
        final rows = await _partyService.loadSeats(widget.room.dbId);
        if (mounted) setState(() => _applySeatRows(rows));
      } catch (_) {}
    }
  }

  void _applySeatRows(List<Map<String, dynamic>> rows) {
    final currentId = Supabase.instance.client.auth.currentUser?.id;
    final next = List<_PartySeat?>.filled(8, null);
    var mySeat = -1;
    for (final row in rows) {
      final number = (row['seat_number'] as num?)?.toInt() ?? 0;
      if (number < 1 || number > 8) continue;
      final id = row['user_id'] as String? ?? '';
      final isMe = id == currentId;
      if (isMe) mySeat = number - 1;
      next[number - 1] = _PartySeat(
        name: isMe ? 'You' : (row['display_name'] as String? ?? 'Singer'),
        host: number == 1,
        muted: row['muted'] as bool? ?? true,
        userId: id,
      );
    }
    _seats.setAll(0, next);
    _selectedSeat = mySeat;
    if (mySeat < 0) _micOn = false;
  }

  void _seatOptions(int index) {
    final seat = _seats[index];
    if (seat == null) { _takeSeat(index); return; }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      builder: (context) => SafeArea(child: Wrap(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 4), child: Text(seat.host ? 'Host seat' : 'Mic seat ${index + 1} • ${seat.name}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800))),
        if (seat.userId == Supabase.instance.client.auth.currentUser?.id) ListTile(
          leading: Icon(seat.muted ? Icons.mic_off_rounded : Icons.mic_rounded, color: _partyPink),
          title: Text(seat.muted ? 'Unmute mic' : 'Mute mic', style: const TextStyle(color: Colors.white)),
          onTap: () async {
            Navigator.pop(context);
            try {
              await _partyService.setSeatMuted(widget.room.dbId, !seat.muted);
              if (seat.muted) {
                if (_selectedSeat != index) setState(() => _selectedSeat = index);
                await _togglePartyMic();
              } else {
                await _voiceService.setMicrophoneEnabled(false);
                await _partyService.setSeatMuted(widget.room.dbId, true);
                if (mounted) setState(() => _micOn = false);
              }
            } catch (e) { _info('Mic setting failed: ${e.toString()}'); }
          },
        ),
        if (seat.userId == Supabase.instance.client.auth.currentUser?.id) ListTile(
          leading: const Icon(Icons.exit_to_app_rounded, color: _partyPink),
          title: const Text('Leave seat', style: TextStyle(color: Colors.white)),
          onTap: () { Navigator.pop(context); _takeSeat(index); },
        ),
        if (seat.host) ListTile(
          leading: Icon(_roomLocked ? Icons.lock_open_rounded : Icons.lock_rounded, color: _partyPink),
          title: Text(_roomLocked ? 'Unlock guest seats' : 'Lock guest seats', style: const TextStyle(color: Colors.white)),
          onTap: () { Navigator.pop(context); setState(() => _roomLocked = !_roomLocked); },
        ),
      ])),
    );
  }

  void _addSystemMessage(String text) => setState(() => _messages.add(_ChatLine('System', text, true)));

  Future<void> _sendChat() async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final author = user?.userMetadata?['display_name'] as String? ?? 'Singer';
      await _partyService.sendMessage(widget.room.dbId, author, text);
      _chatController.clear();
    } catch (e) { _info('Message not sent: ' + e.toString()); }
  }

  void _showQueue() {
    final song = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _partyPanel,
        title: const Text('Queue a Song', style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: song, style: const TextStyle(color: Colors.white), decoration: _partyInputDecoration('Song name or singer')),
          const SizedBox(height: 12),
          ..._songQueue.map((s) => ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.music_note, color: _partyPink), title: Text(s, style: const TextStyle(color: Colors.white70, fontSize: 12)))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white),
            onPressed: () async {
              final value = song.text.trim();
              if (value.isEmpty) return;
              try {
                final user = Supabase.instance.client.auth.currentUser;
                final requester = user?.userMetadata?['display_name'] as String? ?? 'Singer';
                await _partyService.requestSong(widget.room.dbId, requester, value);
                final rows = await _partyService.loadSongQueue(widget.room.dbId);
                if (mounted) setState(() { _songQueue..clear()..addAll(rows.map((r) => r['title'] as String? ?? 'Song')); });
                if (context.mounted) Navigator.pop(context);
                if (mounted) _info('Song added to the shared room queue.');
              } catch (e) { if (mounted) _info('Song could not be queued: ' + e.toString()); }
            },
            child: const Text('Add to Queue'),
          ),
        ],
      ),
    ).whenComplete(song.dispose);
  }

  Future<void> _showGifts() async {
    try {
      final members = await _partyService.loadRoomMembers(widget.room.dbId);
      final currentId = Supabase.instance.client.auth.currentUser?.id;
      final recipients = members.where((m) => m['user_id'] != currentId).toList();
      if (!mounted) return;
      if (recipients.isEmpty) {
        _info('Another singer must join the room before you can send a gift.');
        return;
      }
      const gifts = [
        _Gift('Rose', '🌹', 10, 8),
        _Gift('Heart', '💖', 50, 40),
        _Gift('Mic', '🎤', 100, 80),
        _Gift('Crown', '👑', 500, 400),
      ];
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _partyPanel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Send a Gift to a Singer',
                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('Coins are deducted from your account. The singer receives diamonds.',
                style: TextStyle(color: Colors.white54, fontSize: 10), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Flexible(child: ListView(
                shrinkWrap: true,
                children: recipients.map((member) {
                  final recipientId = member['user_id'] as String;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Singer · ID ${recipientId.substring(0, 8)}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: gifts.map((gift) =>
                        OutlinedButton(
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            try {
                              final result = await _partyService.sendVirtualGift(
                                widget.room.dbId, recipientId,
                                gift.name.toLowerCase(),
                              );
                              final roomStats = await _partyService.loadRoomStats(widget.room.dbId);
                              if (!mounted) return;
                              setState(() {
                                _roomLevel = roomStats['level'] ?? _roomLevel;
                                _roomExp = roomStats['points'] ?? _roomExp;
                              });
                              _addSystemMessage('Gift sent: ${gift.name} ${gift.emoji} to singer ${recipientId.substring(0, 8)}.');
                              _info('${gift.name} sent! Remaining coins: ${result['remaining_coins']}.');
                            } catch (e) {
                              if (mounted) _info('Gift failed: ${e.toString()}');
                            }
                          },
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24)),
                          child: Text('${gift.emoji} ${gift.name} · ${gift.coins}'),
                        )).toList()),
                    ]),
                  );
                }).toList(),
              )),
            ]),
          ),
        ),
      );
    } catch (e) {
      if (mounted) _info('Could not load room singers: ${e.toString()}');
    }
  }

  void _showMiniGames() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(18), child: Text('Mini Games', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17))),
        ListTile(leading: const Icon(Icons.quiz_rounded, color: _partyPink), title: const Text('Music Quiz', style: TextStyle(color: Colors.white)), subtitle: const Text('Guess the song from a hint', style: TextStyle(color: Colors.white54)), onTap: () { Navigator.pop(context); _info('Music Quiz will be connected in the mini-games part.'); }),
        ListTile(leading: const Icon(Icons.casino_rounded, color: _partyPink), title: const Text('Truth or Dare', style: TextStyle(color: Colors.white)), subtitle: const Text('Play with people in this room', style: TextStyle(color: Colors.white54)), onTap: () { Navigator.pop(context); _info('Truth or Dare will be connected with room events later.'); }),
      ])),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData.dark().copyWith(scaffoldBackgroundColor: _partyBg, colorScheme: const ColorScheme.dark(primary: _partyPink, surface: _partyPanel)),
    child: Scaffold(
      backgroundColor: _partyBg,
      body: SafeArea(child: Column(children: [
        _buildHeader(),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(13, 7, 13, 10), child: Column(children: [
          _buildLevelProgress(),
          const SizedBox(height: 15),
          _buildSeats(),
          const SizedBox(height: 15),
          _buildStage(),
          const SizedBox(height: 13),
          _buildChat(),
        ]))),
        _buildActions(),
      ])),
    ),
  );

  Widget _buildHeader() => Container(
    padding: const EdgeInsets.fromLTRB(8, 7, 12, 12),
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
    child: Row(children: [
      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19)),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.room.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('ID: ${widget.room.id}  •  $_onlineCount online', style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ])),
      IconButton(onPressed: () => _info('Room sharing will be connected to the app share service.'), icon: const Icon(Icons.share_outlined, color: Colors.white70)),
      IconButton(onPressed: () => _info('Room settings are available to the host.'), icon: const Icon(Icons.more_vert_rounded, color: Colors.white70)),
    ]),
  );

  Widget _buildLevelProgress() => InkWell(
    onTap: _showLevelTasks,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF382B37), Color(0xFF29233A)]), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFC857).withValues(alpha: 0.25))),
      child: Row(children: [
        _levelBadge(),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Room EXP', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700))),
            Text('$_roomExp / 1000', style: const TextStyle(color: Color(0xFFFFD166), fontSize: 10, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _levelProgress, minHeight: 7, backgroundColor: Colors.white12, color: const Color(0xFFFFC857))),
          const SizedBox(height: 4),
          Text('${1000 - (_roomExp % 1000)} EXP to next level', style: const TextStyle(color: Colors.white54, fontSize: 9)),
        ])),
        const SizedBox(width: 7),
        const Icon(Icons.chevron_right_rounded, color: Colors.white54),
      ]),
    ),
  );

  Widget _buildSeats() => Container(
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 13),
    decoration: BoxDecoration(color: _partyPanel, borderRadius: BorderRadius.circular(18)),
    child: Column(children: [
      Row(children: [
        const Text('MIC SEATS', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
        const Spacer(),
        Text('${_seats.where((s) => s != null).length}/8 occupied', style: const TextStyle(color: Colors.white38, fontSize: 10)),
        IconButton(visualDensity: VisualDensity.compact, onPressed: () => setState(() => _roomLocked = !_roomLocked), icon: Icon(_roomLocked ? Icons.lock_rounded : Icons.lock_open_rounded, color: _roomLocked ? Colors.orangeAccent : Colors.white54, size: 17), tooltip: 'Lock/unlock guest seats'),
      ]),
      const SizedBox(height: 5),
      Center(child: _SeatWidget(index: 0, seat: _seats[0], crown: true, selected: _selectedSeat == 0, onTap: () => _seatOptions(0))),
      const SizedBox(height: 15),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 7,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 13, crossAxisSpacing: 5, childAspectRatio: 0.91),
        itemBuilder: (context, item) { final i = item + 1; return _SeatWidget(index: i, seat: _seats[i], selected: _selectedSeat == i, onTap: () => _seatOptions(i)); },
      ),
      const SizedBox(height: 4),
      const Text('Tap an empty seat to join • Tap a seat for options', style: TextStyle(color: Colors.white30, fontSize: 9)),
    ]),
  );

  Widget _buildStage() => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF33213D), Color(0xFF1A263B)]), border: Border.all(color: Colors.white10)),
    child: Column(children: [
      Row(children: [
        const Icon(Icons.graphic_eq_rounded, color: _partyPink, size: 18),
        const SizedBox(width: 7),
        const Expanded(child: Text('LIVE KARAOKE STAGE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)), child: const Text('● LIVE', style: TextStyle(color: Color(0xFFFF7373), fontSize: 9, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 14),
      const Text('🎵  Kesariya  •  Arijit Singh', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 15),
      AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: Text(_lyrics[_stageIndex % _lyrics.length], key: ValueKey(_stageIndex % _lyrics.length), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.35, fontWeight: FontWeight.w900))),
      const SizedBox(height: 13),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('VOICE SCORE', style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 1)),
        const SizedBox(width: 10),
        Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFFFC857), borderRadius: BorderRadius.circular(20)), child: Text(_scores[_stageIndex % _scores.length], style: const TextStyle(color: Color(0xFF4B2500), fontSize: 14, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(onPressed: () => setState(() { _stagePlaying = !_stagePlaying; if (_stagePlaying) _stageIndex++; }), icon: Icon(_stagePlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: Colors.white, size: 31)),
        Text(_stagePlaying ? 'Stage preview playing' : 'Stage preview paused', style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ]),
      const SizedBox(height: 4),
      const Text('Demo lyrics and grade display • real audio scoring is not connected', textAlign: TextAlign.center, style: TextStyle(color: Colors.white30, fontSize: 9)),
    ]),
  );

  Widget _buildChat() => Container(
    height: 238,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 9),
    decoration: BoxDecoration(color: _partyPanel, borderRadius: BorderRadius.circular(17)),
    child: Column(children: [
      Row(children: [
        const Icon(Icons.forum_rounded, color: _partyPink, size: 17),
        const SizedBox(width: 7),
        const Text('Room Chat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
        const Spacer(),
        Text('${_messages.length} messages', style: const TextStyle(color: Colors.white38, fontSize: 9)),
      ]),
      const Divider(color: Colors.white10, height: 15),
      Expanded(child: ListView.builder(
        reverse: true,
        itemCount: _messages.length,
        itemBuilder: (context, i) {
          final m = _messages[_messages.length - 1 - i];
          return Padding(padding: const EdgeInsets.only(bottom: 7), child: RichText(text: TextSpan(children: [
            TextSpan(text: '${m.name}: ', style: TextStyle(color: m.system ? const Color(0xFFFFC857) : const Color(0xFFFF8CAE), fontSize: 10, fontWeight: FontWeight.w900)),
            TextSpan(text: m.text, style: TextStyle(color: m.system ? Colors.white54 : Colors.white.withValues(alpha: 0.9), fontSize: 10)),
          ])));
        },
      )),
      Row(children: [
        Expanded(child: TextField(
          controller: _chatController,
          style: const TextStyle(color: Colors.white, fontSize: 11),
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _sendChat(),
          decoration: InputDecoration(hintText: 'Say something...', hintStyle: const TextStyle(color: Colors.white30, fontSize: 10), filled: true, fillColor: Colors.black.withValues(alpha: 0.18), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)),
        )),
        const SizedBox(width: 7),
        InkWell(onTap: _sendChat, borderRadius: BorderRadius.circular(30), child: const CircleAvatar(radius: 18, backgroundColor: _partyPink, child: Icon(Icons.send_rounded, color: Colors.white, size: 16))),
      ]),
    ]),
  );

  Widget _buildActions() => Container(
    padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
    decoration: const BoxDecoration(color: Color(0xFF191923), border: Border(top: BorderSide(color: Colors.white10))),
    child: SafeArea(top: false, child: Row(children: [
      _ActionIcon(icon: _micOn ? Icons.mic_rounded : Icons.mic_off_rounded, label: _micOn ? 'Mic On' : 'Mic Off', active: _micOn, onTap: _togglePartyMic),
      const SizedBox(width: 5),
      Expanded(child: SizedBox(height: 43, child: ElevatedButton.icon(
        onPressed: _showQueue,
        icon: const Icon(Icons.queue_music_rounded, size: 18),
        label: const Text('Queue Song', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
        style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), padding: const EdgeInsets.symmetric(horizontal: 8)),
      ))),
      const SizedBox(width: 5),
      _ActionIcon(icon: Icons.sports_esports_rounded, label: 'Games', onTap: _showMiniGames),
      const SizedBox(width: 5),
      _ActionIcon(icon: Icons.card_giftcard_rounded, label: 'Gifts', active: true, onTap: _showGifts),
    ])),
  );
}

class _PartySeat {
  const _PartySeat({required this.name, required this.host, required this.muted, required this.userId});
  final String name;
  final bool host;
  final bool muted;
  final String userId;
  _PartySeat copyWith({String? name, bool? host, bool? muted, String? userId}) => _PartySeat(
    name: name ?? this.name, host: host ?? this.host, muted: muted ?? this.muted,
    userId: userId ?? this.userId,
  );
}

class _SeatWidget extends StatelessWidget {
  const _SeatWidget({required this.index, required this.seat, required this.onTap, this.crown = false, this.selected = false});
  final int index;
  final _PartySeat? seat;
  final VoidCallback onTap;
  final bool crown;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final occupied = seat != null;
    final color = selected ? _partyPink : occupied ? const Color(0xFF7452A8) : const Color(0xFF30303D);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: crown ? 66 : 54,
            height: crown ? 66 : 54,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: selected ? Colors.white : occupied ? const Color(0xFFB99BFF) : Colors.white24, width: selected ? 2.5 : 1.3)),
            child: Center(child: occupied ? Text(seat!.name == 'You' ? 'Y' : seat!.name.substring(0, 1).toUpperCase(), style: TextStyle(color: Colors.white, fontSize: crown ? 24 : 20, fontWeight: FontWeight.w900)) : Icon(Icons.add_rounded, color: Colors.white54, size: crown ? 28 : 23)),
          ),
          if (crown) const Positioned(top: -12, left: 22, child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFC857), size: 23)),
          if (occupied && seat!.muted) const Positioned(right: -2, bottom: 0, child: CircleAvatar(radius: 10, backgroundColor: Color(0xFF3A3035), child: Icon(Icons.mic_off_rounded, color: Colors.white, size: 11))),
          if (occupied && !seat!.muted) const Positioned(right: -2, bottom: 0, child: CircleAvatar(radius: 10, backgroundColor: Color(0xFF277B58), child: Icon(Icons.mic_rounded, color: Colors.white, size: 11))),
        ]),
        const SizedBox(height: 5),
        Text(occupied ? seat!.name : 'Seat ${index + 1}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: occupied ? Colors.white : Colors.white54, fontSize: crown ? 10 : 9, fontWeight: FontWeight.w700)),
        if (crown) const Text('HOST', style: TextStyle(color: Color(0xFFFFC857), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ]),
    );
  }
}

class _ChatLine {
  const _ChatLine(this.name, this.text, this.system);
  final String name;
  final String text;
  final bool system;
}
class _Gift {
  const _Gift(this.name, this.emoji, this.coins, this.exp);
  final String name;
  final String emoji;
  final int coins;
  final int exp;
}
class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, required this.label, required this.onTap, this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(width: 48, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: active ? const Color(0xFFFF719B) : Colors.white70, size: 21),
      const SizedBox(height: 3),
      Text(label, style: TextStyle(color: active ? const Color(0xFFFF719B) : Colors.white54, fontSize: 8, fontWeight: FontWeight.w700)),
    ])),
  );
}
