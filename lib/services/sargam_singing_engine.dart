import 'dart:async';
import 'package:just_audio/just_audio.dart';

/// Shared dual-track clock for Solo Karaoke and Party Room.
/// The karaoke player remains the master clock; the original vocal is a
/// guide-only second player and is never mixed into the user's microphone file.
class SargamPitchPoint {
  const SargamPitchPoint({required this.timeMs, required this.midi, this.confidence = 1});
  final int timeMs;
  final int midi;
  final double confidence;

  factory SargamPitchPoint.fromJson(Map<String, dynamic> json) => SargamPitchPoint(
    timeMs: (json['t'] as num).round(),
    midi: (json['m'] as num).round(),
    confidence: (json['c'] as num?)?.toDouble() ?? 1,
  );
}

class SargamSingingEngine {
  SargamSingingEngine({AudioPlayer? master, AudioPlayer? guide})
      : master = master ?? AudioPlayer(),
        guide = guide ?? AudioPlayer();

  final AudioPlayer master;
  final AudioPlayer guide;
  StreamSubscription<Duration>? _clock;
  bool _guideEnabled = false;
  bool _hasGuide = false;
  bool _disposed = false;
  List<SargamPitchPoint> pitchMap = const [];

  bool get guideEnabled => _guideEnabled;
  bool get hasGuide => _hasGuide;

  Future<void> loadGuide(String? url, {List<dynamic>? pitchData}) async {
    await clearGuide();
    pitchMap = (pitchData ?? const [])
        .whereType<Map>()
        .map((e) => SargamPitchPoint.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
    if (url == null || url.trim().isEmpty) return;
    await guide.setUrl(url);
    _hasGuide = true;
    await guide.setVolume(0);
    _clock?.cancel();
    _clock = master.positionStream.listen(_syncGuideClock);
  }

  void _syncGuideClock(Duration position) {
    if (_disposed || !_guideEnabled || !guide.playing) return;
    final drift = (guide.position - position).inMilliseconds.abs();
    if (drift > 140) unawaited(guide.seek(position));
  }

  Future<void> toggleOriginal() async {
    if (_disposed || !_hasGuide) return;
    final position = master.position;
    if (_guideEnabled) {
      _guideEnabled = false;
      await _fadeGuide(from: guide.volume, to: 0);
      await guide.pause();
    } else {
      _guideEnabled = true;
      await guide.seek(position);
      await guide.setVolume(0);
      await guide.play();
      await _fadeGuide(from: 0, to: 1);
    }
  }

  Future<void> _fadeGuide({required double from, required double to}) async {
    const steps = 8;
    for (var i = 1; i <= steps; i++) {
      if (_disposed) return;
      await guide.setVolume(from + (to - from) * i / steps);
      await Future<void>.delayed(const Duration(milliseconds: 22));
    }
  }

  Future<void> clearGuide() async {
    _guideEnabled = false;
    _hasGuide = false;
    pitchMap = const [];
    await _clock?.cancel();
    _clock = null;
    try { await guide.stop(); } catch (_) {}
  }

  Future<void> pauseGuide() async {
    if (guide.playing) await guide.pause();
  }

  Future<void> resumeGuide() async {
    if (_guideEnabled && !guide.playing) {
      await guide.seek(master.position);
      await guide.play();
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _clock?.cancel();
    await guide.dispose();
  }
}
