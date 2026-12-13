import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/party_service.dart';
import 'services/party_voice_service.dart';
import 'onboarding_auth_screen.dart';
import 'widgets/luxury_gift_effect.dart';

const Color _partyBg = Color(0xFF101018);
const Color _partyPanel = Color(0xFF1C1C29);
const Color _partyPink = Color(0xFFFF4D83);

class _RoomWallpaperTheme {
  const _RoomWallpaperTheme({required this.id, required this.title, required this.subtitle, required this.colors, required this.icon});
  final String id;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final IconData icon;
}

const List<_RoomWallpaperTheme> _roomWallpaperThemes = [
  _RoomWallpaperTheme(id: 'neon_laser_stage', title: 'Neon Laser Stage', subtitle: 'Dark blue & pink laser beams', colors: [Color(0xFF071A42), Color(0xFF31164F), Color(0xFF101018)], icon: Icons.graphic_eq_rounded),
  _RoomWallpaperTheme(id: 'royal_golden_palace', title: 'Royal Golden Palace', subtitle: 'Warm gold & deep velvet', colors: [Color(0xFF51310F), Color(0xFF25142A), Color(0xFF100D18)], icon: Icons.workspace_premium_rounded),
  _RoomWallpaperTheme(id: 'romantic_starry_night', title: 'Romantic Starry Night', subtitle: 'Deep purple & starlight', colors: [Color(0xFF27134F), Color(0xFF111B42), Color(0xFF100D1C)], icon: Icons.nightlight_round),
  _RoomWallpaperTheme(id: 'cyberpunk_music_club', title: 'Cyberpunk Music Club', subtitle: 'Electric cyan & violet', colors: [Color(0xFF063B50), Color(0xFF40205F), Color(0xFF100D1C)], icon: Icons.bolt_rounded),
  _RoomWallpaperTheme(id: 'rose_petal_party', title: 'Rose Petal Party', subtitle: 'Deep crimson & soft pink', colors: [Color(0xFF59152E), Color(0xFF32152F), Color(0xFF120D19)], icon: Icons.local_florist_rounded),
];

InputDecoration _partyInputDecoration(String hint) => InputDecoration(
  hintText: hint,
  hintStyle: const TextStyle(color: Colors.white38),
  filled: true,
  fillColor: Colors.black26,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
);

class PartyRoomInfo {
  PartyRoomInfo({required this.id, String? dbId, required this.name, required this.host, this.hostUserId = '', required this.online, required this.level, required this.tags, this.coverUrl, this.todayGiftCoinsReceived = 0}) : dbId = dbId ?? id;
  final String id;
  final String dbId;
  final String hostUserId;
  final String name;
  final String host;
  final int online;
  final int level;
  final String tags;
  final String? coverUrl;
  final int todayGiftCoinsReceived;
  PartyRoomInfo copyWith({String? coverUrl}) => PartyRoomInfo(id: id, dbId: dbId, name: name, host: host, hostUserId: hostUserId, online: online, level: level, tags: tags, coverUrl: coverUrl ?? this.coverUrl, todayGiftCoinsReceived: todayGiftCoinsReceived);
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
  int currentUserLevel = 1;
  bool hasCreatedRoom = false;
  PartyRoomInfo? _myRoom;

  int _asInt(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

  @override
  void initState() { super.initState(); _loadRooms(); }

  Future<void> _loadRooms() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      final tasks = <Future<dynamic>>[_service.loadOpenRooms(), _service.loadFollowingIds()];
      if (user != null) {
        tasks.add(client.from('singer_progress').select('level').eq('user_id', user.id).maybeSingle());
        tasks.add(client.from('party_rooms').select().eq('host_id', user.id).order('created_at', ascending: false).limit(1).maybeSingle());
      }
      final values = await Future.wait(tasks);
      final rows = values[0] as List<Map<String, dynamic>>;
      final following = values[1] as Set<String>;
      final levelRow = user == null ? null : values[2] as Map<String, dynamic>?;
      final ownRow = user == null ? null : values[3] as Map<String, dynamic>?;
      final mapped = <PartyRoomInfo>[];
      for (final row in rows) {
        final hostId = row['host_id'] as String? ?? '';
        mapped.add(PartyRoomInfo(
          id: row['room_code']?.toString() ?? '',
          dbId: row['id'] as String,
          name: row['room_name'] as String? ?? 'Sargam Party',
          host: row['host_name'] as String? ?? (hostId.length > 6 ? hostId.substring(0, 6) : 'Singer'),
          hostUserId: hostId,
          online: _asInt(row['online_count']),
          level: _asInt(row['room_level']) < 1 ? 1 : _asInt(row['room_level']),
          tags: row['room_language'] as String? ?? 'Open mic',
          coverUrl: row['room_background_url'] as String?,
          todayGiftCoinsReceived: _asInt(row['today_gift_coins'] ?? row['gift_coins_today']),
        ));
      }
      PartyRoomInfo? own;
      if (ownRow != null) {
        final hostId = ownRow['host_id'] as String? ?? '';
        own = PartyRoomInfo(
          id: ownRow['room_code']?.toString() ?? '',
          dbId: ownRow['id'] as String,
          name: ownRow['room_name'] as String? ?? 'My Party Room',
          host: 'You', hostUserId: hostId, online: 0,
          level: _asInt(ownRow['room_level']) < 1 ? 1 : _asInt(ownRow['room_level']),
          tags: ownRow['room_language'] as String? ?? 'Open mic',
          coverUrl: ownRow['room_background_url'] as String?,
        );
        if (!mapped.any((room) => room.dbId == own!.dbId)) mapped.insert(0, own);
      }
      if (!mounted) return;
      setState(() {
        _rooms..clear()..addAll(mapped);
        _followingIds = following;
        currentUserLevel = _asInt(levelRow?['level']);
        if (currentUserLevel < 1) currentUserLevel = 1;
        _myRoom = own;
        hasCreatedRoom = own != null;
        _loadingRooms = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingRooms = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load rooms: ' + e.toString())));
      }
    }
  }

  List<PartyRoomInfo> get _visibleRooms {
    if (_tab == 1) return _rooms.where((r) => _followingIds.contains(r.hostUserId)).toList();
    if (_tab == 3) return _rooms.where((r) => r.hostUserId == Supabase.instance.client.auth.currentUser?.id).toList();
    final result = [..._rooms];
    if (_tab == 0 || _tab == 2) {
      result.sort((a, b) => ((b.online * 100) + b.todayGiftCoinsReceived).compareTo((a.online * 100) + a.todayGiftCoinsReceived));
    }
    return result;
  }

  String _coins(int value) {
    if (value >= 1000000) return (value / 1000000).toStringAsFixed(1) + 'M';
    if (value >= 1000) return (value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1) + 'K';
    return value.toString();
  }

  Future<void> _showLevelRequired() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF22213A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFC857))),
      title: const Text('Level 10 Required', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: Text('Level 10 Required: Your ID must reach Level 10 to create a Party Room (Current: Lv.' + currentUserLevel.toString() + ').',
        style: const TextStyle(color: Colors.white70, height: 1.45)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it'))],
    ),
  );

  Future<void> _createRoom() async {
    if (hasCreatedRoom) {
      if (_myRoom != null) _openRoom(_myRoom!);
      return;
    }
    if (currentUserLevel < 10) { await _showLevelRequired(); return; }
    final name = TextEditingController();
    bool privateRoom = false;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        backgroundColor: _partyPanel,
        title: const Text('Create Party Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 32, style: const TextStyle(color: Colors.white), decoration: _partyInputDecoration('Room name')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: privateRoom, activeColor: _partyPink,
            title: const Text('Followers only', style: TextStyle(color: Colors.white)),
            onChanged: (v) => setDialogState(() => privateRoom = v)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white),
            onPressed: () { if (name.text.trim().isNotEmpty) Navigator.pop(dialogContext, {'name': name.text.trim(), 'private': privateRoom}); },
            child: const Text('Create'),
          ),
        ],
      )),
    );
    name.dispose();
    if (!mounted || result == null) return;
    try {
      final row = await _service.createRoom(result['name'] as String, roomLevel: 1, followersOnly: result['private'] == true);
      final room = PartyRoomInfo(
        id: row['room_code']?.toString() ?? '', dbId: row['id'] as String,
        name: row['room_name'] as String, host: 'You',
        hostUserId: Supabase.instance.client.auth.currentUser?.id ?? '',
        online: 1, level: _asInt(row['room_level']) < 1 ? 1 : _asInt(row['room_level']),
        tags: result['private'] == true ? 'Followers only • Open mic' : 'Open mic',
        coverUrl: row['room_background_url'] as String?,
      );
      if (!mounted) return;
      setState(() { _rooms.insert(0, room); _myRoom = room; hasCreatedRoom = true; });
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
            ]),
          ),
          SizedBox(height: 46, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12), scrollDirection: Axis.horizontal,
            children: List.generate(4, (i) {
              const labels = ['Popular', 'Following', 'Active', 'My Room'];
              final selected = _tab == i;
              return GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 19), alignment: Alignment.center,
                  decoration: BoxDecoration(color: selected ? _partyPink : _partyPanel, borderRadius: BorderRadius.circular(22)),
                  child: Text(labels[i], style: TextStyle(color: selected ? Colors.white : Colors.white70, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, fontSize: 12)),
                ),
              );
            }),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 9),
            child: Row(children: [
              Text(_tab == 3 ? 'My Room' : _tab == 1 ? 'Following Rooms' : _tab == 2 ? 'Active Rooms' : 'Popular Rooms',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              const Spacer(), Text(rooms.length.toString() + ' rooms', style: const TextStyle(color: Colors.white38, fontSize: 11)),
            ]),
          ),
          Expanded(child: _loadingRooms
            ? const Center(child: CircularProgressIndicator(color: _partyPink))
            : rooms.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.meeting_room_outlined, color: Colors.white30, size: 54),
                  const SizedBox(height: 12),
                  const Text('No rooms here yet', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                  if (hasCreatedRoom && _myRoom != null) TextButton(onPressed: () => _openRoom(_myRoom!), child: const Text('Enter My Room')),
                ]))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 18), itemCount: rooms.length,
                  itemBuilder: (context, i) => _PartyRoomCard(room: rooms[i], rank: i + 1, giftHeat: _coins(rooms[i].todayGiftCoinsReceived), onTap: () => _openRoom(rooms[i])),
                ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: SizedBox(width: double.infinity, height: 49,
              child: hasCreatedRoom
                ? OutlinedButton(onPressed: _myRoom == null ? _loadRooms : () => _openRoom(_myRoom!),
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFD36B), side: const BorderSide(color: Color(0xFFFFD36B)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                    child: const Text('Enter My Room', style: TextStyle(fontWeight: FontWeight.w900)))
                : ElevatedButton.icon(onPressed: _createRoom, icon: const Icon(Icons.add_rounded),
                    label: const Text('Create Room', style: TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)))),
            ),
          ),
        ])),
      ),
    );
  }
}

class _PartyRoomCard extends StatelessWidget {
  const _PartyRoomCard({required this.room, required this.onTap, required this.rank, required this.giftHeat});
  final PartyRoomInfo room;
  final VoidCallback onTap;
  final int rank;
  final String giftHeat;

  @override
  Widget build(BuildContext context) {
    final hot = rank == 1;
    return Card(
      color: const Color(0xFF1C1B33), elevation: 0, margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14), onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(children: [
            SizedBox(width: 68, height: 68, child: Stack(clipBehavior: Clip.none, children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child:
                room.coverUrl != null && room.coverUrl!.isNotEmpty
                  ? Image.network(room.coverUrl!, width: 68, height: 68, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _coverFallback())
                  : _coverFallback()),
              if (hot) Positioned(left: 3, top: 3, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFFFC857), borderRadius: BorderRadius.circular(7),
                  boxShadow: const [BoxShadow(color: Color(0x99FFC857), blurRadius: 12, spreadRadius: 1)]),
                child: const Text('#1 HOT 👑', style: TextStyle(color: Color(0xFF38240A), fontSize: 7, fontWeight: FontWeight.w900)))),
              Positioned(left: 4, bottom: 4, child: _LiveEqualizerBadge()),
            ])),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 4),
              Text('ID: ' + (room.id.isEmpty ? '—' : room.id), maxLines: 1, style: const TextStyle(color: Color(0xFFFFD36B), fontSize: 9, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Host: ' + room.host + '  •  Lv.' + room.level.toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 9)),
            ])),
            const SizedBox(width: 7),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              Text('#' + rank.toString(), style: TextStyle(color: hot ? const Color(0xFFFFD36B) : Colors.white54, fontSize: 10, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.people_alt_rounded, color: Color(0xFFFF719B), size: 12), const SizedBox(width: 3),
                Text(room.online.toString(), style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF9B45), size: 12), const SizedBox(width: 3),
                Text(giftHeat, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _coverFallback() => Container(width: 68, height: 68,
    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF30245C), Color(0xFF9D3C78)])),
    child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 28));
}

