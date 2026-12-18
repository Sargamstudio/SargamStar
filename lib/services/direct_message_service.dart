import 'package:supabase_flutter/supabase_flutter.dart';

class DirectMessageService {
  final SupabaseClient _client = Supabase.instance.client;
  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in again.');
    return id;
  }

  Future<List<Map<String, dynamic>>> loadConversations() async {
    final rows = await _client.from('direct_messages').select()
        .or('sender_id.eq.$_uid,recipient_id.eq.$_uid')
        .order('created_at', ascending: false);
    final otherIds = <String>{};
    for (final row in rows) {
      otherIds.add(row['sender_id'] == _uid ? row['recipient_id'] as String : row['sender_id'] as String);
    }
    final profiles = otherIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client.from('profiles').select('id,display_name,username,avatar_url,vip_level,has_active_avatar_frame,last_seen_at').inFilter('id', otherIds.toList());
    final profileMap = {for (final p in profiles) p['id'] as String: p};
    final grouped = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final other = row['sender_id'] == _uid ? row['recipient_id'] as String : row['sender_id'] as String;
      final profile = profileMap[other];
      final name = profile?['display_name'] as String? ?? profile?['username'] as String? ?? 'Sargam Singer';
      final created = DateTime.parse(row['created_at'] as String).toLocal();
      final lastSeen = DateTime.tryParse(profile?['last_seen_at']?.toString() ?? '')?.toUtc();
      final online = lastSeen != null && lastSeen.isAfter(DateTime.now().toUtc().subtract(const Duration(seconds: 90)));
      final time = '${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
      final unread = row['recipient_id'] == _uid && row['read_at'] == null;
      final existing = grouped[other];
      if (existing == null) {
        grouped[other] = {'user_id': other, 'name': name, 'avatar_url': profile?['avatar_url'] as String?, 'vip_level': (profile?['vip_level'] as num?)?.toInt() ?? 0, 'has_active_avatar_frame': profile?['has_active_avatar_frame'] == true, 'last': row['body'] as String, 'time': time, 'unread': unread ? 1 : 0, 'online': online};
      } else if (unread) {
        existing['unread'] = (existing['unread'] as int) + 1;
      }
    }
    return grouped.values.toList();
  }

  Future<List<Map<String, dynamic>>> loadMessages(String otherUserId) async {
    final rows = await _client.from('direct_messages').select()
        .or('and(sender_id.eq.$_uid,recipient_id.eq.$otherUserId),and(sender_id.eq.$otherUserId,recipient_id.eq.$_uid)')
        .order('created_at', ascending: true);
    final unreadIds = rows.where((r) => r['recipient_id'] == _uid && r['read_at'] == null)
        .map((r) => r['id'] as String).toList();
    if (unreadIds.isNotEmpty) {
      await _client.from('direct_messages').update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .inFilter('id', unreadIds);
    }
    return rows.map((r) => <String, dynamic>{...r, 'mine': r['sender_id'] == _uid}).toList();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String otherUserId) {
    return _client.from('direct_messages').stream(primaryKey: ['id']).map((rows) {
      final conversation = rows.where((r) =>
        (r['sender_id'] == _uid && r['recipient_id'] == otherUserId) ||
        (r['sender_id'] == otherUserId && r['recipient_id'] == _uid)).toList();
      conversation.sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
      return conversation.map((r) => <String, dynamic>{...r, 'mine': r['sender_id'] == _uid}).toList();
    });
  }

  Future<void> sendMessage(String otherUserId, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 2000) {
      throw const FormatException('Message must be 1–2000 characters.');
    }
    final blocked = await _client.from('user_blocks').select('blocker_id')
        .or('and(blocker_id.eq.$_uid,blocked_id.eq.$otherUserId),and(blocker_id.eq.$otherUserId,blocked_id.eq.$_uid)')
        .limit(1);
    if (blocked.isNotEmpty) throw StateError('Messaging is unavailable because one user has blocked the other.');
    await _client.from('direct_messages').insert({
      'sender_id': _uid,
      'recipient_id': otherUserId,
      'body': clean,
    });
  }
}
