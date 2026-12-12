import 'package:record/record.dart';
import 'audio_recording_exception.dart';

class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  Future<String> start() async => throw const AudioRecordingException('Audio recording is not supported on this platform.');
  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();
  Future<String?> stop() async => null;
  Future<void> dispose() => _recorder.dispose();
}