class _LiveEqualizerBadge extends StatefulWidget {
  @override
  State<_LiveEqualizerBadge> createState() => _LiveEqualizerBadgeState();
}
class _LiveEqualizerBadgeState extends State<_LiveEqualizerBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat(reverse: true);
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, __) {
      final t = _controller.value;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        decoration: BoxDecoration(color: Colors.black.withOpacity(.72), borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(width: 2, height: 4 + t * 5, decoration: BoxDecoration(color: const Color(0xFF63F5B1), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 2),
          Container(width: 2, height: 10 - t * 4, decoration: BoxDecoration(color: const Color(0xFF63F5B1), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 2),
          Container(width: 2, height: 5 + t * 4, decoration: BoxDecoration(color: const Color(0xFF63F5B1), borderRadius: BorderRadius.circular(2))),
        ]),
      );
    },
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
  final List<Map<String, dynamic>> activeUsers = <Map<String, dynamic>>[];
  final Map<String, String> _seatAvatarUrls = <String, String>{};
  final Set<String> _seatAvatarLoadsInFlight = <String>{};
  String? _hostAvatarUrl;
  final ImagePicker _imagePicker = ImagePicker();
  StreamSubscription<List<Map<String, dynamic>>>? _roomSettingsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _roomEventsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _micRequestsSubscription;
  List<Map<String, dynamic>> _pendingMicRequests = <Map<String, dynamic>>[];
  String? _floatingReaction;
  String? _floatingGiftBanner;
  Map<String, dynamic>? _luxuryGiftData;
  Map<String, dynamic>? _sideGiftData;
  Timer? _luxuryGiftTimer;
  Map<String, dynamic>? _angelWingEntry;
  String? _activeGame;
  Timer? _reactionTimer;
  Timer? _giftTimer;
  Timer? _angelWingTimer;
  String _roomDisplayName = '';
  DateTime? _roomJoinedAt;
  String _roomBackgroundTheme = 'neon_laser_stage';
  String? _roomBackgroundUrl;
  final List<String> _songQueue = <String>[];
  bool _micOn = false;
  bool _roomLocked = false;
  int _roomExp = 0;
  int _todayTaskExp = 0;
  DateTime _dailyTaskDate = DateTime.now();
  final Set<String> _claimedDailyTasks = <String>{};
  int _roomGiftCoinTotal = 0;
  int _roomTotalStars = 0;
  int _roomLevel = 1;
  int _selectedSeat = -1;
  String? _activeSongTitle;
  Timer? _songFinishTimer;
  Timer? _scoreCardTimer;
  bool _showFinalScoreCard = false;
  String _finalSingerName = 'Singer';
  String _finalSongTitle = 'Tum Hi Ho';
  int _finalScore = 2480;
  String _finalGrade = 'SSS';
  bool get isOnMicSeat => _selectedSeat >= 0;
  bool get isCurrentSinger => _micOn;
  bool _isMultiMode = true;
  bool _roomMinimized = false;
  final Map<String, String> _memberRoles = <String, String>{};
  // Local UI mirror; the database ban is authoritative across devices and app restarts.
  final Map<String, DateTime> kickedUsersBanExpiry = <String, DateTime>{};
  final Set<String> _mutedUserIds = <String>{};
  bool _myMuted = false;
  String get _myRole {
    final uid = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (uid.isNotEmpty && uid == widget.room.hostUserId) return 'Owner';
    return _memberRoles[uid] ?? 'Member';
  }
  String _roleLabel(String role) => switch (role) {
    'host' => 'Owner', 'co_owner' => 'Co-owner', 'admin' => 'Admin',
    'lead_singer' => 'Lead Singer', 'singer' => 'Member', _ => role,
  };
  List<Map<String, dynamic>> _includeCurrentUserPresence(List<Map<String, dynamic>> rows) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty || rows.any((row) => row['user_id'] == uid)) return rows;
    return <Map<String, dynamic>>[...rows, {
      'user_id': uid,
      'member_role': uid == widget.room.hostUserId ? 'host' : 'singer',
      'is_muted': false,
      'joined_at': DateTime.now().toUtc().toIso8601String(),
    }];
  }

  void _applyMemberRows(List<Map<String, dynamic>> rows) {
    _memberRoles..clear()..addEntries(rows.map((r) => MapEntry(r['user_id'] as String, _roleLabel(r['member_role'] as String? ?? 'singer'))));
    _mutedUserIds
      ..clear()
      ..addAll(rows.where((r) => r['is_muted'] == true).map((r) => r['user_id'] as String));
    final myId = Supabase.instance.client.auth.currentUser?.id;
    _myMuted = myId != null && _mutedUserIds.contains(myId);
    for (var i = 0; i < _seats.length; i++) {
      final seat = _seats[i];
      if (seat != null) {
        _seats[i] = seat.copyWith(role: _memberRoles[seat.userId] ?? (seat.userId == widget.room.hostUserId ? 'Owner' : 'Member'));
      }
    }
  }
  bool get _canSwitchMode => _myRole == 'Owner' || _myRole == 'Co-owner';
  bool get _canManageRoles => _myRole == 'Owner' || _myRole == 'Co-owner' || _myRole == 'Admin';
  int get _expTarget => getTargetExpForLevel(_roomLevel);
  int get _dailyTaskCap => getDailyTaskCapForLevel(_roomLevel);
  double get _todayTaskProgress => (_todayTaskExp / _dailyTaskCap).clamp(0.0, 1.0);

  int getTargetExpForLevel(int level) {
    final offset = (level < 1 ? 1 : level) - 1;
    return 20000 + (offset * 25000) + (offset * (offset - 1) * 5000);
  }

  int getDailyTaskCapForLevel(int level) {
    if (level <= 1) return 1200;
    if (level == 2) return 1800;
    if (level == 3) return 2500;
    return 2500 + ((level - 3) * 700);
  }

  void _resetDailyTasksIfNeeded() {
    final now = DateTime.now();
    if (_dailyTaskDate.year != now.year || _dailyTaskDate.month != now.month || _dailyTaskDate.day != now.day) {
      _dailyTaskDate = now;
      _todayTaskExp = 0;
      _claimedDailyTasks.clear();
    }
  }

  void _claimDailyTask(String taskId, int reward) {
    _resetDailyTasksIfNeeded();
    if (_claimedDailyTasks.contains(taskId)) return;
    final remaining = (_dailyTaskCap - _todayTaskExp).clamp(0, _dailyTaskCap);
    final awarded = reward.clamp(0, remaining);
    if (awarded <= 0) {
      _info('Today\'s daily EXP cap has been reached.');
      return;
    }
    setState(() {
      _claimedDailyTasks.add(taskId);
      _todayTaskExp += awarded;
    });
    _addRoomExp(awarded);
    if (awarded < reward) _info('Daily cap reached. $awarded EXP added.');
  }

  void _addRoomExp(int amount) {
    if (amount <= 0 || !mounted) return;
    var nextExp = _roomExp + amount;
    var nextLevel = _roomLevel;
    final messages = <String>[];
    while (nextExp >= getTargetExpForLevel(nextLevel)) {
      nextExp -= getTargetExpForLevel(nextLevel);
      nextLevel++;
      messages.add('Room Leveled Up to Lv.$nextLevel!');
    }
    setState(() {
      _roomExp = nextExp;
      _roomLevel = nextLevel;
    });
    for (final message in messages) {
      _addSystemMessage(message);
    }
  }

  @override
  void initState() {
    super.initState();
    _roomLevel = 1;
    _roomExp = 0;
    _seats = List<_PartySeat?>.filled(8, null);
    _connectRoom();
    _loadHostAvatar();
  }


  @override
  void didUpdateWidget(covariant LivePartyRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room.dbId != widget.room.dbId) {
      // Never carry another room's gift stars into this room.
      _roomGiftCoinTotal = 0;
      _refreshRoomGiftRanking();
    }
  }

  Future<List<Map<String, dynamic>>> _refreshRoomGiftRanking() async {
    try {
      final loadedRows = await _partyService.loadRoomGiftRanking(widget.room.dbId);
      // A room starts at zero. Only real, positive gift transactions count.
      final rows = loadedRows.where((row) =>
        ((row['gift_count'] as num?)?.toInt() ?? 0) > 0 &&
        ((row['total_coins'] as num?)?.toInt() ?? 0) > 0
      ).toList();
      final total = rows.fold<int>(0, (sum, row) => sum + ((row['total_coins'] as num?)?.toInt() ?? 0));
      if (mounted) setState(() => _roomGiftCoinTotal = total);
      return rows;
    } catch (e) {
      if (mounted) _info('Could not load room gift ranking: $e');
      rethrow;
    }
  }

  Future<void> _showRoomGiftRanking() async {
    List<Map<String, dynamic>> rows;
    try {
      rows = await _refreshRoomGiftRanking();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          builder: (context, controller) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              child: Row(children: [
                const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD36B), size: 22),
                const SizedBox(width: 9),
                const Expanded(child: Text('This Room · Gift Ranking',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x22FFD36B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x55FFD36B)),
                ),
                child: Row(children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFFFD36B), size: 20),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Total gift coins in this room',
                    style: TextStyle(color: Colors.white70, fontSize: 11))),
                  Text('$_roomGiftCoinTotal',
                    style: const TextStyle(color: Color(0xFFFFD36B), fontSize: 18, fontWeight: FontWeight.w900)),
                ]),
              ),
            ),
            Expanded(child: rows.isEmpty
              ? const Center(child: Text('No gifts sent in this room yet.',
                  style: TextStyle(color: Colors.white54, fontSize: 12)))
              : ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final name = (row['display_name'] as String?)?.trim().isNotEmpty == true
                      ? (row['display_name'] as String).trim()
                      : (row['username'] as String? ?? 'Singer');
                    final avatar = row['avatar_url'] as String?;
                    final sid = row['sid']?.toString() ?? '—';
                    final coins = (row['total_coins'] as num?)?.toInt() ?? 0;
                    final gifts = (row['gift_count'] as num?)?.toInt() ?? 0;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                      leading: SizedBox(width: 48, child: Stack(clipBehavior: Clip.none, children: [
                        CircleAvatar(radius: 22, backgroundColor: const Color(0xFF42334D),
                          backgroundImage: avatar != null && avatar.isNotEmpty ? NetworkImage(avatar) : null,
                          child: avatar == null || avatar.isEmpty
                            ? Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))
                            : null),
                        Positioned(left: -3, top: -5, child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: index == 0 ? const Color(0xFFFFC94A) : const Color(0xFF454252),
                            borderRadius: BorderRadius.circular(9)),
                          child: Text('${index + 1}', style: TextStyle(
                            color: index == 0 ? Colors.black : Colors.white,
                            fontSize: 9, fontWeight: FontWeight.w900)),
                        )),
                      ])),
                      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                      subtitle: Text('ID: $sid  ·  $gifts gifts',
                        style: const TextStyle(color: Colors.white54, fontSize: 10)),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('$coins', style: const TextStyle(color: Color(0xFFFFD36B), fontSize: 14, fontWeight: FontWeight.w900)),
                        const Text('Coins', style: TextStyle(color: Colors.white54, fontSize: 9)),
                      ]),
                      onTap: () {
                        Navigator.pop(sheet);
                        _showUserProfile(row['sender_id'] as String, fallbackName: name);
                      },
                    );
                  },
                )),
          ]),
        ),
      ),
    );
  }

  Future<void> _loadHostAvatar() async {
    if (widget.room.hostUserId.isEmpty) return;
    try {
      final profile = await _partyService.loadPublicProfile(widget.room.hostUserId);
      final url = profile['avatar_url'] as String? ?? '';
      if (mounted && url.isNotEmpty) setState(() => _hostAvatarUrl = url);
    } catch (_) {}
  }

  Future<bool> _confirmRoomGuardPayment() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return false;
    final wallet = await _partyService.loadWallet();
    final balance = (wallet['coin_balance'] as num?)?.toInt() ?? 0;
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _partyPanel,
        title: const Text('Activate Room Guard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: Text(
          'Room entry requires 200 Coins. Your balance: $balance Coins.\n\nRoom Owner, Co-owner and Admin also need to pay.',
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel')),
          FilledButton(
            onPressed: balance >= 200 ? () => Navigator.pop(dialogContext, true) : null,
            child: const Text('Activate Room Guard (200 Coins)'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _connectRoom() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in required');
      final staffRole = await _partyService.loadRoomStaffRole();
      final isOfficialStaff = staffRole == 'app_developer' || staffRole == 'co_founder';
      final activateGuard = isOfficialStaff ? false : await _confirmRoomGuardPayment();
      if (!isOfficialStaff && !activateGuard) return;
      await _partyService.joinRoom(widget.room.dbId, activateRoomGuard: activateGuard, hostUserId: widget.room.hostUserId);
      await UserSession.instance.setRoomId(widget.room.id);
      _roomJoinedAt = DateTime.now().toUtc();
      // The entry event is written by the join RPC before the room event stream
      // is attached below. Show the verified developer's entry locally now,
      // rather than relying on a realtime event that may already have fired.
      if (isOfficialStaff) {
        // The profile lookup must not delay the room's first render.
        _partyService.loadPublicProfile(userId).then((profile) {
          if (!mounted) return;
          setState(() => _angelWingEntry = {
            'display_name': profile['display_name'] as String? ?? 'App Developer',
            'avatar_url': profile['avatar_url'] as String? ?? '',
            'role_tag': staffRole == 'co_founder' ? '✨ CO-FOUNDER' : '👑 OFFICIAL DEVELOPER',
          });
          _angelWingTimer?.cancel();
    _songFinishTimer?.cancel();
    _scoreCardTimer?.cancel();
          _angelWingTimer = Timer(const Duration(milliseconds: 3900), () {
            if (mounted) setState(() => _angelWingEntry = null);
          });
        }).catchError((_) {});
      }
      // Gift totals are secondary UI; load them in the background.
      _refreshRoomGiftRanking().catchError((_) => <Map<String, dynamic>>[]);
      _presenceTimer?.cancel();
      _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
        try { await _partyService.touchRoomPresence(widget.room.dbId); } catch (_) {}
      });
      _roomEventsSubscription = _partyService.watchRoomEvents(widget.room.dbId).listen((rows) {
        if (!mounted || rows.isEmpty) return;
        // Ignore the existing event history on the stream's first snapshot;
        // only show entry/activity events created after this user joined.
        final joinedAt = _roomJoinedAt;
        final newEvents = joinedAt == null ? <Map<String, dynamic>>[] : rows.where((row) {
          final createdAt = DateTime.tryParse(row['created_at'] as String? ?? '');
          return createdAt != null && !createdAt.isBefore(joinedAt);
        }).toList();
        if (newEvents.isEmpty) return;
        final event = newEvents.last;
        final payload = Map<String, dynamic>.from(event['payload'] as Map? ?? {});
        final type = event['event_type'] as String? ?? '';
        if (type == 'reaction') {
          setState(() => _floatingReaction = payload['emoji'] as String? ?? '👏');
          _reactionTimer?.cancel();
          _reactionTimer = Timer(const Duration(seconds: 3), () {
            if (mounted) setState(() => _floatingReaction = null);
          });
        } else if (type == 'game') {
          final game = payload['game'] as String? ?? 'Room Game';
          final action = payload['action'] as String?;
          if (action == null) {
            setState(() => _activeGame = game);
            _addSystemMessage('Room game started: $game');
          } else {
            final player = payload['player'] as String? ?? 'A room member';
            final result = payload['result'] as String? ?? action;
            _addSystemMessage('$player · $game: $result');
          }
        } else if (type == 'gift') {
          final message = payload['message'] as String? ?? 'A virtual gift was sent!';
          setState(() => _floatingGiftBanner = message);
          _giftTimer?.cancel();
    _luxuryGiftTimer?.cancel();
          _giftTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _floatingGiftBanner = null);
          });
          _refreshRoomGiftRanking();
        } else if (type == 'angel_wing_entry') {
          setState(() => _angelWingEntry = <String, dynamic>{...payload, 'role_tag': payload['role_tag'] ?? payload['role'] ?? '🛡️ ROOM GUARD'});
          _angelWingTimer?.cancel();
          _angelWingTimer = Timer(const Duration(milliseconds: 3900), () {
            if (mounted) setState(() => _angelWingEntry = null);
          });
        }
      }, onError: (Object error) { if (mounted) _info('Room event updates failed: $error'); });
      // Fetch independent room data together instead of making the user
      // wait through six sequential network round-trips.
      final initialResults = await Future.wait<dynamic>([
        _partyService.loadMessages(widget.room.dbId),
        _partyService.loadSongQueue(widget.room.dbId),
        _partyService.loadSeats(widget.room.dbId),
        _partyService.loadRoomMembers(widget.room.dbId),
        _partyService.loadRoomSettings(widget.room.dbId),
        _partyService.loadRoomControlState(widget.room.dbId),
      ]);
      final initial = initialResults[0] as List<Map<String, dynamic>>;
      final queuedSongs = initialResults[1] as List<Map<String, dynamic>>;
      final initialSeats = initialResults[2] as List<Map<String, dynamic>>;
      final initialMembers = initialResults[3] as List<Map<String, dynamic>>;
      final initialRoomSettings = initialResults[4] as Map<String, dynamic>;
      final controls = initialResults[5] as Map<String, dynamic>;
      if (mounted) setState(() {
        activeUsers..clear()..addAll(_includeCurrentUserPresence(initialMembers).map((row) => Map<String, dynamic>.from(row)));
        _applyMemberRows(_includeCurrentUserPresence(initialMembers));
        _applySeatRows(initialSeats);
        _messages.clear();
        _messages.addAll(initial.map((r) => _ChatLine(
          r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', r['author_name'] == 'System',
          userId: r['author_name'] == 'System' ? null : r['user_id'] as String?,
        )));
        _songQueue..clear()..addAll(queuedSongs.map((r) => r['title'] as String? ?? 'Song'));
        _roomDisplayName = initialRoomSettings['room_name'] as String? ?? widget.room.name;
        _roomBackgroundTheme = initialRoomSettings['room_background_theme'] as String? ?? 'neon_laser_stage';
        _roomBackgroundUrl = initialRoomSettings['room_background_url'] as String?;
      });
      if (mounted) setState(() {
        _roomLocked = controls['seats_locked'] == true;
        _isMultiMode = (controls['room_mode'] as String? ?? 'multi') != 'solo';
        _roomLevel = (controls['room_level'] as num?)?.toInt() ?? 1;
        _roomExp = (controls['room_points'] as num?)?.toInt() ?? 0;
        _roomTotalStars = (controls['room_total_stars'] as num?)?.toInt() ?? 0;
      });
      _loadSeatAvatars(initialSeats);
      _roomSettingsSubscription = _partyService.watchRoomSettings(widget.room.dbId).listen((rows) {
        if (!mounted || rows.isEmpty) return;
        final row = rows.first;
        setState(() {
          _roomDisplayName = row['room_name'] as String? ?? widget.room.name;
          _roomBackgroundTheme = row['room_background_theme'] as String? ?? 'neon_laser_stage';
          _roomBackgroundUrl = row['room_background_url'] as String?;
          _isMultiMode = (row['room_mode'] as String? ?? 'multi') != 'solo';
          _roomLocked = row['seats_locked'] == true;
          _roomLevel = (row['room_level'] as num?)?.toInt() ?? _roomLevel;
          _roomExp = (row['room_points'] as num?)?.toInt() ?? _roomExp;
          _roomTotalStars = (row['room_total_stars'] as num?)?.toInt() ?? _roomTotalStars;
        });
      }, onError: (Object error) {
        if (mounted) _info('Room settings update failed: $error');
      });
      _songSubscription = _partyService.watchSongQueue(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() { _songQueue..clear()..addAll(rows.map((r) => r['title'] as String? ?? 'Song')); });
      }, onError: (Object error) { if (mounted) _info('Song queue update failed: ' + error.toString()); });
      _memberSubscription = _partyService.watchRoomMembers(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        final currentId = Supabase.instance.client.auth.currentUser?.id;
        if (currentId != null && !rows.any((row) => row['user_id'] == currentId)) {
          _voiceService.disconnect();
          _info('You were removed from this room.');
          Navigator.of(context).maybePop();
          return;
        }
        setState(() {
          activeUsers..clear()..addAll(_includeCurrentUserPresence(rows).map((row) => Map<String, dynamic>.from(row)));
          _applyMemberRows(_includeCurrentUserPresence(rows));
        });
      }, onError: (Object error) { if (mounted) _info('Online count update failed: ' + error.toString()); });
      _micRequestsSubscription = _partyService.watchMicRequests(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() => _pendingMicRequests = rows);
      }, onError: (Object error) { if (mounted) _info('Mic request updates failed: $error'); });
      _seatSubscription = _partyService.watchSeats(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() => _applySeatRows(rows));
        _loadSeatAvatars(rows);
      }, onError: (Object error) { if (mounted) _info('Mic seat update failed: ' + error.toString()); });

      _messageSubscription = _partyService.watchMessages(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() {
          _messages.clear();
          _messages.addAll(rows.map((r) => _ChatLine(
            r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', r['author_name'] == 'System',
            userId: r['author_name'] == 'System' ? null : r['user_id'] as String?,
          )));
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
    _roomSettingsSubscription?.cancel();
    _roomEventsSubscription?.cancel();
    _micRequestsSubscription?.cancel();
    _reactionTimer?.cancel();
    _giftTimer?.cancel();
    _angelWingTimer?.cancel();
    _presenceTimer?.cancel();
    _partyService.leaveRoom(widget.room.dbId);
    if (UserSession.instance.roomId == widget.room.id) {
      UserSession.instance.setRoomId('');
    }
    _voiceService.disconnect();
    _chatController.dispose();
    super.dispose();
  }

  double get _levelProgress => (_roomExp / _expTarget).clamp(0.0, 1.0);

  void _info(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  Future<void> _togglePartyMic() async {
    if (_selectedSeat < 0) { _info('Take a mic seat first to speak'); return; }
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
    _resetDailyTasksIfNeeded();
    final remaining = _expTarget - _roomExp;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(builder: (context, refreshSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 28 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
          const SizedBox(height: 18),
          const Text('Room Level & Daily Tasks', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          const Text('A  •  TOTAL ROOM LEVEL PROGRESS', style: TextStyle(color: Color(0xFFFFD36B), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .5)),
          const SizedBox(height: 10),
          Row(children: [
            _levelBadge(),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Lv.$_roomLevel  →  Lv.${_roomLevel + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('$_roomExp / $_expTarget EXP  •  $remaining EXP remaining', style: const TextStyle(color: Colors.white60, fontSize: 11)),
            ])),
          ]),
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _levelProgress, minHeight: 9, backgroundColor: Colors.white12, color: _partyPink)),
          const SizedBox(height: 22),
          const Text('B  •  TODAY\'S DAILY TASK MISSIONS', style: TextStyle(color: Color(0xFF64E8FF), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .5)),
          const SizedBox(height: 7),
          Row(children: [
            const Expanded(child: Text('Daily EXP Cap', style: TextStyle(color: Colors.white70, fontSize: 12))),
            Text('$_todayTaskExp / $_dailyTaskCap EXP', style: const TextStyle(color: Color(0xFF64E8FF), fontWeight: FontWeight.w900, fontSize: 12)),
          ]),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _todayTaskProgress, minHeight: 7, backgroundColor: Colors.white12, color: const Color(0xFF00E5FF))),
          const SizedBox(height: 12),
          _dailyTaskTile('sing_3', 'Sing 3 songs in room', 400, refreshSheet),
          _dailyTaskTile('stay_5', '5 users stay 10 mins', 400, refreshSheet),
          _dailyTaskTile('gifts_200', 'Receive 200 gift coins', 400, refreshSheet),
          const SizedBox(height: 6),
          const Text('Note: Task claims currently update this room session only; verified mission tracking and cross-device daily persistence still need backend integration.',
            style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.4)),
        ])),
      )),
    );
  }

  Widget _dailyTaskTile(String id, String title, int reward, StateSetter refreshSheet) {
    final claimed = _claimedDailyTasks.contains(id);
    final capped = _todayTaskExp >= _dailyTaskCap;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: Colors.white.withOpacity(.055), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
      child: Row(children: [
        const Icon(Icons.task_alt_rounded, color: Color(0xFF64E8FF), size: 19),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          Text('+$reward EXP', style: const TextStyle(color: Colors.white54, fontSize: 10)),
        ])),
        TextButton(
          onPressed: claimed || capped ? null : () {
            _claimDailyTask(id, reward);
            refreshSheet(() {});
          },
          child: Text(claimed ? 'Claimed' : 'Claim', style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }

  Widget _levelBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFF167D78), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF66E4D0), width: 1)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.shield_rounded, color: Color(0xFFB9FFF2), size: 18),
      const SizedBox(width: 4),
      Text('$_roomLevel', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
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
        role: _memberRoles[id] ?? (id == widget.room.hostUserId ? 'Owner' : 'Member'),
      );
    }
    _seats.setAll(0, next);
    _selectedSeat = mySeat;
    if (mySeat < 0) _micOn = false;
  }

  void _seatOptions(int index) {
    final seat = _seats[index];
    if (seat == null) { _takeSeat(index); return; }
    if (seat.userId != Supabase.instance.client.auth.currentUser?.id) { _showUserCard(index); return; }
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
          onTap: () async {
            Navigator.pop(context);
            try {
              final result = await _partyService.roomToolAction(widget.room.dbId, 'toggle_seat_lock');
              if (mounted) setState(() => _roomLocked = result['seats_locked'] == true);
            } catch (e) { if (mounted) _info('Seat lock failed: $e'); }
          },
        ),
      ])),
    );
  }

  void _addSystemMessage(String text) => setState(() => _messages.add(_ChatLine('System', text, true)));

  Future<void> _sendChat() async {
    if (_myMuted) { _info('You are muted in this room.'); return; }
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final author = user?.userMetadata?['display_name'] as String? ?? 'Singer';
      final role = _myRole;
      final prefix = const <String>{'Owner', 'Co-owner', 'Admin', 'Lead Singer'}.contains(role) ? '[$role] ' : '';
      await _partyService.sendMessage(widget.room.dbId, '$prefix$author', text);
      _chatController.clear();
    } catch (e) { _info('Message not sent: ' + e.toString()); }
  }

  static const List<Map<String, String>> _hotSongs = [
    {'title':'Tum Hi Ho','singer':'Arijit Singh','size':'5.2 MB','category':'Romantic'},
    {'title':'Kesariya','singer':'Arijit Singh','size':'4.8 MB','category':'Bollywood'},
    {'title':'Channa Mereya','singer':'Arijit Singh','size':'5.0 MB','category':'Romantic'},
    {'title':'Apna Bana Le','singer':'Arijit Singh','size':'4.7 MB','category':'Romantic'},
    {'title':'Agar Tum Saath Ho','singer':'Alka Yagnik, Arijit','size':'5.4 MB','category':'Romantic'},
    {'title':'Heeriye','singer':'Arijit Singh, Jasleen','size':'4.6 MB','category':'Bollywood'},
    {'title':'Shayad','singer':'Arijit Singh','size':'4.9 MB','category':'Romantic'},
    {'title':'Raataan Lambiyan','singer':'Jubin Nautiyal, Asees','size':'4.8 MB','category':'Romantic'},
    {'title':'Tera Ban Jaunga','singer':'Akhil Sachdeva','size':'4.5 MB','category':'Romantic'},
    {'title':'Tujh Mein Rab Dikhta Hai','singer':'Roop Kumar Rathod','size':'5.1 MB','category':'Romantic'},
    {'title':'Kal Ho Naa Ho','singer':'Sonu Nigam','size':'5.0 MB','category':'Bollywood'},
    {'title':'Tere Vaaste','singer':'Varun Jain, Sachin-Jigar','size':'4.4 MB','category':'Bollywood'},
    {'title':'O Maahi','singer':'Arijit Singh','size':'4.9 MB','category':'Romantic'},
    {'title':'Lut Gaye','singer':'Jubin Nautiyal','size':'4.6 MB','category':'Bollywood'},
    {'title':'Pehla Pyaar','singer':'Armaan Malik','size':'4.7 MB','category':'Romantic'},
    {'title':'Zara Sa','singer':'KK','size':'4.8 MB','category':'Romantic'},
    {'title':'Tera Hone Laga Hoon','singer':'Atif Aslam, Alisha','size':'4.9 MB','category':'Bollywood'},
    {'title':'Dil Diyan Gallan','singer':'Atif Aslam','size':'4.8 MB','category':'Romantic'},
    {'title':'Galliyan','singer':'Ankit Tiwari','size':'5.0 MB','category':'Bollywood'},
    {'title':'Pani Da Rang','singer':'Ayushmann Khurrana','size':'4.5 MB','category':'Bollywood'},
  ];

  Future<void> _showSongSelectionSheet() async {
    final searchController = TextEditingController();
    String query = '';
    String category = 'Hot Hits';
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: const Color(0xFF19172E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => StatefulBuilder(builder: (context, refreshSheet) {
        final songs = _hotSongs.where((song) {
          final matchesQuery = ('${song['title']} ${song['singer']}').toLowerCase().contains(query.toLowerCase());
          final matchesCategory = category == 'Hot Hits' || (category == 'Queue' ? _songQueue.contains(song['title']) : song['category'] == category);
          return matchesQuery && matchesCategory;
        }).toList();
        Widget tab(String label, String value) => GestureDetector(
          onTap: () => refreshSheet(() => category = value),
          child: Container(margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: category == value ? const Color(0xFFFF557F) : Colors.white10, borderRadius: BorderRadius.circular(18)),
            child: Text(label, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: category == value ? FontWeight.w900 : FontWeight.w600))),
        );
        return SizedBox(height: MediaQuery.sizeOf(context).height * .75,
          child: SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(15, 13, 15, MediaQuery.viewInsetsOf(context).bottom + 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
              const SizedBox(height: 13),
              Row(children: [const Expanded(child: Text('Choose your karaoke song', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
                IconButton(onPressed: () => Navigator.pop(sheetContext), icon: const Icon(Icons.close, color: Colors.white70))]),
              Container(height: 38, decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  const SizedBox(width: 12), const Icon(Icons.search, size: 18, color: Colors.white70),
                  const SizedBox(width: 8), Expanded(child: TextField(controller: searchController, onChanged: (v) => refreshSheet(() => query = v),
                    style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(hintText: 'Search songs, singers...', hintStyle: TextStyle(color: Colors.white54, fontSize: 12), border: InputBorder.none, isDense: true))),
                  if (query.isNotEmpty) IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                    onPressed: () { searchController.clear(); refreshSheet(() => query = ''); }, icon: const Icon(Icons.close, color: Colors.white70, size: 17)),
                ])),
              const SizedBox(height: 12),
              SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                tab('Hot Hits (20)', 'Hot Hits'), tab('Bollywood', 'Bollywood'), tab('Romantic', 'Romantic'), tab('Queue (${_songQueue.length})', 'Queue'),
              ])),
              const SizedBox(height: 8),
              Expanded(child: songs.isEmpty ? const Center(child: Text('No songs found', style: TextStyle(color: Colors.white54)))
                : ListView.builder(itemCount: songs.length, itemBuilder: (context, index) {
                  final song = songs[index]; final title = song['title']!;
                  final queued = _songQueue.contains(title);
                  return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(.045), borderRadius: BorderRadius.circular(13)),
                    child: Row(children: [
                      Container(width: 44, height: 44, decoration: BoxDecoration(borderRadius: BorderRadius.circular(9),
                        gradient: LinearGradient(colors: [Color(0xFF5B347B + index * 101), const Color(0xFF251C46)])),
                        child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 23)),
                      const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        Text('${song['singer']} • ${song['size']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 9)),
                        const Text('🔥 Hot', style: TextStyle(color: Color(0xFFFFB36A), fontSize: 9, fontWeight: FontWeight.w800)),
                      ])),
                      const SizedBox(width: 5),
                      _songActionPill(queued ? 'Queued' : 'Queue', () async {
                        if (queued) return;
                        try {
                          final user = Supabase.instance.client.auth.currentUser;
                          final requester = user?.userMetadata?['display_name'] as String? ?? 'Singer';
                          await _partyService.requestSong(widget.room.dbId, requester, title);
                          if (mounted) setState(() => _songQueue.add(title));
                          refreshSheet(() {});
                        } catch (e) { if (mounted) _info('Could not queue song: $e'); }
                      }, filled: false),
                      const SizedBox(width: 5),
                      _songActionPill('Sing', () { Navigator.pop(sheetContext); _startSoloSong(title); }, filled: true),
                    ]));
                })),
            ]))));
      }),
    );
    searchController.dispose();
  }

  Widget _songActionPill(String label, VoidCallback onTap, {required bool filled}) => Material(
    color: filled ? const Color(0xFFFF557F) : Colors.white10, borderRadius: BorderRadius.circular(15),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(15),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)))));

  Future<void> _startSoloSong(String title) async {
    if (title.trim().isEmpty) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final requester = user?.userMetadata?['display_name'] as String? ?? 'Singer';
      await _partyService.requestSong(widget.room.dbId, requester, title.trim());
      await _voiceService.connect(widget.room.dbId);
      await _voiceService.setMicrophoneEnabled(true);
      if (!mounted) return;
      setState(() {
        _activeSongTitle = title.trim();
        _micOn = true;
      });
      _songFinishTimer?.cancel();
      _songFinishTimer = Timer(const Duration(minutes: 3), _finishCurrentSong);
      _info('Microphone is on. A synced karaoke track is required for real lyrics and pitch analysis.');
    } catch (e) {
      if (mounted) _info('Could not start singing: ${e.toString()}');
    }
  }

  Future<void> _finishCurrentSong() async {
    if (_activeSongTitle == null) return;
    _songFinishTimer?.cancel();
    try { await _voiceService.setMicrophoneEnabled(false); } catch (_) {}
    if (!mounted) return;
    final user = Supabase.instance.client.auth.currentUser;
    final name = user?.userMetadata?['display_name'] as String? ?? 'Singer';
    setState(() {
      _micOn = false;
      _finalSingerName = name;
      _finalSongTitle = _activeSongTitle ?? 'Tum Hi Ho';
      _showFinalScoreCard = true;
      _activeSongTitle = null;
    });
    _addRoomExp(300);
    _todayTaskExp = (_todayTaskExp + 300).clamp(0, _dailyTaskCap).toInt();
    _scoreCardTimer?.cancel();
    _scoreCardTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showFinalScoreCard = false);
    });
  }

  void _closeFinalScoreCard() {
    _scoreCardTimer?.cancel();
    if (mounted) setState(() => _showFinalScoreCard = false);
  }

  Future<void> _showGifts({String? recipientUserId}) async {
    try {
      final members = await _partyService.loadRoomMembers(widget.room.dbId);
      final ownerId = widget.room.hostUserId;
      final seatedIds = _seats.whereType<_PartySeat>().map((seat) => seat.userId).toSet();
      final onlineIds = activeUsers.map((row) => row['user_id']?.toString() ?? '').where((id) => id.isNotEmpty).toSet();
      final recipientIds = <String>[
        ownerId,
        ...members.map((m) => m['user_id']?.toString() ?? '').where(
          (id) => id.isNotEmpty && (seatedIds.contains(id) || onlineIds.contains(id)),
        ),
      ].toSet().toList();
      if (ownerId.isEmpty) throw StateError('Room owner could not be identified.');

      final recipients = <Map<String, dynamic>>[];
      for (final id in recipientIds) {
        final matchingMembers = members.where((m) => m['user_id'] == id);
        final Map<String, dynamic>? member = matchingMembers.isEmpty ? null : matchingMembers.first;
        final profile = await _partyService.loadPublicProfile(id);
        final displayName = (profile['display_name'] as String?)?.trim();
        recipients.add({
          'user_id': id,
          'display_name': displayName?.isNotEmpty == true
              ? displayName
              : (id == ownerId ? widget.room.host : 'Singer'),
          'is_owner': id == ownerId,
          'is_self': id == Supabase.instance.client.auth.currentUser?.id,
          if (member != null) ...member,
        });
      }
      if (!mounted) return;

      const gifts = [
        _Gift('Rose', '🌹', 10, 8, code: 'rose'),
        _Gift('Mic', '🎤', 50, 40, code: 'mic'),
        _Gift('Sports Car', '🏎️', 500, 400, code: 'sports_car'),
      ];
      var selectedRecipientId = recipients.any((r) => r['user_id'] == recipientUserId)
          ? recipientUserId!
          : ownerId;

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _partyPanel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Send a Gift',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                const Text('Choose a recipient. If none is selected, gifts go to the Room Owner.',
                  style: TextStyle(color: Colors.white54, fontSize: 10), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                SizedBox(height: 74, child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: recipients.map((member) {
                    final id = member['user_id'] as String;
                    final selected = selectedRecipientId == id;
                    final label = member['is_owner'] == true
                        ? '👑 Owner · ${member['display_name']}'
                        : (member['is_self'] == true ? 'You' : member['display_name'] as String);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label, style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontWeight: FontWeight.w800, fontSize: 11)),
                        selected: selected,
                        onSelected: (_) => setSheetState(() => selectedRecipientId = id),
                        selectedColor: const Color(0xFF8B3D91),
                        backgroundColor: const Color(0xFF252333),
                        side: BorderSide(
                          color: selected ? const Color(0xFFFFD36B) : Colors.white24,
                          width: selected ? 2.2 : 1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        elevation: selected ? 8 : 0,
                        shadowColor: const Color(0xFFFFD36B),
                      ),
                    );
                  }).toList(),
                )),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: gifts.map((gift) =>
                  SizedBox(width: 104, child: OutlinedButton(
                    onPressed: () async {
                      final recipient = recipients.firstWhere((r) => r['user_id'] == selectedRecipientId,
                        orElse: () => recipients.firstWhere((r) => r['user_id'] == ownerId));
                      final recipientId = recipient['user_id'] as String;
                      Navigator.pop(sheetContext);
                      try {
                        final result = await _partyService.sendVirtualGift(
                          widget.room.dbId, recipientId, gift.code);
                        if (!mounted) return;
                        final sender = Supabase.instance.client.auth.currentUser?.userMetadata?['display_name'] as String? ?? 'Singer';
                        final receiver = recipient['display_name'] as String? ?? 'Room Owner';
                        final giftExp = gift.exp;
                        final giftStars = gift.coins;
                        final isOfficialFounder = result['is_official_founder'] == true;
                        setState(() {
                          _todayTaskExp = (_todayTaskExp + giftExp).clamp(0, _dailyTaskCap).toInt();
                          _roomTotalStars = (result['room_total_stars'] as num?)?.toInt() ?? (_roomTotalStars + giftStars);
                          if (gift.coins >= 200) {
                            _luxuryGiftData = {'sender': sender, 'receiver': receiver, 'giftName': gift.name, 'giftIcon': gift.emoji, 'quantity': 1};
                          } else {
                            _sideGiftData = {'message': '$sender sent ${gift.emoji} ${gift.name} x1 to $receiver', 'combo': 1};
                          }
                        });
                        if (gift.coins >= 200) {
                          _luxuryGiftTimer?.cancel();
                          _luxuryGiftTimer = Timer(const Duration(seconds: 4), () {
                            if (mounted) setState(() => _luxuryGiftData = null);
                          });
                        } else {
                          _giftTimer?.cancel();
                          _giftTimer = Timer(const Duration(milliseconds: 2500), () {
                            if (mounted) setState(() => _sideGiftData = null);
                          });
                        }
                        _addSystemMessage('$sender sent ${gift.name} to $receiver · +$giftStars Stars · +$giftExp Room EXP${isOfficialFounder ? ' · 👑 Official Founder Gift: No Diamonds' : ''}');
                        final stats = await _partyService.loadRoomControlState(widget.room.dbId);
                        if (mounted) setState(() {
                          _roomLevel = (stats['room_level'] as num?)?.toInt() ?? _roomLevel;
                          _roomExp = (stats['room_points'] as num?)?.toInt() ?? _roomExp;
                          _roomTotalStars = (stats['room_total_stars'] as num?)?.toInt() ?? _roomTotalStars;
                        });
                        _info(isOfficialFounder
                          ? '👑 Founder Gift sent: +$giftStars Stars and +$giftExp Room EXP; 0 Diamonds.'
                          : '${gift.name} sent! +$giftStars recipient Stars. Remaining coins: ${result['remaining_coins']}.');
                      } catch (e) {
                        if (mounted) _info('Gift failed: ${e.toString()}');
                      }
                    },
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(vertical: 12)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(gift.emoji, style: const TextStyle(fontSize: 22)),
                      Text(gift.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                      Text('${gift.coins} Coins · ${gift.coins} Stars', style: const TextStyle(fontSize: 9)),
                    ]),
                  ))).toList()),
              ]),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) _info('Could not open Gift Box: ${e.toString()}');
    }
  }

  Future<void> _showActiveGamePanel() async {
    final game = _activeGame;
    if (game == null) return;
    final guessController = TextEditingController();
    final outcomes = ['Bonus turn', 'Sing a chorus', 'Send a compliment', 'Choose the next song'];
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(game, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if (game == 'Ludo Room')
            ElevatedButton.icon(onPressed: () async {
              final roll = (DateTime.now().microsecondsSinceEpoch % 6) + 1;
              await _sendGameAction('roll', 'rolled $roll');
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            }, icon: const Icon(Icons.casino), label: const Text('Roll Dice')),
          if (game == 'Guess the Song') ...[
            TextField(controller: guessController, style: const TextStyle(color: Colors.white),
              decoration: _partyInputDecoration('Enter your song guess')),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: () async {
              final guess = guessController.text.trim();
              if (guess.isEmpty) return;
              await _sendGameAction('guess', 'guessed "$guess"');
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            }, child: const Text('Submit Guess')),
          ],
          if (game == 'Truth or Dare')
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () async {
                await _sendGameAction('truth', 'chose Truth');
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              }, child: const Text('Truth'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () async {
                await _sendGameAction('dare', 'chose Dare');
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              }, child: const Text('Dare'))),
            ]),
          if (game == 'Lucky Wheel')
            ElevatedButton.icon(onPressed: () async {
              final result = outcomes[DateTime.now().microsecondsSinceEpoch % outcomes.length];
              await _sendGameAction('spin', 'won: $result');
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            }, icon: const Icon(Icons.cyclone), label: const Text('Spin the Wheel')),
        ]),
      )),
    );
    guessController.dispose();
  }

  Future<void> _sendGameAction(String action, String result) async {
    final user = Supabase.instance.client.auth.currentUser;
    final player = user?.userMetadata?['display_name'] as String? ?? 'Singer';
    try {
      await _partyService.postRoomEvent(widget.room.dbId, 'game', {
        'game': _activeGame ?? 'Room Game', 'action': action, 'result': result, 'player': player,
      });
    } catch (e) { if (mounted) _info('Game action failed: $e'); }
  }

  void _showMiniGames() {
    const games = [
      ('Ludo Room', Icons.casino_rounded, 'Play a room-wide Ludo match'),
      ('Guess the Song', Icons.music_note_rounded, 'Guess the song from a short clue'),
      ('Truth or Dare', Icons.question_answer_rounded, 'Take turns with room members'),
      ('Lucky Wheel', Icons.cyclone_rounded, 'Spin for a random room challenge'),
    ];
    showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Room Games', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17))),
        ...games.map((game) => ListTile(
          leading: Icon(game.$2, color: _partyPink),
          title: Text(game.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          subtitle: Text(game.$3, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          onTap: () async {
            Navigator.pop(sheetContext);
            try {
              await _partyService.postRoomEvent(widget.room.dbId, 'game', {'game': game.$1});
              if (mounted) setState(() => _activeGame = game.$1);
            } catch (e) { if (mounted) _info('Could not start game: $e'); }
          },
        )),
      ])),
    );
  }

    Future<void> _switchMode(bool multi) async {
    if (!_canSwitchMode) { _info('Only Owner or Co-owner can switch room mode'); return; }
    if (_isMultiMode == multi) return;
    try {
      await _partyService.changeRoomMode(widget.room.dbId, multi ? 'multi' : 'solo');
      if (!mounted) return;
      setState(() => _isMultiMode = multi);
      _addSystemMessage('Room switched to ${multi ? 'Multi' : 'Solo'} Mode.');
      _info('Switched to ${multi ? 'Multi' : 'Solo'} Mode');
    } catch (e) { if (mounted) _info('Room mode update failed: $e'); }
  }

    void _showModeSelector() {
    if (!_canSwitchMode) { _info('Only Owner or Co-owner can switch room mode'); return; }
    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: _partyPanel,
      title: const Text('Choose Room Mode', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _modeCard(dialogContext, multi: true, icon: Icons.grid_view_rounded, title: 'Multi Mode', subtitle: 'Up to 8 users on mic, group chat & singing'),
        const SizedBox(height: 10),
        _modeCard(dialogContext, multi: false, icon: Icons.mic_external_on_rounded, title: 'Solo Mode', subtitle: '1-by-1 karaoke singing stage with song queue'),
      ]),
    ));
  }

  Widget _modeCard(BuildContext dialogContext, {required bool multi, required IconData icon, required String title, required String subtitle}) {
    final selected = _isMultiMode == multi;
    return InkWell(onTap: () { Navigator.pop(dialogContext); _switchMode(multi); }, borderRadius: BorderRadius.circular(15),
      child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
        color: selected ? _partyPink.withValues(alpha: .15) : Colors.white.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(15), border: Border.all(color: selected ? _partyPink : Colors.white12)),
        child: Row(children: [
          Icon(icon, color: selected ? _partyPink : Colors.white70, size: 30), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          ])),
          if (selected) const Icon(Icons.check_circle, color: _partyPink),
        ]),
      ),
    );
  }

  void _showRoomTools() {
    showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Room Tools', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ListTile(leading: const Icon(Icons.queue_music, color: _partyPink),
            title: const Text('Queue Song / Sing', style: TextStyle(color: Colors.white)),
            subtitle: Text(isOnMicSeat ? 'Choose a song for your mic seat' : 'Take a mic seat first', style: const TextStyle(color: Colors.white54, fontSize: 10)),
            enabled: isOnMicSeat,
            onTap: isOnMicSeat ? () { Navigator.pop(sheetContext); _showSongSelectionSheet(); } : null),
          if (_canSwitchMode) ListTile(leading: const Icon(Icons.swap_horizontal_circle, color: _partyPink),
            title: const Text('Room Mode (Solo / Multi)', style: TextStyle(color: Colors.white)),
            subtitle: Text(_isMultiMode ? 'Multi Mode' : 'Solo Mode', style: const TextStyle(color: Colors.white54)),
            onTap: () { Navigator.pop(sheetContext); _showModeSelector(); }),
          ListTile(leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
            title: const Text('Room Management', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Roles, members and 10-minute kick bans', style: TextStyle(color: Colors.white54, fontSize: 10)),
            onTap: () { Navigator.pop(sheetContext); _showRoleManager(); }),
          if (_canManageRoles) ListTile(leading: const Icon(Icons.wallpaper, color: Color(0xFF8BCBFF)),
            title: const Text('Room Wallpaper', style: TextStyle(color: Colors.white)),
            onTap: () { Navigator.pop(sheetContext); _showRoomSettings(); }),
          if (_canManageRoles) ListTile(
            leading: Icon(_roomLocked ? Icons.lock_open : Icons.lock, color: Colors.white70),
            title: Text(_roomLocked ? 'Unlock All Seats' : 'Lock All Seats', style: const TextStyle(color: Colors.white)),
            onTap: () async {
              Navigator.pop(sheetContext);
              try {
                final result = await _partyService.roomToolAction(widget.room.dbId, 'toggle_seat_lock');
                if (mounted) setState(() => _roomLocked = result['seats_locked'] == true);
                if (mounted) _info(_roomLocked ? 'All guest seats locked.' : 'All guest seats unlocked.');
              } catch (e) { if (mounted) _info('Seat lock failed: $e'); }
            }),
          if (_canManageRoles) ListTile(leading: const Icon(Icons.delete_sweep, color: Colors.redAccent),
            title: const Text('Clear Chat', style: TextStyle(color: Colors.white)),
            onTap: () async {
              Navigator.pop(sheetContext);
              try { await _partyService.roomToolAction(widget.room.dbId, 'clear_chat'); }
              catch (e) { if (mounted) _info('Clear chat failed: $e'); }
            }),
          if (_canManageRoles && _pendingMicRequests.isNotEmpty) ListTile(
            leading: const Icon(Icons.back_hand, color: Colors.orange),
            title: Text('Mic Requests (${_pendingMicRequests.length})', style: const TextStyle(color: Colors.white)),
            onTap: () { Navigator.pop(sheetContext); _showMicRequests(); }),
        ]),
      )),
    );
  }

    _RoomWallpaperTheme get _selectedWallpaper => _roomWallpaperThemes.firstWhere(
    (theme) => theme.id == _roomBackgroundTheme,
    orElse: () => _roomWallpaperThemes.first,
  );

  Future<void> _showPublishAnnouncement() async {
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner or Admin can publish an announcement.');
      return;
    }
    final controller = TextEditingController();
    try { controller.text = await _partyService.loadRoomAnnouncement(widget.room.dbId); }
    catch (_) {}
    if (!mounted) { controller.dispose(); return; }
    final value = await showModalBottomSheet<String?>(
      context: context, backgroundColor: _partyPanel, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Publish Room Announcement', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Share a short notice with everyone in this room. Leave empty to clear it.', style: TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 12),
          TextField(controller: controller, maxLength: 180, maxLines: 3,
            style: const TextStyle(color: Colors.white), decoration: _partyInputDecoration('Write an announcement...')),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () => Navigator.pop(sheetContext, controller.text.trim()),
            child: const Text('Publish'),
          )),
        ]),
      )),
    );
    controller.dispose();
    if (value == null) return;
    try {
      await _partyService.publishRoomAnnouncement(widget.room.dbId, value);
      if (mounted) _info(value.isEmpty ? 'Announcement cleared.' : 'Announcement published to the room.');
    } catch (e) { if (mounted) _info('Could not publish announcement: $e'); }
  }

  Future<void> _showRoomSettings() async {
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner, or Admin can change room background');
      return;
    }
    final nameController = TextEditingController(
      text: _roomDisplayName.isEmpty ? widget.room.name : _roomDisplayName,
    );
    final updatedName = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: _partyPanel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18, 16, 18, 18 + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Room Settings', style: TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900,
              )),
              const SizedBox(height: 16),
              const Text('Room Name', style: TextStyle(
                color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700,
              )),
              const SizedBox(height: 7),
              TextField(
                controller: nameController,
                maxLength: 32,
                style: const TextStyle(color: Colors.white),
                decoration: _partyInputDecoration('Enter room name'),
              ),
              const SizedBox(height: 8),
              Material(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _showWallpaperSelector,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: LinearGradient(
                            colors: _selectedWallpaper.colors,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Icon(Icons.wallpaper, color: Colors.white, size: 25),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Room Background / Wallpaper', style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12,
                          )),
                          const SizedBox(height: 4),
                          Text(
                            _roomBackgroundUrl != null && _roomBackgroundUrl!.isNotEmpty
                                ? 'Custom Photo'
                                : _selectedWallpaper.title,
                            style: const TextStyle(color: Colors.white60, fontSize: 10),
                          ),
                        ],
                      )),
                      const Icon(Icons.chevron_right, color: Colors.white60),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: const Color(0x22FFC857),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _pickCustomRoomBackground(context),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(Icons.add_photo_alternate_rounded, color: Color(0xFFFFD36B), size: 25),
                      SizedBox(width: 12),
                      Expanded(child: Text('Change Room Cover Photo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
                      Icon(Icons.chevron_right, color: Colors.white60),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _partyPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(sheetContext, nameController.text.trim()),
                  child: const Text('Save Room Name', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    nameController.dispose();
    if (updatedName != null && updatedName.trim().isNotEmpty) {
      await _saveRoomName(updatedName.trim());
    }
  }

  Future<void> _saveRoomName(String name) async {
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner, or Admin can change room settings');
      return;
    }
    if (name.isEmpty || name.length > 32) {
      _info('Room name must be 1–32 characters.');
      return;
    }
    try {
      await _partyService.updateRoomSettings(widget.room.dbId, roomName: name);
      if (mounted) setState(() => _roomDisplayName = name);
    } catch (e) {
      if (mounted) _info('Room name could not be updated: $e');
    }
  }

  Future<void> _showWallpaperSelector() async {
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner, or Admin can change room background');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 42, height: 4, decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(8),
              )),
              const SizedBox(height: 14),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Room Background / Wallpaper', style: TextStyle(
                  color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900,
                )),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: () => _pickCustomRoomBackground(sheetContext),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, color: Colors.white, size: 27),
                          SizedBox(height: 7),
                          Text('+ Custom Photo', style: TextStyle(
                            color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800,
                          )),
                        ],
                      ),
                    ),
                  ),
                  for (final theme in _roomWallpaperThemes)
                    InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        await _applyRoomBackground(theme.id);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: theme.colors,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: _roomBackgroundTheme == theme.id &&
                                    (_roomBackgroundUrl == null || _roomBackgroundUrl!.isEmpty)
                                ? Colors.white
                                : Colors.white24,
                            width: _roomBackgroundTheme == theme.id ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(theme.icon, color: Colors.white, size: 21),
                            const SizedBox(height: 5),
                            Text(theme.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                            Text(theme.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 8)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCustomRoomBackground(BuildContext sheetContext) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 86,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked == null) return;
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) throw StateError('Please sign in again.');
      final extension = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        throw const FormatException('Choose a JPG, PNG, or WEBP image.');
      }
      final path = '$uid/${widget.room.dbId}/background_${DateTime.now().microsecondsSinceEpoch}.$extension';
      final contentType = extension == 'png'
          ? 'image/png'
          : extension == 'webp' ? 'image/webp' : 'image/jpeg';
      await Supabase.instance.client.storage
          .from('party-room-covers')
          .uploadBinary(
            path,
            await picked.readAsBytes(),
            fileOptions: FileOptions(contentType: contentType, upsert: false),
          );
      final url = Supabase.instance.client.storage
          .from('party-room-covers')
          .getPublicUrl(path);
      if (Navigator.of(sheetContext).canPop()) Navigator.pop(sheetContext);
      await _applyRoomBackground('neon_laser_stage', photoUrl: url);
    } catch (e) {
      if (mounted) _info('Custom wallpaper upload failed: $e');
    }
  }

  Future<void> _applyRoomBackground(String theme, {String? photoUrl}) async {
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner, or Admin can change room background');
      return;
    }
    try {
      await _partyService.updateRoomSettings(
        widget.room.dbId,
        backgroundTheme: theme,
        backgroundUrl: photoUrl ?? '',
      );
      if (!mounted) return;
      setState(() {
        _roomBackgroundTheme = theme;
        _roomBackgroundUrl = photoUrl;
      });
    } catch (e) {
      if (mounted) _info('Room wallpaper could not be updated: $e');
    }
  }

  Widget _buildRoomBackground() {
    final theme = _selectedWallpaper;
    if (_roomBackgroundUrl != null && _roomBackgroundUrl!.isNotEmpty) {
      return Stack(fit: StackFit.expand, children: [
        Image.network(
          _roomBackgroundUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(
              colors: theme.colors, begin: Alignment.topLeft, end: Alignment.bottomRight,
            )),
          ),
        ),
        Container(color: Colors.black.withOpacity(0.35)),
      ]);
    }
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(
          colors: theme.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )),
      ),
      if (theme.id == 'neon_laser_stage' || theme.id == 'cyberpunk_music_club') ...[
        for (var i = 0; i < 4; i++)
          Positioned(
            left: -28 + i * 22,
            top: -120,
            height: 1320,
            width: 3,
            child: Transform.rotate(
              angle: -0.34,
              child: Container(decoration: const BoxDecoration(
                color: Color(0x5539CFFF),
                boxShadow: [BoxShadow(color: Color(0x5539CFFF), blurRadius: 8)],
              )),
            ),
          ),
        for (var i = 0; i < 5; i++)
          Positioned(
            right: -25 + i * 20,
            top: -100,
            height: 1320,
            width: 3,
            child: Transform.rotate(
              angle: 0.34,
              child: Container(decoration: const BoxDecoration(
                color: Color(0x55FF4D9D),
                boxShadow: [BoxShadow(color: Color(0x55FF4D9D), blurRadius: 8)],
              )),
            ),
          ),
      ],
      Container(color: Colors.black.withOpacity(0.35)),
    ]);
  }

  Future<void> _showRoleManager() async {
    if (!_canManageRoles) { _info('Only Owner, Co-owner or Admin can manage room roles.'); return; }
    try {
      final members = await _partyService.loadRoomMembers(widget.room.dbId);
      final profiles = await Future.wait(members.map((row) =>
        _partyService.loadPublicProfile(row['user_id'] as String)));
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context, backgroundColor: _partyPanel, isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (sheet) => SafeArea(child: SizedBox(
          height: MediaQuery.of(sheet).size.height * .65,
          child: ListView(children: [
            const Padding(padding: EdgeInsets.all(18), child: Text('Room Members', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900))),
            for (var i = 0; i < members.length; i++)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF49365F),
                  backgroundImage: (profiles[i]['avatar_url'] as String?)?.isNotEmpty == true
                      ? NetworkImage(profiles[i]['avatar_url'] as String) : null,
                  child: (profiles[i]['avatar_url'] as String?)?.isNotEmpty == true
                      ? null : const Icon(Icons.person, color: Colors.white),
                ),
                title: Text(
                  ((profiles[i]['display_name'] as String?)?.trim().isNotEmpty == true)
                      ? (profiles[i]['display_name'] as String).trim()
                      : ((profiles[i]['username'] as String?) ?? 'Singer'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(_memberRoles[members[i]['user_id']] ?? 'Member',
                    style: const TextStyle(color: Colors.white54, fontSize: 10)),
                trailing: members[i]['user_id'] == widget.room.hostUserId
                    ? const Text('OWNER', style: TextStyle(color: Color(0xFFFFD45C), fontSize: 9, fontWeight: FontWeight.w900))
                    : const Icon(Icons.more_vert, color: Colors.white54),
                onTap: () {
                  Navigator.pop(sheet);
                  _showUserProfile(members[i]['user_id'] as String);
                },
              ),
          ]),
        )),
      );
    } catch (e) { if (mounted) _info('Could not load room members: $e'); }
  }

  void _showUserCard(int seatIndex) {
    final member = _seats[seatIndex];
    if (member != null) _showUserProfile(member.userId, fallbackName: member.name);
  }

  Future<void> _showUserProfile(String userId, {String fallbackName = 'Singer'}) async {
    try {
      final profile = await _partyService.loadPublicProfile(userId);
      final follows = await _partyService.loadFollowingIds();
      if (!mounted) return;
      final name = ((profile['display_name'] as String?)?.trim().isNotEmpty == true)
          ? (profile['display_name'] as String).trim()
          : ((profile['username'] as String?) ?? fallbackName);
      final role = userId == widget.room.hostUserId ? 'Owner' : (_memberRoles[userId] ?? 'Member');
      var following = follows.contains(userId);
      await showModalBottomSheet<void>(
        context: context, backgroundColor: _partyPanel, isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sheet) => StatefulBuilder(builder: (context, setSheetState) => SafeArea(
          child: Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                const Spacer(),
                if (_canManageRoles && role != 'Owner')
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Colors.white),
                    color: const Color(0xFF292936),
                    onSelected: (action) async {
                      Navigator.pop(sheet);
                      await _manageMemberAction(userId, name, action);
                    },
                    itemBuilder: (_) => _memberManagementItems(role, userId),
                  ),
              ]),
              CircleAvatar(radius: 37, backgroundColor: const Color(0xFFFFD45C),
                child: CircleAvatar(radius: 33, backgroundColor: const Color(0xFF49365F),
                  backgroundImage: (profile['avatar_url'] as String?)?.isNotEmpty == true ? NetworkImage(profile['avatar_url'] as String) : null,
                  child: (profile['avatar_url'] as String?)?.isNotEmpty == true ? null :
                    Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)))),
              const SizedBox(height: 9),
              Text(name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              Wrap(spacing: 6, children: [
                _profilePill((profile['gender'] ?? 'Gender —').toString() + ' • ' + ((profile['age'] == null) ? 'Age —' : 'Age ' + profile['age'].toString())),
                _rolePill(role),
              ]),
              const SizedBox(height: 8),
              InkWell(
                onTap: () {
                  final sid = (profile['sid'] as String?) ?? '';
                  if (sid.length != 16 || int.tryParse(sid) == null) {
                    _info('A valid 16-digit SID is not available.');
                    return;
                  }
                  Clipboard.setData(ClipboardData(text: sid));
                  _info('16-digit SID copied.');
                },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('SID: ' + ((profile['sid'] as String?) ?? 'Not set'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  const SizedBox(width: 5),
                  const Icon(Icons.copy, size: 13, color: Colors.white54),
                ]),
              ),
              const SizedBox(height: 17),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: role == 'Owner' ? null : () async {
                  try {
                    if (following) { await _partyService.unfollowUser(userId); }
                    else { await _partyService.followUser(userId); }
                    setSheetState(() => following = !following);
                  } catch (e) { _info('Follow failed: $e'); }
                }, child: Text(following ? 'Following' : 'Follow'))),
                const SizedBox(width: 7),
                Expanded(child: OutlinedButton(onPressed: () {
                  Navigator.pop(sheet);
                  _chatController.text = '@' + name + ' ';
                  _info('Mention added to chat input.');
                }, child: const Text('@Mention'))),
                const SizedBox(width: 7),
                Expanded(child: ElevatedButton(
                  onPressed: () { Navigator.pop(sheet); _showGifts(recipientUserId: userId); },
                  style: ElevatedButton.styleFrom(backgroundColor: _partyPink, foregroundColor: Colors.white),
                  child: const Text('Send Gift'))),
              ]),
            ]),
          ),
        )),
      );
    } catch (e) { if (mounted) _info('Could not open profile: $e'); }
  }

  Widget _rolePill(String role) {
    final color = role == 'Co-owner' ? const Color(0xFFFFD45C)
        : role == 'Admin' ? const Color(0xFF65B7FF)
        : role == 'Lead Singer' ? const Color(0xFFFF8B83)
        : role == 'Owner' ? const Color(0xFFFFC857)
        : const Color(0xFF69CBB5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: .18), border: Border.all(color: color.withValues(alpha: .65)), borderRadius: BorderRadius.circular(18)),
      child: Text(role, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)),
    );
  }

  Widget _profilePill(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(18)),
    child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
  );

  List<PopupMenuEntry<String>> _memberManagementItems(String role, String userId) {
    final items = <PopupMenuEntry<String>>[];
    if (_myRole == 'Owner') items.add(PopupMenuItem(
      value: role == 'Co-owner' ? 'remove_co_owner' : 'set_co_owner',
      child: Text(role == 'Co-owner' ? 'Remove Co-owner' : 'Set as Co-owner', style: const TextStyle(color: Color(0xFFFFD45C)))));
    if (_myRole == 'Owner' || _myRole == 'Co-owner') items.add(PopupMenuItem(
      value: role == 'Admin' ? 'remove_admin' : 'set_admin',
      child: Text(role == 'Admin' ? 'Remove Admin' : 'Set as Admin', style: const TextStyle(color: Color(0xFF65B7FF)))));
    if (_canManageRoles) {
      items.add(PopupMenuItem(value: role == 'Lead Singer' ? 'remove_lead_singer' : 'set_lead_singer',
        child: Text(role == 'Lead Singer' ? 'Remove Lead Singer' : 'Set as Lead Singer', style: const TextStyle(color: Color(0xFFFF8B83)))));
      final isSeated = _seats.any((seat) => seat?.userId == userId);
      items.add(PopupMenuItem(
        value: isSeated ? 'remove_from_mic' : 'invite_to_mic',
        child: Text(isSeated ? 'Remove from Mic Seat' : 'Invite to Mic'),
      ));
      final isMuted = _mutedUserIds.contains(userId);
      items.add(PopupMenuItem(
        value: isMuted ? 'unmute' : 'mute',
        child: Text(isMuted ? 'Unmute in Room' : 'Mute in Room'),
      ));
      items.add(const PopupMenuItem(value: 'kick', child: Text('Remove from Room (Kick)', style: TextStyle(color: Colors.redAccent))));
    }
    return items;
  }

  Future<void> _manageMemberAction(String userId, String name, String action) async {
    try {
      await _partyService.manageRoomMember(widget.room.dbId, userId, action);
      if (action == 'kick') {
        final profile = await _partyService.loadPublicProfile(userId);
        final sid = (profile['sid'] as String?) ?? '';
        final key = sid.length == 16 && int.tryParse(sid) != null ? sid : userId;
        kickedUsersBanExpiry[key] = DateTime.now().add(const Duration(minutes: 10));
      }
      if (!mounted) return;
      final rows = await _partyService.loadRoomMembers(widget.room.dbId);
      if (mounted) setState(() => _applyMemberRows(rows));
      _info(action == 'kick'
          ? name + ' was kicked. Re-entry is blocked for 10 minutes.'
          : 'Room member updated: ' + name);
    } catch (e) { if (mounted) _info('Room management failed: $e'); }
  }

  Future<void> _showOnlineViewers() async {
    // Use the same realtime member snapshot that drives the eye counter.
    final rows = activeUsers.map((row) => Map<String, dynamic>.from(row)).toList();
    try {
      final profiles = await Future.wait(rows.map((row) =>
        _partyService.loadPublicProfile(row['user_id'] as String)));
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _partyPanel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (sheet) => SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.62,
            minChildSize: 0.35,
            maxChildSize: 0.9,
            builder: (context, scrollController) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                  child: Row(
                    children: [
                      const Icon(Icons.visibility, color: _partyPink, size: 19),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Online Users (${rows.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      Text(
                        '${rows.length} online',
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                Expanded(
                  child: rows.isEmpty
                    ? const Center(
                        child: Text('No users are currently online.',
                          style: TextStyle(color: Colors.white54)),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: rows.length,
                        separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: Colors.white10, indent: 72),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final profile = profiles[index];
                          final userId = row['user_id'] as String;
                          final avatar = (profile['avatar_url'] as String?) ?? '';
                          final name = ((profile['display_name'] as String?)?.trim().isNotEmpty == true)
                            ? (profile['display_name'] as String).trim()
                            : ((profile['username'] as String?) ?? 'Singer');
                          final sid = (profile['sid'] as String?) ?? '';
                          final validSid = sid.length == 16 && int.tryParse(sid) != null;
                          final role = userId == widget.room.hostUserId
                            ? 'Owner'
                            : (_memberRoles[userId] ?? 'Member');
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 3),
                            leading: CircleAvatar(
                              radius: 23,
                              backgroundColor: const Color(0xFF49365F),
                              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                              child: avatar.isNotEmpty ? null
                                : Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                            ),
                            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'SID: ${validSid ? sid : 'Not set'}',
                                style: const TextStyle(color: Colors.white54, fontSize: 10),
                              ),
                            ),
                            trailing: _rolePill(role),
                            onTap: () {
                              Navigator.pop(sheet);
                              _showUserProfile(userId, fallbackName: name);
                            },
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) _info('Could not load online users: $e');
    }
  }


  void _showGiftSheet() => _showGifts();

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData.dark().copyWith(scaffoldBackgroundColor: _partyBg,
      colorScheme: const ColorScheme.dark(primary: _partyPink, surface: _partyPanel)),
    child: Scaffold(backgroundColor: _partyBg, body: Stack(children: [
      Positioned.fill(child: _buildRoomBackground()),
      SafeArea(child: Column(children: [
        _buildHeader(),
        Expanded(child: _roomMinimized
          ? Center(child: TextButton.icon(onPressed: () => setState(() => _roomMinimized = false),
              icon: const Icon(Icons.keyboard_arrow_up), label: const Text('Restore room')))
          : Stack(clipBehavior: Clip.none, children: [
              if (_isMultiMode) Positioned(top: 0, left: 0, right: 0, child: _buildSeats()),
              if (!_isMultiMode)
                Positioned(right: 14, bottom: 130, child: _buildSingButton()),
              if (!_isMultiMode && _micOn && _activeSongTitle != null)
                Positioned(top: 24, left: 24, right: 24, child: Text(_activeSongTitle!,
                  textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700))),
              Positioned(left: 14, right: 12, bottom: 10, height: 170, child: _buildChat()),
              if (_floatingReaction != null)
                Positioned(top: 175, left: 0, right: 0, child: IgnorePointer(
                  child: Center(child: Text(_floatingReaction!, style: const TextStyle(fontSize: 48,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 12)]))),
                )),
              if (_activeGame != null)
                Positioned(top: 215, left: 24, right: 24, child: Card(
                  color: const Color(0xEE202033),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFF4DD0E1))),
                  child: InkWell(onTap: _showActiveGamePanel, borderRadius: BorderRadius.circular(14),
                    child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                      const Icon(Icons.sports_esports, color: Color(0xFF4DD0E1), size: 20),
                      const SizedBox(width: 9),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_activeGame!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                        const Text('Room game is live · Tap to play', style: TextStyle(color: Colors.white60, fontSize: 10)),
                      ])),
                      const Icon(Icons.play_circle_fill, color: Color(0xFF4DD0E1), size: 22),
                      IconButton(onPressed: () => setState(() => _activeGame = null),
                        icon: const Icon(Icons.close, color: Colors.white54, size: 17)),
                    ])),
                  ),
                )),
              if (_floatingGiftBanner != null)
                Positioned(left: 20, right: 20, bottom: 50, child: IgnorePointer(
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(color: const Color(0xEE292034), borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFFF4081))),
                    child: Text('🎁 $_floatingGiftBanner', textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                )),
            ])),
        _buildActions(),
      ])),
      if (_angelWingEntry != null)
        Positioned.fill(child: _buildAngelWingEntry()),
      if (_luxuryGiftData != null)
        Positioned.fill(child: LuxuryGiftEffectOverlay(
          sender: _luxuryGiftData!['sender'] as String,
          receiver: _luxuryGiftData!['receiver'] as String,
          giftName: _luxuryGiftData!['giftName'] as String,
          giftIcon: _luxuryGiftData!['giftIcon'] as String,
          quantity: _luxuryGiftData!['quantity'] as int,
        )),
      if (_sideGiftData != null)
        Positioned(top: 205, left: 0, right: 0, child: IgnorePointer(child: SideComboGiftBanner(
          message: _sideGiftData!['message'] as String,
          combo: _sideGiftData!['combo'] as int,
        ))),
      if (_showFinalScoreCard)
        Positioned.fill(child: _FinalSongScoreOverlay(
          singerName: _finalSingerName, songTitle: _finalSongTitle, score: _finalScore, grade: _finalGrade,
          onClose: _closeFinalScoreCard, onClap: () async {
            try { await _partyService.postRoomEvent(widget.room.dbId, 'reaction', {'emoji': '👏'}); }
            catch (e) { if (mounted) _info('Clap could not be sent: $e'); }
          },
        )),
    ])),
  );

  // ignore: unused_element
  Future<void> _showChatComposer() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: _partyPanel,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 16),
        child: Row(children: [
          Expanded(child: TextField(controller: _chatController, autofocus: true, enabled: !_myMuted,
            style: const TextStyle(color: Colors.white),
            decoration: _partyInputDecoration(_myMuted ? 'You are muted' : 'Say something...'),
            onSubmitted: (_) { Navigator.pop(sheetContext); _sendChat(); })),
          IconButton(onPressed: _myMuted ? null : () { Navigator.pop(sheetContext); _sendChat(); },
            icon: const Icon(Icons.send_rounded, color: _partyPink)),
        ]),
      )),
    );
  }

  void _showReactionPicker() {
    const reactions = ['👏', '❤️', '🔥', '😂', '🎤', '👑'];
    showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: reactions.map((emoji) =>
          InkWell(onTap: () async {
            Navigator.pop(sheetContext);
            try { await _partyService.postRoomEvent(widget.room.dbId, 'reaction', {'emoji': emoji}); }
            catch (e) { if (mounted) _info('Reaction failed: $e'); }
          }, child: Padding(padding: const EdgeInsets.all(7), child: Text(emoji, style: const TextStyle(fontSize: 25)))),
        ).toList()),
      )),
    );
  }

  Future<void> _raiseHand() async {
    if (isOnMicSeat) { _info('You already have a mic seat.'); return; }
    try {
      await _partyService.requestMic(widget.room.dbId);
      if (mounted) _info('Raised hand to request mic');
    } catch (e) { if (mounted) _info('Mic request failed: $e'); }
  }

  Future<void> _showMicRequests() async {
    if (!_canManageRoles || _pendingMicRequests.isEmpty) return;
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Mic Requests', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
          ..._pendingMicRequests.map((request) {
            final id = request['id'] as String;
            final userId = request['user_id'] as String;
            return ListTile(
              title: Text('Singer · ${userId.substring(0, 8)}', style: const TextStyle(color: Colors.white)),
              subtitle: const Text('Raised hand to request mic', style: TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: Wrap(spacing: 4, children: [
                TextButton(onPressed: () async {
                  try { await _partyService.resolveMicRequest(id, false); }
                  catch (e) { if (mounted) _info('Could not decline: $e'); }
                }, child: const Text('Decline')),
                ElevatedButton(onPressed: () async {
                  try {
                    await _partyService.resolveMicRequest(id, true);
                    if (mounted) { Navigator.pop(sheetContext); _info('Mic request accepted.'); }
                  } catch (e) { if (mounted) _info('Could not accept: $e'); }
                }, child: const Text('Accept')),
              ]),
            );
          }),
        ]),
      )),
    );
  }

    Widget _buildSingButton() => SizedBox(
    width: 55,
    height: 55,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF5E62), Color(0xFFFF2E63)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF2E63).withValues(alpha: 0.32),
            blurRadius: 9,
            spreadRadius: 1,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _showSongSelectionSheet,
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mic, color: Colors.white, size: 27),
              Text('Sing', style: TextStyle(
                color: Colors.white, fontSize: 9, height: 1.0,
                fontWeight: FontWeight.w800,
              )),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildHeader() => SizedBox(height: 190, child: Stack(clipBehavior: Clip.none, children: [
    Positioned(left: 16, top: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Material(color: const Color(0xAA07101F), borderRadius: BorderRadius.circular(24),
        child: InkWell(borderRadius: BorderRadius.circular(24), onTap: _showRoomSettings,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              InkWell(
                onTap: _showRoomGiftRanking,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star, color: Color(0xFFFFD36B), size: 14),
                    const SizedBox(width: 3),
                    Text('$_roomTotalStars', style: const TextStyle(
                      color: Color(0xFFFFE6A0), fontSize: 10, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ),
              const SizedBox(width: 7),
              Text(_roomDisplayName.isEmpty ? widget.room.id : _roomDisplayName,
                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4), const Icon(Icons.chevron_right, color: Colors.white, size: 12),
            ])))),
      const SizedBox(height: 14),
      InkWell(onTap: _showPublishAnnouncement,
        child: Container(height: 22, padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFE7A0), Color(0xFFB77B12)]),
            borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xFFFFE6A0), width: 1.5)),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bolt, color: Colors.white, size: 12), SizedBox(width: 4),
            Text('Publish', style: TextStyle(color: Color(0xFFFFF0BD), fontSize: 10, fontStyle: FontStyle.italic, fontWeight: FontWeight.w900)),
          ]))),
      const SizedBox(height: 24),
      InkWell(onTap: _showLevelTasks, child: const Icon(Icons.emoji_events, color: Color(0xFFE8C46B), size: 29)),
      Container(width: 47, height: 5, margin: const EdgeInsets.only(left: 3, top: 3),
        decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8))),
    ])),
    Positioned(top: 9, right: 14, child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 36, height: 36, padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFD77D), width: 3),
          boxShadow: const [BoxShadow(color: Color(0x99FFD36B), blurRadius: 12)],
          gradient: const LinearGradient(colors: [Color(0xFFFFE6A0), Color(0xFF8E5A12)])),
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          CircleAvatar(
            backgroundColor: const Color(0xFF30223B),
            backgroundImage: _hostAvatarUrl == null ? null : NetworkImage(_hostAvatarUrl!),
            child: _hostAvatarUrl == null
                ? Text(widget.room.host.isEmpty ? 'H' : widget.room.host[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900))
                : null,
          ),
          const Positioned(top: -13, child: Icon(Icons.workspace_premium, color: Color(0xFFFFE7A0), size: 18)),
          const Positioned(left: -10, child: Icon(Icons.air, color: Color(0xFFFFD77D), size: 16)),
          const Positioned(right: -10, child: Icon(Icons.air, color: Color(0xFFFFD77D), size: 16)),
        ])),
      const SizedBox(width: 12),
      InkWell(onTap: _showOnlineViewers, child: Row(children: [
        const Icon(Icons.visibility, color: Colors.white, size: 13), const SizedBox(width: 4),
        Text('${activeUsers.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
      ])),
      const SizedBox(width: 8),
      InkWell(onTap: () => Navigator.pop(context), child: const Icon(Icons.power_settings_new, color: Colors.white, size: 18)),
    ])),
    if (_canManageRoles && _pendingMicRequests.isNotEmpty)
      Positioned(top: 56, right: 142, child: InkWell(
        onTap: _showMicRequests,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xFFE5394F), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.back_hand, color: Colors.white, size: 12),
            const SizedBox(width: 4),
            Text('${_pendingMicRequests.length}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
            const SizedBox(width: 4),
            const Text('Requests', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
          ]),
        ),
      )),
    Positioned(top: 108, right: 17, child: InkWell(onTap: _showLevelTasks,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 20, height: 22,
          decoration: const BoxDecoration(color: Color(0xFF147F7B),
            borderRadius: BorderRadius.only(topLeft: Radius.circular(7), bottomRight: Radius.circular(7))),
          child: Center(child: Text('$_roomLevel', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)))),
        const SizedBox(width: 7),
        SizedBox(width: 105, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text("Today's EXP", style: TextStyle(color: Colors.white70, fontSize: 11))),
            Text('$_todayTaskExp/$_dailyTaskCap', style: const TextStyle(color: Color(0xFFFFE6A0), fontSize: 10, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: _todayTaskProgress, minHeight: 3.5, backgroundColor: Colors.black54, color: const Color(0xFF00E5FF))),
        ])),
      ]))),
    Positioned(top: 157, right: 20, child: Text('ID: ${widget.room.id}',
      style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 0.5))),
    Positioned(top: 63, right: 17, child: InkWell(onTap: _showSongSelectionSheet,
      borderRadius: BorderRadius.circular(24),
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xAA292637), borderRadius: BorderRadius.circular(25),
          border: Border.all(color: Colors.white24, width: 0.7)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.equalizer_rounded, color: Colors.white, size: 19), SizedBox(width: 6),
          Text('Singing...', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
        ])))),
  ]));

  Widget _buildSeats() {
    final width = MediaQuery.sizeOf(context).width;
    final seatSize = (width * 0.105).clamp(42.0, 92.0);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _buildHostSeat(),
      SizedBox(height: width * 0.075),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _buildSeatPair(0, seatSize), SizedBox(width: width * 0.075), _buildSeatPair(2, seatSize),
      ]),
      SizedBox(height: width * 0.07),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _buildSeatPair(4, seatSize), SizedBox(width: width * 0.075), _buildSeatPair(6, seatSize),
      ]),
    ]);
  }

  Widget _buildHostSeat() => Column(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 56, height: 56,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white12, border: Border.all(color: Colors.white10)),
      child: const Icon(Icons.person, color: Colors.white70, size: 31)),
    const SizedBox(height: 3),
    const Text('Host', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
    const SizedBox(height: 9),
    const Text('No.0', style: TextStyle(color: Colors.white60, fontSize: 10)),
  ]);

  Widget _buildSeatPair(int firstIndex, double seatSize) {
    final left = _seats[firstIndex], right = _seats[firstIndex + 1];
    final linked = left != null && right != null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _SeatWidget(index: firstIndex, seat: left, size: seatSize,
        avatarUrl: left == null ? null : _seatAvatarUrls[left.userId],
        selected: _selectedSeat == firstIndex, locked: _roomLocked, onTap: () => _seatOptions(firstIndex)),
      SizedBox(width: 18, child: linked
        ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.air, color: Color(0xFF72CFFF), size: 9), Icon(Icons.favorite, color: Color(0xFFBCEBFF), size: 14),
            Icon(Icons.air, color: Color(0xFF72CFFF), size: 9),
          ])
        : const Text('~♡~', textAlign: TextAlign.center, maxLines: 1,
            style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w600))),
      _SeatWidget(index: firstIndex + 1, seat: right, size: seatSize,
        avatarUrl: right == null ? null : _seatAvatarUrls[right.userId],
        selected: _selectedSeat == firstIndex + 1, locked: _roomLocked, onTap: () => _seatOptions(firstIndex + 1)),
    ]);
  }

  Future<void> _loadSeatAvatars(List<Map<String, dynamic>> rows) async {
    // Load only missing avatars, concurrently. Seat realtime updates can arrive
    // repeatedly; the in-flight set prevents duplicate profile requests.
    final ids = rows
        .map((row) => row['user_id'] as String? ?? '')
        .where((id) => id.isNotEmpty &&
            !_seatAvatarUrls.containsKey(id) &&
            !_seatAvatarLoadsInFlight.contains(id))
        .toSet();
    if (ids.isEmpty) return;
    _seatAvatarLoadsInFlight.addAll(ids);
    await Future.wait(ids.map((id) async {
      try {
        final profile = await _partyService.loadPublicProfile(id);
        final url = profile['avatar_url'] as String? ?? '';
        if (mounted && url.isNotEmpty) {
          setState(() => _seatAvatarUrls[id] = url);
        }
      } catch (_) {
        // Keep the initials fallback when a public avatar is unavailable.
      } finally {
        _seatAvatarLoadsInFlight.remove(id);
      }
    }));
  }

  Widget _buildAngelWingEntry() {
    final entry = _angelWingEntry ?? const <String, dynamic>{};
    return AngelWingEntryOverlay(
      name: entry['display_name'] as String? ?? entry['displayName'] as String? ?? 'Angel Guest',
      avatarUrl: entry['avatar_url'] as String? ?? entry['avatarUrl'] as String? ?? '',
      roleTag: entry['role_tag'] as String? ?? entry['role'] as String? ?? '🛡️ ROOM GUARD',
    );
  }

  Widget _buildChat() => ClipRect(child: ListView.builder(
    reverse: true, padding: const EdgeInsets.fromLTRB(2, 4, 2, 4), itemCount: _messages.length,
    itemBuilder: (context, index) {
      final message = _messages[_messages.length - 1 - index];
        final roleMatch = RegExp(r'^\[(Owner|Co-owner|Admin|Lead Singer)\]\s*').firstMatch(message.name);
      final role = roleMatch?.group(1);
      final displayName = roleMatch == null ? message.name : message.name.substring(roleMatch.end);
      final liveRole = message.userId == null ? role : (_memberRoles[message.userId] ?? role);
      final profileTap = message.userId == null ? null : () => _showUserProfile(message.userId!, fallbackName: displayName);
      return Padding(padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: profileTap, customBorder: const CircleBorder(),
            child: CircleAvatar(radius: 10, backgroundColor: const Color(0xFF365B87),
              child: message.system ? const Icon(Icons.campaign_rounded, size: 13, color: Colors.white)
                : Text(displayName.isEmpty ? '?' : displayName[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)))),
          const SizedBox(width: 5),
          Expanded(child: InkWell(onTap: profileTap, child: RichText(text: TextSpan(children: [
            if (liveRole != null) TextSpan(text: '$liveRole  ',
              style: const TextStyle(color: Color(0xFFFFC36C), fontSize: 10, fontWeight: FontWeight.w800)),
            TextSpan(text: '$displayName: ', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            TextSpan(text: message.text, style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.25)),
          ])))),
        ]));
    },
  ));

  Widget _buildActions() => Container(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
    decoration: const BoxDecoration(color: Color(0x5510182B), border: Border(top: BorderSide(color: Colors.white10))),
    child: SafeArea(top: false, child: Row(children: [
      Expanded(child: Container(height: 34,
        decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(17)),
        padding: const EdgeInsets.only(left: 12, right: 5),
        child: Row(children: [
          Expanded(child: TextField(controller: _chatController, enabled: !_myMuted,
            textInputAction: TextInputAction.send, onSubmitted: (_) => _sendChat(),
            style: const TextStyle(color: Colors.white, fontSize: 11.5),
            decoration: InputDecoration(
              hintText: _myMuted ? 'You are muted' : 'Say something...',
              hintStyle: const TextStyle(color: Colors.white54, fontSize: 11.5),
              border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero,
            ))),
          InkWell(onTap: _myMuted ? null : _sendChat, customBorder: const CircleBorder(),
            child: const SizedBox(width: 25, height: 28, child: Center(
              child: Icon(Icons.send, color: Colors.white70, size: 15)))),
        ]))),
      const SizedBox(width: 7),
      _dockButton(_myMuted || !_micOn ? Icons.mic_off_rounded : Icons.mic_rounded, _togglePartyMic),
      if (_activeSongTitle != null) const SizedBox(width: 5),
      if (_activeSongTitle != null) _dockButton(Icons.stop_circle_rounded, _finishCurrentSong, gift: true),
      const SizedBox(width: 6), _dockButton(Icons.emoji_emotions_outlined, _showReactionPicker),
      const SizedBox(width: 6), _dockButton(Icons.pan_tool_outlined, _raiseHand),
      const SizedBox(width: 6), _dockButton(Icons.videogame_asset, _showMiniGames, active: true),
      const SizedBox(width: 6), _dockButton(Icons.menu, _showRoomTools, badge: 1),
      const SizedBox(width: 6), _dockButton(Icons.card_giftcard, _showGiftSheet, gift: true),
    ])),
  );

  Widget _dockButton(IconData icon, VoidCallback onTap, {
    int badge = 0, bool active = false, bool gift = false, double size = 32,
  }) => SizedBox(width: size, height: size, child: Stack(clipBehavior: Clip.none, children: [
    Material(color: gift ? const Color(0xFFFF3D78) : active ? const Color(0xFF43C9C2) : const Color(0xFF20202D),
      shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
        child: Center(child: Icon(icon, color: Colors.white, size: 16)))),
    if (badge > 0) Positioned(right: -2, top: -4, child: Container(
      width: 11, height: 11,
      decoration: const BoxDecoration(color: Color(0xFFE52F42), shape: BoxShape.circle),)),
  ]));

}


