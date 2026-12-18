import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'audio_recording_exception.dart';

/// One microphone capture feeds both the saved WAV and the live PCM pitch
/// detector. No second recorder is opened.
class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<Uint8List> _pcmController =
      StreamController<Uint8List>.broadcast();
  String? _currentPath;
  RandomAccessFile? _wavFile;
  StreamSubscription<Uint8List>? _pcmSubscription;
  Future<void> _writeTail = Future<void>.value();
  int _pcmBytes = 0;

  Stream<Uint8List> get pcmStream => _pcmController.stream;
  static const int sampleRate = 48000;

  Future<String> start() async {
    if (!await _recorder.hasPermission()) {
      throw const AudioRecordingException('Microphone permission denied. Allow microphone access in phone settings.');
    }
    final directory = await getApplicationDocumentsDirectory();
    final recordings = Directory('${directory.path}/sargam_recordings');
    if (!await recordings.exists()) await recordings.create(recursive: true);
    final path = '${recordings.path}/sargam_${DateTime.now().millisecondsSinceEpoch}.wav';
    final file = await File(path).open(mode: FileMode.write);
    await file.writeFrom(List<int>.filled(44, 0));
    _wavFile = file;
    _currentPath = path;
    _pcmBytes = 0;
    _writeTail = Future<void>.value();
    try {
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        autoGain: true,
        echoCancel: true,
        noiseSuppress: true,
      ));
      _pcmSubscription = stream.listen((frame) {
        if (frame.isEmpty) return;
        _pcmController.add(frame);
        final copy = Uint8List.fromList(frame);
        _pcmBytes += copy.length;
        _writeTail = _writeTail.then((_) async {
          final output = _wavFile;
          if (output != null) await output.writeFrom(copy);
        });
      }, onError: (Object error, StackTrace stack) {
        _pcmController.addError(error, stack);
      });
      return path;
    } catch (error) {
      await file.close();
      _wavFile = null;
      try { await File(path).delete(); } catch (_) {}
      _currentPath = null;
      throw AudioRecordingException('Microphone recording could not start: $error');
    }
  }

  Future<void> _finalizeWav() async {
    await _writeTail;
    final file = _wavFile;
    if (file == null) return;
    final data = ByteData(44)
      ..setUint8(0, 0x52)..setUint8(1, 0x49)..setUint8(2, 0x46)..setUint8(3, 0x46)
      ..setUint32(4, 36 + _pcmBytes, Endian.little)
      ..setUint8(8, 0x57)..setUint8(9, 0x41)..setUint8(10, 0x56)..setUint8(11, 0x45)
      ..setUint8(12, 0x66)..setUint8(13, 0x6d)..setUint8(14, 0x74)..setUint8(15, 0x20)
      ..setUint32(16, 16, Endian.little)..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)..setUint16(34, 16, Endian.little)
      ..setUint8(36, 0x64)..setUint8(37, 0x61)..setUint8(38, 0x74)..setUint8(39, 0x61)
      ..setUint32(40, _pcmBytes, Endian.little);
    await file.setPosition(0);
    await file.writeFrom(data.buffer.asUint8List());
    await file.close();
    _wavFile = null;
  }

  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();

  Future<String?> stop() async {
    try { await _recorder.stop(); } finally {
      await _pcmSubscription?.cancel();
      _pcmSubscription = null;
      await _finalizeWav();
    }
    return _currentPath;
  }

  Future<void> dispose() async {
    try { await _recorder.dispose(); } finally {
      await _pcmSubscription?.cancel();
      await _finalizeWav();
      await _pcmController.close();
    }
  }
}
