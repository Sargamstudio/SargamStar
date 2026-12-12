import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'audio_recording_exception.dart';

class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentPath;

  Future<String> start() async {
    if (!await _recorder.hasPermission()) {
      throw const AudioRecordingException('Microphone permission denied. Allow microphone access in phone settings.');
    }
    final directory = await getApplicationDocumentsDirectory();
    final recordings = Directory('${directory.path}/sargam_recordings');
    if (!await recordings.exists()) await recordings.create(recursive: true);
    final path = '${recordings.path}/sargam_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(
      encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100, numChannels: 1,
    ), path: path);
    _currentPath = path;
    return path;
  }

  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();
  Future<String?> stop() async => await _recorder.stop() ?? _currentPath;
  Future<void> dispose() => _recorder.dispose();
}
