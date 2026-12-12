import 'dart:io';\nimport 'dart:typed_data';
import 'package:flutter_audio_fx/flutter_audio_fx.dart';
import 'package:path_provider/path_provider.dart';

class AudioEffectsService {
  bool get isSupported => true;

  Future<String> process({
    required String inputPath,
    required String preset,
    required double reverbMix,
  }) async {
    if (preset == 'None' && reverbMix <= 0.001) return inputPath;
    if (!inputPath.toLowerCase().endsWith('.wav')) {
      throw StateError('Audio effects need a WAV recording. Please record again in the latest app version.');
    }
    final input = File(inputPath);
    if (!await input.exists() || await input.length() < 44) {
      throw StateError('The recording WAV file is missing or invalid.');
    }
    final directory = await getApplicationDocumentsDirectory();
    final outputPath = '${directory.path}/sargam_recordings/processed_${DateTime.now().microsecondsSinceEpoch}.wav';
    final output = File(outputPath);
    await output.parent.create(recursive: true);

    final engine = AudioFxEngine(config: const EngineConfig(sampleRate: 48000, bufferSize: 512, channels: 1));
    try {
      await engine.init();
      final effects = <AudioEffect>[];
      switch (preset) {
        case 'Studio':
          effects.addAll([
            NoiseSuppress(strength: 0.55),
            Compressor(thresholdDb: -22, ratio: 2.5, makeupGainDb: 1.5),
            Reverb(roomSize: 0.32, damping: 0.62, mix: reverbMix),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Distant':
          effects.addAll([
            Reverb(roomSize: 0.92, damping: 0.35, mix: (reverbMix + 0.35).clamp(0, 0.9).toDouble()),
            DelayEffect(timeMs: 360, feedback: 0.28, mix: 0.2),
          ]);
          break;
        case 'Warm':
          effects.addAll([
            Compressor(thresholdDb: -24, ratio: 2.2, makeupGainDb: 2),
            Reverb(roomSize: 0.28, damping: 0.78, mix: reverbMix),
          ]);
          break;
        case 'Vinyl':
          effects.addAll([
            Chorus(rateHz: 0.45, depth: 0.22, mix: 0.12),
            Reverb(roomSize: 0.42, damping: 0.7, mix: reverbMix),
          ]);
          break;
        case 'Party':
          effects.addAll([
            Chorus(rateHz: 1.2, depth: 0.42, mix: 0.24),
            Reverb(roomSize: 0.58, damping: 0.48, mix: reverbMix),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Supernatural':
          effects.addAll([
            DelayEffect(timeMs: 520, feedback: 0.48, mix: 0.38),
            Reverb(roomSize: 1, damping: 0.25, mix: (reverbMix + 0.3).clamp(0, 1).toDouble()),
          ]);
          break;
        default:
          effects.add(Reverb(roomSize: 0.5, damping: 0.55, mix: reverbMix));
      }
      engine.setChain(effects);
      await engine.processFile(inputPath: preparedPath, outputPath: outputPath);
      if (!await output.exists() || await output.length() < 44) {
        throw StateError('The processed audio file was not created.');
      }
      return outputPath;
    } finally {
      engine.dispose();
    }
  }
}