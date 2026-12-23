import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'widgets/sargam_ad_banner.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/party_service.dart';
import 'services/party_room_entry_manager.dart';
import 'services/song_catalog_service.dart';
import 'party_room_song_picker.dart';
import 'party_room_game_sheet.dart';
import 'party_room_karaoke_player.dart';
import 'services/party_voice_service.dart';
import 'onboarding_auth_screen.dart';
import 'widgets/gift_animation_overlay.dart';
import 'widgets/gift_animation_queue_manager.dart';
import 'gift_bottom_sheet.dart';
import 'vip_entry_effect.dart';
import 'party_room_entry_overlay.dart';
import 'widgets/noble_fire_effects.dart';
import 'widgets/noble_animated_avatar_frame.dart';
import 'widgets/profile_frame_avatar.dart';
import 'widgets/noble_enhanced_name_widget.dart';
import 'widgets/party_room_noble_chat_bubble.dart';
import 'widgets/galaxy_cover_background.dart';
import 'models/party_singing_session.dart';
import 'services/party_singing_session_service.dart';
import 'widgets/party_singing_judge_widgets.dart';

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
  PartyRoomInfo({required this.id,String? dbId,required this.name,required this.host,this.hostUserId='',required this.online,required this.level,required this.tags,this.coverUrl,this.todayGiftCoinsReceived=0,this.roomMode='solo',this.isLive=true}) : dbId=dbId??id;
  final String id,dbId,hostUserId,name,host,tags,roomMode;
  final int online,level,todayGiftCoinsReceived;
  final String? coverUrl;
  final bool isLive;
  PartyRoomInfo copyWith({String? coverUrl}) => PartyRoomInfo(id:id,dbId:dbId,name:name,host:host,hostUserId:hostUserId,online:online,level:level,tags:tags,coverUrl:coverUrl??this.coverUrl,todayGiftCoinsReceived:todayGiftCoinsReceived,roomMode:roomMode,isLive:isLive);
}

/// Supabase-backed classic Party discovery.
class PartyDiscoveryScreen extends StatefulWidget {
  const PartyDiscoveryScreen({super.key});
  @override
  State<PartyDiscoveryScreen> createState() => _PartyDiscoveryScreenState();
}
class _PartyDiscoveryScreenState extends State<PartyDiscoveryScreen> {
  int _tab = 0, _shortcut = 0, currentUserLevel = 1;
  final _search = TextEditingController();
  final _service = PartyService();
  final _throttle = TapThrottle();
  final List<PartyRoomInfo> _rooms = [];
  final Set<String> _history = {};
  Set<String> _following = {};
  bool _loading = true, hasCreatedRoom = false;
  PartyRoomInfo? _myRoom;

  int _int(dynamic v) => v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? 0;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final c = Supabase.instance.client, user = Supabase.instance.client.auth.currentUser;
      final jobs = <Future<dynamic>>[_service.loadOpenRooms(), _service.loadFollowingIds()];
      if (user != null) {
        jobs.add(c.from('singer_progress').select('level').eq('user_id', user.id).maybeSingle());
        jobs.add(c.from('party_rooms').select().eq('host_id', user.id).eq('status', 'open').order('created_at', ascending: false).limit(1).maybeSingle());
      }
      final v = await Future.wait(jobs);
      final rows = v[0] as List<Map<String,dynamic>>;
      final mapped = rows.map((r) {
        final host = r['host_id']?.toString() ?? '';
        return PartyRoomInfo(
          id: r['room_code']?.toString() ?? '', dbId: r['id']?.toString() ?? '',
          name: r['room_name']?.toString() ?? 'Sargam Party',
          host: r['host_name']?.toString() ?? (host.length > 6 ? host.substring(0,6) : 'Singer'),
          hostUserId: host, online: _int(r['online_count']),
          level: _int(r['room_level']) < 1 ? 1 : _int(r['room_level']),
          tags: r['room_language']?.toString() ?? 'Open mic',
          coverUrl: (r['room_photo_url'] ?? r['room_background_url'])?.toString(),
          todayGiftCoinsReceived: _int(r['today_gift_coins'] ?? r['gift_coins_today']),
          roomMode: r['room_mode']?.toString() ?? 'solo',
          isLive: (r['status']?.toString().toLowerCase() ?? '') == 'open',
        );
      }).toList();
      final ownRow = user == null ? null : v[3] as Map<String,dynamic>?;
      PartyRoomInfo? own;
      if (ownRow != null) {
        final host = ownRow['host_id']?.toString() ?? '';
        own = PartyRoomInfo(
          id: ownRow['room_code']?.toString() ?? '', dbId: ownRow['id']?.toString() ?? '',
          name: ownRow['room_name']?.toString() ?? 'My Room', host: 'You', hostUserId: host,
          online: 0, level: _int(ownRow['room_level']) < 1 ? 1 : _int(ownRow['room_level']),
          tags: ownRow['room_language']?.toString() ?? 'Open mic',
          coverUrl: (ownRow['room_photo_url'] ?? ownRow['room_background_url'])?.toString(),
          roomMode: ownRow['room_mode']?.toString() ?? 'solo',
        );
        if (!mapped.any((r) => r.dbId == own!.dbId)) mapped.insert(0, own);
      }
      if (!mounted) return;
      setState(() {
        _rooms..clear()..addAll(mapped);
        _following = v[1] as Set<String>;
        currentUserLevel = user == null ? 1 : _int((v[2] as Map<String,dynamic>?)?['level']);
        if (currentUserLevel < 1) currentUserLevel = 1;
        _myRoom = own; hasCreatedRoom = own != null; _loading = false;
      });
    } catch (e) {
      if (mounted) { setState(() => _loading = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load rooms: $e'))); }
    }
  }

  List<PartyRoomInfo> get _visible {
    var list = List<PartyRoomInfo>.from(_rooms);
    if (_shortcut == 1) list = list.where((r) => _following.contains(r.hostUserId)).toList();
    if (_shortcut == 2) list = list.where((r) => _history.contains(r.dbId)).toList();
    if (_shortcut == 3) list = list.where((r) => r.hostUserId == Supabase.instance.client.auth.currentUser?.id).toList();
    if (_shortcut == 0) {
      if (_tab == 0) list = list.where((r) => r.roomMode.toLowerCase().contains('solo')).toList();
      if (_tab == 1) list = list.where((r) => r.isLive).toList();
      if (_tab == 2) list = list.where((r) => r.roomMode.toLowerCase().contains('multi')).toList();
    }
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) list = list.where((r) => r.name.toLowerCase().contains(q) || r.id.toLowerCase().contains(q)).toList();
    list.sort((x,y) => _tab == 3
      ? ((y.todayGiftCoinsReceived * 1000) + y.online).compareTo((x.todayGiftCoinsReceived * 1000) + x.online)
      : y.online.compareTo(x.online));
    return list;
  }

  void _open(PartyRoomInfo room) {
    if (!_throttle.tryAcquire()) return;
    _history.add(room.dbId);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LivePartyRoomScreen(room: room)));
  }
  void _tabTo(int i) => setState(() { _tab = i; _shortcut = 0; });

  Future<void> _createRoom() async {
    if (_myRoom != null) { _open(_myRoom!); return; }
    if (currentUserLevel < 10) {
      await showDialog<void>(context: context, builder: (c) => AlertDialog(
        title: const Text('Level 10 Required'),
        content: Text('Your ID must reach Level 10 to create a room. Current level: $currentUserLevel.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ));
      return;
    }
    final name = TextEditingController();
    bool followersOnly = false;
    final data = await showDialog<Map<String,dynamic>>(context: context, builder: (d) =>
      StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        title: const Text('Create My Room'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 32, decoration: const InputDecoration(hintText: 'Room name')),
          SwitchListTile(value: followersOnly, contentPadding: EdgeInsets.zero, title: const Text('Followers only'),
            onChanged: (v) => setD(() => followersOnly = v)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          ElevatedButton(onPressed: () { if (name.text.trim().isNotEmpty) Navigator.pop(d, {'name': name.text.trim(), 'private': followersOnly}); }, child: const Text('Create')),
        ],
      )));
    final roomName = name.text.trim(); name.dispose();
    if (!mounted || data == null || roomName.isEmpty) return;
    try {
      final row = await _service.createRoom(roomName, roomLevel: 1, followersOnly: data['private'] == true);
      final room = PartyRoomInfo(
        id: row['room_code']?.toString() ?? '', dbId: row['id']?.toString() ?? '',
        name: row['room_name']?.toString() ?? roomName, host: 'You',
        hostUserId: Supabase.instance.client.auth.currentUser?.id ?? '', online: 1,
        level: _int(row['room_level']) < 1 ? 1 : _int(row['room_level']),
        tags: data['private'] == true ? 'Followers only' : 'Open mic',
        coverUrl: (row['room_photo_url'] ?? row['room_background_url'])?.toString(),
        roomMode: row['room_mode']?.toString() ?? 'solo');
      if (!mounted) return;
      setState(() { _rooms.insert(0, room); _myRoom = room; hasCreatedRoom = true; _shortcut = 3; });
      _open(room);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Room creation failed: $e')));
    }
  }

  Widget _action(IconData icon, String label, int index) => Expanded(child: InkWell(
    onTap: () {
      if (index == 0) {
        setState(() { _shortcut = 0; _tab = 1; });
        final choices = _rooms.where((r) => r.isLive && r.online < 8).toList();
        if (choices.isNotEmpty) _open(choices[math.Random().nextInt(choices.length)]);
      } else if (index == 3 && _myRoom == null) { _createRoom(); }
      else { setState(() => _shortcut = index); }
    },
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 25, color: const Color(0xFFFF2E7E)),
      const SizedBox(height: 5),
      Text(label, style: TextStyle(fontSize: 11, color: _shortcut == index ? const Color(0xFFFF2E7E) : const Color(0xFF777777))),
    ]),
  ));

  @override
  Widget build(BuildContext context) {
    final rooms = _visible;
    const tabs = ['Solo','Live','Multi-Guest','Ranking'];
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14,10,10,8), child: Row(children: [
          Expanded(child: Row(children: List.generate(4, (i) => Padding(
            padding: EdgeInsets.only(right: i == 3 ? 0 : 15),
            child: GestureDetector(onTap: () => _tabTo(i), child: Text(tabs[i],
              style: TextStyle(fontSize: _tab == i ? 20 : 16, fontWeight: _tab == i ? FontWeight.bold : FontWeight.w500,
                color: _tab == i ? const Color(0xFFFF2E7E) : const Color(0xFF888888)))),
          )))),
          const Icon(Icons.graphic_eq_rounded, size: 23, color: Color(0xFF888888)),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(14,0,14,8), child: SizedBox(height:38, child: TextField(
          controller: _search, onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize:13, color:Color(0xFF222222)),
          decoration: InputDecoration(hintText:'Search room by name or room ID',
            hintStyle: const TextStyle(fontSize:12,color:Color(0xFF999999)),
            prefixIcon: const Icon(Icons.search,size:19,color:Color(0xFF888888)),
            filled:true,fillColor:const Color(0xFFF3F4F6),contentPadding:EdgeInsets.zero,
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(20),borderSide:BorderSide.none)),
        ))),
        Padding(padding: const EdgeInsets.fromLTRB(8,10,8,13), child: Row(children: [
          _action(Icons.bolt_rounded,'Match Now',0),
          _action(Icons.favorite_border_rounded,'Following',1),
          _action(Icons.history_rounded,'History',2),
          _action(Icons.home_outlined,'My Room',3),
        ])),
        Expanded(child: _loading
          ? const Center(child:CircularProgressIndicator(color:Color(0xFFFF2E7E)))
          : rooms.isEmpty
            ? Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
                const Icon(Icons.meeting_room_outlined,size:48,color:Color(0xFFBBBBBB)),
                const SizedBox(height:9),
                Text(_shortcut == 2 ? 'No recently visited rooms' : 'No rooms found',style:const TextStyle(color:Color(0xFF888888))),
                if (_shortcut == 3 && _myRoom == null) TextButton(onPressed:_createRoom,child:const Text('Create My Room')),
              ]))
            : GridView.builder(
                padding:const EdgeInsets.fromLTRB(12,2,12,14),
                gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,crossAxisSpacing:10,mainAxisSpacing:12,childAspectRatio:.78),
                itemCount:rooms.length,
                itemBuilder:(ctx,i)=>_PartyRoomCard(room:rooms[i],rank:i+1,giftHeat:rooms[i].online.toString(),onTap:()=>_open(rooms[i])),
              )),
      ])),
    );
  }
}

class _PartyRoomCard extends StatelessWidget {
  const _PartyRoomCard({required this.room,required this.onTap,required this.rank,required this.giftHeat});
  final PartyRoomInfo room; final VoidCallback onTap; final int rank; final String giftHeat;
  @override
  Widget build(BuildContext context) {
    final cover = room.coverUrl;
    return Material(color:Colors.white,elevation:1.4,borderRadius:BorderRadius.circular(10),
      child: InkWell(onTap:onTap,borderRadius:BorderRadius.circular(10),
        child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Expanded(child:Stack(fit:StackFit.expand,children:[
            if (cover != null && cover.isNotEmpty)
              CachedNetworkImage(imageUrl:cover,fit:BoxFit.cover,errorWidget:(_,__,___)=>_fallback())
            else _fallback(),
            Positioned(right:7,top:7,child:Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:4),
              decoration:BoxDecoration(color:const Color(0xDDFFFFFF),borderRadius:BorderRadius.circular(8)),
              child:Text('Lv.'+room.level.toString(),style:const TextStyle(color:Color(0xFF555555),fontSize:10,fontWeight:FontWeight.bold)))),
            if(room.isLive) Positioned(left:7,top:7,child:Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:3),
              decoration:BoxDecoration(color:const Color(0xFFFF2E7E),borderRadius:BorderRadius.circular(5)),
              child:const Text('LIVE',style:TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.bold)))),
            Positioned(left:0,right:0,bottom:0,child:Container(padding:const EdgeInsets.fromLTRB(7,16,7,6),
              decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Color(0xCC000000)])),
              child:Row(children:[const Icon(Icons.mic,color:Colors.white,size:13),const SizedBox(width:3),
                Text(room.online.toString()+'/8',style:const TextStyle(color:Colors.white,fontSize:10)),
                const Spacer(),const Icon(Icons.person,color:Colors.white,size:13),const SizedBox(width:2),
                Text(giftHeat,style:const TextStyle(color:Colors.white,fontSize:10))]))),
          ])),
          Padding(padding:const EdgeInsets.fromLTRB(8,7,8,8),child:Text(room.name,maxLines:2,overflow:TextOverflow.ellipsis,
            style:const TextStyle(color:Color(0xFF292929),fontSize:12,fontWeight:FontWeight.w700,height:1.15))),
        ]))));
  }
  Widget _fallback()=>Container(color:const Color(0xFFF0EAF0),child:const Center(child:Icon(Icons.graphic_eq_rounded,color:Color(0xFFFF2E7E),size:34)));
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
  Widget build(BuildContext context) => RepaintBoundary(child: AnimatedBuilder(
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
  ));
}

class LivePartyRoomScreen extends StatefulWidget {
  const LivePartyRoomScreen({super.key, required this.room});
  final PartyRoomInfo room;
  @override
  State<LivePartyRoomScreen> createState() => _LivePartyRoomScreenState();
}

