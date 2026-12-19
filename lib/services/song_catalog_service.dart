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
    this.lyrics,
    this.autoSyncedLrc,
    this.coverPath,
    this.category = 'Hindi',
    this.source = 'catalog',
    this.copyrightNotice = '',
    this.originalAudioPath,
    this.syncStatus = 'pending',
    this.pitchMap = const [],
    this.alignedLyrics = const [],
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
  final String? lyrics;
  final String? autoSyncedLrc;
  final String? coverPath;
  final String category;
  final String source;
  final String copyrightNotice;
  final String? originalAudioPath;
  final String syncStatus;
  final List<dynamic> pitchMap;
  final List<dynamic> alignedLyrics;

  factory SongCatalogItem.fromJson(Map<String, dynamic> json) {
    return SongCatalogItem(
      id: json['id'] as String,
      title: json['title'] as String,
      artistName: json['artist_name'] as String,
      language: json['language'] as String? ?? 'Hindi',
      durationSeconds: json['duration_seconds'] as int,
      audioPath: json['audio_path'] as String,
      licenseName: json['license_name'] as String? ?? '',
      licenseUrl: json['license_url'] as String? ?? '',
      lyricsLrc: json['auto_synced_lrc'] as String? ?? json['lyrics_lrc'] as String? ?? json['lyrics'] as String?,
      lyrics: json['lyrics'] as String? ?? json['lyrics_lrc'] as String?,
      autoSyncedLrc: json['auto_synced_lrc'] as String?,
      coverPath: json['cover_path'] as String?,
      category: json['category'] as String? ?? (json['language'] as String? ?? 'Hindi'),
      source: json['source'] as String? ?? 'catalog',
      copyrightNotice: json['copyright_notice'] as String? ?? '',
      originalAudioPath: json['original_audio_path'] as String?,
      syncStatus: json['sync_status'] as String? ?? 'pending',
      pitchMap: (json['pitch_map'] as List<dynamic>?) ?? const [],
      alignedLyrics: (json['aligned_lyrics'] as List<dynamic>?) ?? const [],
    );
  }
}

class SongCatalogService {
  final SupabaseClient _client = Supabase.instance.client;

  static const List<String> preferredLanguageOrder = [
    'hindi',
    'bhojpuri',
    'english',
    'tamil',
    'marathi',
    'bengali',
  ];

  static int languagePriority(String language) {
    final index = preferredLanguageOrder.indexOf(language.trim().toLowerCase());
    return index < 0 ? preferredLanguageOrder.length : index;
  }

  /// Returns every active catalog entry, including a user's own upload while
  /// its optional lyric-sync step is still pending. License review must never
  /// be used to hide a song from the uploader's song list.
  Future<List<SongCatalogItem>> loadSongs({String query = ''}) async {
    const pageSize = 500;
    final songs = <SongCatalogItem>[];
    var offset = 0;
    while (true) {
      final rows = await _client
          .from('song_catalog')
          .select()
          .eq('is_active', true)
          .order('title')
          .range(offset, offset + pageSize - 1);
      songs.addAll(rows.map((row) =>
          SongCatalogItem.fromJson(Map<String, dynamic>.from(row))));
      if (rows.length < pageSize) break;
      offset += pageSize;
    }
    songs.sort((a, b) {
      final languageOrder = languagePriority(a.language)
          .compareTo(languagePriority(b.language));
      if (languageOrder != 0) return languageOrder;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return songs;
    return songs.where((song) =>
      song.title.toLowerCase().contains(normalized) ||
      song.artistName.toLowerCase().contains(normalized) ||
      song.language.toLowerCase().contains(normalized)
    ).toList(growable: false);
  }

  /// Realtime list for Solo and Party. Newly uploaded active songs appear
  /// immediately, without waiting for lyrics to be synced or marked ready.
  Stream<List<SongCatalogItem>> watchSongs() {
    return _client
        .from('song_catalog')
        .stream(primaryKey: ['id'])
        .eq('is_active', true)
        .map((rows) {
          final songs = rows
              .map((row) => SongCatalogItem.fromJson(Map<String, dynamic>.from(row)))
              .toList(growable: true);
          songs.sort((a, b) {
            final languageOrder = languagePriority(a.language)
                .compareTo(languagePriority(b.language));
            if (languageOrder != 0) return languageOrder;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
          return List<SongCatalogItem>.unmodifiable(songs);
        });
  }

  Future<String> createAudioUrl(String audioPath) {
    final uri = Uri.tryParse(audioPath);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      return Future<String>.value(audioPath);
    }
    return _client.storage.from('song-catalog').createSignedUrl(audioPath, 3600);
  }

  Future<String> createOriginalAudioUrl(String path) => createAudioUrl(path);

  Future<String?> createCoverUrl(String? coverPath) async {
    if (coverPath == null || coverPath.isEmpty) return null;
    return _client.storage.from('song-catalog').createSignedUrl(coverPath, 3600);
  }
}
