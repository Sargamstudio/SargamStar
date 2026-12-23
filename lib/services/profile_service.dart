import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads and writes the signed-in singer's public profile.
class ProfileService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<String?> loadDisplayName() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final profile = await _client
        .from('profiles')
        .select('display_name')
        .eq('id', user.id)
        .maybeSingle();

    final displayName = profile?['display_name'] as String?;
    if (displayName != null && displayName.trim().isNotEmpty) {
      return displayName.trim();
    }

    final singerProfile = await _client
        .from('singer_profiles')
        .select('display_name')
        .eq('user_id', user.id)
        .maybeSingle();

    final singerName = singerProfile?['display_name'] as String?;
    return singerName?.trim().isNotEmpty == true ? singerName!.trim() : null;
  }

  Future<Map<String, int>> loadAccountStats() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final profileStars = await _client.from('profiles').select('user_stars').eq('id', user.id).maybeSingle();
    final wallet = await _client.from('wallets').select('coin_balance')
        .eq('user_id', user.id).maybeSingle();
    final giftWallet = await _client.from('singer_gift_wallets')
        .select('diamond_balance').eq('user_id', user.id).maybeSingle();
    final followers = await _client.from('singer_follows')
        .select('follower_id').eq('following_id', user.id);
    final following = await _client.from('singer_follows')
        .select('following_id').eq('follower_id', user.id);
    final followerIds = followers.map((r) => r['follower_id'] as String).toSet();
    final followingIds = following.map((r) => r['following_id'] as String).toSet();
    final mutualFriends = followerIds.intersection(followingIds).length;
    final received = await _client.from('gift_transactions')
        .select('gift_star_value').eq('recipient_id', user.id);
    final spent = await _client.from('gift_transactions')
        .select('coin_cost').eq('sender_id', user.id);
    final giftValue = received.fold<int>(0, (sum, row) {
      return sum + ((row['gift_star_value'] as num?)?.toInt() ?? 0);
    });
    final coinsSpent = spent.fold<int>(
        0, (sum, row) => sum + ((row['coin_cost'] as num?)?.toInt() ?? 0));
    return {
      'coins': (wallet?['coin_balance'] as num?)?.toInt() ?? 0,
      'diamonds': (giftWallet?['diamond_balance'] as num?)?.toInt() ?? 0,
      'followers': followers.length,
      'following': following.length,
      'friends': mutualFriends,
      'gift_value': giftValue,
      'user_stars': (profileStars?['user_stars'] as num?)?.toInt() ?? giftValue,
      'coins_spent': coinsSpent,
    };
  }

  Future<void> saveDisplayName(String displayName) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');

    final cleanName = displayName.trim();
    if (cleanName.length < 2 || cleanName.length > 60) {
      throw const FormatException('Name must be between 2 and 60 characters.');
    }

    final existing = await _client
        .from('profiles')
        .select('username')
        .eq('id', user.id)
        .maybeSingle();

    final existingUsername = existing?['username'] as String?;
    final base = cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final username = existingUsername?.trim().isNotEmpty == true
        ? existingUsername!.trim()
        : '${base.isEmpty ? 'singer' : base}_${user.id.substring(0, 6)}';

    await _client.from('profiles').upsert({
      'id': user.id,
      'display_name': cleanName,
      'username': username,
    }, onConflict: 'id');

    await _client.from('singer_profiles').upsert({
      'user_id': user.id,
      'display_name': cleanName,
      'username': username,
    }, onConflict: 'user_id');
  }

  Future<Map<String, int>> loadProgress() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final row = await _client.from('singer_progress').select('level,exp,total_exp')
        .eq('user_id', user.id).maybeSingle();
    final checkinState = await _client.rpc('get_daily_checkin_state');
    final today = checkinState is Map && checkinState['today_ist'] != null
        ? checkinState['today_ist'].toString()
        : DateTime.now().toIso8601String().substring(0, 10);
    final tasks = await _client.from('daily_task_completions')
        .select('task_key').eq('user_id', user.id).eq('task_day', today);
    final completed = tasks.map((r) => r['task_key'] as String).toSet();
    return {
      'level': (row?['level'] as num?)?.toInt() ?? 1,
      'exp': (row?['exp'] as num?)?.toInt() ?? 0,
      'total_exp': (row?['total_exp'] as num?)?.toInt() ?? 0,
      'checkin': (completed.contains('checkin') || (checkinState is Map && checkinState['checked_in_today'] == true)) ? 1 : 0,
      'record_count': completed.where((k) => k.startsWith('song_publish_')).length,
      'share_count': completed.where((k) => k.startsWith('share_')).length,
      'party_exp': completed.where((k) => k.startsWith('party_minute_')).length * 10,
    };
  }

  Future<Map<String, int>> completeDailyTask(String task) async {
    if (!['checkin', 'record', 'share'].contains(task)) {
      throw const FormatException('This task is not available yet.');
    }
    await _client.rpc('complete_daily_singer_task', params: {'p_task': task});
    return loadProgress();
  }

  Future<List<Map<String, dynamic>>> loadLevelRewardClaims() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final rows = await _client.from('singer_level_reward_claims')
        .select('milestone_level,reward_key,claimed_at')
        .eq('user_id', user.id);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> claimLevelReward(int milestoneLevel) async {
    final result = await _client.rpc('claim_singer_level_reward',
        params: {'p_level': milestoneLevel});
    if (result is! Map) throw StateError('Reward claim could not be confirmed.');
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>?> loadProfileDetails() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final row = await _client.from('profiles')
        .select('sid,display_name,bio,gender,age,avatar_url,cover_url,vip_level,vip_expires_at,cover_preset_index,interest_tags,active_entry_effect,equipped_noble_tier,equipped_profile_frame_id,is_developer,is_official,has_trending_song,is_top_spender')
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) return null;
    final level = (row['vip_level'] as num?)?.toInt() ?? 0;
    final expiryRaw = row['vip_expires_at'];
    final expiry = expiryRaw is String ? DateTime.tryParse(expiryRaw) : null;
    if (level > 0 && expiry != null && DateTime.now().isAfter(expiry)) {
      // VIP expiry is derived at read time. Client sessions must never write
      // privileged membership columns; the server remains the source of truth.
      row['vip_level'] = 0;
    }
    return row;
  }

  Future<void> saveProfileDetails({
    required String displayName,
    required String bio,
    required String gender,
    required int? age,
    int? coverPresetIndex,
    List<String>? interestTags,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final cleanName = displayName.trim();
    if (cleanName.length < 2 || cleanName.length > 60) {
      throw const FormatException('Name must be between 2 and 60 characters.');
    }
    if (bio.length > 160) throw const FormatException('Bio is too long.');
    if (age != null && (age < 13 || age > 100)) {
      throw const FormatException('Age must be between 13 and 100.');
    }
    await _client.from('profiles').upsert({
      'id': user.id,
      'display_name': cleanName,
      'bio': bio.trim(),
      'gender': gender,
      'age': age,
      if (coverPresetIndex != null) 'cover_preset_index': coverPresetIndex,
      if (interestTags != null) 'interest_tags': interestTags,
    }, onConflict: 'id');
    await saveDisplayName(cleanName);
    final confirmed = await _client.from('profiles').select('display_name').eq('id', user.id).single();
    if ((confirmed['display_name'] as String?) != cleanName) throw StateError('Profile save could not be confirmed.');
  }



  Future<void> saveProfilePreferences({int? coverPresetIndex, List<String>? interestTags}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    if (coverPresetIndex == null && interestTags == null) return;
    if (coverPresetIndex != null && (coverPresetIndex < 0 || coverPresetIndex > 3)) {
      throw const FormatException('Invalid cover preset.');
    }
    if (interestTags != null && interestTags.length > 20) {
      throw const FormatException('You can save up to 20 interest tags.');
    }
    await _client.from('profiles').update({
      if (coverPresetIndex != null) 'cover_preset_index': coverPresetIndex,
      if (interestTags != null) 'interest_tags': interestTags,
    }).eq('id', user.id);
    final confirmed = await _client.from('profiles').select('cover_preset_index,interest_tags').eq('id', user.id).single();
    if (coverPresetIndex != null && (confirmed['cover_preset_index'] as num?)?.toInt() != coverPresetIndex) {
      throw StateError('Cover preset save could not be confirmed.');
    }
    if (interestTags != null && (confirmed['interest_tags'] as List?)?.length != interestTags.length) {
      throw StateError('Interest tags save could not be confirmed.');
    }
  }

  Future<void> sendFriendRequestBySid(String targetSid) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    if (targetSid.length != 16 || !targetSid.split('').every((char) => char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57)) {
      throw const FormatException('Enter a valid 16-digit SID.');
    }
    final target = await _client.from('profiles').select('id')
        .eq('sid', targetSid).maybeSingle();
    if (target == null) throw StateError('No account found with this SID.');
    final recipientId = target['id'] as String;
    if (recipientId == user.id) throw StateError('You cannot add yourself.');
    final existing = await _client.from('friend_requests')
        .select('id,status').eq('sender_id', user.id)
        .eq('recipient_id', recipientId).maybeSingle();
    if (existing != null) {
      final status = existing['status'] as String? ?? 'pending';
      if (status == 'pending') throw StateError('Friend request already sent.');
      throw StateError('A previous friend request already exists.');
    }
    await _client.from('friend_requests').insert({
      'sender_id': user.id,
      'recipient_id': recipientId,
      'status': 'pending',
    });
  }

  Future<Map<String, dynamic>> exchangeDiamondsForCoins() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final result = await _client.rpc('exchange_diamonds_for_coins');
    if (result is! Map) throw StateError('Wallet exchange could not be confirmed.');
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> loadGiftIncomeHistory() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final rows = await _client.from('gift_transactions')
        .select('gift_code,coin_cost,diamonds_earned,created_at,sender_id,room_id')
        .eq('recipient_id', user.id)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }
}