class _FinalSongScoreOverlay extends StatefulWidget {
  const _FinalSongScoreOverlay({required this.singerName, required this.songTitle, required this.score, required this.grade, required this.onClose, required this.onClap});
  final String singerName, songTitle, grade;
  final int score;
  final VoidCallback onClose;
  final VoidCallback onClap;
  @override
  State<_FinalSongScoreOverlay> createState() => _FinalSongScoreOverlayState();
}
class _FinalSongScoreOverlayState extends State<_FinalSongScoreOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..forward();
  @override
  void dispose() { _animation.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Material(color: Colors.black54, child: Center(child: FadeTransition(
    opacity: _animation, child: ScaleTransition(scale: CurvedAnimation(parent: _animation, curve: Curves.easeOutBack),
      child: Container(margin: const EdgeInsets.symmetric(horizontal: 22), padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1E1B3A), Color(0xFF3A1C4A)]),
          border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x66FFD700), blurRadius: 28, spreadRadius: 2)]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [const Expanded(child: Text('✦ STARMaker FINAL SCORE ✦', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFE58A), fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 12))),
            IconButton(onPressed: widget.onClose, icon: const Icon(Icons.close, color: Colors.white70, size: 18))]),
          const CircleAvatar(radius: 28, backgroundColor: Color(0xFF76539A), child: Icon(Icons.person, color: Colors.white, size: 30)),
          const SizedBox(height: 8),
          Text(widget.singerName, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
          Text(widget.songTitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 10),
          Text(widget.grade, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 58, height: 1, fontWeight: FontWeight.w900,
            shadows: [Shadow(color: Color(0xFFFFD700), blurRadius: 22)])),
          const SizedBox(height: 5),
          Text('${widget.score.toString()} pts • Pitch score not connected', textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFFFE8A6), fontSize: 11, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: const Color(0x33FFD700), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x88FFD700))),
            child: const Text('+300 Today\'s EXP', style: TextStyle(color: Color(0xFFFFE58A), fontWeight: FontWeight.w900, fontSize: 12))),
          const SizedBox(height: 6),
          const Text('Room level target: 20,000 EXP', style: TextStyle(color: Colors.white60, fontSize: 10)),
          const SizedBox(height: 13),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: widget.onClap,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF557F), foregroundColor: Colors.white),
            icon: const Icon(Icons.waving_hand_rounded, size: 17), label: const Text('👏 Clap / Send Rose'))),
        ]),
      ),
    ),
  )));
}

