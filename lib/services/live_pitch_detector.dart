import 'dart:math' as math;
import 'dart:typed_data';

/// Small YIN-like normalized-autocorrelation detector for signed 16-bit PCM.
/// Feed mono PCM frames from the SAME microphone capture pipeline used to
/// record audio. It does not open a second microphone or alter recorded audio.
class LivePitchDetector {
  const LivePitchDetector({
    this.minHz = 70,
    this.maxHz = 1000,
    this.minRms = 0.012,
    this.minConfidence = 0.58,
  });

  final double minHz;
  final double maxHz;
  final double minRms;
  final double minConfidence;

  /// Returns MIDI pitch (fractional semitones), or null for silence/noise.
  double? detectMidi(Uint8List pcm16le, {required int sampleRate}) {
    if (sampleRate < 8000 || pcm16le.length < 1024 || pcm16le.length.isOdd) return null;
    final count = pcm16le.length ~/ 2;
    final data = ByteData.sublistView(pcm16le);
    final samples = List<double>.generate(count, (i) => data.getInt16(i * 2, Endian.little) / 32768.0);
    final mean = samples.reduce((a, b) => a + b) / count;
    var energy = 0.0;
    for (var i = 0; i < count; i++) {
      final v = samples[i] - mean;
      samples[i] = v * (0.5 - 0.5 * math.cos(2 * math.pi * i / (count - 1)));
      energy += v * v;
    }
    if (math.sqrt(energy / count) < minRms) return null;

    final minLag = (sampleRate / maxHz).floor().clamp(2, count ~/ 2);
    final maxLag = (sampleRate / minHz).ceil().clamp(minLag + 1, count ~/ 2);
    var bestLag = 0;
    var best = 0.0;
    for (var lag = minLag; lag <= maxLag; lag++) {
      var cross = 0.0, left = 0.0, right = 0.0;
      for (var i = 0; i < count - lag; i++) {
        final a = samples[i], b = samples[i + lag];
        cross += a * b;
        left += a * a;
        right += b * b;
      }
      final denom = math.sqrt(left * right);
      final score = denom > 0 ? cross / denom : 0.0;
      if (score > best) { best = score; bestLag = lag; }
    }
    if (bestLag == 0 || best < minConfidence) return null;
    final hz = sampleRate / bestLag;
    return 69 + 12 * (math.log(hz / 440) / math.ln2);
  }
}
