import 'package:supabase_flutter/supabase_flutter.dart';

class DailyCheckinService {
  DailyCheckinService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<Map<String, dynamic>> loadState() async {
    if (_client.auth.currentUser == null) {
      throw StateError('Please sign in to view daily rewards.');
    }
    final result = await _client.rpc('get_daily_checkin_state');
    if (result is! Map) throw StateError('Could not load check-in status.');
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> claimToday() async {
    if (_client.auth.currentUser == null) {
      throw StateError('Please sign in to claim your daily reward.');
    }
    final result = await _client.rpc('claim_daily_checkin');
    if (result is! Map) throw StateError('The check-in reward was not confirmed.');
    return Map<String, dynamic>.from(result);
  }
}
