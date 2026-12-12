import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Captures microphone audio into an AAC file in the app's documents folder.
class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();

  String? _currentPath;
  bool get isRecording => _recorder.isRecording;
  bool get isPaused => _recorder.isPaused;

  Future<String> start() async {
    if (!await _recorder.hasPermission()) {
      throw const AudioRecordingException(
        'Microphone permission denied. Allow microphone access in phone settings.',
      );
    }

    final directory = await getApplicationDocumentsDirectory();
    final recordings = Directory('${directory.path}/sargam_recordings');
    if (!await recordings.exists()) {
      await recordings.create(recursive: true);
    }

    final path =
        '${recordings.path}/sargam_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );
    _currentPath = path;
    return path;
  }

  Future<void> pause() => _recorder.pause();

  Future<void> resume() => _recorder.resume();

  Future<String?> stop() async {
    final path = await _recorder.stop();
    return path ?? _currentPath;
  }

  Future<void> dispose() => _recorder.dispose();
}

class AudioRecordingException implements Exception {
  const AudioRecordingException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Keeps local draft metadata on this device. This is not a cloud upload.
class LocalRecordingDrafts {
  static const _key = 'sargam_star_recording_drafts';

  static Future<void> save({
    required String path,
    required String songName,
    required String artistName,
    required String duration,
  }) async {
    if (!await File(path).exists()) {
      throw const AudioRecordingException('Recording file was not found.');
    }
    final preferences = await SharedPreferences.getInstance();
    final drafts = preferences.getStringList(_key) ?? <String>[];
    final entry = '${DateTime.now().toIso8601String()}|$path|$songName|$artistName|$duration';
    drafts.insert(0, entry);
    await preferences.setStringList(_key, drafts.take(100).toList());
  }
}
