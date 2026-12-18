import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/vocal_sync_line.dart';

/// Persists exact line boundaries in song_catalog.vocal_sync_lines (jsonb).
class VocalSyncRepository {
  VocalSyncRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> save({
    required String songId,
    required List<VocalSyncLine> lines,
  }) async {
    if (lines.isEmpty || lines.any((line) => !line.isValid)) {
      throw ArgumentError('Every non-empty lyric line needs valid start/end timestamps.');
    }
    final ordered = [...lines]..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    for (var i = 1; i < ordered.length; i++) {
      if (ordered[i].lineIndex <= ordered[i - 1].lineIndex) {
        throw ArgumentError('Lyric line indexes must be unique and ascending.');
      }
    }
    await _client.from('song_catalog').update({
      'vocal_sync_lines': ordered.map((line) => line.toJson()).toList(),
    }).eq('id', songId);
  }

  Future<List<VocalSyncLine>> load(String songId) async {
    final row = await _client.from('song_catalog')
        .select('vocal_sync_lines')
        .eq('id', songId)
        .maybeSingle();
    final raw = row?['vocal_sync_lines'];
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((item) =>
      VocalSyncLine.fromJson(Map<String, dynamic>.from(item))).toList(growable: false);
  }
}
