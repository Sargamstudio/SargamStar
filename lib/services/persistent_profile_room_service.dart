import 'package:supabase_flutter/supabase_flutter.dart';

/// Explicit-save persistence for Sargam Star. Never copies Auth metadata over
/// an existing profile. Each save sends only the fields the user edited.
class PersistentProfileRoomService {
  PersistentProfileRoomService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in again.');
    return id;
  }

  Stream<Map<String, dynamic>?> watchMyProfile() {
    final uid = _uid;
    return _client.from('profiles').stream(primaryKey: ['id']).eq('id', uid)
        .map((rows) => rows.isEmpty ? null : Map<String, dynamic>.from(rows.first));
  }

  Stream<Map<String, dynamic>?> watchRoom(String roomId) {
    return _client.from('party_rooms').stream(primaryKey: ['id']).eq('id', roomId)
        .map((rows) => rows.isEmpty ? null : Map<String, dynamic>.from(rows.first));
  }

  /// Safe login bootstrap: create a row only if missing; do not reset saved
  /// display_name, bio, avatar_url, cover_url or other user-editable fields.
  Future<void> ensureProfileExists() async {
    final uid = _uid;
    final existing = await _client.from('profiles').select('id')
        .eq('id', uid).maybeSingle();
    if (existing != null) return;
    final auth = _client.auth.currentUser!;
    final suggested = (auth.userMetadata?['full_name'] ??
        auth.userMetadata?['name'] ?? '').toString().trim();
    await _client.from('profiles').insert({
      'id': uid,
      if (suggested.isNotEmpty) 'display_name': suggested,
    });
  }

  Future<void> saveProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
  }) async {
    final patch = <String, dynamic>{};
    if (displayName != null) {
      final value = displayName.trim();
      if (value.length < 2 || value.length > 60) {
        throw const FormatException('Name must be 2–60 characters.');
      }
      patch['display_name'] = value;
    }
    if (bio != null) {
      if (bio.length > 160) throw const FormatException('Bio must be 160 characters or less.');
      patch['bio'] = bio.trim();
    }
    if (avatarUrl != null) patch['avatar_url'] = avatarUrl.trim();
    if (patch.isEmpty) return;
    patch['id'] = _uid;
    await _client.from('profiles').upsert(patch, onConflict: 'id');
    final saved = await _client.from('profiles').select()
        .eq('id', _uid).single();
    for (final key in patch.keys.where((k) => k != 'id')) {
      if (saved[key] != patch[key]) {
        throw StateError('Could not verify saved profile field: $key');
      }
    }
  }

  Future<void> saveRoomSettings({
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
      if (announcement.length > 500) {
        throw const FormatException('Announcement must be 500 characters or less.');
      }
      patch['room_announcement'] = announcement.trim();
    }
    if (patch.isEmpty) return;
    final result = await _client.from('party_rooms').update(patch)
        .eq('id', roomId).eq('host_id', _uid).select('id').maybeSingle();
    if (result == null) throw StateError('Only the room host can save room settings.');
    final saved = await _client.from('party_rooms').select()
        .eq('id', roomId).single();
    for (final key in patch.keys) {
      if (saved[key] != patch[key]) {
        throw StateError('Could not verify saved room field: $key');
      }
    }
  }
}
