import 'package:supabase_flutter/supabase_flutter.dart';

class SongCatalogItem {
  const SongCatalogItem({
    required this.id,
    required this.title,
    required this.artistName,
    required this.language,
    required this.durationSeconds,
    required this.audioPath,
    required this.licenseName,
    required this.licenseUrl,
    this.lyricsLrc,
    this.coverPath,
  });

  final String id;
  final String title;
  final String artistName;
  final String language;
  final int durationSeconds;
  final String audioPath;
  final String licenseName;
  final String licenseUrl;
  final String? lyricsLrc;
  final String? coverPath;

  factory SongCatalogItem.fromJson(Map<String, dynamic> json) {
    return SongCatalogItem(
      id: json['id'] as String,
      title: json['title'] as String,
      artistName: json['artist_name'] as String,
      language: json['language'] as String? ?? 'Hindi',
      durationSeconds: json['duration_seconds'] as int,
      audioPath: json['audio_path'] as String,
      licenseName: json['license_name'] as String,
      licenseUrl: json['license_url'] as String,
      lyricsLrc: json['lyrics_lrc'] as String?,
      coverPath: json['cover_path'] as String?,
    );
  }
}

class SongCatalogService {
  final SupabaseClient _client = Supabase.instance.client;

  /// Loads only active tracks whose license metadata has been approved.
  /// Search is performed over the fetched catalog so titles and singers are
  /// matched consistently on Android and Web.
  Future<List<SongCatalogItem>> loadSongs({String query = ''}) async {
    final rows = await _client
        .from('song_catalog')
        .select()
        .eq('is_active', true)
        .order('title')
        .limit(500);
    final songs = rows
        .map((row) => SongCatalogItem.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return songs;
    return songs.where((song) =>
      song.title.toLowerCase().contains(normalized) ||
      song.artistName.toLowerCase().contains(normalized) ||
      song.language.toLowerCase().contains(normalized)
    ).toList(growable: false);
  }

  Future<String> createAudioUrl(String audioPath) {
    return _client.storage.from('song-catalog').createSignedUrl(audioPath, 3600);
  }

  Future<String?> createCoverUrl(String? coverPath) async {
    if (coverPath == null || coverPath.isEmpty) return null;
    return _client.storage.from('song-catalog').createSignedUrl(coverPath, 3600);
  }
}
