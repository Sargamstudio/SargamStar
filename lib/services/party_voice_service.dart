import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'browser_microphone_permission.dart';
import 'party_voice_effect_processor.dart';

class PartyVoiceService {
  Room? _room;
  final PartyVoiceEffectProcessor _voiceEffects = PartyVoiceEffectProcessor();
  bool get isConnected => _room != null;

  void setVoiceEffect(String effect) => _voiceEffects.setEffect(effect);

  void setVoiceVolume(double volume) => _voiceEffects.setVoiceVolume(volume);

  static Future<void>? _liveKitInitialization;

  Future<void> _ensureLiveKitInitialized() {
    return _liveKitInitialization ??= LiveKitClient.initialize();
  }

  Future<void> connect(String partyRoomId) async {
    if (isConnected) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) {
      throw StateError('Please sign in before using party voice.');
    }

    await _ensureLiveKitInitialized();

    final response = await client.functions.invoke(
      'livekit-room-token',
      body: {'room_id': partyRoomId},
    );
    final data = response.data;
    if (response.status != 200) {
      final message = data is Map
          ? (data['error']?.toString() ?? 'Voice token request failed (HTTP ${response.status}).')
          : 'Voice token request failed (HTTP ${response.status}).';
      throw StateError(message);
    }
    if (data is! Map) {
      throw StateError('Voice server returned an invalid response.');
    }

    final serverUrl = data['server_url'] as String?;
    final token = data['participant_token'] as String?;
    if (serverUrl == null || token == null || serverUrl.isEmpty || token.isEmpty) {
      throw StateError(data['error']?.toString() ?? 'Voice server is not configured yet.');
    }

    final room = Room(roomOptions: const RoomOptions(
      adaptiveStream: true,
      dynacast: true,
    ));
    try {
      await room.connect(serverUrl, token);
      _room = room;
    } catch (error) {
      await room.disconnect();
      throw StateError('Live voice connection failed: $error');
    }
  }

  // Request browser microphone access from the user's tap before the
  // asynchronous LiveKit token and room connection begins.
  Future<void> prepareSoloMicrophone() async {
    if (kIsWeb) {
      // Unlock both getUserMedia and Web Audio from the original tap.
      // LiveKit's token/room network calls happen only after this preparation.
      await Future.wait<void>([
        _voiceEffects.prepare(),
        requestBrowserMicrophonePermission(),
      ]);
    }
  }

  // Solo Mode uses the browser's native microphone permission prompt on Web.
  // Keep the existing Multi Mode permission path unchanged.
  Future<void> setSoloMicrophoneEnabled(bool enabled) async {
    final room = _room;
    if (room == null) throw StateError('Join the voice room first.');
    final participant = room.localParticipant;
    if (participant == null) throw StateError('Voice participant is not ready yet.');
    if (enabled && !kIsWeb) {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        throw StateError(permission.isPermanentlyDenied
            ? 'Microphone permission is blocked. Open Android Settings > Apps > SargamStar > Permissions > Microphone and allow it.'
            : 'Microphone permission is required to speak in Party Room.');
      }
    }
    await participant.setMicrophoneEnabled(enabled,
      // The custom Web Audio processor currently relies on extracting the
      // browser track from a dart_webrtc wrapper. On Web that interop path
      // can throw a minified NoSuchMethodError before the mic is published.
      // Use LiveKit's native browser capture path so singing can start; keep
      // the processor on native platforms.
      audioCaptureOptions: kIsWeb
          ? AudioCaptureOptions()
          : AudioCaptureOptions(processor: _voiceEffects));
  }

  Future<void> setMicrophoneEnabled(bool enabled) async {
    final room = _room;
    if (room == null) throw StateError('Join the voice room first.');
    final participant = room.localParticipant;
    if (participant == null) throw StateError('Voice participant is not ready yet.');

    // Browser permission must be requested from the original user gesture
    // before awaiting LiveKit connection. Native Android uses permission_handler.
    if (enabled && !kIsWeb) {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        throw StateError(permission.isPermanentlyDenied
            ? 'Microphone permission is blocked. Open Android Settings > Apps > SargamStar > Permissions > Microphone and allow it.'
            : 'Microphone permission is required to speak in Party Room.');
      }
    }

    await participant.setMicrophoneEnabled(enabled,
      // The custom Web Audio processor currently relies on extracting the
      // browser track from a dart_webrtc wrapper. On Web that interop path
      // can throw a minified NoSuchMethodError before the mic is published.
      // Use LiveKit's native browser capture path so singing can start; keep
      // the processor on native platforms.
      audioCaptureOptions: kIsWeb
          ? AudioCaptureOptions()
          : AudioCaptureOptions(processor: _voiceEffects));
  }

  Future<void> disconnect() async {
    final room = _room;
    _room = null;
    if (room != null) await room.disconnect();
    await _voiceEffects.destroy();
  }
}
