import 'package:shared_preferences/shared_preferences.dart';
import 'audio_file_access.dart';

export 'audio_recording_service_stub.dart'
    if (dart.library.io) 'audio_recording_service_io.dart'
    if (dart.library.html) 'audio_recording_service_web.dart';

class AudioRecordingException implements Exception {
  const AudioRecordingException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LocalRecordingDrafts {
  static const _key = 'sargam_star_recording_drafts';

  static Future<void> save({
    required String path,
    required String songName,
    required String artistName,
    required String duration,
  }) async {
    if (!await recordingExists(path)) {
      throw const AudioRecordingException('Recording file was not found.');
    }
    final preferences = await SharedPreferences.getInstance();
    final drafts = preferences.getStringList(_key) ?? <String>[];
    final entry = '${DateTime.now().toIso8601String()}|$path|$songName|$artistName|$duration';
    drafts.insert(0, entry);
    await preferences.setStringList(_key, drafts.take(100).toList());
  }
}