class AngelWingEntryOverlay extends StatefulWidget {
  const AngelWingEntryOverlay({super.key, required this.name, required this.avatarUrl, required this.roleTag});
  final String name, avatarUrl, roleTag;
  @override
  State<AngelWingEntryOverlay> createState() => _AngelWingEntryOverlayState();
}

class _AngelWingEntryOverlayState extends State<AngelWingEntryOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..forward();
  @override
  void dispose() { _animation.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final t = _animation.value;
      final flight = Curves.easeOutCubic.transform((t / .23).clamp(0.0, 1.0));
      final fade = Curves.easeInCubic.transform(((t - .78) / .22).clamp(0.0, 1.0));
      final opacity = t < .78 ? flight : 1.0 - fade;
      final scale = t < .23 ? .08 + .92 * flight : 1.0 + .15 * fade;
      final align = Alignment.lerp(const Alignment(.85, -.88), Alignment.center, flight)!;
      final pulse = 1 + math.sin(t * math.pi * 8) * .025;
      return Align(alignment: align, child: Opacity(opacity: opacity.clamp(0.0, 1.0).toDouble(),
        child: Transform.scale(scale: scale, child: SizedBox(
          width: math.min(MediaQuery.sizeOf(context).width - 12, 440.0).toDouble(), height: 292,
          child: Transform(alignment: Alignment.center, transform: Matrix4.identity()..scale(pulse, 1.0),
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: 48, height: 174,
                child: CustomPaint(painter: AngelWingsPainter(), size: const Size(320, 174))),
              Positioned(top: 56, child: Transform.rotate(angle: _animation.value * math.pi * 2, child: _jewelRing())),
              Positioned(top: 192, left: 5, right: 5, child: _ribbon()),
            ]),
          ),
        )),
      ));
    },
  ));

  Widget _jewelRing() {
    final url = widget.avatarUrl.trim();
    return SizedBox(width: 144, height: 144, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
      Container(width: 132, height: 132, padding: const EdgeInsets.all(5),
        decoration: const BoxDecoration(shape: BoxShape.circle,
          gradient: SweepGradient(colors: [Color(0xFFFFD700), Color(0xFF00E5FF), Colors.white, Color(0xFF00B8D4), Color(0xFFFFD700)]),
          boxShadow: [BoxShadow(color: Color(0xAA00E5FF), blurRadius: 28, spreadRadius: 5), BoxShadow(color: Color(0x99FFD700), blurRadius: 22, spreadRadius: 2)]),
        child: Container(padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Colors.white, Color(0xFF70DFFF), Color(0xFF8B5B12)]),
            border: Border.all(color: const Color(0xFFFFF4C2), width: 2)),
          child: CircleAvatar(radius: 48, backgroundColor: const Color(0xFF172A46),
            backgroundImage: url.isEmpty ? null : NetworkImage(url),
            child: url.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 43) : null))),
      const Positioned(top: -10, child: Icon(Icons.workspace_premium, color: Color(0xFFFFE7A0), size: 34,
        shadows: [Shadow(color: Color(0xFFFFD700), blurRadius: 16), Shadow(color: Color(0xFF8B5A00), blurRadius: 5, offset: Offset(1, 3))])),
      Positioned(bottom: -7, child: Transform.rotate(angle: math.pi / 4, child: Container(width: 17, height: 17,
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Colors.white, Color(0xFF00E5FF), Color(0xFF1266A5)]),
          borderRadius: BorderRadius.circular(3), border: Border.all(color: Colors.white, width: 1.2),
          boxShadow: const [BoxShadow(color: Color(0xFF00E5FF), blurRadius: 14, spreadRadius: 2)])))),
    ]));
  }

  Widget _ribbon() => Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(colors: [Color(0xFF7A180E), Color(0xFFD83B22), Color(0xFF7A180E)]),
      border: Border.all(color: const Color(0xFFFFD76A), width: 2),
      boxShadow: const [BoxShadow(color: Color(0xCCFFD700), blurRadius: 20, spreadRadius: 2), BoxShadow(color: Colors.black87, blurRadius: 12, offset: Offset(0, 6))]),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('✨ ${widget.name} entered the room ✨', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFFFFF5D5), fontSize: 13, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 5)])),
      const SizedBox(height: 4),
      Text(widget.roleTag.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFFFFE28A), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w900)),
    ]));

}

class AngelWingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .55);
    final outline = Paint()..color = const Color(0xFFEAFBFF)..style = PaintingStyle.stroke..strokeWidth = 1;
    canvas.save();
    for (var side=0; side<2; side++) {
      canvas.save();
      if (side==1) { canvas.translate(size.width, 0); canvas.scale(-1, 1); }
      final wing = Path()..moveTo(c.dx, c.dy+8)..cubicTo(c.dx-40,c.dy-42,18,0,4,7)..cubicTo(18,48,42,92,c.dx-5,c.dy+34)..close();
      canvas.drawShadow(wing, const Color(0xCC00BDEB), 17, true);
      canvas.drawPath(wing, Paint()..shader=const LinearGradient(begin: Alignment.topCenter,end: Alignment.bottomCenter,colors:[Colors.white,Color(0xFF80D8FF),Color(0xFFFFD700)]).createShader(Offset.zero&size));
      canvas.drawPath(wing, outline);
      for (var i=0;i<8;i++) {
        final x=8.0+i*13, y=5.0+i*6;
        final feather=Path()..moveTo(c.dx-5,c.dy+18)..cubicTo(x+35,y+70,x-4,y+20,x,y)..cubicTo(x+20,y+12,x+43,y+54,c.dx+5,c.dy+24)..close();
        final p=Paint()..shader=LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
          colors:[Colors.white.withOpacity(.98-i*.035),const Color(0xFF80D8FF),const Color(0xFFFFD700)]).createShader(Rect.fromLTWH(x,y,70,90));
        canvas.drawShadow(feather,const Color(0x8800CFFF),6,true); canvas.drawPath(feather,p); canvas.drawPath(feather,outline);
      }
      for (var row=0;row<3;row++) {
        for (var i=0;i<6;i++) {
          final x=24.0+i*13, y=48.0+row*15;
          final f=Path()..moveTo(c.dx-9,c.dy+5+row*4)..quadraticBezierTo(x+22,y-12,x+27,y+9)..quadraticBezierTo(x+8,y+19,c.dx-3,c.dy+22)..close();
          canvas.drawPath(f,Paint()..shader=const LinearGradient(colors:[Colors.white,Color(0xFFB8ECFF),Color(0xFF4CAED8)]).createShader(Rect.fromLTWH(x,y,42,28)));
          canvas.drawPath(f,outline);
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant AngelWingsPainter oldDelegate)=>false;
}

