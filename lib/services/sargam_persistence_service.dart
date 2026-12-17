import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase-backed profile and room persistence helpers.
///
/// Only explicitly supplied fields are written. PostgREST upsert updates the
/// supplied columns on conflict and leaves all omitted columns untouched.
class SargamPersistenceService {
  SargamPersistenceService([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in again.');
    return id;
  }

  Stream<Map<String, dynamic>?> watchProfile([String? userId]) {
    final id = userId ?? _uid;
    return _client.from('profiles').stream(primaryKey: ['id']).eq('id', id).map(
      (rows) => rows.isEmpty ? null : Map<String, dynamic>.from(rows.first),
    );
  }

  Future<void> saveMyProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
    String? coverUrl,
  }) async {
    final id = _uid;
    final patch = <String, dynamic>{'id': id};
    if (displayName != null) {
      final value = displayName.trim();
      if (value.length < 2 || value.length > 60) {
        throw const FormatException('Name must be between 2 and 60 characters.');
      }
      patch['display_name'] = value;
    }
    if (bio != null) {
      final value = bio.trim();
      if (value.length > 160) throw const FormatException('Bio is too long.');
      patch['bio'] = value;
    }
    if (avatarUrl != null) patch['avatar_url'] = avatarUrl.trim();
    if (coverUrl != null) patch['cover_url'] = coverUrl.trim();
    if (patch.length == 1) return;

    await _client.from('profiles').upsert(patch, onConflict: 'id');
    final fields = patch.keys.where((key) => key != 'id').join(',');
    final saved = await _client.from('profiles').select(fields).eq('id', id).single();
    for (final key in patch.keys.where((key) => key != 'id')) {
      if (saved[key] != patch[key]) {
        throw StateError('Profile field "$key" did not persist.');
      }
    }
  }

  Stream<Map<String, dynamic>?> watchRoom(String roomId) {
    return _client.from('party_rooms').stream(primaryKey: ['id']).eq('id', roomId).map(
      (rows) => rows.isEmpty ? null : Map<String, dynamic>.from(rows.first),
    );
  }

  Future<void> saveRoomDetails({
    required String roomId,
    String? roomName,
    String? announcement,
  }) async {
    final patch = <String, dynamic>{};
    if (roomName != null) {
      final value = roomName.trim();
      if (value.isEmpty || value.length > 32) {
        throw const FormatException('Room name must be 1–32 characters.');
      }
      patch['room_name'] = value;
    }
    if (announcement != null) {
      final value = announcement.trim();
      if (value.length > 180) {
        throw const FormatException('Announcement must be 180 characters or less.');
      }
      patch['room_announcement'] = value;
    }
    if (patch.isEmpty) return;

    // Use the existing security-checked room RPCs; never bypass room roles
    // with a direct client-side table update.
    if (patch.containsKey('room_name')) {
      final result = await _client.rpc('update_party_room_settings', params: {
        'p_room_id': roomId,
        'p_room_name': patch['room_name'],
      });
      if (result is! Map || result['success'] != true) {
        throw StateError('Room name save was not authorized or confirmed.');
      }
    }
    if (patch.containsKey('room_announcement')) {
      await _client.rpc('update_party_room_announcement', params: {
        'p_room_id': roomId,
        'p_announcement': patch['room_announcement'],
      });
    }
    final fields = patch.keys.join(',');
    final saved = await _client.from('party_rooms').select(fields).eq('id', roomId).single();
    for (final key in patch.keys) {
      if (saved[key] != patch[key]) {
        throw StateError('Room field "$key" did not persist.');
      }
    }
  }
}
