import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> loadNotifications() async {
    final rows = await _client.from('notifications').select()
        .order('created_at', ascending: false).limit(100);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<void> markRead(String id) async {
    await _client.from('notifications').update({
      'read_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }
}
