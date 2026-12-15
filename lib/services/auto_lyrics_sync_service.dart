import 'dart:math' as math;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'lrc_parser.dart';

/// Generates estimated LRC timing from plain text and track duration.
///
/// Important: without audio transcription/forced alignment this is a pacing
/// estimate, not true vocal detection. The output is cached so all singers see
/// the same timestamps.
class AutoLyricsSyncService {
  AutoLyricsSyncService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient? _client;

  static final RegExp _timestamp = RegExp(r'\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\]');
  static final RegExp _word = RegExp(r"[\p{L}\p{N}]+", unicode: true);

  bool hasTimestamps(String text) => _timestamp.hasMatch(text);

  String generateLrc(String rawLyrics, Duration trackDuration) {
    final source = rawLyrics.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    if (source.isEmpty) return '';
    if (hasTimestamps(source)) return source;

    final durationMs = math.max(1000, trackDuration.inMilliseconds).toInt();
    final rawLines = source.split('\n');
    final lineTexts = <String>[];
    final gapAfter = <int, int>{};
    for (final raw in rawLines) {
      final line = raw.trim();
      if (line.isEmpty) {
        if (lineTexts.isNotEmpty) gapAfter[lineTexts.length - 1] = 600;
      } else {
        lineTexts.add(line);
      }
    }
    if (lineTexts.isEmpty) return '';

    final introMs = (durationMs * .10).round().clamp(8000, 18000).toInt();
    final outroMs = (durationMs * .05).round();
    final available = math.max(1000, durationMs - introMs - outroMs).toInt();
    final weights = lineTexts.map(_lineWeight).toList(growable: false);
    final totalWeight = weights.fold<double>(0, (a, b) => a + b);
    final totalGaps = gapAfter.values.fold<int>(0, (a, b) => a + b);
    final singingMs = math.max(500, available - totalGaps).toInt();

    var cursor = introMs;
    final output = StringBuffer();
    for (var i = 0; i < lineTexts.length; i++) {
      final stamp = _formatTimestamp(cursor);
      output.writeln('[$stamp] ${lineTexts[i]}');
      final share = weights[i] / totalWeight;
      cursor += (singingMs * share).round();
      cursor += gapAfter[i] ?? 0;
    }
    return output.toString().trimRight();
  }

  double _lineWeight(String line) {
    final words = _word.allMatches(line).length;
    final chars = line.replaceAll(RegExp(r'\s+'), '').runes.length;
    final punctuationPauses = RegExp(r'[,;:!?।…]').allMatches(line).length;
    // Word/syllable proxy: characters + word starts, with natural punctuation.
    final syllableProxy = math.max(words.toDouble(), chars / 3.2).toDouble();
    return math.max(1, syllableProxy + punctuationPauses * .55).toDouble();
  }

  String _formatTimestamp(int milliseconds) {
    final safe = math.max(0, milliseconds).toInt();
    final minutes = safe ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    final centiseconds = (safe % 1000) ~/ 10;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${centiseconds.toString().padLeft(2, '0')}';
  }

  /// Generates and stores the cache for song_catalog. Returns the saved LRC.
  Future<String> syncAndSave({
    required String songId,
    required String rawLyrics,
    required Duration trackDuration,
  }) async {
    final generated = generateLrc(rawLyrics, trackDuration);
    if (generated.isEmpty || hasTimestamps(rawLyrics)) return generated;
    final client = _client;
    if (client == null) return generated;
    await client.from('song_catalog').update({
      'auto_synced_lrc': generated,
      'lyrics_lrc': generated,
    }).eq('id', songId);
    return generated;
  }

  static String readLyrics(Map<String, dynamic> data) =>
      (data['auto_synced_lrc'] ?? data['lyrics'] ?? data['lyrics_lrc'] ?? data['lrcLyrics'] ?? '').toString().trim();

  static List<LrcLyricLine> parseForPlayback(Map<String, dynamic> data) {
    final text = readLyrics(data);
    return LrcParser.parse(text);
  }
}
