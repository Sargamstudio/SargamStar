import 'dart:typed_data';
import 'dart:math' as math;
import 'audio_file_access.dart';

/// Estimates voiced-pitch stability from mono 16-bit PCM WAV audio.
/// This is not melody matching: a reference melody/notes track is required
/// for a true karaoke accuracy score.
class AudioPitchAnalyzer {
  static Future<double?> analyze(String path) async {
    if (!path.toLowerCase().endsWith('.wav')) return null;
    final bytes = await readRecordingBytes(path);
    if (bytes.length < 48) return null;
    final data = ByteData.sublistView(bytes);
    if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') return null;

    var sampleRate = 0;
    var channels = 0;
    var bitsPerSample = 0;
    var dataOffset = -1;
    var dataLength = 0;
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = data.getUint32(offset + 4, Endian.little);
      final start = offset + 8;
      if (id == 'fmt ' && size >= 16 && start + 16 <= bytes.length) {
        channels = data.getUint16(start + 2, Endian.little);
        sampleRate = data.getUint32(start + 4, Endian.little);
        bitsPerSample = data.getUint16(start + 14, Endian.little);
      } else if (id == 'data') {
        dataOffset = start;
        dataLength = size;
        break;
      }
      offset = start + size + (size.isOdd ? 1 : 0);
    }
    if (dataOffset < 0 || channels < 1 || sampleRate < 8000 || bitsPerSample != 16) return null;
    final totalSamples = (dataLength ~/ 2) ~/ channels;
    if (totalSamples < sampleRate ~/ 2) return null;

    final stride = sampleRate > 16000 ? (sampleRate / 12000).round() : 1;
    final effectiveRate = sampleRate / stride;
    final frameSize = 480;
    final hop = 1200;
    final minLag = (effectiveRate / 1000).round().clamp(8, 200).toInt();
    final maxLag = (effectiveRate / 70).round().clamp(minLag + 1, 500).toInt();
    final pitches = <double>[];
    var examined = 0;
    var voiced = 0;

    for (var start = 0; start + frameSize * stride < totalSamples; start += hop) {
      final frame = List<double>.filled(frameSize, 0);
      var energy = 0.0;
      for (var i = 0; i < frameSize; i++) {
        var sum = 0.0;
        for (var channel = 0; channel < channels; channel++) {
          final sampleIndex = ((start + i * stride) * channels + channel);
          final byteIndex = dataOffset + sampleIndex * 2;
          if (byteIndex + 1 >= bytes.length || byteIndex + 1 >= dataOffset + dataLength) break;
          sum += data.getInt16(byteIndex, Endian.little) / 32768.0;
        }
        final value = sum / channels;
        frame[i] = value;
        energy += value * value;
      }
      examined++;
      final rms = math.sqrt(energy / frameSize);
      if (rms < 0.012) continue;
      final mean = frame.reduce((a, b) => a + b) / frameSize;
      for (var i = 0; i < frameSize; i++) {
        frame[i] = (frame[i] - mean) * (0.5 - 0.5 * math.cos(2 * math.pi * i / (frameSize - 1)));
      }
      var bestLag = 0;
      var bestCorrelation = 0.0;
      for (var lag = minLag; lag <= maxLag; lag++) {
        var cross = 0.0;
        var left = 0.0;
        var right = 0.0;
        for (var i = 0; i < frameSize - lag; i++) {
          final a = frame[i];
          final b = frame[i + lag];
          cross += a * b;
          left += a * a;
          right += b * b;
        }
        final denominator = math.sqrt(left * right);
        final correlation = denominator > 0 ? cross / denominator : 0.0;
        if (correlation > bestCorrelation) {
          bestCorrelation = correlation;
          bestLag = lag;
        }
      }
      if (bestLag > 0 && bestCorrelation > 0.55) {
        voiced++;
        pitches.add(effectiveRate / bestLag);
      }
    }
    if (examined == 0 || pitches.length < 3) return null;
    final voicedRatio = voiced / examined;
    final jumps = <double>[];
    for (var i = 1; i < pitches.length; i++) {
      final cents = (1200 * (math.log(pitches[i] / pitches[i - 1]) / math.ln2)).abs();
      if (cents < 350) jumps.add(cents);
    }
    jumps.sort();
    final medianJump = jumps.isEmpty ? 180.0 : jumps[jumps.length ~/ 2];
    final steadiness = (100 - (medianJump / 3.5)).clamp(0, 100).toDouble();
    return (voicedRatio * 45 + steadiness * 0.55).clamp(0, 100).toDouble();
  }

}
