import 'dart:async';
import 'dart:typed_data';
import 'package:record/record.dart';
import 'audio_file_access.dart';
import 'audio_recording_exception.dart';

class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  final List<Uint8List> _chunks = <Uint8List>[];

  Future<String> start() async {
    if (!await _recorder.hasPermission()) {
      throw const AudioRecordingException('Microphone permission denied. Allow microphone access in browser settings.');
    }
    _chunks.clear();
    final stream = await _recorder.startStream(const RecordConfig(
      encoder: AudioEncoder.opus, bitRate: 128000, sampleRate: 48000, numChannels: 1,
    ));
    _subscription = stream.listen((chunk) => _chunks.add(Uint8List.fromList(chunk)));
    return 'browser-recording';
  }

  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();

  Future<String?> stop() async {
    await _recorder.stop();
    await _subscription?.cancel();
    _subscription = null;
    final total = _chunks.fold<int>(0, (sum, chunk) => sum + chunk.length);
    if (total == 0) return null;
    final bytes = Uint8List(total);
    var offset = 0;
    for (final chunk in _chunks) {
      bytes.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    final url = await createRecordingFromBytes(bytes);
    _chunks.clear();
    return url;
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _recorder.dispose();
  }
}
