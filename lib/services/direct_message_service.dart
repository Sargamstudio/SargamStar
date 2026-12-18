import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

class DirectMessageService {
  final SupabaseClient _client = Supabase.instance.client;
  static const _mediaBucket = 'direct-message-media';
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
      final type = row['message_type']?.toString() ?? 'text';
      final preview = type == 'image' ? '📷 Photo' : type == 'video' ? '🎥 Video' : type == 'gift' ? '🎁 Gift' : (row['body'] as String? ?? '');
      final existing = grouped[other];
      if (existing == null) {
        grouped[other] = {'user_id': other, 'name': name, 'avatar_url': profile?['avatar_url'] as String?, 'vip_level': (profile?['vip_level'] as num?)?.toInt() ?? 0, 'has_active_avatar_frame': profile?['has_active_avatar_frame'] == true, 'last': preview, 'time': time, 'unread': unread ? 1 : 0, 'online': online};
      } else if (unread) {
        existing['unread'] = (existing['unread'] as int) + 1;
      }
    }
    return grouped.values.toList();
  }

  Future<List<Map<String, dynamic>>> _withSignedMedia(List<Map<String, dynamic>> rows) async {
    return Future.wait(rows.map((row) async {
      final copy = Map<String, dynamic>.from(row);
      final path = copy['media_path']?.toString();
      if (path != null && path.isNotEmpty) {
        try {
          copy['media_url'] = await _client.storage.from(_mediaBucket).createSignedUrl(path, 3600);
        } catch (_) {
          copy['media_url'] = null;
        }
      }
      return copy;
    }));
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
    final mapped = rows.map((r) => <String, dynamic>{...r, 'mine': r['sender_id'] == _uid}).toList();
    return _withSignedMedia(mapped);
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String otherUserId) {
    return _client.from('direct_messages').stream(primaryKey: ['id']).asyncMap((rows) async {
      final conversation = rows.where((r) =>
        (r['sender_id'] == _uid && r['recipient_id'] == otherUserId) ||
        (r['sender_id'] == otherUserId && r['recipient_id'] == _uid)).toList();
      conversation.sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
      final mapped = conversation.map((r) => <String, dynamic>{...r, 'mine': r['sender_id'] == _uid}).toList();
      return _withSignedMedia(mapped);
    });
  }

  Future<void> sendMessage(String otherUserId, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 2000) {
      throw const FormatException('Message must be 1–2000 characters.');
    }
    await _ensureNotBlocked(otherUserId);
    await _client.from('direct_messages').insert({
      'sender_id': _uid, 'recipient_id': otherUserId, 'body': clean, 'message_type': 'text',
    });
  }

  Future<void> _ensureNotBlocked(String otherUserId) async {
    final blocked = await _client.from('user_blocks').select('blocker_id')
        .or('and(blocker_id.eq.$_uid,blocked_id.eq.$otherUserId),and(blocker_id.eq.$otherUserId,blocked_id.eq.$_uid)')
        .limit(1);
    if (blocked.isNotEmpty) throw StateError('Messaging is unavailable because one user has blocked the other.');
  }

  Future<void> sendMediaMessage(String otherUserId, XFile file, {required bool isVideo}) async {
    await _ensureNotBlocked(otherUserId);
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw StateError('Selected file is empty.');
    if (bytes.length > 50 * 1024 * 1024) throw StateError('Photo/video must be 50 MB or smaller.');
    final name = file.name;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : (isVideo ? 'mp4' : 'jpg');
    const imageTypes = {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp','gif':'image/gif'};
    const videoTypes = {'mp4':'video/mp4','mov':'video/quicktime','webm':'video/webm'};
    final mime = isVideo ? (videoTypes[ext] ?? 'video/mp4') : (imageTypes[ext] ?? 'image/jpeg');
    final path = '$_uid/$otherUserId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from(_mediaBucket).uploadBinary(path, bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false));
    try {
      await _client.from('direct_messages').insert({
        'sender_id': _uid, 'recipient_id': otherUserId,
        'body': isVideo ? 'Video' : 'Photo',
        'message_type': isVideo ? 'video' : 'image',
        'media_path': path, 'media_mime_type': mime,
      });
    } catch (_) {
      await _client.storage.from(_mediaBucket).remove([path]);
      rethrow;
    }
  }
}
