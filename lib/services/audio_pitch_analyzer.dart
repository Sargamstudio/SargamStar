import 'dart:typed_data';
import 'dart:math' as math;
import 'audio_file_access.dart';

/// Compares the recorded voice pitch with the AI reference melody.
/// Returns null when a usable reference melody or enough voiced samples are
/// unavailable; it never labels simple pitch steadiness as karaoke accuracy.
class AudioPitchAnalyzer {
  static Future<double?> analyze(
    String path, {
    required List<dynamic> referencePitchMap,
  }) async {
    if (!path.toLowerCase().endsWith('.wav') || referencePitchMap.isEmpty) {
      return null;
    }
    final reference = <({int timeMs, double midi, double confidence})>[];
    for (final raw in referencePitchMap) {
      if (raw is! Map) continue;
      final time = raw['t'];
      final midi = raw['m'];
      if (time is! num || midi is! num) continue;
      final confidence = (raw['c'] as num?)?.toDouble() ?? 1;
      if (confidence >= .55) {
        reference.add((timeMs: time.round(), midi: midi.toDouble(), confidence: confidence));
      }
    }
    if (reference.length < 3) return null;
    reference.sort((a, b) => a.timeMs.compareTo(b.timeMs));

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
    const frameSize = 480;
    const hop = 1200;
    final minLag = (effectiveRate / 1000).round().clamp(8, 200).toInt();
    final maxLag = (effectiveRate / 70).round().clamp(minLag + 1, 500).toInt();
    final matchedScores = <double>[];
    var voicedFrames = 0;
    var examinedFrames = 0;
    var referenceCursor = 0;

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
      examinedFrames++;
      final rms = math.sqrt(energy / frameSize);
      if (rms < 0.012) continue;

      final mean = frame.reduce((a, b) => a + b) / frameSize;
      for (var i = 0; i < frameSize; i++) {
        frame[i] = (frame[i] - mean) *
            (0.5 - 0.5 * math.cos(2 * math.pi * i / (frameSize - 1)));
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
      if (bestLag == 0 || bestCorrelation < 0.55) continue;
      voicedFrames++;

      // Recording begins just before the backing track. Allow a small capture
      // start offset and use the closest confident reference point.
      final timeMs = (start / effectiveRate * 1000).round();
      while (referenceCursor + 1 < reference.length &&
          reference[referenceCursor + 1].timeMs < timeMs) {
        referenceCursor++;
      }
      var nearest = reference[referenceCursor];
      var nearestDelta = (nearest.timeMs - timeMs).abs();
      if (referenceCursor + 1 < reference.length) {
        final next = reference[referenceCursor + 1];
        final delta = (next.timeMs - timeMs).abs();
        if (delta < nearestDelta) {
          nearest = next;
          nearestDelta = delta;
        }
      }
      if (nearestDelta > 180) continue;

      final detectedMidi = 69 + 12 * (math.log((effectiveRate / bestLag) / 440) / math.ln2);
      final cents = ((detectedMidi - nearest.midi) * 100).abs();
      final score = cents <= 50 ? 100.0
          : cents <= 100 ? 80.0
          : cents <= 200 ? 50.0
          : cents <= 350 ? 20.0
          : 0.0;
      matchedScores.add(score * nearest.confidence);
    }

    if (examinedFrames == 0 || voicedFrames < 5 || matchedScores.length < 5) return null;
    final matchAverage = matchedScores.reduce((a, b) => a + b) / matchedScores.length;
    final voicedRatio = voicedFrames / examinedFrames;
    // Matching is primary; voice presence is a modest quality factor.
    return (matchAverage * (0.85 + 0.15 * voicedRatio.clamp(0.0, 1.0)))
        .clamp(0.0, 100.0)
        .toDouble();
  }
}
