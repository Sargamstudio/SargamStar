/// Exact, millisecond-based vocal timing for one unchanged lyric line.
class VocalSyncLine {
  const VocalSyncLine({
    required this.lineIndex, required this.text,
    required this.vocalStartMs, required this.vocalEndMs,
    this.targetPitchLevel = 0.5,
  });
  final int lineIndex;
  final String text;
  final int vocalStartMs;
  final int vocalEndMs;
  final double targetPitchLevel;

  bool get isValid {
    if (lineIndex < 0 || vocalStartMs < 0 ||
        targetPitchLevel < 0 || targetPitchLevel > 1) return false;
    // Preserve blank separator lines exactly without asking singers to time them.
    if (text.trim().isEmpty) return vocalStartMs == 0 && vocalEndMs == 0;
    return vocalEndMs > vocalStartMs;
  }

  VocalSyncLine copyWith({
    int? vocalStartMs, int? vocalEndMs, double? targetPitchLevel,
  }) => VocalSyncLine(
    lineIndex: lineIndex, text: text,
    vocalStartMs: vocalStartMs ?? this.vocalStartMs,
    vocalEndMs: vocalEndMs ?? this.vocalEndMs,
    targetPitchLevel: (targetPitchLevel ?? this.targetPitchLevel).clamp(0.0, 1.0).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'lineIndex': lineIndex, 'text': text, 'vocalStartMs': vocalStartMs,
    'vocalEndMs': vocalEndMs, 'targetPitchLevel': targetPitchLevel,
  };

  factory VocalSyncLine.fromJson(Map<String, dynamic> json) => VocalSyncLine(
    lineIndex: (json['lineIndex'] as num).toInt(),
    text: json['text'] as String,
    vocalStartMs: (json['vocalStartMs'] as num).toInt(),
    vocalEndMs: (json['vocalEndMs'] as num).toInt(),
    targetPitchLevel: (json['targetPitchLevel'] as num?)?.toDouble() ?? 0.5,
  );

  /// Keeps each source line exactly as supplied; blank lines are retained.
  static List<VocalSyncLine> fromPlainLyrics(String lyrics) {
    final lines = lyrics.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    return List.generate(lines.length, (index) => VocalSyncLine(
      lineIndex: index, text: lines[index], vocalStartMs: 0, vocalEndMs: 0,
    ), growable: false);
  }
}
