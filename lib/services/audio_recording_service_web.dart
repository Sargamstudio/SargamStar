import 'dart:typed_data';
import 'package:record/record.dart';
import 'audio_recording_exception.dart';

class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  Stream<Uint8List> get pcmStream => const Stream<Uint8List>.empty();

  Future<String> start() async {
    if (!await _recorder.hasPermission()) {
      throw const AudioRecordingException(
        'Microphone permission denied. Allow microphone access in browser settings.',
      );
    }
    try {
      // On Web, record.start() writes a MediaRecorder blob URL when stopped.
      // startStream() is not supported by the browser implementation used here.
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.opus,
          bitRate: 128000,
          sampleRate: 48000,
          numChannels: 1,
        ),
        path: '',
      );
      return 'browser-recording';
    } catch (error) {
      throw AudioRecordingException('Browser recording could not start: $error');
    }
  }

  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();

  Future<String?> stop() => _recorder.stop();

  Future<void> dispose() => _recorder.dispose();
}