class _PartySeat {
  const _PartySeat({required this.name, required this.host, required this.muted, required this.userId, this.role = 'Member'});
  final String name;
  final bool host;
  final bool muted;
  final String userId;
  final String role;
  _PartySeat copyWith({String? name, bool? host, bool? muted, String? userId, String? role}) => _PartySeat(
    name: name ?? this.name, host: host ?? this.host, muted: muted ?? this.muted,
    userId: userId ?? this.userId, role: role ?? this.role,
  );
}

class _SeatWidget extends StatelessWidget {
  const _SeatWidget({
    required this.index,
    required this.seat,
    required this.onTap,
    required this.locked,
    required this.size,
    this.avatarUrl,
    this.selected = false,
  });

  final int index;
  final _PartySeat? seat;
  final VoidCallback onTap;
  final bool locked;
  final double size;
  final String? avatarUrl;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final occupied = seat != null;
    final avatarSize = size * 0.64;
    final validAvatar = avatarUrl != null && avatarUrl!.isNotEmpty;
    return SizedBox(
      width: size + 10,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: size + 8,
            height: size,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              if (occupied) ...[
                Positioned(left: 0, child: Icon(Icons.air, size: size * .40, color: const Color(0xFF69BFFF))),
                Positioned(right: 0, child: Transform.flip(
                  flipX: true,
                  child: Icon(Icons.air, size: size * .52, color: const Color(0xFF9ADFFF)),
                )),
              ],
              Container(
                width: avatarSize,
                height: avatarSize,
                padding: EdgeInsets.all(size * .045),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: occupied
                      ? const LinearGradient(colors: [Color(0xFFBDEEFF), Color(0xFF2365A9), Color(0xFFE4F7FF)])
                      : null,
                  color: occupied ? null : Colors.white.withOpacity(0.12),
                  border: Border.all(
                    color: selected ? Colors.white : occupied ? const Color(0xFF8EDBFF) : Colors.white24,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: occupied
                      ? const [BoxShadow(color: Color(0x8871CFFF), blurRadius: 13, spreadRadius: 2)]
                      : const [],
                ),
                child: ClipOval(
                  child: occupied
                      ? validAvatar
                          ? Image.network(avatarUrl!, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _avatarFallback(seat!.name))
                          : _avatarFallback(seat!.name)
                      : Icon(locked ? Icons.lock : Icons.workspace_premium,
                          color: Colors.white54, size: size * .25),
                ),
              ),
              if (occupied)
                Positioned(right: 1, bottom: size * .10,
                  child: Container(
                    width: 12, height: 12,
                    decoration: BoxDecoration(
                      color: seat!.muted ? const Color(0xFFE5394F) : const Color(0xFF258A67),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF171522), width: 1),
                    ),
                    child: Icon(seat!.muted ? Icons.mic_off : Icons.mic, color: Colors.white, size: 7),
                  )),
            ]),
          ),
          const SizedBox(height: 2),
          if (occupied)
            Text(seat!.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 9, height: 1.05, fontWeight: FontWeight.w700))
          else
            const SizedBox(height: 9),
          if (occupied)
            const Text('★ 5', style: TextStyle(color: Color(0xFFFF496D), fontSize: 8, height: 1.05, fontWeight: FontWeight.w900))
          else
            const SizedBox(height: 7),
          const SizedBox(height: 3),
          Text('NO.${index + 1}', style: const TextStyle(
            color: Colors.white60, fontSize: 8.5, height: 1, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _avatarFallback(String name) => Container(
    color: const Color(0xFF49365F),
    alignment: Alignment.center,
    child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
  );
}

class _ChatLine {
  const _ChatLine(this.name, this.text, this.system, {this.userId});
  final String name;
  final String text;
  final bool system;
  final String? userId;
}
class _Gift {
  const _Gift(this.name, this.emoji, this.coins, this.exp, {required this.code});
  final String name;
  final String emoji;
  final int coins;
  final int exp;
  final String code;
}
