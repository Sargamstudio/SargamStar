import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PartyVoiceService {
  Room? _room;
  bool get isConnected => _room != null;

  Future<void> connect(String partyRoomId) async {
    if (isConnected) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) throw StateError('Please sign in before using party voice.');
    final response = await client.functions.invoke(
      'livekit-room-token',
      body: {'room_id': partyRoomId},
    );
    final data = response.data;
    if (data is! Map) throw StateError('Voice server returned an invalid response.');
    final serverUrl = data['server_url'] as String?;
    final token = data['participant_token'] as String?;
    if (serverUrl == null || token == null || serverUrl.isEmpty || token.isEmpty) {
      throw StateError(data['error']?.toString() ?? 'Voice server is not configured yet.');
    }
    final room = Room();
    try {
      await room.connect(serverUrl, token, roomOptions: RoomOptions(
        adaptiveStream: true,
        dynacast: true,
      ));
      _room = room;
    } catch (_) {
      await room.disconnect();
      rethrow;
    }
  }

  Future<void> setMicrophoneEnabled(bool enabled) async {
    final room = _room;
    if (room == null || !isConnected) throw StateError('Join the voice room first.');
    final participant = room.localParticipant;
    if (participant == null) throw StateError('Voice participant is not ready yet.');
    await participant.setMicrophoneEnabled(enabled);
  }

  Future<void> disconnect() async {
    final room = _room;
    _room = null;
    if (room != null) await room.disconnect();
  }
}
