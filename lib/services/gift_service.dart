import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase-backed gift catalog, send RPC/Edge Function, and room event stream.
/// Wallet deductions and diamond credits are performed atomically on the server.
class GiftService {
  GiftService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> loadCatalog() async {
    final rows = await _client.from('gifts').select()
        .eq('is_active', true).order('sort_order');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchRoomGiftEvents(String roomId) {
    return _client.from('party_room_events')
        .stream(primaryKey: ['id']).eq('room_id', roomId)
        .map((rows) => rows.where((row) => row['event_type'] == 'gift')
            .map((row) => Map<String, dynamic>.from(row)).toList());
  }

  Future<Map<String, dynamic>> sendRoomGift({
    required String roomId,
    required List<String> recipientIds,
    required String giftCode,
    required int quantity,
  }) async {
    if (_client.auth.currentUser == null) throw StateError('Please sign in to send gifts.');
    if (recipientIds.isEmpty || recipientIds.length > 9) {
      throw ArgumentError('Choose between 1 and 9 room recipients.');
    }
    final response = await _client.functions.invoke('send-virtual-gift', body: {
      'room_id': roomId,
      'recipient_ids': recipientIds,
      'recipient_id': recipientIds.first,
      'gift_code': giftCode,
      'quantity': quantity,
      'source': 'wallet',
    });
    if (response.status != 200 || response.data is! Map) {
      final data = response.data;
      throw StateError(data is Map
          ? (data['error']?.toString() ?? 'Gift could not be sent.')
          : 'Gift could not be sent.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }
}
