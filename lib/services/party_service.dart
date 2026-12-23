import 'package:supabase_flutter/supabase_flutter.dart';
import 'auto_lyrics_sync_service.dart';
import 'song_catalog_service.dart';

class PartyService {
  final SupabaseClient _client = Supabase.instance.client;
  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in again.');
    return id;
  }

  static int capacityForLevel(int level) {
    if (level <= 1) return 26;
    // Only the level-1 limit has been confirmed for this app version.
    return 26;
  }

  Future<List<Map<String, dynamic>>> loadOpenRooms() async {
    final rooms = await _client.from('party_rooms').select()
        .eq('status', 'open').order('created_at', ascending: false);
    if (rooms.isEmpty) return <Map<String, dynamic>>[];
    final ids = rooms.map((r) => r['id'] as String).toList();
    final cutoff = DateTime.now().toUtc().subtract(const Duration(seconds: 90)).toIso8601String();
    final members = await _client.from('party_room_members').select('room_id')
        .inFilter('room_id', ids).gte('last_seen_at', cutoff);
    final counts = <String, int>{};
    for (final member in members) {
      final id = member['room_id'] as String;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return rooms.map((r) => <String, dynamic>{...r, 'online_count': counts[r['id']] ?? 0}).toList();
  }

  Future<Map<String, dynamic>> createRoom(String name, {int roomLevel = 1, bool followersOnly = false}) async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 32) throw const FormatException('Room name must be 1–32 characters.');
    final capacity = capacityForLevel(roomLevel);
    final row = await _client.from('party_rooms').insert({
      'host_id': _uid,
      'room_name': clean,
      'room_level': roomLevel,
      'max_members': capacity,
      'join_policy': followersOnly ? 'following' : 'anyone',
    }).select().single();
    // The room screen performs the guarded join so hosts must confirm/pay too.
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> joinRoom(String roomId, {bool activateRoomGuard = false, String hostUserId = ''}) async {
    // The server verifies the official Developer SID and charges Room Guard atomically.
    final response = await _client.rpc('join_party_room', params: {
      'p_room_id': roomId,
      'p_activate_room_guard': activateRoomGuard,
    });
    // The server-side join RPC creates membership atomically. Presence
    // cleanup is handled by the database heartbeat RPC, so no service-role
    // Edge Function is needed here.
    // The room card already contains the authoritative host ID, so avoid an
    // extra round-trip just to discover whether this user owns the room.
    // Seat 0 is the virtual Owner seat; guest seats are numbered 1–8.
    // Remove any legacy Owner row that used to occupy guest seat 1.
    if (hostUserId == _uid) {
      await _client.rpc('leave_party_room_seat', params: {'p_room_id': roomId});
    }
    await touchRoomPresence(roomId);
    return Map<String, dynamic>.from(response as Map);
  }

  Future<void> touchRoomPresence(String roomId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _client.from('party_room_members').update({'last_seen_at': now})
        .eq('room_id', roomId).eq('user_id', _uid);
    await _client.from('party_room_seats').update({'last_seen_at': now})
        .eq('room_id', roomId).eq('user_id', _uid);
    try {
      await _client.rpc('cleanup_party_room_presence', params: {'p_room_id': roomId});
    } catch (_) {
      // A temporary cleanup failure must not interrupt the member heartbeat.
    }
  }

  Future<Set<String>> loadFollowingIds() async {
    final rows = await _client.from('singer_follows').select('following_id')
        .eq('follower_id', _uid);
    return rows.map((row) => row['following_id'] as String).toSet();
  }

  Stream<List<Map<String, dynamic>>> watchRoomMembers(String roomId) {
    return _client.from('party_room_members').stream(primaryKey: ['room_id', 'user_id'])
        .eq('room_id', roomId)
        .map((rows) {
          final cutoff = DateTime.now().toUtc().subtract(const Duration(seconds: 90));
          return rows.where((row) {
            final seen = DateTime.tryParse(row['last_seen_at']?.toString() ?? '');
            return seen != null && !seen.isBefore(cutoff);
          }).map((row) => Map<String, dynamic>.from(row)).toList();
        });
  }

  Future<List<Map<String, dynamic>>> loadSeats(String roomId) async {
    final rows = await _client.from('party_room_seats').select()
        .eq('room_id', roomId).order('seat_number');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchSeats(String roomId) {
    return _client.from('party_room_seats').stream(primaryKey: ['room_id','seat_number'])
        .eq('room_id', roomId).order('seat_number')
        .map((rows) => rows.map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<void> joinSeat(String roomId, int seatNumber) async {
    await _client.rpc('take_party_room_seat', params: {
      'p_room_id': roomId,
      'p_seat_number': seatNumber,
    });
  }

  Future<Set<int>> loadSeatLocks(String roomId) async {
    final rows = await _client.from('party_room_seat_locks')
        .select('seat_number').eq('room_id', roomId).eq('is_locked', true);
    return rows.map((row) => (row['seat_number'] as num).toInt()).toSet();
  }

  Stream<List<Map<String, dynamic>>> watchSeatLocks(String roomId) {
    return _client.from('party_room_seat_locks')
        .stream(primaryKey: ['room_id', 'seat_number'])
        .eq('room_id', roomId)
        .map((rows) => rows.map((row) => Map<String, dynamic>.from(row)).toList());
  }

  Future<void> setSeatLocked(String roomId, int seatNumber, bool locked) async {
    await _client.rpc('set_party_room_seat_lock', params: {
      'p_room_id': roomId, 'p_seat_number': seatNumber, 'p_locked': locked,
    });
  }

  Future<void> setRoomLocked(String roomId, bool locked) async {
    await _client.rpc('set_party_room_lock', params: {
      'p_room_id': roomId, 'p_locked': locked,
    });
  }

  Future<void> setSeatMuted(String roomId, bool muted) async {
    await _client.rpc('set_party_room_seat_muted', params: {
      'p_room_id': roomId, 'p_muted': muted,
    });
  }

  Future<void> leaveSeat(String roomId) async {
    await _client.rpc('leave_party_room_seat', params: {'p_room_id': roomId});
  }

  Future<void> leaveRoom(String roomId) async {
    await leaveSeat(roomId);
    await _client.from('party_room_members').delete()
        .eq('room_id', roomId).eq('user_id', _uid);
  }

  Future<List<Map<String, dynamic>>> loadMessages(String roomId) async {
    final rows = await _client.from('party_room_messages').select()
        .eq('room_id', roomId).order('created_at', ascending: false).limit(30);
    return rows.reversed.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String roomId) {
    return _client.from('party_room_messages').stream(primaryKey: ['id'])
        .eq('room_id', roomId).order('created_at')
        .map((rows) => rows.skip(rows.length > 30 ? rows.length - 30 : 0)
            .map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<List<Map<String, dynamic>>> loadSongQueue(String roomId) async {
    final rows = await _client.from('party_room_songs').select()
        .eq('room_id', roomId).eq('status', 'queued')
        .order('created_at', ascending: true).limit(50);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchSongQueue(String roomId) {
    return _client.from('party_room_songs').stream(primaryKey: ['id'])
        .eq('room_id', roomId).order('created_at')
        .map((rows) => rows.where((r) => r['status'] == 'queued')
            .map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<void> requestCatalogSong(
    String roomId,
    String requesterName,
    SongCatalogItem song, {
    bool startPlayback = false,
    String singingMode = 'solo',
  }) async {
    final cleanName = requesterName.trim().isEmpty ? 'Singer' : requesterName.trim();
    final rawLyrics = (song.lyrics ?? song.lyricsLrc ?? '').trim();
    final syncedLrc = (song.autoSyncedLrc ?? '').trim().isNotEmpty
        ? song.autoSyncedLrc!.trim()
        : AutoLyricsSyncService().generateLrc(rawLyrics, Duration(seconds: song.durationSeconds));
    await _client.from('party_room_songs').insert({
      'room_id': roomId,
      'requested_by': _uid,
      'requester_name': cleanName,
      'title': song.title,
      'song_id': song.id,
      'artist_name': song.artistName,
      'language': song.language,
      'audio_path': song.audioPath,
      'lyrics': rawLyrics.isEmpty ? null : rawLyrics,
      'lyrics_lrc': syncedLrc.isEmpty ? (song.lyricsLrc ?? rawLyrics) : syncedLrc,
      'auto_synced_lrc': syncedLrc.isEmpty ? null : syncedLrc,
      'cover_path': song.coverPath,
      'duration_seconds': song.durationSeconds,
      'singing_mode': singingMode == 'collab' ? 'collab' : 'solo',
      if (startPlayback) 'playback_started_at': DateTime.now().toUtc().add(const Duration(seconds: 5)).toIso8601String(),
      'status': 'queued',
    });
  }

  Future<void> requestSong(String roomId, String requesterName, String title) async {
    final clean = title.trim();
    if (clean.isEmpty || clean.length > 120) {
      throw const FormatException('Song title must be 1–120 characters.');
    }
    await _client.from('party_room_songs').insert({
      'room_id': roomId,
      'requested_by': _uid,
      'requester_name': requesterName.trim().isEmpty ? 'Singer' : requesterName.trim(),
      'title': clean,
      'status': 'queued',
    });
  }

  Future<void> finishQueuedSong(String roomId, String songId) async {
    await _client.from('party_room_songs')
        .update({'status': 'completed'})
        .eq('room_id', roomId)
        .eq('id', songId);
  }

  Future<void> cutQueuedSong(String roomId, String songId) async {
    await _client.from('party_room_songs')
        .delete()
        .eq('room_id', roomId)
        .eq('id', songId);
  }

  Future<void> sendMessage(String roomId, String authorName, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 500) throw const FormatException('Message must be 1–500 characters.');
    await _client.from('party_room_messages').insert({
      'room_id': roomId,
      'user_id': _uid,
      'author_name': authorName.trim().isEmpty ? 'Singer' : authorName.trim(),
      'body': clean,
    });
  }

  Future<Map<String, dynamic>> loadRoomSettings(String roomId) async {
    final row = await _client.from('party_rooms')
        .select('room_name,room_background_theme,room_background_url')
        .eq('id', roomId).single();
    return Map<String, dynamic>.from(row);
  }

  Stream<List<Map<String, dynamic>>> watchRoomSettings(String roomId) {
    return _client.from('party_rooms').stream(primaryKey: ['id'])
        .eq('id', roomId)
        .map((rows) => rows.map((row) => Map<String, dynamic>.from(row)).toList());
  }

  Future<void> updateRoomSettings(
    String roomId, {
    String? roomName,
    String? backgroundTheme,
    String? backgroundUrl,
  }) async {
    final result = await _client.rpc('update_party_room_settings', params: {
      'p_room_id': roomId,
      if (roomName != null) 'p_room_name': roomName,
      if (backgroundTheme != null) 'p_background_theme': backgroundTheme,
      if (backgroundUrl != null) 'p_background_url': backgroundUrl,
    });
    if (result is! Map || result['success'] != true) {
      throw StateError('Room settings save could not be confirmed.');
    }
    final saved = await _client.from('party_rooms')
        .select('room_name,room_background_theme,room_background_url')
        .eq('id', roomId).single();
    if (roomName != null && saved['room_name'] != roomName.trim()) {
      throw StateError('Room name did not persist in the database.');
    }
    if (backgroundTheme != null && saved['room_background_theme'] != backgroundTheme) {
      throw StateError('Room background did not persist in the database.');
    }
  }

  Future<List<Map<String, dynamic>>> loadRoomMembers(String roomId) async {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(seconds: 90)).toIso8601String();
    final rows = await _client.from('party_room_members')
        .select('user_id,member_role,is_muted,joined_at,last_seen_at')
        .eq('room_id', roomId).gte('last_seen_at', cutoff).order('joined_at');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<Map<String, dynamic>> loadPublicProfile(String userId) async {
    final row = await _client.from('profiles')
        .select('id,display_name,username,avatar_url,sid,gender,age,bio,user_stars,has_active_room_level_frame,room_frame_url,vip_level,vip_expires_at,active_entry_effect,equipped_noble_tier,equipped_profile_frame_id,is_developer,is_official,has_trending_song,is_top_spender')
        .eq('id', userId).maybeSingle();
    return row == null ? <String, dynamic>{'id': userId} : Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> loadMiniProfile(String userId) async {
    final profile = await loadPublicProfile(userId);
    final giftWallet = await _client.from('singer_gift_wallets')
        .select('diamond_balance').eq('user_id', userId).maybeSingle();
    final progress = await _client.from('singer_progress')
        .select('level').eq('user_id', userId).maybeSingle();
    final followers = await _client.from('singer_follows')
        .select('follower_id')
        .eq('following_id', userId);
    final following = await _client.from('singer_follows')
        .select('following_id')
        .eq('follower_id', userId);
    final familyMember = await _client.from('family_members')
        .select('family_id').eq('user_id', userId).maybeSingle();
    Map<String, dynamic>? family;
    if (familyMember != null) {
      final familyRow = await _client.from('families')
          .select('name,tag,crest_url').eq('id', familyMember['family_id']).maybeSingle();
      if (familyRow != null) family = Map<String, dynamic>.from(familyRow);
    }
    final me = _client.auth.currentUser?.id;
    var isFollowing = false;
    if (me != null && me != userId) {
      final relation = await _client.from('singer_follows')
          .select('follower_id').eq('follower_id', me).eq('following_id', userId).maybeSingle();
      isFollowing = relation != null;
    }
    return <String, dynamic>{
      ...profile,
      'diamond_balance': (giftWallet?['diamond_balance'] as num?)?.toInt() ?? 0,
      'account_level': (progress?['level'] as num?)?.toInt() ?? 1,
      'followers_count': followers.length,
      'following_count': following.length,
      'family': family,
      'is_following': isFollowing,
    };
  }

  Future<void> reportRoomUser(String userId, String reason, {String? details}) async {
    await _client.from('content_reports').insert({
      'reporter_id': _uid,
      'reported_user_id': userId,
      'reason': reason,
      'details': details,
      'status': 'pending',
    });
  }

  Future<void> followUser(String userId) async {
    await _client.from('singer_follows').upsert({
      'follower_id': _uid,
      'following_id': userId,
    }, onConflict: 'follower_id,following_id', ignoreDuplicates: true);
  }

  Future<void> unfollowUser(String userId) async {
    await _client.from('singer_follows').delete()
        .eq('follower_id', _uid).eq('following_id', userId);
  }

  Future<void> setRoomMemberApproved(String roomId, String targetUserId, bool approved) async {
    await _client.rpc('set_party_room_member_approval', params: {
      'p_room_id': roomId,
      'p_target_user_id': targetUserId,
      'p_approved': approved,
    });
  }

  Future<void> manageRoomMember(String roomId, String targetUserId, String action) async {
    await _client.rpc('manage_party_room_member', params: {
      'p_room_id': roomId,
      'p_target_user_id': targetUserId,
      'p_action': action,
    });
  }

  Future<void> banRoomMember(String roomId, String targetUserId) async {
    await _client.rpc('ban_party_room_member', params: {
      'p_room_id': roomId,
      'p_target_user_id': targetUserId,
    });
  }

  Future<void> sendDirectMessage(String recipientId, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 2000) {
      throw const FormatException('Message must be 1–2000 characters.');
    }
    await _client.from('direct_messages').insert({
      'sender_id': _uid,
      'recipient_id': recipientId,
      'body': clean,
    });
  }

  Future<Map<String, dynamic>> sendVirtualGift(
      String roomId, String recipientId, String giftCode) async {
    final response = await _client.functions.invoke('send-virtual-gift', body: {
      'room_id': roomId,
      'recipient_id': recipientId,
      'gift_code': giftCode,
    });
    if (response.status != 200) {
      final data = response.data;
      throw StateError(data is Map
          ? (data['error']?.toString() ?? 'Gift could not be sent.')
          : 'Gift could not be sent.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> loadRoomGiftRanking(String roomId) async {
    final rows = await _client.rpc('get_party_room_gift_ranking', params: {
      'p_room_id': roomId,
    });
    return (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<Map<String, int>> loadRoomStats(String roomId) async {
    final row = await _client.from('party_rooms').select('room_level,room_points')
        .eq('id', roomId).single();
    final points = (row['room_points'] as num?)?.toInt() ?? 0;
    return {
      'level': (row['room_level'] as num?)?.toInt() ?? 1,
      'points': points % 1000,
      'total_points': points,
    };
  }

  Future<Set<String>> loadRoomEventIds(String roomId) async {
    final rows = await _client.from('party_room_events').select('id')
        .eq('room_id', roomId);
    return rows.map((row) => row['id'].toString()).toSet();
  }

  Stream<List<Map<String, dynamic>>> watchRoomEvents(String roomId) {
    return _client.from('party_room_events').stream(primaryKey: ['id'])
      .eq('room_id', roomId).order('created_at')
      .map((rows) => rows.map((r) => Map<String, dynamic>.from(r)).toList());
  }

  /// Recent gifts from every open party room, visible to signed-in users.
  /// The database policy limits this feed to the last 30 minutes.
  Stream<List<Map<String, dynamic>>> watchGlobalGiftFeed() {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(minutes: 30)).toIso8601String();
    return _client.from('party_gift_feed').stream(primaryKey: ['id'])
      .gte('created_at', cutoff)
      .order('created_at', ascending: false)
      .map((rows) => rows.map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<Map<String, dynamic>?> loadOpenRoomForGift(String roomId) async {
    final row = await _client.from('party_rooms')
      .select('id,room_code,room_name,host_id,status,room_level,room_language,room_photo_url,room_background_url,room_mode')
      .eq('id', roomId).eq('status', 'open').maybeSingle();
    if (row == null) return null;
    return Map<String, dynamic>.from(row);
  }

  Future<void> postRoomEvent(String roomId, String eventType, Map<String, dynamic> payload) async {
    await _client.from('party_room_events').insert({
      'room_id': roomId, 'user_id': _uid, 'event_type': eventType, 'payload': payload,
    });
  }

  Stream<List<Map<String, dynamic>>> watchMicRequests(String roomId) {
    return _client.from('party_room_hand_requests').stream(primaryKey: ['id'])
      .eq('room_id', roomId)
      .map((rows) => rows.where((r) => r['status'] == 'pending')
        .map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<void> requestMic(String roomId) async {
    await _client.rpc('request_party_room_mic', params: {'p_room_id': roomId});
  }

  Future<void> resolveMicRequest(String requestId, bool accept) async {
    await _client.rpc('resolve_party_room_mic_request', params: {
      'p_request_id': requestId, 'p_accept': accept,
    });
  }

  Future<Map<String, dynamic>> roomToolAction(String roomId, String action) async {
    final result = await _client.rpc('party_room_tool_action', params: {
      'p_room_id': roomId, 'p_action': action,
    });
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> changeRoomMode(String roomId, String mode) async {
    await _client.rpc('change_party_room_mode', params: {
      'p_room_id': roomId, 'p_room_mode': mode,
    });
  }

  Future<Map<String, dynamic>> loadRoomControlState(String roomId) async {
    final row = await _client.from('party_rooms').select('room_mode,seats_locked,room_locked,room_announcement,room_level,room_points,room_total_stars')
      .eq('id', roomId).single();
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> loadWallet() async {
    final row = await _client.from('wallets').select('coin_balance').eq('user_id', _uid).maybeSingle();
    return {'coin_balance': (row?['coin_balance'] as num?)?.toInt() ?? 0};
  }

  Future<String?> loadRoomStaffRole() async {
    final role = await _client.rpc('get_party_room_staff_role');
    return role as String?;
  }

  Future<void> publishRoomAnnouncement(String roomId, String announcement) async {
    final clean = announcement.trim();
    if (clean.isEmpty || clean.length > 180) {
      throw const FormatException('Announcement must be 1–180 characters.');
    }
    await _client.rpc('update_party_room_announcement', params: {
      'p_room_id': roomId, 'p_announcement': clean,
    });
    final saved = await _client.from('party_rooms')
        .select('room_announcement').eq('id', roomId).single();
    if ((saved['room_announcement'] as String? ?? '') != clean) {
      throw StateError('Room announcement did not persist in the database.');
    }
  }

  Future<String> loadRoomAnnouncement(String roomId) async {
    final row = await _client.from('party_rooms').select('room_announcement')
      .eq('id', roomId).single();
    return row['room_announcement'] as String? ?? '';
  }

  Future<Map<String, dynamic>> loadTreasureChest(String roomId) async {
    final row = await _client.from('party_room_treasure_chests')
        .select('room_id,current_exp,target_exp,ready_at')
        .eq('room_id', roomId).maybeSingle();
    return row == null ? <String,dynamic>{'current_exp':0,'target_exp':5000,'ready_at':null} : Map<String,dynamic>.from(row);
  }

  Stream<List<Map<String, dynamic>>> watchTreasureChest(String roomId) {
    return _client.from('party_room_treasure_chests').stream(primaryKey:['room_id'])
        .eq('room_id',roomId)
        .map((rows)=>rows.map((r)=>Map<String,dynamic>.from(r)).toList());
  }

  Future<Map<String,dynamic>> claimTreasureChest(String roomId) async {
    final result=await _client.rpc('claim_party_room_treasure',params:{'p_room_id':roomId});
    return Map<String,dynamic>.from(result as Map);
  }

}
