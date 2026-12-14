import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_audio_fx/flutter_audio_fx.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path_provider/path_provider.dart';

class AudioEffectsService {
  bool get isSupported => true;

  Future<String> process({
    required String inputPath,
    required String preset,
    required double reverbMix,
    double voiceVolume = 1,
    double syncMs = 0,
    double denoiseStrength = 0,
    double eqTone = 0.5,
    int pitchShiftSemitones = 0,
  }) async {
    if ((preset == 'None' || preset == 'Original') && reverbMix <= 0.001 && voiceVolume == 1 && syncMs == 0 && denoiseStrength <= 0.001 && (eqTone - 0.5).abs() <= 0.01 && pitchShiftSemitones == 0) {
      return inputPath;
    }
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
    final preparedPath = await _preparePcm(inputPath, directory.path, voiceVolume, syncMs);

    if ((preset == 'None' || preset == 'Original') && reverbMix <= 0.001 && denoiseStrength <= 0.001 && (eqTone - 0.5).abs() <= 0.01 && pitchShiftSemitones == 0) return preparedPath;

    final engine = AudioFxEngine(config: const EngineConfig(sampleRate: 48000, bufferSize: 512, channels: 1));
    try {
      await engine.init();
      final effects = <AudioEffect>[];
      final eqDb = ((eqTone.clamp(0, 1) - 0.5) * 12).toDouble();
      if (eqDb.abs() > 0.05) {
        const frequencies = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        const toneCurve = [0.25, 0.35, 0.5, 0.65, 0.8, 1.0, 1.0, 0.9, 0.75, 0.6];
        effects.add(Equalizer(bands: [
          for (var i = 0; i < frequencies.length; i++)
            EqBand(freq: frequencies[i], gainDb: eqDb * toneCurve[i]),
        ]));
      }
      switch (preset) {
        case 'Original':
        case 'None':
          if (denoiseStrength > 0.001) effects.add(NoiseSuppress(strength: denoiseStrength.clamp(0, 1).toDouble()));
          break;
        case 'Custom':
          effects.addAll([
            NoiseSuppress(strength: denoiseStrength > 0.001 ? denoiseStrength.clamp(0, 1).toDouble() : 0.45),
            Compressor(thresholdDb: -21, ratio: 2.4, makeupGainDb: 1.5),
            Reverb(roomSize: 0.35, damping: 0.65, mix: reverbMix),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'KTV':
        case 'Karaoke':
          effects.addAll([
            NoiseSuppress(strength: denoiseStrength > 0.001 ? denoiseStrength.clamp(0, 1).toDouble() : 0.7),
            Compressor(thresholdDb: -20, ratio: 3.0, makeupGainDb: 2.0),
            Reverb(roomSize: 0.24, damping: 0.72, mix: reverbMix.clamp(0.12, 0.35).toDouble()),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Superstar':
          effects.addAll([
            NoiseSuppress(strength: denoiseStrength > 0.001 ? denoiseStrength.clamp(0, 1).toDouble() : 0.62),
            Compressor(thresholdDb: -24, ratio: 3.2, makeupGainDb: 2.5),
            Reverb(roomSize: 0.62, damping: 0.5, mix: reverbMix.clamp(0.25, 0.7).toDouble()),
            DelayEffect(timeMs: 145, feedback: 0.12, mix: 0.08),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Gig':
          effects.addAll([
            Compressor(thresholdDb: -23, ratio: 2.1, makeupGainDb: 1.8),
            Reverb(roomSize: 0.78, damping: 0.4, mix: reverbMix.clamp(0.25, 0.65).toDouble()),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Pop':
          effects.addAll([
            NoiseSuppress(strength: denoiseStrength > 0.001 ? denoiseStrength.clamp(0, 1).toDouble() : 0.5),
            Compressor(thresholdDb: -20, ratio: 2.8, makeupGainDb: 2.2),
            Chorus(rateHz: 0.7, depth: 0.18, mix: 0.08),
            Reverb(roomSize: 0.3, damping: 0.7, mix: reverbMix.clamp(0.12, 0.38).toDouble()),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Concert':
          effects.addAll([
            Compressor(thresholdDb: -23, ratio: 2.0, makeupGainDb: 1.5),
            Reverb(roomSize: 0.82, damping: 0.42, mix: reverbMix.clamp(0.3, 0.75).toDouble()),
            DelayEffect(timeMs: 180, feedback: 0.16, mix: 0.10),
            Limiter(ceilingDb: -1),
          ]);
          break;
        case 'Echo':
          effects.addAll([
            DelayEffect(timeMs: 300, feedback: 0.34, mix: 0.32),
            Reverb(roomSize: 0.48, damping: 0.56, mix: reverbMix),
          ]);
          break;
        case 'Studio':
          effects.addAll([
            NoiseSuppress(strength: denoiseStrength > 0.001 ? denoiseStrength.clamp(0, 1).toDouble() : 0.55),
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
        case 'Hall':
          effects.add(Reverb(roomSize: 0.72, damping: 0.48, mix: (reverbMix + 0.15).clamp(0, 1).toDouble()));
          break;
        default:
          effects.add(Reverb(roomSize: 0.5, damping: 0.55, mix: reverbMix));
      }
      engine.setChain(effects);
      await engine.processFile(inputPath: preparedPath, outputPath: outputPath);
      if (!await output.exists() || await output.length() < 44) {
        throw StateError('The processed audio file was not created.');
      }
      if (pitchShiftSemitones == 0) return outputPath;
      final ratio = math.pow(2, pitchShiftSemitones / 12).toDouble();
      final shiftedPath = '${directory.path}/sargam_recordings/pitch_${DateTime.now().microsecondsSinceEpoch}.wav';
      final pitchCommand = '-y -i "${outputPath.replaceAll('"', '\\"')}" -af "asetrate=48000*${ratio.toStringAsFixed(6)},aresample=48000,atempo=${(1 / ratio).toStringAsFixed(6)}" "${shiftedPath.replaceAll('"', '\\"')}"';
      final pitchSession = await FFmpegKit.execute(pitchCommand);
      final pitchCode = await pitchSession.getReturnCode();
      if (!ReturnCode.isSuccess(pitchCode)) {
        throw StateError('Pitch shift could not be applied: $pitchCode');
      }
      final shifted = File(shiftedPath);
      if (!await shifted.exists() || await shifted.length() < 44) {
        throw StateError('Pitch shifted audio file was not created.');
      }
      return shiftedPath;
    } finally {
      engine.dispose();
    }
  }

  Future<String> _preparePcm(String inputPath, String directory, double gain, double syncMs) async {
    if (gain == 1 && syncMs == 0) return inputPath;
    final bytes = await File(inputPath).readAsBytes();
    if (bytes.length < 44 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') {
      throw StateError('Volume and sync adjustments require a valid WAV recording.');
    }
    final data = ByteData.sublistView(bytes);
    var offset = 12;
    var dataOffset = -1;
    var dataLength = 0;
    var sampleRate = 0;
    var channels = 0;
    var bits = 0;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = data.getUint32(offset + 4, Endian.little);
      final start = offset + 8;
      if (id == 'fmt ' && size >= 16) {
        channels = data.getUint16(start + 2, Endian.little);
        sampleRate = data.getUint32(start + 4, Endian.little);
        bits = data.getUint16(start + 14, Endian.little);
      } else if (id == 'data') {
        dataOffset = start;
        dataLength = size;
        break;
      }
      offset = start + size + (size.isOdd ? 1 : 0);
    }
    if (dataOffset < 0 || bits != 16 || channels < 1 || sampleRate < 8000) {
      throw StateError('Only 16-bit PCM WAV recordings can use volume and sync adjustment.');
    }
    final frameBytes = channels * 2;
    final sourceFrames = dataLength ~/ frameBytes;
    final shiftFrames = (sampleRate * syncMs / 1000).round();
    final destinationFrames = shiftFrames >= 0
        ? sourceFrames + shiftFrames
        : (sourceFrames + shiftFrames).clamp(0, sourceFrames).toInt();
    final outputDataLength = destinationFrames * frameBytes;
    final outputBytes = Uint8List(dataOffset + outputDataLength + (outputDataLength.isOdd ? 1 : 0));
    outputBytes.setRange(0, dataOffset, bytes);
    final outputData = ByteData.sublistView(outputBytes);
    outputData.setUint32(4, outputBytes.length - 8, Endian.little);
    outputData.setUint32(dataOffset - 4, outputDataLength, Endian.little);
    for (var frame = 0; frame < destinationFrames; frame++) {
      final sourceFrame = shiftFrames > 0
          ? frame - shiftFrames
          : frame + (shiftFrames < 0 ? -shiftFrames : 0);
      for (var channel = 0; channel < channels; channel++) {
        var sample = 0;
        if (sourceFrame >= 0 && sourceFrame < sourceFrames) {
          sample = data.getInt16(dataOffset + sourceFrame * frameBytes + channel * 2, Endian.little);
        }
        final adjusted = (sample * gain).round().clamp(-32768, 32767).toInt();
        outputData.setInt16(dataOffset + frame * frameBytes + channel * 2, adjusted, Endian.little);
      }
    }
    final preparedPath = '$directory/sargam_adjusted_${DateTime.now().microsecondsSinceEpoch}.wav';
    await File(preparedPath).writeAsBytes(outputBytes, flush: true);
    return preparedPath;
  }
}
