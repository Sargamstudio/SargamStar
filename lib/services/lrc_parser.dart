/// Parser for synchronized LRC karaoke lyrics.
class LrcLyricLine {
  const LrcLyricLine({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;
}

class LrcParser {
  static final RegExp _timestamp =
      RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _offset = RegExp(r'^\[offset:([+-]?\d+)\]$', caseSensitive: false);

  /// Parses standard LRC timestamps, multiple timestamps per line and
  /// optional [offset:+/-milliseconds]. Metadata-only lines are ignored.
  static List<LrcLyricLine> parse(String source) {
    final result = <LrcLyricLine>[];
    var offsetMs = 0;

    for (final rawLine in source.replaceAll('\r', '').split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final offsetMatch = _offset.firstMatch(line);
      if (offsetMatch != null) {
        offsetMs = int.tryParse(offsetMatch.group(1)!) ?? 0;
        continue;
      }

      final matches = _timestamp.allMatches(line).toList(growable: false);
      if (matches.isEmpty) continue;
      final text = line.substring(matches.last.end).trim();
      if (text.isEmpty) continue;

      for (final match in matches) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final fraction = match.group(3) ?? '';
        final millis = fraction.isEmpty
            ? 0
            : int.parse(fraction.padRight(3, '0').substring(0, 3));
        final totalMs = (minutes * 60 + seconds) * 1000 + millis + offsetMs;
        result.add(LrcLyricLine(
          timestamp: Duration(milliseconds: totalMs < 0 ? 0 : totalMs),
          text: text,
        ));
      }
    }

    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return List.unmodifiable(result);
  }

  /// Returns -1 before the first lyric, otherwise the active line index.
  static int activeIndexAt(List<LrcLyricLine> lines, Duration position) {
    var low = 0;
    var high = lines.length - 1;
    var active = -1;
    while (low <= high) {
      final middle = low + ((high - low) ~/ 2);
      if (lines[middle].timestamp <= position) {
        active = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return active;
  }
}