class _LivePartyRoomScreenState extends State<LivePartyRoomScreen> {
  late final List<_PartySeat?> _seats;
  final PartyRoomEntryManager _entryManager = PartyRoomEntryManager();
  bool _roomJoinSucceeded = false;
  _PartySeat? _ownerSeat;
  final TextEditingController _chatController = TextEditingController();
  final PartyService _partyService = PartyService();
  final PartyVoiceService _voiceService = PartyVoiceService();
  final List<_ChatLine> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _messageSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _songSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _seatSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _seatLockSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _memberSubscription;
  Timer? _presenceTimer;
  Timer? _singerExpTimer;
  final List<Map<String, dynamic>> activeUsers = <Map<String, dynamic>>[];
  final Map<String, String> _seatAvatarUrls = <String, String>{};
  final Map<String, String> _seatNobleTiers = <String, String>{};
  final Map<String, String> _seatProfileFrameIds = <String, String>{};
  String? _hostProfileFrameId;
  final Set<String> _nobleLookupsInFlight = <String>{};
  final Set<String> _seatAvatarLoadsInFlight = <String>{};
  final Map<String, StreamSubscription<List<Map<String, dynamic>>>> _nobleProfileSubscriptions = {};
  String? _hostAvatarUrl;
  StreamSubscription<List<Map<String, dynamic>>>? _roomSettingsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _roomEventsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _globalGiftFeedSubscription;
  final Set<String> _seenGlobalGiftIds = <String>{};
  Map<String, dynamic>? _globalGiftBanner;
  Timer? _globalGiftBannerTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _treasureSubscription;
  Map<String, dynamic> _treasureState = {'current_exp': 0, 'target_exp': 5000, 'ready_at': null};
  String? _guardianAngelAvatarUrl;
  StreamSubscription<List<Map<String, dynamic>>>? _micRequestsSubscription;
  List<Map<String, dynamic>> _pendingMicRequests = <Map<String, dynamic>>[];
  String? _floatingReaction;
  String? _floatingGiftBanner;
  final GiftAnimationQueueManager _giftAnimationQueue = GiftAnimationQueueManager();
  Map<String, dynamic>? _angelWingEntry;
  StreamSubscription<List<Map<String, dynamic>>>? _guardianAngelSubscription;
  Map<String, dynamic>? _guardianAngel;
  Timer? _guardianAngelTick;
  final TextEditingController _guardianBidController = TextEditingController(text: '200');
  Map<String, dynamic>? _vipRoomEntry;
  Timer? _vipRoomEntryTimer;
  String? _activeGame;
  Timer? _reactionTimer;
  Timer? _giftTimer;
  Timer? _angelWingTimer;
  String _roomDisplayName = '';
  DateTime? _roomJoinedAt;
  String _roomBackgroundTheme = 'neon_laser_stage';
  String? _roomBackgroundUrl;
  final List<String> _songQueue = <String>[];
  final List<Map<String, dynamic>> _queuedPartySongs = <Map<String, dynamic>>[];
  final PartySingingSessionService _singingSessions = PartySingingSessionService();
  String _selectedSingingMode = 'solo';
  String? _activeSingingSessionId;
  Map<String, dynamic>? _activePartySong;
  bool _micOn = false;
  bool _micBusy = false;
  bool _seatActionBusy = false;
  String _selectedVoiceEffect = 'original';
  bool _roomLocked = false;
  bool _roomIsLocked = false;
  final Set<int> _lockedSeatNumbers = <int>{};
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
  bool get _canSwitchMode => _myRole == 'Owner' || _myRole == 'Co-owner';
  String _roleLabel(String role) => switch (role) {
    'host' => 'Owner', 'co_owner' => 'Co-owner', 'admin' => 'Admin',
    'lead_singer' => 'Lead Singer', 'singer' => 'Member', _ => role,
  };
  List<Map<String, dynamic>> _includeCurrentUserPresence(List<Map<String, dynamic>> rows) {
    // Online presence must come only from the server membership table.
    // Never synthesize the current user: that can display phantom members.
    return rows;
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
    _giftAnimationQueue.addListener(_onGiftQueueChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_entryManager.start(
        connect: () async {
          unawaited(_loadHostAvatar());
          unawaited(_loadGuardianAngel());
          await _connectRoom();
        },
        afterLayout: _startEntryEffects,
      ));
    });
    _guardianAngelTick = Timer.periodic(const Duration(seconds: 30), (_) { if (mounted) setState(() {}); });
    _singerExpTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_roomJoinSucceeded && _micOn && _selectedSeat >= 0 && !_myMuted) {
        unawaited(_awardSingerPartyMinuteExp());
      }
    });
  }


  Future<void> _awardSingerPartyMinuteExp() async {
    try {
      await Supabase.instance.client.rpc('award_party_room_minute_exp', params: {
        'p_room_id': widget.room.dbId,
      });
    } catch (error) {
      debugPrint('Party singer EXP minute was not awarded: $error');
    }
  }

  void _onGiftQueueChanged() { if (mounted) setState(() {}); }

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
                          backgroundImage: avatar != null && avatar.isNotEmpty ? CachedNetworkImageProvider(avatar, maxWidth: 100, maxHeight: 100) : null,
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
      if (mounted) setState(() { if (url.isNotEmpty) _hostAvatarUrl = url; _hostProfileFrameId = profile['equipped_profile_frame_id']?.toString() ?? '01'; });
      _watchNobleProfile(widget.room.hostUserId);
    } catch (_) {}
  }

  Future<void> _connectRoom() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in required');
      final staffRole = await _partyService.loadRoomStaffRole();
      final isOfficialStaff = staffRole == 'app_developer' || staffRole == 'co_founder';
      // Public rooms are free to join; wallet charges must never block entry.
      await _partyService.joinRoom(widget.room.dbId, activateRoomGuard: false, hostUserId: widget.room.hostUserId);
      _roomJoinSucceeded = true;
      await UserSession.instance.setRoomId(widget.room.id);
      _roomJoinedAt = DateTime.now().toUtc();
      // Every open room listens to the same recent global gift feed. Its first
      // snapshot is only a baseline, so old notifications are never replayed.
      var firstGlobalGiftSnapshot = true;
      _globalGiftFeedSubscription?.cancel();
      _globalGiftFeedSubscription = _partyService.watchGlobalGiftFeed().listen((rows) {
        if (!mounted) return;
        if (firstGlobalGiftSnapshot) {
          firstGlobalGiftSnapshot = false;
          _seenGlobalGiftIds.addAll(rows.map((row) => row['id']?.toString() ?? '').where((id) => id.isNotEmpty));
          return;
        }
        final fresh = rows.where((row) {
          final id = row['id']?.toString() ?? '';
          return id.isNotEmpty && !_seenGlobalGiftIds.contains(id);
        }).toList();
        if (fresh.isEmpty) return;
        for (final row in fresh) {
          final id = row['id']?.toString() ?? '';
          if (id.isNotEmpty) _seenGlobalGiftIds.add(id);
        }
        final newest = fresh.first;
        setState(() => _globalGiftBanner = newest);
        _globalGiftBannerTimer?.cancel();
        _globalGiftBannerTimer = Timer(const Duration(seconds: 8), () {
          if (mounted) setState(() => _globalGiftBanner = null);
        });
      }, onError: (Object error) {
        debugPrint('Global party gift feed error: $error');
      });
      // Take a server-backed event-ID baseline after joining. Comparing event
      // timestamps to the phone clock can silently discard real gifts when
      // the device clock differs from the database clock.
      final seenRoomEventIds = await _partyService.loadRoomEventIds(widget.room.dbId);
      if (!mounted) return;
      // Gift totals are secondary UI; load them in the background.
      _refreshRoomGiftRanking().catchError((_) => <Map<String, dynamic>>[]);
      _presenceTimer?.cancel();
    _singerExpTimer?.cancel();
      _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
        try { await _partyService.touchRoomPresence(widget.room.dbId); } catch (_) {}
      });
      _partyService.loadTreasureChest(widget.room.dbId).then((row) {
        if (mounted) setState(() => _treasureState = row);
      }).catchError((_) {});
      _treasureSubscription = _partyService.watchTreasureChest(widget.room.dbId).listen((rows) {
        if (mounted && rows.isNotEmpty) setState(() => _treasureState = rows.first);
      }, onError: (_) {});
      _roomEventsSubscription = _partyService.watchRoomEvents(widget.room.dbId).listen((rows) {
        if (!mounted || rows.isEmpty) return;
        // Only process event IDs that were not present when this user joined.
        // This is independent of client/server clock skew.
        final newEvents = rows.where((row) {
          final id = row['id']?.toString() ?? '';
          return id.isNotEmpty && !seenRoomEventIds.contains(id);
        }).toList();
        if (newEvents.isEmpty) return;
        for (final row in newEvents) {
          final id = row['id']?.toString() ?? '';
          if (id.isNotEmpty) seenRoomEventIds.add(id);
        }
        // Queue every newly received gift event in database order. A snapshot may
        // contain several gifts; processing only the last one drops animations.
        for (final giftEvent in newEvents.where((row) => row['event_type'] == 'gift')) {
          final giftPayload = Map<String, dynamic>.from(giftEvent['payload'] as Map? ?? {});
          final giftCode = giftPayload['gift_code']?.toString() ?? '';
          const prices = {'red_rose':1,'heart':2,'golden_mic':5,'lollipop':10,
            'teddy_bear':50,'rose_bouquet':99,'love_perfume':199,'sports_car':500,
            'love_yacht':1000,'love_ferris_wheel':2000,'royal_castle':5000,
            'golden_dragon':8000,'galaxy_phoenix':10000};
          final quantity = (giftPayload['quantity'] as num?)?.toInt() ?? 1;
          final eventId = giftEvent['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString();
          _giftAnimationQueue.enqueue(GiftEvent.fromPayload(
            giftPayload, id: eventId, fallbackPrice: prices[giftCode] ?? 1));
        }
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
          final sender = payload['sender'] as String? ?? 'A singer';
          final receiver = payload['receiver'] as String? ?? 'a room member';
          final giftCode = payload['gift_code'] as String? ?? '';
          const giftIcons = {'red_rose':'🌹','heart':'💗','golden_mic':'🎤','lollipop':'🍭',
            'teddy_bear':'🧸','rose_bouquet':'💐','love_perfume':'🧴','sports_car':'🏎️',
            'love_yacht':'🛥️','love_ferris_wheel':'🎡','royal_castle':'🏰',
            'golden_dragon':'🐉','galaxy_phoenix':'🦅'};
          final giftIcon = (payload['giftIcon'] ?? payload['gift_icon'] ?? payload['emoji'] ?? giftIcons[giftCode] ?? '🎁').toString();
          final quantity = (payload['quantity'] as num?)?.toInt() ?? 1;
          final message = '$sender sent $giftIcon ×$quantity to $receiver';
          setState(() {
            _floatingGiftBanner = message;
          });
          _giftTimer?.cancel();
          _giftTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() { _floatingGiftBanner = null; });
          });
          _refreshRoomGiftRanking();
        } else if (type == 'angel_wing_entry') {
          // Do not replay an Angel entry overlay for the person who just joined.
          final enteringUserId = (payload['user_id'] ?? payload['sender_id'] ?? payload['id'])?.toString();
          final currentUserId = Supabase.instance.client.auth.currentUser?.id;
          if (enteringUserId != null && enteringUserId != currentUserId) {
            setState(() => _angelWingEntry = <String, dynamic>{...payload, 'role_tag': payload['role_tag'] ?? payload['role'] ?? '🛡️ ROOM GUARD'});
            _angelWingTimer?.cancel();
            _angelWingTimer = Timer(const Duration(milliseconds: 3000), () {
              if (mounted) setState(() => _angelWingEntry = null);
            });
          }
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
        _partyService.loadSeatLocks(widget.room.dbId),
      ]);
      final initial = initialResults[0] as List<Map<String, dynamic>>;
      final queuedSongs = (initialResults[1] as List<Map<String, dynamic>>).where((row) {
        final startedText = row['playback_started_at'] as String?;
        if (startedText == null) return true; // Keep songs that are waiting in the queue.
        final startedAt = DateTime.tryParse(startedText)?.toUtc();
        if (startedAt == null) return false;
        final duration = (row['duration_seconds'] as num?)?.toInt() ?? 180;
        final elapsed = DateTime.now().toUtc().difference(startedAt).inSeconds;
        return elapsed >= -15 && elapsed <= duration + 12;
      }).toList();
      final initialSeats = initialResults[2] as List<Map<String, dynamic>>;
      final initialMembers = initialResults[3] as List<Map<String, dynamic>>;
      final initialRoomSettings = initialResults[4] as Map<String, dynamic>;
      final controls = initialResults[5] as Map<String, dynamic>;
      final initialSeatLocks = initialResults[6] as Set<int>;
      if (mounted) setState(() {
        activeUsers..clear()..addAll(_includeCurrentUserPresence(initialMembers).map((row) => Map<String, dynamic>.from(row)));
        _applyMemberRows(_includeCurrentUserPresence(initialMembers));
        _applySeatRows(initialSeats);
        _messages.clear();
        _messages.addAll(initial.where((r) {
          final body = (r['body'] as String? ?? '').toLowerCase();
          final createdAt = DateTime.tryParse(r['created_at'] as String? ?? '');
          final joinedAt = _roomJoinedAt;
          return !body.contains('updated the room background wallpaper') &&
              joinedAt != null && createdAt != null && !createdAt.isBefore(joinedAt);
        }).map((r) => _ChatLine(
          r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', r['author_name'] == 'System',
          userId: r['author_name'] == 'System' ? null : r['user_id'] as String?,
        )));
        _songQueue..clear()..addAll(queuedSongs.map((r) => r['title'] as String? ?? 'Song'));
        _queuedPartySongs..clear()..addAll(queuedSongs.map((r) => Map<String, dynamic>.from(r)));
        _roomDisplayName = initialRoomSettings['room_name'] as String? ?? widget.room.name;
        _roomBackgroundTheme = initialRoomSettings['room_background_theme'] as String? ?? 'neon_laser_stage';
        _roomBackgroundUrl = initialRoomSettings['room_background_url'] as String?;
      });
      if (mounted) setState(() {
        _roomLocked = controls['seats_locked'] == true;
        _roomIsLocked = controls['room_locked'] == true;
        _lockedSeatNumbers..clear()..addAll(initialSeatLocks);
        _isMultiMode = ((controls['room_mode'] as String?) ?? 'multi').trim().toLowerCase() != 'solo';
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
          _isMultiMode = ((row['room_mode'] as String?) ?? 'multi').trim().toLowerCase() != 'solo';
          _roomLocked = row['seats_locked'] == true;
          _roomIsLocked = row['room_locked'] == true;
          _roomLevel = (row['room_level'] as num?)?.toInt() ?? _roomLevel;
          _roomExp = (row['room_points'] as num?)?.toInt() ?? _roomExp;
          _roomTotalStars = (row['room_total_stars'] as num?)?.toInt() ?? _roomTotalStars;
        });
      }, onError: (Object error) {
        if (mounted) _info('Room settings update failed: $error');
      });
      _songSubscription = _partyService.watchSongQueue(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        final now = DateTime.now().toUtc();
        // Keep unstarted requests in the waiting queue, but remove stale
        // playback rows completely so they cannot reappear as a song card.
        final visibleRows = rows.where((row) {
          final startedText = row['playback_started_at'] as String?;
          if (startedText == null) return true;
          final startedAt = DateTime.tryParse(startedText)?.toUtc();
          if (startedAt == null) return false;
          final durationSeconds = (row['duration_seconds'] as num?)?.toInt() ?? 180;
          final elapsed = now.difference(startedAt).inSeconds;
          return elapsed >= -15 && elapsed <= durationSeconds + 12;
        }).toList();
        final playable = visibleRows.where((row) {
          final path = row['audio_path'];
          return path is String && path.trim().isNotEmpty &&
              row['playback_started_at'] != null;
        }).toList();
        setState(() {
          _songQueue..clear()..addAll(visibleRows.map((r) => r['title'] as String? ?? 'Song'));
          _queuedPartySongs..clear()..addAll(visibleRows.map((r) => Map<String, dynamic>.from(r)));
          _activePartySong = playable.isEmpty ? null : Map<String, dynamic>.from(playable.last);
        });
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
      _seatLockSubscription = _partyService.watchSeatLocks(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() => _lockedSeatNumbers..clear()..addAll(rows.where((r) => r['is_locked'] == true).map((r) => (r['seat_number'] as num).toInt())));
      }, onError: (Object error) { if (mounted) _info('Seat lock updates failed: ' + error.toString()); });

      _messageSubscription = _partyService.watchMessages(widget.room.dbId).listen((rows) {
        if (!mounted) return;
        setState(() {
          _messages.clear();
          _messages.addAll(rows.where((r) {
            final body = (r['body'] as String? ?? '').toLowerCase();
            final createdAt = DateTime.tryParse(r['created_at'] as String? ?? '');
            final joinedAt = _roomJoinedAt;
            return !body.contains('updated the room background wallpaper') &&
                joinedAt != null && createdAt != null && !createdAt.isBefore(joinedAt);
          }).map((r) => _ChatLine(
            r['author_name'] as String? ?? 'Singer', r['body'] as String? ?? '', r['author_name'] == 'System',
            userId: r['author_name'] == 'System' ? null : r['user_id'] as String?,
          )));
        });
      }, onError: (Object error) { if (mounted) _info('Live chat update failed: ' + error.toString()); });
      unawaited(_voiceService.connect(widget.room.dbId).catchError((Object voiceError) {
        if (mounted) _info('Voice is not configured yet: ' + voiceError.toString());
      }));
    } catch (e) { if (mounted) _info('Could not join party room: ' + e.toString()); }
  }


  Future<void> _startEntryEffects() async {
    if (!mounted || !_roomJoinSucceeded) return;
    // Effects are intentionally started after the room's first layout and
    // never hold up the room controls or audio connection.
    unawaited(publishNobleEntryOnRoomJoin(roomId: widget.room.dbId).catchError((_) {}));
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final profile = await Supabase.instance.client.from('profiles')
          .select('display_name,avatar_url,vip_level,vip_expires_at')
          .eq('id', userId).maybeSingle();
      final vip = (profile?['vip_level'] as num?)?.toInt() ?? 0;
      final expiry = DateTime.tryParse(profile?['vip_expires_at']?.toString() ?? '');
      if (vip < 1 || expiry == null || !DateTime.now().isBefore(expiry) || !mounted) return;
      setState(() => _vipRoomEntry = {
        'name': (profile?['display_name'] as String?)?.trim().isNotEmpty == true
            ? profile!['display_name'] : 'Singer',
        'avatar': profile?['avatar_url'] as String? ?? '',
        'level': vip.clamp(1, 4),
      });
      _vipRoomEntryTimer?.cancel();
      _vipRoomEntryTimer = Timer(
        Duration(milliseconds: vip >= 4 ? 4500 : vip == 3 ? 3500 : vip == 2 ? 3000 : 2500),
        () { if (mounted) setState(() => _vipRoomEntry = null); },
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _entryManager.dispose();
    _messageSubscription?.cancel();
    _songSubscription?.cancel();
    _seatSubscription?.cancel();
    _seatLockSubscription?.cancel();
    _memberSubscription?.cancel();
    for (final subscription in _nobleProfileSubscriptions.values) { subscription.cancel(); }
    _nobleProfileSubscriptions.clear();
    _guardianAngelSubscription?.cancel();
    _guardianAngelTick?.cancel();
    _guardianBidController.dispose();
    _roomSettingsSubscription?.cancel();
    _roomEventsSubscription?.cancel();
    _globalGiftFeedSubscription?.cancel();
    _globalGiftBannerTimer?.cancel();
    _treasureSubscription?.cancel();
    _micRequestsSubscription?.cancel();
    _reactionTimer?.cancel();
    _giftTimer?.cancel();
    _giftAnimationQueue.removeListener(_onGiftQueueChanged);
    _giftAnimationQueue.dispose();
    _angelWingTimer?.cancel();
    _presenceTimer?.cancel();
    final activeSessionId = _activeSingingSessionId;
    if (activeSessionId != null) { unawaited(_singingSessions.end(activeSessionId).catchError((_) {})); }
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
    if (_micBusy) return;
    if (_myMuted) {
      _info('You are muted by the room moderator.');
      return;
    }
    // Multi Mode requires a claimed mic seat. Solo Mode has no seats.
    if (_isMultiMode && _selectedSeat < 0) {
      _info('Take an available mic seat first to speak in Multi Mode.');
      return;
    }

    final enable = !_micOn;
    final previousMicOn = _micOn;
    setState(() {
      _micBusy = true;
      _micOn = enable;
      if (_isMultiMode && _selectedSeat >= 0 && _seats[_selectedSeat] != null) {
        _seats[_selectedSeat] = _seats[_selectedSeat]!.copyWith(muted: !enable);
      }
    });
    _info(enable ? 'Connecting microphone to LiveKit…' : 'Turning microphone off…');
    try {
      if (enable) {
        // On Web, ask for getUserMedia while the tap still carries browser
        // user activation; requesting after the LiveKit await can be ignored.
        await _voiceService.prepareSoloMicrophone();
        await _voiceService.connect(widget.room.dbId);
        await _voiceService.setMicrophoneEnabled(true);
      } else {
        await _voiceService.setMicrophoneEnabled(false);
      }
      // Seat mute state exists only in Multi Mode.
      if (_isMultiMode && _selectedSeat >= 0) {
        await _partyService.setSeatMuted(widget.room.dbId, !enable);
      }
      if (!mounted) return;
      setState(() {
        _micOn = enable;
        if (_isMultiMode && _selectedSeat >= 0 && _seats[_selectedSeat] != null) {
          final seat = _seats[_selectedSeat]!;
          _seats[_selectedSeat] = seat.copyWith(muted: !enable);
        }
      });
      _info(enable ? 'Live microphone is on.' : 'Your microphone is muted.');
    } catch (e) {
      if (mounted) setState(() {
        _micOn = previousMicOn;
        if (_isMultiMode && _selectedSeat >= 0 && _seats[_selectedSeat] != null) {
          _seats[_selectedSeat] = _seats[_selectedSeat]!.copyWith(muted: !previousMicOn);
        }
      });
      if (mounted) _info('Microphone error: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _micBusy = false);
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
    if (_seatActionBusy) return;
    final current = _seats[index];
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (current != null) {
      if (current.userId == userId) {
        final previousSelected = _selectedSeat;
        setState(() {
          _seatActionBusy = true;
          _seats[index] = null;
          _selectedSeat = -1;
          _micOn = false;
        });
        try {
          await _voiceService.setMicrophoneEnabled(false);
          await _voiceService.disconnect();
          await _partyService.leaveSeat(widget.room.dbId);
          _addSystemMessage('You left mic seat ${index + 1}.');
        } catch (e) {
          if (mounted) setState(() {
            _seats[index] = current;
            _selectedSeat = previousSelected;
          });
          _info('Could not leave mic seat: ${e.toString()}');
        } finally {
          if (mounted) setState(() => _seatActionBusy = false);
        }
      } else {
        _info('${current.name} is already on this seat.');
      }
      return;
    }
    if ((_roomLocked || _lockedSeatNumbers.contains(index + 1)) && !_canManageRoles) {
      _info(_lockedSeatNumbers.contains(index + 1) ? 'This seat is locked by room staff.' : 'Room seats are locked by the host.');
      return;
    }
    final previousSelected = _selectedSeat;
    setState(() {
      _seatActionBusy = true;
      _seats[index] = _PartySeat(name: 'You', host: false, muted: true, userId: userId ?? '');
      _selectedSeat = index;
      _micOn = false;
    });
    try {
      await _partyService.joinSeat(widget.room.dbId, index + 1);
      if (!mounted) return;
      _addSystemMessage('You joined mic seat ${index + 1}.');
    } catch (e) {
      if (mounted) setState(() {
        _seats[index] = null;
        _selectedSeat = previousSelected;
      });
      _info('This mic seat is no longer available: ${e.toString()}');
      try {
        final rows = await _partyService.loadSeats(widget.room.dbId);
        if (mounted) setState(() => _applySeatRows(rows));
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _seatActionBusy = false);
    }
  }

  void _applySeatRows(List<Map<String, dynamic>> rows) {
    final currentId = Supabase.instance.client.auth.currentUser?.id;
    final next = List<_PartySeat?>.filled(8, null);
    _PartySeat? ownerSeat;
    var mySeat = -1;
    for (final row in rows) {
      final number = (row['seat_number'] as num?)?.toInt() ?? -1;
      final id = row['user_id'] as String? ?? '';
      final isMe = id == currentId;
      final seat = _PartySeat(
        name: isMe ? 'You' : (row['display_name'] as String? ?? 'Singer'),
        host: number == 0 || id == widget.room.hostUserId,
        muted: row['muted'] as bool? ?? true,
        userId: id,
        role: number == 0 ? 'Owner Seat' : (_memberRoles[id] ?? (id == widget.room.hostUserId ? 'Owner' : 'Member')),
      );
      if (number == 0) {
        ownerSeat = seat;
        if (isMe) mySeat = -2;
      } else if (number >= 1 && number <= 8) {
        if (isMe) mySeat = number - 1;
        next[number - 1] = seat;
      }
    }
    _ownerSeat = ownerSeat;
    _seats.setAll(0, next);
    _selectedSeat = mySeat;
    if (mySeat < 0) _micOn = false;
  }

  Future<void> _takeOwnerSeat() async {
    final current = _ownerSeat;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (current != null) {
      if (current.userId == userId) {
        try {
          await _voiceService.setMicrophoneEnabled(false);
          await _voiceService.disconnect();
          await _partyService.leaveSeat(widget.room.dbId);
          if (mounted) {
            setState(() { _ownerSeat = null; _selectedSeat = -1; _micOn = false; });
            _addSystemMessage('You left the Owner seat.');
          }
        } catch (e) { _info('Could not leave Owner seat: $e'); }
      } else {
        _info('${current.name} is using the Owner seat.');
      }
      return;
    }
    if (!_canManageRoles) {
      _info('Only Owner, Co-owner or Admin can take the Owner seat.');
      return;
    }
    try {
      await _partyService.joinSeat(widget.room.dbId, 0);
      if (!mounted) return;
      setState(() { _selectedSeat = -2; _micOn = false; });
      _addSystemMessage('You took the Owner seat.');
    } catch (e) {
      _info('Owner seat is no longer available: $e');
      try {
        final rows = await _partyService.loadSeats(widget.room.dbId);
        if (mounted) setState(() => _applySeatRows(rows));
      } catch (_) {}
    }
  }

  void _seatOptions(int index) {
    final seat = _seats[index];
    final seatNumber = index + 1;
    final isLocked = _lockedSeatNumbers.contains(seatNumber);
    if (seat != null && seat.userId != Supabase.instance.client.auth.currentUser?.id) {
      // Any tap on another occupied mic seat opens the same Mini-Profile popup.
      // Moderator actions remain available from the popup's three-dot menu.
      unawaited(_showUserCard(index));
      return;
    }
    if (seat == null) {
      if (!_canManageRoles) {
        if (_roomLocked || isLocked) { _info(isLocked ? 'This seat is locked by room staff.' : 'Room seats are locked by the host.'); }
        else { _takeSeat(index); }
        return;
      }
      showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
        builder: (sheet) => SafeArea(child: Wrap(children: [
          ListTile(leading: Icon(isLocked ? Icons.lock_open : Icons.lock, color: _partyPink),
            title: Text(isLocked ? 'Unlock seat ' + seatNumber.toString() : 'Lock seat ' + seatNumber.toString(), style: const TextStyle(color: Colors.white)),
            onTap: () async {
              Navigator.pop(sheet);
              try { await _partyService.setSeatLocked(widget.room.dbId, seatNumber, !isLocked);
                if (mounted) setState(() { if (isLocked) { _lockedSeatNumbers.remove(seatNumber); } else { _lockedSeatNumbers.add(seatNumber); } });
              } catch (e) { if (mounted) _info('Seat lock failed: ' + e.toString()); }
            }),
          if (!isLocked) ListTile(leading: const Icon(Icons.mic, color: _partyPink),
            title: const Text('Take this seat', style: TextStyle(color: Colors.white)),
            onTap: () { Navigator.pop(sheet); _takeSeat(index); }),
        ])),
      );
      return;
    }
    if (seat.userId != Supabase.instance.client.auth.currentUser?.id) {
      if (!_canManageRoles) { _showUserCard(index); return; }
      showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
        builder: (sheet) => SafeArea(child: Wrap(children: [
          ListTile(leading: const Icon(Icons.person, color: _partyPink),
            title: Text(seat.name, style: const TextStyle(color: Colors.white)),
            subtitle: Text('Seat ' + seatNumber.toString() + ' · ' + seat.role, style: const TextStyle(color: Colors.white54)),
            onTap: () { Navigator.pop(sheet); _showUserCard(index); }),
          ListTile(leading: Icon(isLocked ? Icons.lock_open : Icons.lock, color: _partyPink),
            title: Text(isLocked ? 'Unlock seat ' + seatNumber.toString() : 'Lock seat ' + seatNumber.toString(), style: const TextStyle(color: Colors.white)),
            onTap: () async { Navigator.pop(sheet);
              try { await _partyService.setSeatLocked(widget.room.dbId, seatNumber, !isLocked);
                if (mounted) setState(() { if (isLocked) { _lockedSeatNumbers.remove(seatNumber); } else { _lockedSeatNumbers.add(seatNumber); } });
              } catch (e) { if (mounted) _info('Seat lock failed: ' + e.toString()); }
            }),
          ListTile(leading: const Icon(Icons.volume_off, color: _partyPink),
            title: const Text('Remove from mic', style: TextStyle(color: Colors.white)),
            onTap: () async { Navigator.pop(sheet);
              try { await _partyService.manageRoomMember(widget.room.dbId, seat.userId, 'remove_from_mic'); }
              catch (e) { if (mounted) _info('Could not remove singer: ' + e.toString()); }
            }),
        ])),
      );
      return;
    }
    showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      builder: (sheet) => SafeArea(child: Wrap(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 4), child: Text('Mic seat ' + seatNumber.toString() + ' • ' + seat.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800))),
        ListTile(leading: Icon(seat.muted ? Icons.mic_off_rounded : Icons.mic_rounded, color: _partyPink),
          title: Text(seat.muted ? 'Unmute mic' : 'Mute mic', style: const TextStyle(color: Colors.white)),
          onTap: () async { Navigator.pop(sheet);
            try { await _partyService.setSeatMuted(widget.room.dbId, !seat.muted);
              if (seat.muted) { if (_selectedSeat != index) setState(() => _selectedSeat = index); await _togglePartyMic(); }
              else { await _voiceService.setMicrophoneEnabled(false); await _partyService.setSeatMuted(widget.room.dbId, true); if (mounted) setState(() => _micOn = false); }
            } catch (e) { _info('Mic setting failed: ' + e.toString()); }
          }),
        ListTile(leading: const Icon(Icons.exit_to_app_rounded, color: _partyPink),
          title: const Text('Leave seat', style: TextStyle(color: Colors.white)),
          onTap: () { Navigator.pop(sheet); _takeSeat(index); }),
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
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) { _info('Message not sent: ' + e.toString()); }
  }

  Future<void> _showSongSelectionSheet() async {
    final mode = await showModalBottomSheet<String>(context: context, backgroundColor: const Color(0xFF19172E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Choose Singing Mode', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
        ListTile(leading: const Icon(Icons.mic, color: Color(0xFFFFD36A)), title: const Text('Solo', style: TextStyle(color: Colors.white)), subtitle: const Text('Single singer', style: TextStyle(color: Colors.white60)), onTap: () => Navigator.pop(ctx, 'solo')),
        ListTile(leading: const Icon(Icons.people_alt, color: Color(0xFFFF82B0)), title: const Text('Collab', style: TextStyle(color: Colors.white)), subtitle: const Text('9-second duet join window', style: TextStyle(color: Colors.white60)), onTap: () => Navigator.pop(ctx, 'collab')),
      ]))));
    if (mode == null || !mounted) return;
    _selectedSingingMode = mode;
    // Song browsing/selection must open on the first mic-button tap.
    // A mic seat is required only when starting to sing, not to browse or queue.
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF19172E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => PartyRoomSongPicker(
        queuedTitles: _songQueue.toSet(),
        onQueueSong: (song) async {
          final user = Supabase.instance.client.auth.currentUser;
          final requester = user?.userMetadata?['display_name'] as String? ?? 'Singer';
          await _partyService.requestCatalogSong(widget.room.dbId, requester, song, singingMode: _selectedSingingMode);
          if (mounted) _info('Added to the Party Room singing queue.');
        },
        onSingSong: _startSoloSong,
      ),
    );
  }

  Future<void> _startSoloSong(SongCatalogItem song) async {
    if (_isMultiMode && _selectedSeat < 0) {
      _info('Song selected. Take an available mic seat to start singing.');
      return;
    }
    PartySingingSession? singingSession;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final requester = user?.userMetadata?['display_name'] as String? ?? 'Singer';
      final profile = user?.userMetadata ?? const <String, dynamic>{};
      await _voiceService.prepareSoloMicrophone();
      await _voiceService.connect(widget.room.dbId);
      if (_isMultiMode) {
        await _voiceService.setMicrophoneEnabled(true);
      } else {
        await _voiceService.setSoloMicrophoneEnabled(true);
      }

      if (_selectedSingingMode == 'collab') {
        // Countdown begins after mic setup. Queue playback is scheduled for T+9s
        // using the room's existing five-second synchronized playback lead.
        singingSession = await _singingSessions.create(
          roomId: widget.room.dbId, mode: 'collab', singerName: requester,
          singerAvatar: profile['avatar_url'] as String?,
          songTitle: song.title, durationSeconds: song.durationSeconds,
        );
        _activeSingingSessionId = singingSession.sessionId;
        await Future<void>.delayed(const Duration(seconds: 4));
        if (!mounted || _activeSingingSessionId != singingSession.sessionId) return;
        await _partyService.requestCatalogSong(widget.room.dbId, requester, song, startPlayback: true, singingMode: _selectedSingingMode);
        await Future<void>.delayed(const Duration(seconds: 5));
        await _singingSessions.advance(singingSession.sessionId);
      } else {
        // The existing room player schedules its common playback start five
        // seconds ahead. Create the voting session at that exact start instead.
        await _partyService.requestCatalogSong(widget.room.dbId, requester, song, startPlayback: true);
        await Future<void>.delayed(const Duration(seconds: 5));
        singingSession = await _singingSessions.create(
          roomId: widget.room.dbId, mode: 'solo', singerName: requester,
          singerAvatar: profile['avatar_url'] as String?,
          songTitle: song.title, durationSeconds: song.durationSeconds,
        );
        _activeSingingSessionId = singingSession.sessionId;
      }
      if (!mounted) return;
      setState(() {
        _activeSongTitle = song.title;
        _micOn = true;
      });
      _songFinishTimer?.cancel();
      _songFinishTimer = Timer(Duration(seconds: song.durationSeconds), _finishCurrentSong);
    } catch (e) {
      final failedSessionId = singingSession?.sessionId ?? _activeSingingSessionId;
      _activeSingingSessionId = null;
      if (failedSessionId != null) {
        try { await _singingSessions.end(failedSessionId); } catch (_) {}
      }
      try {
        if (_isMultiMode) {
          await _voiceService.setMicrophoneEnabled(false);
        } else {
          await _voiceService.setSoloMicrophoneEnabled(false);
        }
      } catch (_) {}
      if (mounted) _info('Could not start singing: ${e.toString()}');
    }
  }

  Future<void> _finishQueuedPartySong(Map<String, dynamic> song) async {
    final songId = song['id']?.toString();
    if (songId == null || songId.isEmpty) return;
    try {
      await _partyService.finishQueuedSong(widget.room.dbId, songId);
      if (mounted) _info('Song finished.');
    } catch (e) {
      if (mounted) _info('Could not finish song: $e');
    }
  }

  Future<void> _finishActivePartyKaraokeSong() async {
    final song = _activePartySong;
    if (song != null) {
      final songId = song['id']?.toString();
      if (songId == null || songId.isEmpty) return;
      try {
        // Persist the terminal state first; the database constraint accepts
        // only queued, playing, completed, or removed.
        await _partyService.finishQueuedSong(widget.room.dbId, songId);
        if (!mounted) return;
        setState(() {
          _activePartySong = null;
          _queuedPartySongs.removeWhere((row) => row['id']?.toString() == songId);
          _songQueue.remove(song['title']?.toString() ?? '');
        });
      } catch (e) {
        if (mounted) _info('Could not finish song: $e');
        return;
      }
    }
    // If this device started singing, Finish also turns off its LiveKit mic.
    if (_activeSongTitle != null) await _finishCurrentSong();
  }

  Future<void> _cutQueuedPartySong(Map<String, dynamic> song) async {
    final songId = song['id']?.toString();
    if (songId == null || songId.isEmpty) return;
    try {
      await _partyService.cutQueuedSong(widget.room.dbId, songId);
      if (mounted) _info('Song cut from the room queue.');
    } catch (e) {
      if (mounted) _info('Could not cut song: $e');
    }
  }

  void _selectPartyVoiceEffect(String effect) {
    setState(() => _selectedVoiceEffect = effect);
    _voiceService.setVoiceEffect(effect);
    _info('Voice effect: ${effect[0].toUpperCase()}${effect.substring(1)}');
  }

  Future<void> _finishCurrentSong() async {
    if (_activeSongTitle == null) return;
    _songFinishTimer?.cancel();
    final sessionId = _activeSingingSessionId;
    _activeSingingSessionId = null;
    if (sessionId != null) { try { await _singingSessions.end(sessionId); } catch (_) {} }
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

  Widget _buildRoomBackground() {
    final colors = switch (_roomBackgroundTheme) {
      'royal_golden_palace' => const [Color(0xFF51310F), Color(0xFF25142A), Color(0xFF100D18)],
      'romantic_starry_night' => const [Color(0xFF27134F), Color(0xFF111B42), Color(0xFF100D1C)],
      'cyberpunk_music_club' => const [Color(0xFF063B50), Color(0xFF40205F), Color(0xFF100D1C)],
      'rose_petal_party' => const [Color(0xFF59152E), Color(0xFF32152F), Color(0xFF120D19)],
      _ => const [Color(0xFF071A42), Color(0xFF31164F), Color(0xFF101018)],
    };
    final imageUrl = _roomBackgroundUrl;
    return Container(decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      image: imageUrl == null || imageUrl.isEmpty ? null : DecorationImage(
        image: CachedNetworkImageProvider(imageUrl, maxWidth: 150, maxHeight: 150), fit: BoxFit.cover,
        colorFilter: const ColorFilter.mode(Colors.black38, BlendMode.darken),
      ),
    ));
  }

  Future<void> _showUserCard(int index) async {
    if (index < 0 || index >= _seats.length) return;
    final seat = _seats[index];
    if (seat == null) return;
    await _showUserProfile(seat.userId, fallbackName: seat.name);
  }

  Widget _profilePill(String text, Color color, {IconData? icon}) => Container(
    margin: const EdgeInsets.only(right: 5, bottom: 5),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: color.withOpacity(.18), borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withOpacity(.55))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 11, color: color), const SizedBox(width: 3)],
      Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)),
    ]),
  );

  Widget _buildRoomIdentityBanner(Map<String, dynamic> profile, String role, {required bool isOwner, bool miniProfile = false}) {
    final name = (profile['display_name'] as String?)?.trim().isNotEmpty == true
        ? (profile['display_name'] as String).trim()
        : (profile['username'] as String? ?? 'Singer');
    final avatar = profile['avatar_url'] as String? ?? '';
    final frame = profile['room_frame_url'] as String? ?? '';
    final hasFrame = profile['has_active_room_level_frame'] == true && frame.isNotEmpty;
    final profileId = profile['id']?.toString();
    final tier = (profileId == null ? null : _seatNobleTiers[profileId]) ??
        profile['equipped_noble_tier']?.toString() ?? 'none';
    final diamonds = (profile['diamond_balance'] as num?)?.toInt() ?? 0;
    final received = (profile['user_stars'] as num?)?.toInt() ?? 0;
    final sid = profile['sid']?.toString() ?? '';
    final roles = <Widget>[];
    if (!miniProfile) {
      if (isOwner) {
        roles.add(_roomRoleBadge('Owner', const Color(0xFF13B9C8), icon: Icons.workspace_premium_rounded));
      } else if (role == 'Admin') {
        roles.add(_roomRoleBadge('Admin', const Color(0xFFFF765E), icon: Icons.shield_rounded));
      } else if (role == 'Lead Singer') {
        roles.add(_roomRoleBadge('Lead Singer', const Color(0xFF9637B7), icon: Icons.mic_rounded));
      }
    }
    final photo = CircleAvatar(
      radius: 30, backgroundColor: const Color(0xFF49365F),
      backgroundImage: avatar.isEmpty ? null : CachedNetworkImageProvider(avatar, maxWidth: 150, maxHeight: 150),
      child: avatar.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 34) : null,
    );
    final avatarVisual = isNobleTier(tier)
        ? NobleAnimatedAvatarFrame(tier: tier, size: 82, avatar: photo)
        : SizedBox(width: 76, height: 82, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Container(width: 68, height: 68,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(
                colors: [Color(0xFF55D8F4), Color(0xFF2468C7), Color(0xFF9BEAFF)])),
              padding: const EdgeInsets.all(4), child: photo),
            if (hasFrame)
              CachedNetworkImage(imageUrl: frame, width: 82, height: 82, fit: BoxFit.contain,
                memCacheWidth: 164, memCacheHeight: 164,
                errorWidget: (_, __, ___) => const SizedBox.shrink()),
          ]));
    return Container(
      width: double.infinity, padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFCFCFF),
        borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFE7E8F1)),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 5))]),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(width: 82, height: 82, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          avatarVisual,
          const Positioned(right: 0, bottom: 1, child: CircleAvatar(radius: 11,
            backgroundColor: Color(0xFFFFC928), child: Icon(Icons.star, color: Colors.white, size: 14))),
        ])),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          NobleFireNickname(name: name, tier: tier,
            style: const TextStyle(color: Color(0xFF171925), fontSize: 17, fontWeight: FontWeight.w900)),
          if (sid.isNotEmpty) Text('ID: $sid', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF656A78), fontSize: 10, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Wrap(spacing: 4, runSpacing: 4, children: [
            ...roles,
            if (!miniProfile) _roomRoleBadge('💎 $diamonds', const Color(0xFF4564B8)),
          ]),
          const SizedBox(height: 5),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.star, color: Color(0xFFE63883), size: 17),
            const SizedBox(width: 4),
            const Text('Received', style: TextStyle(color: Color(0xFF626A77), fontSize: 11)),
            const SizedBox(width: 7),
            Flexible(child: Text(received.toString(), overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFD72E79), fontSize: 16, fontWeight: FontWeight.w900))),
          ]),
        ])),
      ]),
    );
  }

  Widget _roomRoleBadge(String label, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [color.withOpacity(.96), Color.lerp(color, const Color(0xFF17142D), .28)!],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withOpacity(.72), width: 1),
      boxShadow: [BoxShadow(color: color.withOpacity(.38), blurRadius: 8, spreadRadius: 1)],
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[
        Icon(icon, color: Colors.white, size: 14),
        const SizedBox(width: 4),
      ],
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
    ]),
  );

  Future<void> _showUserProfile(String userId, {String? fallbackName, Map<String,dynamic>? guardianAngel}) async {
    try {
      final profile = await _partyService.loadMiniProfile(userId);
      if (!mounted) return;
      final name = (profile['display_name'] as String?)?.trim().isNotEmpty == true
          ? profile['display_name'] as String : (fallbackName ?? 'Singer');
      final family = profile['family'] as Map<String, dynamic>?;
      final level = (profile['account_level'] as num?)?.toInt() ?? 1;
      final stars = (profile['user_stars'] as num?)?.toInt() ?? 0;
      final vip = (profile['vip_level'] as num?)?.toInt() ?? 0;
      final vipExpiry = DateTime.tryParse(profile['vip_expires_at']?.toString() ?? '');
      final vipActive = vip > 0 && (vipExpiry == null || vipExpiry.isAfter(DateTime.now().toUtc()));
      final nobleTier = profile['equipped_noble_tier']?.toString() ?? 'none';
      var isFollowing = profile['is_following'] == true;
      final isSelf = userId == Supabase.instance.client.auth.currentUser?.id;
      await showDialog<void>(context: context, builder: (dialog) => StatefulBuilder(
        builder: (dialog, refresh) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: NobleMiniProfilePopup(tier: nobleTier, child: SingleChildScrollView(child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                const Spacer(),
                if (!isSelf) PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white),
                  color: const Color(0xFF30233D),
                  onSelected: (action) async {
                    Navigator.pop(dialog);
                    await _runMiniProfileAction(userId, name, action, profile);
                  },
                  itemBuilder: (ctx) {
                    final role = _memberRoles[userId] ?? 'Member';
                    final items = <PopupMenuEntry<String>>[];
                    if (_canManageRoles && !isSelf) {
                      final occupiedSeat = _seats.indexWhere((seat) => seat?.userId == userId);
                      if (occupiedSeat >= 0) {
                        final locked = _lockedSeatNumbers.contains(occupiedSeat + 1);
                        items.add(PopupMenuItem(value: locked ? 'unlock_seat' : 'lock_seat',
                          child: Text(locked ? 'Unlock Mic Seat' : 'Lock Mic Seat')));
                      }
                      if (_myRole == 'Owner') items.add(PopupMenuItem(value: role == 'Co-owner' ? 'remove_co_owner' : 'set_co_owner', child: Text(role == 'Co-owner' ? 'Remove Co-Owner' : 'Set as Co-Owner')));
                      if (_myRole == 'Owner') items.add(PopupMenuItem(value: role == 'Admin' ? 'remove_admin' : 'set_admin', child: Text(role == 'Admin' ? 'Remove Admin' : 'Set as Admin')));
                      if (_myRole == 'Owner') items.add(PopupMenuItem(value: role == 'Lead Singer' ? 'remove_lead_singer' : 'set_lead_singer', child: Text(role == 'Lead Singer' ? 'Remove Lead Singer' : 'Set as Lead Singer')));
                      items.add(const PopupMenuDivider());
                      items.add(const PopupMenuItem(value: 'invite_to_mic', child: Text('Invite to Mic Seat')));
                      items.add(const PopupMenuItem(value: 'mute', child: Text('Mute Mic')));
                      items.add(const PopupMenuItem(value: 'unmute', child: Text('Unmute Mic')));
                      items.add(const PopupMenuItem(value: 'remove_from_mic', child: Text('Kick from Seat')));
                      items.add(const PopupMenuItem(value: 'kick', child: Text('Kick out of Room')));
                      items.add(const PopupMenuItem(value: 'ban', child: Text('Ban from Room')));
                    }
                    items.add(const PopupMenuItem(value: 'report', child: Text('Report User')));
                    return items;
                  },
                ),
              ]),
              const SizedBox(height: 2),
              if (profile['is_developer'] == true || profile['is_official'] == true ||
                  profile['has_trending_song'] == true || profile['is_top_spender'] == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GalaxyCoverBackground(
                      height: 92,
                      isDeveloper: profile['is_developer'] == true,
                      isOfficial: profile['is_official'] == true,
                      hasTrendingSong: profile['has_trending_song'] == true,
                      isTopSpender: profile['is_top_spender'] == true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 16,
                            fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                      ),
                    ),
                  ),
                ),
              _buildRoomIdentityBanner(profile, _memberRoles[userId] ?? 'Member', isOwner: userId == widget.room.hostUserId, miniProfile: true),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: Text(
                'UID: ${profile['sid'] ?? userId.substring(0, 8)}',
                style: const TextStyle(color: Colors.white60, fontSize: 11))),
              Align(alignment: Alignment.centerRight, child: IconButton(
                icon: const Icon(Icons.copy, color: Colors.white70, size: 16),
                onPressed: () { Clipboard.setData(ClipboardData(text: profile['sid']?.toString() ?? userId)); _info('UID copied'); })),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _profilePill('Lv.$level', Colors.lightBlueAccent, icon: Icons.diamond),
                  if (vipActive) _profilePill('VIP $vip', const Color(0xFFFFC857), icon: Icons.workspace_premium),
                  if (family != null)
                    _profilePill((family['tag'] ?? family['name'] ?? 'Family').toString(),
                      Colors.purpleAccent, icon: Icons.groups),
                ]),
              ),
              if ((profile['bio'] as String? ?? '').trim().isNotEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(profile['bio'] as String, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
              const SizedBox(height: 10),
              Row(children: [
                _profileStat('Followers', '${profile['followers_count'] ?? 0}'),
                Container(width: 1, height: 38, color: Colors.white24),
                _profileStat('Following', '${profile['following_count'] ?? 0}'),
                Container(width: 1, height: 38, color: Colors.white24),
                _profileStat('Received ★', '★ $stars'),
              ]),
              const SizedBox(height: 14),
              if (!isSelf) Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                _profileAction(isFollowing ? 'Following' : 'Follow', isFollowing ? Icons.person_remove : Icons.person_add, () async {
                  try {
                    if (isFollowing) { await _partyService.unfollowUser(userId); }
                    else { await _partyService.followUser(userId); }
                    isFollowing = !isFollowing;
                    profile['is_following'] = isFollowing;
                    profile['followers_count'] = ((profile['followers_count'] as num?)?.toInt() ?? 0) + (isFollowing ? 1 : -1);
                    refresh(() {});
                  } catch (e) { _info('Follow failed: $e'); }
                }),
                _profileAction('@Mention', Icons.alternate_email, () {
                  _chatController.text = '@${profile['username'] ?? name} ';
                  _chatController.selection = TextSelection.collapsed(offset: _chatController.text.length);
                  Navigator.pop(dialog);
                }),
                _profileAction('Send Gift', Icons.card_giftcard, () {
                  Navigator.pop(dialog); _showGifts(recipientUserId: userId);
                }),
                _profileAction('Chat (DM)', Icons.chat_bubble_outline, () {
                  Navigator.pop(dialog); _openDirectMessage(userId, name);
                }),
              ]),

              if (guardianAngel != null) ...[
                const SizedBox(height:14),
                Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(
                  gradient:const LinearGradient(colors:[Color(0xFF5D4215),Color(0xFF1B4262)]),
                  borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFFFD36B)) ),
                  child:Column(children:[
                    Text('Current Angel Bid: ${guardianAngel['bid_amount'] ?? 200} Coins · ${_guardianTimeLeft()} left',
                      textAlign:TextAlign.center,style:const TextStyle(color:Color(0xFFFFE7A0),fontWeight:FontWeight.w900,fontSize:12)),
                    const SizedBox(height:8),
                    TextField(controller:_guardianBidController,keyboardType:TextInputType.number,
                      inputFormatters:[FilteringTextInputFormatter.digitsOnly],
                      style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800),
                      decoration:_partyInputDecoration('Enter more than ${guardianAngel['bid_amount']} coins')),
                    const SizedBox(height:8),
                    SizedBox(width:double.infinity,child:ElevatedButton(
                      style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFFFFD36B),foregroundColor:const Color(0xFF261A2B)),
                      onPressed:() async { final value=int.tryParse(_guardianBidController.text.trim())??0;
                        final current=(guardianAngel['bid_amount'] as num?)?.toInt()??200;
                        if(value<=current){_info('Bid must be higher than $current coins');return;}
                        Navigator.pop(dialog); await _placeGuardianBid(); },
                      child:const Text('Take Over Angel',style:TextStyle(fontWeight:FontWeight.w900)))),
                  ])),
              ],
            ]),
          ))),
        ),
      ));
    } catch (e) { if (mounted) _info('Could not load singer profile: $e'); }
  }

  Widget _profileStat(String label, String value) => Expanded(child: Column(children: [
    Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
    const SizedBox(height: 3),
    Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 10)),
  ]));

  Widget _profileAction(String label, IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(12),
    child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(color: _partyPink.withOpacity(.15), borderRadius: BorderRadius.circular(12)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: _partyPink, size: 19), const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
      ])),
  );

  Future<void> _openDirectMessage(String userId, String name) async {
    final controller = TextEditingController();
    final send = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      backgroundColor: _partyPanel, title: Text('Chat with $name', style: const TextStyle(color: Colors.white)),
      content: TextField(controller: controller, autofocus: true, maxLength: 2000,
        style: const TextStyle(color: Colors.white), decoration: _partyInputDecoration('Write a private message')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Send')),
      ],
    ));
    if (send == true && controller.text.trim().isNotEmpty) {
      try { await _partyService.sendDirectMessage(userId, controller.text); if (mounted) _info('Private message sent.'); }
      catch (e) { if (mounted) _info('DM failed: $e'); }
    }
    controller.dispose();
  }

  Future<void> _runMiniProfileAction(String userId, String name, String action, Map<String, dynamic> profile) async {
    try {
      if (action == 'lock_seat' || action == 'unlock_seat') {
        final seatIndex = _seats.indexWhere((seat) => seat?.userId == userId);
        if (seatIndex >= 0) {
          final locked = action == 'lock_seat';
          await _partyService.setSeatLocked(widget.room.dbId, seatIndex + 1, locked);
          if (mounted) setState(() {
            if (locked) { _lockedSeatNumbers.add(seatIndex + 1); }
            else { _lockedSeatNumbers.remove(seatIndex + 1); }
          });
          if (mounted) _info(locked ? 'Mic seat locked.' : 'Mic seat unlocked.');
        }
        return;
      }
      if (action == 'report') {
        final reason = await showDialog<String>(context: context, builder: (d) => AlertDialog(
          backgroundColor: _partyPanel, title: const Text('Report User', style: TextStyle(color: Colors.white)),
          content: const Text('Report this user for inappropriate behaviour?', style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, 'Inappropriate behaviour'), child: const Text('Report')),
          ],
        ));
        if (reason != null) { await _partyService.reportRoomUser(userId, reason, details: 'Reported from room ${widget.room.id}'); _info('Report submitted.'); }
        return;
      }
      if (action == 'ban') {
        final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
          backgroundColor: _partyPanel, title: const Text('Permanently ban?', style: TextStyle(color: Colors.white)),
          content: Text('$name will not be able to re-enter this room.', style: const TextStyle(color: Colors.white70)),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ban'))],
        ));
        if (ok != true) return;
        await _partyService.banRoomMember(widget.room.dbId, userId);
      } else {
        await _partyService.manageRoomMember(widget.room.dbId, userId, action);
      }
      if (mounted) _info('Room action completed: $action');
    } catch (e) { if (mounted) _info('Action failed: $e'); }
  }

  Future<void> _showActiveGamePanel() async {
    if (_activeGame == null) return;
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      builder: (sheet) => SafeArea(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_activeGame!, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('The room game is active.', style: TextStyle(color: Colors.white70)),
          TextButton(onPressed: () { Navigator.pop(sheet); setState(() => _activeGame = null); },
            child: const Text('Close Game')),
        ]),
      )),
    );
  }

  Future<void> _editRoomName() async {
    final controller = TextEditingController(text: _roomDisplayName);
    final saved = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      backgroundColor: _partyPanel,
      title: const Text('Edit Room Name', style: TextStyle(color: Colors.white)),
      content: TextField(controller: controller, maxLength: 32, style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(hintText: 'Room name', hintStyle: TextStyle(color: Colors.white54))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Save')),
      ],
    ));
    final value = controller.text.trim();
    controller.dispose();
    if (saved != true || value.isEmpty) return;
    try {
      await _partyService.updateRoomSettings(widget.room.dbId, roomName: value);
      if (mounted) setState(() => _roomDisplayName = value);
    } catch (e) { if (mounted) _info('Room name update failed: ' + e.toString()); }
  }

  Future<void> _showStaffManagement() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(child: SizedBox(height: 420, child: Column(children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Co-Owner & Admin Management',
          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
        Expanded(child: ListView(children: activeUsers.map((user) {
          final id = user['user_id']?.toString() ?? '';
          final name = user['display_name']?.toString() ?? 'Singer';
          final role = _memberRoles[id] ?? 'Member';
          final isSelf = id == Supabase.instance.client.auth.currentUser?.id;
          return ListTile(
            leading: CircleAvatar(child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
            title: Text(name, style: const TextStyle(color: Colors.white)),
            subtitle: Text(role, style: const TextStyle(color: Colors.white54)),
            enabled: !isSelf,
            onTap: isSelf ? null : () async {
              Navigator.pop(sheet);
              await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
                builder: (actions) => SafeArea(child: Wrap(children: [
                  if (_myRole == 'Owner' && role != 'Co-owner')
                    ListTile(title: const Text('Make Co-owner', style: TextStyle(color: Colors.white)),
                      onTap: () async { Navigator.pop(actions); try { await _partyService.manageRoomMember(widget.room.dbId,id,'set_co_owner'); } catch(e) { if(mounted) _info('Role update failed: ' + e.toString()); } }),
                  if (_myRole == 'Owner' && role == 'Co-owner')
                    ListTile(title: const Text('Remove Co-owner', style: TextStyle(color: Colors.white)),
                      onTap: () async { Navigator.pop(actions); try { await _partyService.manageRoomMember(widget.room.dbId,id,'remove_co_owner'); } catch(e) { if(mounted) _info('Role update failed: ' + e.toString()); } }),
                  if ((_myRole == 'Owner' || _myRole == 'Co-owner') && role != 'Admin')
                    ListTile(title: const Text('Make Admin', style: TextStyle(color: Colors.white)),
                      onTap: () async { Navigator.pop(actions); try { await _partyService.manageRoomMember(widget.room.dbId,id,'set_admin'); } catch(e) { if(mounted) _info('Role update failed: ' + e.toString()); } }),
                  if ((_myRole == 'Owner' || _myRole == 'Co-owner') && role == 'Admin')
                    ListTile(title: const Text('Remove Admin', style: TextStyle(color: Colors.white)),
                      onTap: () async { Navigator.pop(actions); try { await _partyService.manageRoomMember(widget.room.dbId,id,'remove_admin'); } catch(e) { if(mounted) _info('Role update failed: ' + e.toString()); } }),
                ])),
              );
            },
          );
        }).toList())),
      ]))),
    );
  }

  Future<void> _showRoomSettings() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      builder: (sheet) => StatefulBuilder(builder: (context, refresh) => SafeArea(
        child: Padding(padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Room Settings', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text('Room: ' + _roomDisplayName, style: const TextStyle(color: Colors.white70)),
            Text('Mode: ' + (_isMultiMode ? 'Multi' : 'Solo'), style: const TextStyle(color: Colors.white70)),
            Text('Level: ' + _roomLevel.toString(), style: const TextStyle(color: Colors.white70)),
            if (_canManageRoles) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit, color: _partyPink),
              title: const Text('Edit room name', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(sheet); _editRoomName(); },
            ),
            if (_canManageRoles) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.campaign, color: _partyPink),
              title: const Text('Room announcement', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(sheet); _showPublishAnnouncement(); },
            ),
            if (_canManageRoles) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.admin_panel_settings, color: _partyPink),
              title: const Text('Manage Co-Owner / Admin', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(sheet); _showStaffManagement(); },
            ),
            if (_canManageRoles) SwitchListTile(contentPadding: EdgeInsets.zero, value: _roomIsLocked, activeColor: _partyPink,
              title: const Text('Lock entire room', style: TextStyle(color: Colors.white)),
              subtitle: const Text('Only Owner, Co-owner, Admin and approved members can enter.', style: TextStyle(color: Colors.white54, fontSize: 11)),
              onChanged: (value) async {
                try { await _partyService.setRoomLocked(widget.room.dbId, value); if (mounted) setState(() => _roomIsLocked = value); refresh(() {}); }
                catch (e) { if (mounted) _info('Room lock failed: ' + e.toString()); }
              }),
            if (_canManageRoles) SwitchListTile(contentPadding: EdgeInsets.zero, value: _roomLocked, activeColor: _partyPink,
              title: const Text('Lock all guest seats', style: TextStyle(color: Colors.white)),
              onChanged: (value) async {
                try { if (value != _roomLocked) { await _partyService.roomToolAction(widget.room.dbId, 'toggle_seat_lock'); } if (mounted) setState(() => _roomLocked = value); refresh(() {}); }
                catch (e) { if (mounted) _info('Seat lock failed: ' + e.toString()); }
              }),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Close'))),
          ]),
        ),
      )),
    );
  }
  Future<void> _showPublishAnnouncement() async {
    final controller = TextEditingController();
    final publish = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      backgroundColor: _partyPanel,
      title: const Text('Room Announcement', style: TextStyle(color: Colors.white)),
      content: TextField(controller: controller, maxLength: 180, maxLines: 3,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(hintText: 'Write an announcement...', hintStyle: TextStyle(color: Colors.white38))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Publish')),
      ],
    ));
    if (publish == true && controller.text.trim().isNotEmpty) {
      try { await _partyService.publishRoomAnnouncement(widget.room.dbId, controller.text.trim()); if (mounted) _info('Announcement published.'); }
      catch (e) { if (mounted) _info('Announcement failed: $e'); }
    }
    controller.dispose();
  }

  Future<void> _showOnlineViewers() async {
    final visibleUsers = activeUsers.take(30).toList(growable: false);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheet) => SafeArea(
        top: false,
        child: Container(
          height: MediaQuery.of(sheet).size.height * .55,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: .5)),
                ),
                alignment: Alignment.centerLeft,
                child: Text(
                  'Online Members (${activeUsers.length})',
                  style: const TextStyle(
                    color: Color(0xFF222222),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: visibleUsers.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: .5,
                    thickness: .5,
                    color: Color(0xFFEEEEEE),
                  ),
                  itemBuilder: (ctx, index) {
                    final user = visibleUsers[index];
                    final id = user['user_id']?.toString() ?? '';
                    final role = _memberRoles[id] ??
                        (id == widget.room.hostUserId ? 'Owner' : 'Member');
                    _watchNobleProfile(id);
                    return FutureBuilder<Map<String, dynamic>>(
                      future: _partyService.loadMiniProfile(id),
                      builder: (ctx, snap) {
                        final profile = snap.data ?? <String, dynamic>{};
                        final name = (profile['display_name'] as String?)?.trim().isNotEmpty == true
                            ? (profile['display_name'] as String).trim()
                            : (profile['username'] as String? ?? 'Singer');
                        final avatar = profile['avatar_url']?.toString() ?? '';
                        final profileId = profile['id']?.toString() ?? id;
                        final tier = _seatNobleTiers[profileId] ??
                            profile['equipped_noble_tier']?.toString() ?? 'none';
                        final level = (profile['account_level'] as num?)?.toInt() ?? 0;
                        final family = profile['family'] as Map<String, dynamic>?;
                        final familyTag = (family?['tag'] ?? family?['name'] ??
                            profile['family_tag'] ?? '').toString().trim();
                        final vip = (profile['vip_level'] as num?)?.toInt() ?? 0;
                        final vipExpiry = DateTime.tryParse(
                          profile['vip_expires_at']?.toString() ?? '',
                        );
                        final vipActive = vip > 0 &&
                            (vipExpiry == null || vipExpiry.isAfter(DateTime.now().toUtc()));
                        final compactRole = id == widget.room.hostUserId
                            ? 'Owner'
                            : (role == 'Co-owner' || role == 'Admin' ? role : '');
                        final photo = CircleAvatar(
                          radius: 18,
                          backgroundColor: const Color(0xFFECEFF3),
                          backgroundImage: avatar.isEmpty
                              ? null
                              : CachedNetworkImageProvider(
                                  avatar, maxWidth: 96, maxHeight: 96,
                                ),
                          child: avatar.isEmpty
                              ? const Icon(Icons.person, color: Color(0xFF9AA1AA), size: 20)
                              : null,
                        );
                        final avatarWidget = isNobleTier(tier)
                            ? NobleAnimatedAvatarFrame(tier: tier, size: 42, avatar: photo)
                            : SizedBox(
                                width: 42,
                                height: 42,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    photo,
                                    if (profile['has_active_room_level_frame'] == true &&
                                        (profile['room_frame_url']?.toString().isNotEmpty ?? false))
                                      CachedNetworkImage(
                                        imageUrl: profile['room_frame_url'].toString(),
                                        width: 42,
                                        height: 42,
                                        fit: BoxFit.contain,
                                        memCacheWidth: 84,
                                        memCacheHeight: 84,
                                        errorWidget: (_, __, ___) => const SizedBox.shrink(),
                                      ),
                                  ],
                                ),
                              );
                        return InkWell(
                          onTap: () {
                            Navigator.pop(sheet);
                            _showUserProfile(id, fallbackName: name);
                          },
                          child: SizedBox(
                            height: 50,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Row(
                                children: [
                                  SizedBox(width: 42, height: 42, child: avatarWidget),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: NobleFireNickname(
                                            name: name,
                                            tier: tier,
                                            style: TextStyle(
                                              color: vipActive
                                                  ? const Color(0xFFFF3B30)
                                                  : const Color(0xFF222222),
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            maxLines: 1,
                                            showCrest: isNobleTier(tier),
                                          ),
                                        ),
                                        if (compactRole.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          _onlineMemberPill(
                                            compactRole,
                                            const Color(0xFF13A9B8),
                                          ),
                                        ],
                                        const SizedBox(width: 4),
                                        _onlineMemberPill(
                                          'Lv.$level',
                                          const Color(0xFFEAF3FF),
                                          textColor: const Color(0xFF3974B8),
                                          icon: Icons.diamond,
                                        ),
                                        if (familyTag.isNotEmpty) ...[
                                          const SizedBox(width: 4),
                                          _onlineMemberPill(
                                            familyTag,
                                            const Color(0xFFF1E8FA),
                                            textColor: const Color(0xFF8752A5),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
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
  }

  Widget _onlineMemberPill(
    String label,
    Color background, {
    Color textColor = Colors.white,
    IconData? icon,
  }) => Container(
    height: 15,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    alignment: Alignment.center,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 9, color: textColor),
          const SizedBox(width: 2),
        ],
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textColor,
            fontSize: 9.5,
            height: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Future<void> _showMiniGames() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _partyPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Room Games', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900))),
        ListTile(
          leading: const Text('🪐', style: TextStyle(fontSize: 27)),
          title: const Text('STAR TREASURE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          subtitle: const Text('Play inside this room', style: TextStyle(color: Colors.white54, fontSize: 11)),
          onTap: () {
            Navigator.pop(sheet);
            showPartyRoomGameSheet(context, roomId: widget.room.dbId);
          },
        ),
      ])),
    );
  }

  Future<void> _switchMode(bool multi) async {
    if (!_canSwitchMode) { _info('Only Owner or Co-owner can switch room mode.'); return; }
    if (_isMultiMode == multi) return;
    try {
      await _partyService.changeRoomMode(widget.room.dbId, multi ? 'multi' : 'solo');
      if (!mounted) return;
      setState(() => _isMultiMode = multi);
      _addSystemMessage('Room switched to ${multi ? 'Multi' : 'Solo'} Mode.');
      _info('Switched to ${multi ? 'Multi' : 'Solo'} Mode');
    } catch (e) {
      if (mounted) _info('Room mode change failed: $e');
    }
  }

  void _showModeSelector() {
    if (!_canSwitchMode) { _info('Only Owner or Co-owner can switch room mode.'); return; }
    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: _partyPanel,
      title: const Text('Choose Room Mode', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _modeCard(dialogContext, multi: true, icon: Icons.grid_view_rounded,
          title: 'Multi Mode', subtitle: 'Up to 8 users on mic, group chat & singing'),
        const SizedBox(height: 10),
        _modeCard(dialogContext, multi: false, icon: Icons.mic_external_on_rounded,
          title: 'Solo Mode', subtitle: 'Single-singer karaoke stage with song queue'),
      ]),
    ));
  }

  Widget _modeCard(BuildContext dialogContext, {required bool multi, required IconData icon,
    required String title, required String subtitle}) {
    final selected = _isMultiMode == multi;
    return InkWell(
      onTap: () { Navigator.pop(dialogContext); _switchMode(multi); },
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? _partyPink.withOpacity(.15) : Colors.white.withOpacity(.04),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: selected ? _partyPink : Colors.white12),
        ),
        child: Row(children: [
          Icon(icon, color: selected ? _partyPink : Colors.white70, size: 30),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          ])),
          if (selected) const Icon(Icons.check_circle, color: _partyPink),
        ]),
      ),
    );
  }

  Future<void> _showRoomTools() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: _partyPanel,
      builder: (sheet) => SafeArea(child: Wrap(children: [
        if (_canSwitchMode) ListTile(
          leading: const Icon(Icons.swap_horizontal_circle_outlined, color: _partyPink),
          title: const Text('Room Mode', style: TextStyle(color: Colors.white)),
          subtitle: Text(_isMultiMode ? 'Currently Multi Mode' : 'Currently Solo Mode',
            style: const TextStyle(color: Colors.white54)),
          onTap: () { Navigator.pop(sheet); _showModeSelector(); },
        ),
        ListTile(leading: const Icon(Icons.emoji_events, color: _partyPink), title: const Text('Gift Ranking', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(sheet); _showRoomGiftRanking(); }),
        ListTile(leading: const Icon(Icons.campaign, color: _partyPink), title: const Text('Announcement', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(sheet); _showPublishAnnouncement(); }),
        ListTile(leading: const Icon(Icons.settings, color: _partyPink), title: const Text('Room Settings', style: TextStyle(color: Colors.white)), onTap: () { Navigator.pop(sheet); _showRoomSettings(); }),
      ])),
    );
  }

  Future<void> _openGiftFeedRoom(Map<String, dynamic> gift) async {
    final roomId = gift['room_id']?.toString() ?? '';
    if (roomId.isEmpty) return;
    setState(() => _globalGiftBanner = null);
    _globalGiftBannerTimer?.cancel();
    if (roomId == widget.room.dbId) return;
    try {
      final row = await _partyService.loadOpenRoomForGift(roomId);
      if (row == null || !mounted) {
        if (mounted) _info('This Party Room is no longer available.');
        return;
      }
      final hostId = row['host_id']?.toString() ?? '';
      String hostName = 'Singer';
      if (hostId.isNotEmpty) {
        try {
          final profile = await _partyService.loadPublicProfile(hostId);
          hostName = (profile['display_name'] ?? profile['username'] ?? 'Singer').toString();
        } catch (_) {}
      }
      if (!mounted) return;
      final room = PartyRoomInfo(
        id: row['room_code']?.toString() ?? '',
        dbId: row['id']?.toString() ?? roomId,
        name: row['room_name']?.toString() ?? 'Sargam Party',
        host: hostName,
        hostUserId: hostId,
        online: 0,
        level: (row['room_level'] as num?)?.toInt() ?? 1,
        tags: row['room_language']?.toString() ?? 'Open mic',
        coverUrl: (row['room_photo_url'] ?? row['room_background_url'])?.toString(),
        roomMode: row['room_mode']?.toString() ?? 'solo',
      );
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => LivePartyRoomScreen(room: room),
      ));
    } catch (e) {
      if (mounted) _info('Could not open the gift room: $e');
    }
  }

  Widget _buildGlobalGiftBanner() {
    final gift = _globalGiftBanner;
    if (gift == null) return const SizedBox.shrink();
    final sender = gift['sender_name']?.toString() ?? 'Singer';
    final receiver = gift['receiver_names']?.toString() ?? 'room members';
    final icon = gift['gift_icon']?.toString() ?? '🎁';
    final quantity = (gift['quantity'] as num?)?.toInt() ?? 1;
    final roomName = gift['room_name']?.toString() ?? 'Party Room';
    final avatarUrl = gift['sender_avatar_url']?.toString() ?? '';
    return Positioned(
      top: MediaQuery.of(context).padding.top + 54,
      left: 12, right: 12,
      child: TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(begin: const Offset(-1.05, 0), end: Offset.zero),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, offset, child) => Transform.translate(
          offset: Offset(offset.dx * MediaQuery.of(context).size.width, 0),
          child: child,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openGiftFeedRoom(gift),
            borderRadius: BorderRadius.circular(16),
            child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xF01D172B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFC66D), width: 1.2),
              boxShadow: const [BoxShadow(color: Color(0x66FF4D83), blurRadius: 16, spreadRadius: 1)],
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFF40304D),
                backgroundImage: avatarUrl.isNotEmpty ? CachedNetworkImageProvider(avatarUrl) : null,
                child: avatarUrl.isEmpty ? const Icon(Icons.person, color: Colors.white70, size: 18) : null,
              ),
              const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('$sender sent $icon ×$quantity to $receiver',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                Text('$roomName · Tap to enter room',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFFFD47A), fontSize: 10, fontWeight: FontWeight.w700)),
              ])),
              const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 22),
            ]),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showGifts({String? recipientUserId}) async {
    final ownerId = widget.room.hostUserId;
    if (ownerId.isEmpty) { _info('Room owner could not be identified.'); return; }
    if (!_isMultiMode) {
      await showStarMakerGiftBox(context, recipientId: ownerId, recipientName: widget.room.host,
        recipientIds: [ownerId], roomId: widget.room.dbId, roomMode: 'solo');
      return;
    }
    final seated = <Map<String,dynamic>>[];
    if (_ownerSeat != null && _ownerSeat!.userId.isNotEmpty) {
      final id = _ownerSeat!.userId;
      final profile = await _partyService.loadPublicProfile(id);
      seated.add({'user_id':id,'display_name':(profile['display_name'] as String?)?.trim().isNotEmpty==true?profile['display_name']:_ownerSeat!.name,
        'avatar_url':profile['avatar_url'] ?? _seatAvatarUrls[id], 'seat_number':0});
    }
    for (var i=0;i<_seats.length && i<8;i++) {
      final seat=_seats[i];
      if(seat==null || seat.userId.isEmpty) continue;
      final profile=await _partyService.loadPublicProfile(seat.userId);
      seated.add({'user_id':seat.userId,'display_name':(profile['display_name'] as String?)?.trim().isNotEmpty==true?profile['display_name']:seat.name,
        'avatar_url':profile['avatar_url'] ?? _seatAvatarUrls[seat.userId], 'seat_number':i+1});
    }
    if(!mounted) return;
    if(seated.isEmpty){_info('No users are seated on the mic.');return;}
    final ids=recipientUserId!=null && seated.any((r)=>r['user_id']==recipientUserId)
      ? <String>[recipientUserId] : seated.map((r)=>r['user_id'] as String).toList();
    final names=seated.where((r)=>ids.contains(r['user_id'])).map((r)=>r['display_name'].toString()).toList();
    await showStarMakerGiftBox(context,recipientId:ids.first,recipientName:names.length==1?names.first:'${names.length} selected users',
      recipientIds:ids,recipientNames:names,roomId:widget.room.dbId,roomMode:'multi',availableRecipients:seated);
  }
  void _showGiftSheet() => _showGifts();

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData.dark().copyWith(scaffoldBackgroundColor: _partyBg,
      colorScheme: const ColorScheme.dark(primary: _partyPink, surface: _partyPanel)),
    child: Scaffold(backgroundColor: _partyBg, body: Stack(children: [
      Positioned.fill(child: _buildRoomBackground()),
      PartyRoomEntryOverlay(roomId: widget.room.dbId),
      if (_globalGiftBanner != null) _buildGlobalGiftBanner(),
      SafeArea(child: Column(children: [
        _buildHeader(),
        Expanded(child: _roomMinimized
          ? Center(child: TextButton.icon(onPressed: () => setState(() => _roomMinimized = false),
              icon: const Icon(Icons.keyboard_arrow_up), label: const Text('Restore room')))
          : Stack(clipBehavior: Clip.none, children: [
              if (_isMultiMode) Positioned(top: 0, left: 0, right: 0, child: _buildSeats()),
              // Keep the queue/lyrics controls hidden on room entry. Show them
              // only after a song is actually active in the room.
              if (_activePartySong != null)
                Positioned(top: 0, left: 14, right: 14, bottom: 185,
                  child: PartyRoomKaraokePlayer(
                    key: ValueKey(_activePartySong!['id']),
                    song: _activePartySong!,
                    canManageSong: _activePartySong!['requested_by'] == Supabase.instance.client.auth.currentUser?.id ||
                        widget.room.hostUserId == Supabase.instance.client.auth.currentUser?.id,
                    onFinish: _finishActivePartyKaraokeSong,
                    onCut: () => _cutQueuedPartySong(_activePartySong!),
                    initialVoiceEffect: switch (_selectedVoiceEffect.toLowerCase()) {
                      'studio' => 'Studio',
                      'ktv' => 'KTV',
                      'concert' => 'Concert',
                      'hall' => 'Hall',
                      'warm' => 'Warm',
                      _ => 'Original',
                    },
                    onVoiceEffectChanged: _selectPartyVoiceEffect,
                    onVoiceVolumeChanged: _voiceService.setVoiceVolume,
                  )),
              if (!_isMultiMode)
                Positioned(right: 14, bottom: 245, child: _buildSingButton()),
              Positioned.fill(child: StreamBuilder<PartySingingSession?>(stream: _singingSessions.watchRoom(widget.room.dbId), builder: (context, snapshot) {
                final session = snapshot.data; final uid = Supabase.instance.client.auth.currentUser?.id;
                if (session == null || uid == null) return const SizedBox.shrink();
                final currentUser = Supabase.instance.client.auth.currentUser;
                final metadata = currentUser?.userMetadata ?? const <String, dynamic>{};
                return PartySingingAudienceOverlay(session: session, currentUserId: uid, currentUserName: metadata['display_name'] as String? ?? 'Singer', currentUserAvatar: metadata['avatar_url'] as String?, service: _singingSessions, onJoin: () async {
                  _activeSingingSessionId = session.sessionId;
                  await _voiceService.prepareSoloMicrophone(); await _voiceService.connect(widget.room.dbId);
                  await _voiceService.setMicrophoneEnabled(true); if (mounted) setState(() => _micOn = true);
                });
              })),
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
      if (_vipRoomEntry != null)
        Positioned.fill(child: VipRoomEntryOverlay(
          key: ValueKey('vip-entry-${_vipRoomEntry!['level']}-${_vipRoomEntry!['name']}'),
          name: _vipRoomEntry!['name'] as String,
          avatarUrl: _vipRoomEntry!['avatar'] as String,
          vipLevel: _vipRoomEntry!['level'] as int,
          onFinished: () { if (mounted) setState(() => _vipRoomEntry = null); },
        )),
      if (_angelWingEntry != null)
        Positioned.fill(
          // This is a decorative 3-second entrance animation. It must never
          // sit above the room controls in the hit-test tree or block taps.
          child: IgnorePointer(
            ignoring: true,
            child: _buildAngelWingEntry(),
          ),
        ),
      if (_giftAnimationQueue.active case final activeGift?)
        Positioned.fill(child: RepaintBoundary(child: GiftAnimationOverlay(
          key: ValueKey<String>(activeGift.id),
          event: activeGift,
          onFinished: () => _giftAnimationQueue.complete(activeGift.id),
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
      barrierColor: const Color(0x66000000),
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
    width: 59,
    height: 59,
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
              Icon(Icons.mic, color: Colors.white, size: 29),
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


  Future<void> _loadGuardianAngel() async {
    final db = Supabase.instance.client;
    try {
      final row = await db.from('party_room_guardian_angels').select('room_id,user_id,bid_amount,started_at,expires_at')
          .eq('room_id', widget.room.dbId).maybeSingle();
      if (mounted) {
        setState(() => _guardianAngel = row);
        unawaited(_loadGuardianAngelAvatar(row));
      }
    } catch (_) {}
    _guardianAngelSubscription = db.from('party_room_guardian_angels')
      .stream(primaryKey: ['room_id']).eq('room_id', widget.room.dbId).listen((rows) {
        if (!mounted) return;
        final next = rows.isEmpty ? null : rows.first;
        setState(() => _guardianAngel = next);
        unawaited(_loadGuardianAngelAvatar(next));
      }, onError: (_) {});
  }


  Future<void> _loadGuardianAngelAvatar(Map<String, dynamic>? angel) async {
    final userId = angel?['user_id']?.toString() ?? '';
    if (userId.isEmpty) {
      if (mounted) setState(() => _guardianAngelAvatarUrl = null);
      return;
    }
    try {
      final row = await Supabase.instance.client.from('profiles')
          .select('avatar_url').eq('id', userId).maybeSingle();
      if (!mounted || _guardianAngel?['user_id']?.toString() != userId) return;
      setState(() => _guardianAngelAvatarUrl = row?['avatar_url']?.toString());
    } catch (_) {}
  }

  bool get _hasActiveGuardianAngel {
    final expiry = DateTime.tryParse(_guardianAngel?['expires_at']?.toString() ?? '');
    return _guardianAngel != null && expiry != null && expiry.isAfter(DateTime.now().toUtc());
  }

  String _guardianTimeLeft() {
    final expiry = DateTime.tryParse(_guardianAngel?['expires_at']?.toString() ?? '');
    if (expiry == null) return '00:00';
    final seconds = expiry.difference(DateTime.now().toUtc()).inSeconds;
    if (seconds <= 0) return '00:00';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    return '${hours.toString().padLeft(2,'0')}:${minutes.toString().padLeft(2,'0')}';
  }

  Future<void> _openGuardianAngel() async {
    if (!_hasActiveGuardianAngel) {
      _guardianBidController.text = '200';
      await _showGuardianBidSheet();
      return;
    }
    final id = _guardianAngel!['user_id']?.toString() ?? '';
    if (id.isEmpty) return;
    await _showUserProfile(id, guardianAngel: Map<String,dynamic>.from(_guardianAngel!));
  }

  Future<void> _showGuardianBidSheet({Map<String,dynamic>? currentAngel}) async {
    final currentBid = (currentAngel?['bid_amount'] as num?)?.toInt() ?? 199;
    _guardianBidController.text = currentAngel == null ? '200' : (currentBid + 1).toString();
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFF171A2B),
      builder: (sheet) => StatefulBuilder(builder: (sheet, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(20,20,20,MediaQuery.of(sheet).viewInsets.bottom+22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🪽 Become Guardian Angel',style:TextStyle(color:Color(0xFFFFD978),fontSize:19,fontWeight:FontWeight.w900)),
          const SizedBox(height:8),
          Text(currentAngel == null ? 'Minimum starting bid: 200 Gold Coins' : 'Current Angel Bid: $currentBid Coins · Must bid higher',
            style:const TextStyle(color:Colors.white70)),
          const SizedBox(height:14),
          TextField(controller:_guardianBidController,keyboardType:TextInputType.number,
            inputFormatters:[FilteringTextInputFormatter.digitsOnly],
            style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800),
            decoration:_partyInputDecoration('Gold Coins')),
          const SizedBox(height:14),
          SizedBox(width:double.infinity,child:ElevatedButton(
            style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFFFFC857),foregroundColor:const Color(0xFF24182A)),
            onPressed:() async { Navigator.pop(sheet); await _placeGuardianBid(); },
            child:Text(currentAngel == null ? 'Bid 200+ Coins' : 'Take Over Angel'))),
        ]),
      )));
  }

  Future<void> _placeGuardianBid() async {
    final amount = int.tryParse(_guardianBidController.text.trim());
    if (amount == null || amount < 200) { _info('Minimum bid is 200 Gold Coins'); return; }
    try {
      await Supabase.instance.client.rpc('bid_guardian_angel', params:{
        'p_room_id': widget.room.dbId, 'p_bid_amount': amount,
      });
      if (!mounted) return;
      _info('Guardian Angel activated for $amount Gold Coins!');
      await _loadGuardianAngel();
    } catch (e) {
      if (mounted) _info(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget _buildGuardianAngelBadge() {
    final active = _hasActiveGuardianAngel;
    return GestureDetector(behavior:HitTestBehavior.opaque,onTap:_openGuardianAngel,
      child: ClipOval(child: Container(width:74,height:74,padding:const EdgeInsets.all(3),
        decoration:BoxDecoration(
          shape:BoxShape.circle,
          gradient:const LinearGradient(colors:[Color(0xFFFFE9A6),Color(0xFFB77A1A),Color(0xFF79C8E9)]),
          border:Border.all(color:const Color(0xFFFFF1BD),width:1.4),
          boxShadow:const [BoxShadow(color:Color(0xAAFFD36B),blurRadius:13)]),
        child:Stack(alignment:Alignment.center,clipBehavior:Clip.none,children:[
          Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
            const Icon(Icons.air,color:Color(0xFF7ABCE4),size:14),
            if(active)
              CircleAvatar(radius:15,backgroundColor:const Color(0xFF322443),
                backgroundImage: (_guardianAngelAvatarUrl?.isNotEmpty ?? false)
                    ? CachedNetworkImageProvider(_guardianAngelAvatarUrl!, maxWidth: 100, maxHeight: 100) : null,
                child: (_guardianAngelAvatarUrl?.isNotEmpty ?? false) ? null
                    : const Icon(Icons.person,color:Colors.white,size:17))
            else const Icon(Icons.shield_moon,color:Color(0xFF6DB9E5),size:22),
            const Icon(Icons.air,color:Color(0xFF7ABCE4),size:14),
          ]),
          Positioned(top:-5,child:const Icon(Icons.workspace_premium,color:Color(0xFFFFE7A0),size:16)),
          Positioned(bottom:3,child:Container(padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),
            decoration:BoxDecoration(color:const Color(0xFF17172A),borderRadius:BorderRadius.circular(8)),
            child:Text(active?_guardianTimeLeft():'Be Angel · 200',style:const TextStyle(color:Color(0xFFFFE7A0),fontSize:7,fontWeight:FontWeight.w900)))),
        ]))));
  }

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
      const SizedBox(height: 12),
      _RoomTreasureChest(
        currentExp: (_treasureState['current_exp'] as num?)?.toInt() ?? 0,
        targetExp: (_treasureState['target_exp'] as num?)?.toInt() ?? 5000,
        readyAt: DateTime.tryParse(_treasureState['ready_at']?.toString() ?? ''),
        onClaim: () async {
          try {
            final reward = await _partyService.claimTreasureChest(widget.room.dbId);
            if (!mounted) return;
            _info('Treasure claimed: ${reward['gift_code']} ×${reward['item_count']} added to Baggage!');
          } catch (e) {
            if (mounted) _info(e.toString().replaceFirst('Exception: ', ''));
          }
        },
      ),
    ])),
    Positioned(top: 9, right: 14, child: Row(mainAxisSize: MainAxisSize.min, children: [
      _buildGuardianAngelBadge(),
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
    Positioned(top: 82, right: 17, child: InkWell(onTap: _showSongSelectionSheet,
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

  Widget _buildHostSeat() {
    final seat = _ownerSeat;
    final occupied = seat != null;
    final avatar = occupied ? _seatAvatarUrls[seat.userId] : null;
    final tier = occupied ? _seatNobleTiers[seat.userId] : null;
    final frameId = occupied ? (_seatProfileFrameIds[seat.userId] ?? _hostProfileFrameId ?? '01') : '01';
    final photo = CircleAvatar(
      backgroundColor: const Color(0xFF30223B),
      backgroundImage: avatar == null || avatar.isEmpty ? null : CachedNetworkImageProvider(avatar, maxWidth: 150, maxHeight: 150),
      child: !occupied ? const Icon(Icons.workspace_premium, color: Color(0xFFFFD77D), size: 25)
        : (avatar == null || avatar.isEmpty
            ? Text(seat.name.isEmpty ? 'A' : seat.name[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))
            : null),
    );
    final portrait = occupied
        ? ProfileFrameAvatar(frameId: frameId, size: 56, avatar: photo)
        : Container(width: 56, height: 56,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white12,
              border: Border.all(color: const Color(0xFFFFD77D), width: 1.5)),
            child: photo);
    return InkWell(
      onTap: () {
        if (occupied) { _showUserProfile(seat.userId, fallbackName: seat.name); }
        else { _takeOwnerSeat(); }
      },
      borderRadius: BorderRadius.circular(18),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 86, height: 82, child: Center(child: portrait)),
        const SizedBox(height: 3),
        NobleFireNickname(name: occupied ? seat.name : 'Owner Seat',
          tier: tier ?? 'none',
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        Text(occupied ? 'No.0 · ${seat.role}' : 'No.0 · Available to Admin',
          style: const TextStyle(color: Colors.white60, fontSize: 10)),
      ]),
    );
  }

  Widget _buildSeatPair(int firstIndex, double seatSize) {
    final left = _seats[firstIndex], right = _seats[firstIndex + 1];
    final linked = left != null && right != null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _SeatWidget(index: firstIndex, seat: left, size: seatSize,
        avatarUrl: left == null ? null : _seatAvatarUrls[left.userId],
        nobleTier: left == null ? null : _seatNobleTiers[left.userId],
        frameId: left == null ? null : _seatProfileFrameIds[left.userId],
        selected: _selectedSeat == firstIndex, locked: _roomLocked || _lockedSeatNumbers.contains(firstIndex + 1), onTap: () => _seatOptions(firstIndex)),
      SizedBox(width: 18, child: linked
        ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.air, color: Color(0xFF72CFFF), size: 9), Icon(Icons.favorite, color: Color(0xFFBCEBFF), size: 14),
            Icon(Icons.air, color: Color(0xFF72CFFF), size: 9),
          ])
        : const Text('~♡~', textAlign: TextAlign.center, maxLines: 1,
            style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w600))),
      _SeatWidget(index: firstIndex + 1, seat: right, size: seatSize,
        avatarUrl: right == null ? null : _seatAvatarUrls[right.userId],
        nobleTier: right == null ? null : _seatNobleTiers[right.userId],
        frameId: right == null ? null : _seatProfileFrameIds[right.userId],
        selected: _selectedSeat == firstIndex + 1, locked: _roomLocked || _lockedSeatNumbers.contains(firstIndex + 2), onTap: () => _seatOptions(firstIndex + 1)),
    ]);
  }

  void _watchNobleProfile(String userId) {
    if (userId.isEmpty || _nobleProfileSubscriptions.containsKey(userId)) return;
    final subscription = Supabase.instance.client.from('profiles')
        .stream(primaryKey: ['id']).eq('id', userId).listen((rows) {
      if (!mounted || rows.isEmpty) return;
      final tier = rows.first['equipped_noble_tier']?.toString() ?? 'none';
      final frameId = rows.first['equipped_profile_frame_id']?.toString() ?? '01';
      setState(() {
        _seatProfileFrameIds[userId] = frameId;
        if (isNobleTier(tier)) {
          _seatNobleTiers[userId] = tier;
        } else {
          _seatNobleTiers.remove(userId);
        }
      });
    }, onError: (Object error) {
      debugPrint('Noble profile realtime stream failed: $error');
    });
    _nobleProfileSubscriptions[userId] = subscription;
  }

  Future<void> _loadSeatAvatars(List<Map<String, dynamic>> rows) async {
    final ids = rows.map((row) => row['user_id'] as String? ?? '')
        .where((id) => id.isNotEmpty && !_seatAvatarLoadsInFlight.contains(id) && !_nobleProfileSubscriptions.containsKey(id))
        .toSet();
    if (ids.isEmpty) return;
    _seatAvatarLoadsInFlight.addAll(ids);
    await Future.wait(ids.map((id) async {
      try {
        final profile = await _partyService.loadPublicProfile(id);
        final url = profile['avatar_url'] as String? ?? '';
        final tier = profile['equipped_noble_tier']?.toString() ?? 'none';
        final frameId = profile['equipped_profile_frame_id']?.toString() ?? '01';
        if (mounted) setState(() {
          _seatProfileFrameIds[id] = frameId;
          if (url.isNotEmpty) _seatAvatarUrls[id] = url;
          if (isNobleTier(tier)) {
            _seatNobleTiers[id] = tier;
          } else {
            _seatNobleTiers.remove(id);
          }
        });
        _watchNobleProfile(id);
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

  Future<void> _ensureChatNobleIdentity(String userId) async {
    if (userId.isEmpty || _nobleLookupsInFlight.contains(userId) ||
        _nobleProfileSubscriptions.containsKey(userId)) return;
    _nobleLookupsInFlight.add(userId);
    try {
      final profile = await _partyService.loadMiniProfile(userId);
      final tier = profile['equipped_noble_tier']?.toString() ?? 'none';
      if (mounted) setState(() {
        if (isNobleTier(tier)) {
          _seatNobleTiers[userId] = tier;
        } else {
          _seatNobleTiers.remove(userId);
        }
      });
      _watchNobleProfile(userId);
    } catch (_) {
      // Chat remains readable if the optional Noble identity lookup fails.
    } finally {
      _nobleLookupsInFlight.remove(userId);
    }
  }

  Widget _buildChat() => ClipRect(child: ListView.builder(
    reverse: true, padding: const EdgeInsets.fromLTRB(2, 4, 2, 4), itemCount: _messages.length,
    itemBuilder: (context, index) {
      final message = _messages[_messages.length - 1 - index];
      final roleMatch = RegExp(r'^\\[(Owner|Co-owner|Admin|Lead Singer)\\]\\s*').firstMatch(message.name);
      final role = roleMatch?.group(1);
      final displayName = roleMatch == null ? message.name : message.name.substring(roleMatch.end);
      final liveRole = message.userId == null ? role : (_memberRoles[message.userId] ?? role);
      final profileTap = message.userId == null ? null : () => _showUserProfile(message.userId!, fallbackName: displayName);
      final nobleTier = message.userId == null ? null : _seatNobleTiers[message.userId!];
      if (message.userId != null && nobleTier == null) {
        unawaited(_ensureChatNobleIdentity(message.userId!));
      }
      final nobleColors = nobleTierColors[nobleTier];
      return Padding(padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: profileTap, customBorder: const CircleBorder(),
            child: CircleAvatar(radius: 10, backgroundColor: const Color(0xFF365B87),
              child: message.system ? const Icon(Icons.campaign_rounded, size: 13, color: Colors.white)
                : Text(displayName.isEmpty ? '?' : displayName[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)))),
          const SizedBox(width: 5),
          Expanded(child: InkWell(
            onTap: profileTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: nobleColors == null ? Colors.transparent : nobleColors.first.withOpacity(.13),
                borderRadius: BorderRadius.circular(9),
                border: nobleColors == null ? null : Border.all(
                  color: nobleColors.first.withOpacity(.65), width: .8),
                boxShadow: nobleColors == null ? const [] : [
                  BoxShadow(color: nobleColors.first.withOpacity(.18), blurRadius: 9, spreadRadius: .2),
                ],
              ),
              child: RichText(text: TextSpan(children: [
                if (liveRole != null) TextSpan(text: '$liveRole  ',
                  style: const TextStyle(color: Color(0xFFFFC36C), fontSize: 10, fontWeight: FontWeight.w800)),
                WidgetSpan(alignment: PlaceholderAlignment.middle,
                  child: NobleEnhancedNameWidget(name: '$displayName: ',
                    tier: nobleTier ?? 'none',
                    style: const TextStyle(color: Colors.white, fontSize: 11,
                      fontWeight: FontWeight.w900))),
                TextSpan(text: message.text, style: const TextStyle(
                  color: Colors.white, fontSize: 11, height: 1.25)),
              ])),
            ),
          )),
        ]));
    },
  ));

  bool _canManageQueuedSong(Map<String, dynamic> song) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    return userId != null &&
        (song['requested_by'] == userId || widget.room.hostUserId == userId);
  }

  Future<void> _showSongQueueDrawer() async {
    final items = List<Map<String, dynamic>>.from(_queuedPartySongs);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161622),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .62,
          child: Column(children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4,
              decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(8))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
              child: Row(children: [
                const Expanded(child: Text('Song Queue',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
                Text('${items.length} songs',
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
                IconButton(onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close, color: Colors.white70)),
              ]),
            ),
            Expanded(
              child: items.isEmpty
                ? const Center(child: Text('No songs in the queue yet.',
                    style: TextStyle(color: Colors.white54)))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 12),
                    itemBuilder: (context, index) {
                      final song = items[index];
                      final userId = song['requested_by']?.toString();
                      final requester = song['requester_name']?.toString() ?? 'Singer';
                      final title = song['title']?.toString() ?? 'Song';
                      final active = song['playback_started_at'] != null;
                      final profileFuture = userId == null
                          ? Future<Map<String, dynamic>>.value(<String, dynamic>{})
                          : _partyService.loadPublicProfile(userId);
                      return FutureBuilder<Map<String, dynamic>>(
                        future: profileFuture,
                        builder: (context, snapshot) {
                          final profile = snapshot.data ?? const <String, dynamic>{};
                          final avatar = profile['avatar_url']?.toString() ?? '';
                          final level = (profile['account_level'] as num?)?.toInt() ?? 1;
                          final vip = (profile['vip_level'] as num?)?.toInt() ?? 0;
                          final frame = profile['room_frame_url']?.toString() ?? '';
                          final framed = profile['has_active_room_level_frame'] == true && frame.isNotEmpty;
                          return Material(
                            color: Colors.white.withOpacity(.045),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: userId == null ? null : () {
                                Navigator.pop(sheetContext);
                                unawaited(_showUserProfile(userId, fallbackName: requester));
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(children: [
                                  SizedBox(width: 42, height: 42,
                                    child: Stack(clipBehavior: Clip.none, children: [
                                      Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(shape: BoxShape.circle,
                                          gradient: LinearGradient(colors: [Color(0xFFFFC66D), Color(0xFFFF4D83)])),
                                        child: CircleAvatar(
                                          backgroundColor: const Color(0xFF41314F),
                                          backgroundImage: avatar.isEmpty ? null : CachedNetworkImageProvider(avatar),
                                          child: avatar.isEmpty ? const Icon(Icons.person, color: Colors.white70) : null,
                                        ),
                                      ),
                                      if (framed)
                                        Positioned.fill(child: IgnorePointer(child: CachedNetworkImage(
                                          imageUrl: frame, fit: BoxFit.contain,
                                          errorWidget: (_, __, ___) => const SizedBox.shrink()))),
                                      Positioned(right: -4, bottom: -4,
                                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                          decoration: BoxDecoration(color: const Color(0xFF198F9D),
                                            borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF161622))),
                                          child: Text('Lv.$level', style: const TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.w900)))),
                                    ]),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Flexible(child: Text(requester, maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800))),
                                      if (vip > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(color: const Color(0xFFFFC66D).withOpacity(.18),
                                            borderRadius: BorderRadius.circular(6)),
                                          child: Text('VIP $vip', style: const TextStyle(color: Color(0xFFFFD17A), fontSize: 8, fontWeight: FontWeight.w900))),
                                      ],
                                    ]),
                                    const SizedBox(height: 3),
                                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white70, fontSize: 10)),
                                  ])),
                                  const SizedBox(width: 8),
                                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                    Text('${index + 1}',
                                      style: const TextStyle(color: Color(0xFFFF91AD), fontSize: 17, fontWeight: FontWeight.w900)),
                                    Text(active ? 'PLAYING' : 'QUEUED',
                                      style: TextStyle(color: active ? const Color(0xFF71E5B5) : Colors.white38,
                                        fontSize: 7, fontWeight: FontWeight.w900)),
                                  ]),
                                ]),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildSongQueuePanel() => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
    decoration: BoxDecoration(
      color: const Color(0xE8171428),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0x66FF6C9A)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.queue_music_rounded, color: Color(0xFFFF86A8), size: 13),
        const SizedBox(width: 5),
        Text('SONG QUEUE · ${_queuedPartySongs.length}',
          style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w900)),
        const Spacer(),
        InkWell(onTap: _showSongQueueDrawer, borderRadius: BorderRadius.circular(12),
          child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('View all', style: TextStyle(color: Color(0xFFFF91AD), fontSize: 8, fontWeight: FontWeight.w900)),
              Icon(Icons.keyboard_arrow_up_rounded, color: Color(0xFFFF91AD), size: 15),
            ]))),
      ]),
      const SizedBox(height: 4),
      Expanded(child: ListView(
        reverse: true,
        scrollDirection: Axis.horizontal,
        children: _queuedPartySongs.map((song) {
          final title = song['title'] as String? ?? 'Song';
          final requester = song['requester_name'] as String? ?? 'Singer';
          final active = song['playback_started_at'] != null;
          return Container(
            width: 190,
            margin: const EdgeInsets.only(left: 7),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.white.withOpacity(.06),
              borderRadius: BorderRadius.circular(9)),
            child: Row(children: [
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                Text(active ? 'Playing · $requester' : 'Queued · $requester',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 8)),
              ])),
              if (_canManageQueuedSong(song)) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () => _finishQueuedPartySong(song),
                  child: const Padding(padding: EdgeInsets.all(3),
                    child: Text('Finish', style: TextStyle(color: Color(0xFF70E5B3), fontSize: 8, fontWeight: FontWeight.w900))),
                ),
                GestureDetector(
                  onTap: () => _cutQueuedPartySong(song),
                  child: const Padding(padding: EdgeInsets.all(3),
                    child: Text('Cut', style: TextStyle(color: Color(0xFFFF8CA8), fontSize: 8, fontWeight: FontWeight.w900))),
                ),
              ],
            ]),
          );
        }).toList(),
      )),
    ]),
  );

  Widget _buildActions() => Container(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
    decoration: const BoxDecoration(color: Color(0x5510182B), border: Border(top: BorderSide(color: Colors.white10))),
    child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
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
      // No separate mic ON/OFF control in the Party Room dock.
      // Singing starts from the Sing button and the selected song panel.
      if (_activeSongTitle != null) const SizedBox(width: 5),
      if (_activeSongTitle != null) _dockButton(Icons.stop_circle_rounded, _finishCurrentSong, gift: true),
      const SizedBox(width: 6), _dockButton(Icons.emoji_emotions_outlined, _showReactionPicker),
      const SizedBox(width: 6), _dockButton(Icons.pan_tool_outlined, _raiseHand),
      const SizedBox(width: 6), _dockButton(Icons.videogame_asset, _showMiniGames, active: true),
      const SizedBox(width: 6), _dockButton(Icons.menu, _showRoomTools, badge: 1),
      const SizedBox(width: 6), _dockButton(Icons.card_giftcard, _showGiftSheet, gift: true),
      ]),
    ])),
  );

  Future<void> _toggleSoloMic() async {
    if (_micBusy) return;
    if (_myMuted) {
      _info('You are muted by the room moderator.');
      return;
    }
    final enable = !_micOn;
    setState(() => _micBusy = true);
    _info(enable ? 'Solo mic: connecting…' : 'Solo mic: turning off…');
    try {
      if (enable) {
        await _voiceService.prepareSoloMicrophone();
        await _voiceService.connect(widget.room.dbId);
        await _voiceService.setSoloMicrophoneEnabled(true);
      } else {
        await _voiceService.setSoloMicrophoneEnabled(false);
      }
      if (!mounted) return;
      setState(() => _micOn = enable);
      _info(enable ? 'Solo microphone is ON.' : 'Solo microphone is OFF.');
    } catch (e) {
      if (mounted) _info('Solo microphone error: $e');
    } finally {
      if (mounted) setState(() => _micBusy = false);
    }
  }

  Widget _dockButton(IconData icon, VoidCallback onTap, {
    int badge = 0, bool active = false, bool gift = false, double size = 32, Key? key,
  }) => SizedBox(key: key, width: size, height: size, child: Stack(clipBehavior: Clip.none, children: [
    Positioned.fill(child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Material(
        color: gift ? const Color(0xFFFF3D78) : active ? const Color(0xFF43C9C2) : const Color(0xFF20202D),
        elevation: gift ? 7 : 0,
        shadowColor: gift ? const Color(0xFFFFD36B) : Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: gift ? const Color(0xFFFFD36B) : Colors.transparent, width: gift ? 1.3 : 0)),
        child: Center(child: Icon(icon, color: gift ? const Color(0xFFFFE5A0) : Colors.white, size: 16)),
      ),
    )),
    if (badge > 0) Positioned(right: -2, top: -4, child: IgnorePointer(child: Container(
      width: 11, height: 11,
      decoration: const BoxDecoration(color: Color(0xFFE52F42), shape: BoxShape.circle),))),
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

