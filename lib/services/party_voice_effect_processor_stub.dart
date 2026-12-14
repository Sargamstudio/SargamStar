import 'package:flutter_webrtc/flutter_webrtc.dart' show MediaStreamTrack;
import 'package:livekit_client/livekit_client.dart';

/// Native fallback. Browser voice processing is implemented in the web build.
class PartyVoiceEffectProcessor implements TrackProcessor<AudioProcessorOptions> {
  String _selectedEffect = 'original';

  @override
  String get name => 'sargam-party-voice-effects';

  @override
  MediaStreamTrack? get processedTrack => null;

  void setEffect(String effect) { _selectedEffect = effect.toLowerCase(); }

  void setVoiceVolume(double volume) {}

  String get selectedEffect => _selectedEffect;

  Future<void> prepare() async {}

  @override
  Future<void> init(AudioProcessorOptions options) async {}

  @override
  Future<void> restart(AudioProcessorOptions options) async {}

  @override
  Future<void> onPublish(Room room) async {}

  @override
  Future<void> onUnpublish() async {}

  @override
  Future<void> destroy() async {}
}
