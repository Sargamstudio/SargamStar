import 'package:supabase_flutter/supabase_flutter.dart';

class CommunityService {
  final SupabaseClient _db = Supabase.instance.client;
  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in to use this feature.');
    return id;
  }

  Future<Map<String, dynamic>?> myFamily() async {
    final row = await _db.from('family_members')
        .select('family_id,role,families(id,name,invite_code,family_level,family_exp,owner_id)')
        .eq('user_id', _uid).maybeSingle();
    if (row == null || row['families'] == null) return null;
    return Map<String, dynamic>.from(row['families'] as Map);
  }

  Future<void> createFamily(String name) async {
    final clean = name.trim();
    if (clean.length < 2 || clean.length > 40) {
      throw const FormatException('Family name must be 2–40 characters.');
    }
    final family = await _db.from('families').insert({
      'name': clean, 'owner_id': _uid,
    }).select('id').single();
    await _db.from('family_members').insert({
      'family_id': family['id'], 'user_id': _uid, 'role': 'leader',
    });
  }

  Future<void> joinFamily(String inviteCode) async {
    final code = inviteCode.trim().toUpperCase();
    if (code.length != 8) throw const FormatException('Enter the 8-character family invite code.');
    final family = await _db.from('families').select('id')
        .eq('invite_code', code).maybeSingle();
    if (family == null) throw StateError('Family invite code not found.');
    await _db.from('family_members').insert({
      'family_id': family['id'], 'user_id': _uid,
      'role': 'member', 'invite_code_used': code,
    });
  }

  Future<List<Map<String, dynamic>>> familyMembers(String familyId) async {
    final rows = await _db.from('family_members')
        .select('user_id,role,joined_at')
        .eq('family_id', familyId).order('joined_at');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<List<Map<String, dynamic>>> familyMessages(String familyId) async {
    final rows = await _db.from('family_messages').select()
        .eq('family_id', familyId).order('created_at').limit(100);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchFamilyMessages(String familyId) {
    return _db.from('family_messages').stream(primaryKey: ['id'])
        .eq('family_id', familyId).order('created_at')
        .map((rows) => rows.map((r) => Map<String, dynamic>.from(r)).toList());
  }

  Future<void> sendFamilyMessage(String familyId, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 500) {
      throw const FormatException('Message must be 1–500 characters.');
    }
    await _db.from('family_messages').insert({
      'family_id': familyId, 'user_id': _uid, 'body': clean,
    });
  }

  Future<List<Map<String, dynamic>>> loadEvents() async {
    final events = await _db.from('official_events').select()
        .order('starts_at', ascending: true);
    final joined = await _db.from('event_participants').select('event_id')
        .eq('user_id', _uid);
    final joinedIds = joined.map((r) => r['event_id'] as String).toSet();
    return events.map((r) => <String, dynamic>{
      ...Map<String, dynamic>.from(r),
      'joined_by_me': joinedIds.contains(r['id']),
    }).toList();
  }

  Future<void> joinEvent(String eventId) async {
    await _db.from('event_participants').insert({
      'event_id': eventId, 'user_id': _uid,
    });
  }

  Future<void> leaveEvent(String eventId) async {
    await _db.from('event_participants').delete()
        .eq('event_id', eventId).eq('user_id', _uid);
  }
}