class _AngelWingEntryOverlayState extends State<AngelWingEntryOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..forward();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final visualWidth = math.min(screen.width * .96, 540.0).toDouble();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final t = _animation.value;
          final appear = Curves.easeOutBack.transform((t / .20).clamp(0.0, 1.0));
          final fade = Curves.easeInCubic.transform(((t - .84) / .16).clamp(0.0, 1.0));
          final opacity = (1.0 - fade).clamp(0.0, 1.0).toDouble();
          // 2.5 complete open/close cycles while the portrait remains centered.
          final flap = .66 + .34 * ((math.sin(t * math.pi * 5) + 1) / 2);
          return Opacity(
            opacity: opacity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xC9081022),
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.05,
                      colors: [
                        const Color(0xAA164D70),
                        const Color(0x99101830),
                        const Color(0xD9000000),
                      ],
                      stops: const [0, .48, 1],
                    ),
                  ),
                ),
                Center(
                  child: Transform.scale(
                    scale: (.58 + .42 * appear).clamp(.58, 1.06).toDouble(),
                    child: SizedBox(
                      width: visualWidth,
                      height: math.min(screen.height * .62, 420.0).toDouble(),
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 20,
                            height: 250,
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()..scale(flap, 1.0),
                              child: CustomPaint(
                                painter: AngelWingsPainter(),
                                size: Size(visualWidth, 250),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 78,
                            child: _jewelRing(),
                          ),
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 20,
                            child: _ribbon(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _jewelRing() {
    final url = widget.avatarUrl.trim();
    return SizedBox(
      width: 178,
      height: 178,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 164,
            height: 164,
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(colors: [
                Color(0xFFFFD700), Color(0xFF00E5FF), Colors.white,
                Color(0xFF00B8D4), Color(0xFFFFD700),
              ]),
              boxShadow: [
                BoxShadow(color: Color(0xCC00BDEB), blurRadius: 38, spreadRadius: 8),
                BoxShadow(color: Color(0xAAFFD700), blurRadius: 30, spreadRadius: 4),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [
                  Colors.white, Color(0xFF70DFFF), Color(0xFF8B5B12),
                ]),
                border: Border.all(color: const Color(0xFFFFF4C2), width: 2),
              ),
              child: CircleAvatar(
                radius: 66,
                backgroundColor: const Color(0xFF172A46),
                backgroundImage: url.isEmpty ? null : CachedNetworkImageProvider(url, maxWidth: 200, maxHeight: 200),
                child: url.isEmpty
                    ? const Icon(Icons.person, color: Colors.white, size: 54)
                    : null,
              ),
            ),
          ),
          const Positioned(
            top: -12,
            child: Icon(Icons.workspace_premium, color: Color(0xFFFFE7A0), size: 40,
              shadows: [Shadow(color: Color(0xFFFFD700), blurRadius: 18)],
            ),
          ),
          Positioned(
            bottom: -7,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Colors.white, Color(0xFF00E5FF), Color(0xFF1266A5),
                  ]),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.white, width: 1.2),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFF00E5FF), blurRadius: 16, spreadRadius: 2),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ribbon() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: const LinearGradient(colors: [
        Color(0xFF7A180E), Color(0xFFD83B22), Color(0xFF7A180E),
      ]),
      border: Border.all(color: const Color(0xFFFFD76A), width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0xCCFFD700), blurRadius: 24, spreadRadius: 3),
        BoxShadow(color: Colors.black87, blurRadius: 14, offset: Offset(0, 6)),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '✨ ${widget.name} entered the room ✨',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFFFF5D5), fontSize: 15,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          widget.roleTag.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFFFE28A), fontSize: 11,
            letterSpacing: 1.1, fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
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
    required this.index, required this.seat, required this.onTap,
    required this.locked, required this.size, this.avatarUrl,
    this.nobleTier, this.frameId, this.selected = false,
  });
  final int index;
  final _PartySeat? seat;
  final VoidCallback onTap;
  final bool locked;
  final double size;
  final String? avatarUrl;
  final String? nobleTier;
  final String? frameId;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final occupied = seat != null;
    final avatarSize = size * .64;
    final validAvatar = avatarUrl != null && avatarUrl!.isNotEmpty;
    final photo = occupied
        ? (validAvatar
            ? CachedNetworkImage(imageUrl: avatarUrl!, fit: BoxFit.cover,
                memCacheWidth: 160, memCacheHeight: 160,
                errorWidget: (_, __, ___) => _avatarFallback(seat!.name))
            : _avatarFallback(seat!.name))
        : Icon(locked ? Icons.lock : Icons.workspace_premium,
            color: Colors.white54, size: size * .25);
    final avatarVisual = occupied && frameId != null
        ? ProfileFrameAvatar(frameId: frameId!, size: size, avatar: photo)
        : occupied && isNobleTier(nobleTier)
            ? NobleAnimatedAvatarFrame(tier: nobleTier!, size: size, avatar: photo)
            : Container(
            width: avatarSize, height: avatarSize,
            padding: EdgeInsets.all(size * .045),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: occupied ? const LinearGradient(colors: [
                Color(0xFFBDEEFF), Color(0xFF2365A9), Color(0xFFE4F7FF),
              ]) : null,
              color: occupied ? null : Colors.white.withOpacity(.12),
              border: Border.all(
                color: selected ? Colors.white : occupied
                    ? const Color(0xFF8EDBFF) : Colors.white24,
                width: selected ? 2 : 1,
              ),
              boxShadow: occupied ? const [
                BoxShadow(color: Color(0x8871CFFF), blurRadius: 13, spreadRadius: 2),
              ] : const [],
            ),
            child: ClipOval(child: photo),
          );
    return SizedBox(
      width: size + 10,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: size + 8, height: size,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              if (occupied) ...[
                Positioned(left: 0, child: Icon(Icons.air, size: size*.40, color: const Color(0xFF69BFFF))),
                Positioned(right: 0, child: Transform.flip(flipX: true,
                  child: Icon(Icons.air, size: size*.52, color: const Color(0xFF9ADFFF)))),
              ],
              avatarVisual,
              if (occupied) Positioned(right: 1, bottom: size*.10,
                child: Container(width: 12, height: 12,
                  decoration: BoxDecoration(
                    color: seat!.muted ? const Color(0xFFE5394F) : const Color(0xFF258A67),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF171522), width: 1),
                  ),
                  child: Icon(seat!.muted ? Icons.mic_off : Icons.mic,
                    color: Colors.white, size: 7))),
            ])),
          const SizedBox(height: 2),
          if (occupied)
            NobleEnhancedNameWidget(name: seat!.name, tier: nobleTier ?? 'none',
              style: const TextStyle(color: Colors.white, fontSize: 9,
                height: 1.05, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center)
          else const SizedBox(height: 9),
          if (occupied)
            const Text('★ 5', style: TextStyle(color: Color(0xFFFF496D),
              fontSize: 8, height: 1.05, fontWeight: FontWeight.w900))
          else const SizedBox(height: 7),
          const SizedBox(height: 3),
          Text('NO.${index + 1}', style: const TextStyle(color: Colors.white60,
            fontSize: 8.5, height: 1, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _avatarFallback(String name) => Container(
    color: const Color(0xFF49365F), alignment: Alignment.center,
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



class _RoomTreasureChest extends StatefulWidget {
  const _RoomTreasureChest({
    required this.currentExp,
    required this.targetExp,
    required this.readyAt,
    required this.onClaim,
  });
  final int currentExp, targetExp;
  final DateTime? readyAt;
  final VoidCallback onClaim;

  @override
  State<_RoomTreasureChest> createState() => _RoomTreasureChestState();
}

class _RoomTreasureChestState extends State<_RoomTreasureChest> {
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.readyAt != null) setState(() {});
    });
  }
  @override
  void didUpdateWidget(covariant _RoomTreasureChest oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.readyAt != widget.readyAt && mounted) setState(() {});
  }
  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final target = widget.targetExp <= 0 ? 5000 : widget.targetExp;
    final progress = (widget.currentExp / target).clamp(0.0, 1.0);
    final seconds = widget.readyAt == null
        ? null : widget.readyAt!.difference(DateTime.now()).inSeconds.clamp(0, 10);
    final ready = widget.readyAt != null && seconds == 0;
    return RepaintBoundary(child: Material(
      color: Colors.transparent,
      child: SizedBox(width: 72, child: Padding(
        padding: const EdgeInsets.all(7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          InkWell(
            onTap: ready ? widget.onClaim : null,
            customBorder: const CircleBorder(),
            child: Container(
              width: 42, height: 42, alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFD36B).withOpacity(.13),
                border: Border.all(color: const Color(0xFFFFD36B).withOpacity(.55)),
              ),
              child: Text(ready ? '🎁' : '🧰', style: const TextStyle(fontSize: 27)),
            ),
          ),
          Text(ready ? 'CLAIM' : seconds != null ? 'Ready in ${seconds}s' : 'TREASURE',
            style: const TextStyle(color: Color(0xFFFFD36B), fontSize: 8, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(
            value: progress, minHeight: 5, backgroundColor: Colors.white12, color: const Color(0xFFFFC857))),
          const SizedBox(height: 2),
          Text('${widget.currentExp} / $target', style: const TextStyle(color: Colors.white70, fontSize: 7)),
        ]),
      )),
    ));
  }
}
