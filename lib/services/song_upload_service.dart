import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/vocal_sync_line.dart';

class SongUploadResult {
  const SongUploadResult({required this.songId, required this.audioPath, this.coverPath});
  final String songId;
  final String audioPath;
  final String? coverPath;
}

class SongUploadService {
  SongUploadService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  static const String bucket = 'song-catalog';

  String _safeExtension(String name, {required bool image}) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final allowed = image ? const {'jpg', 'jpeg', 'png', 'webp'} : const {'mp3', 'm4a'};
    if (!allowed.contains(ext)) throw FormatException('Unsupported file type: .$ext');
    return ext == 'jpeg' ? 'jpg' : ext;
  }

  Future<SongUploadResult> upload({
    required String title,
    required String singer,
    required String category,
    required Uint8List audioBytes,
    required String audioFileName,
    required int durationSeconds,
    required String uploaderName,
    required String lyrics,
    List<VocalSyncLine> vocalSyncLines = const [],
    Uint8List? originalAudioBytes,
    String? originalAudioFileName,
    Uint8List? coverBytes,
    String? coverFileName,
    void Function(String stage)? onStage,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw AuthException('Please sign in before uploading.');
    final cleanTitle = title.trim();
    final cleanSinger = singer.trim();
    if (cleanTitle.isEmpty || cleanSinger.isEmpty) throw ArgumentError('Song title and singer name are required.');
    if (audioBytes.isEmpty) throw ArgumentError('Selected audio file is empty.');
    if (durationSeconds < 1 || durationSeconds > 3600) throw ArgumentError('Audio duration must be between 1 second and 60 minutes.');

    final audioExt = _safeExtension(audioFileName, image: false);
    final originalExt = originalAudioBytes == null ? null : _safeExtension(originalAudioFileName ?? 'original.mp3', image: false);
    final coverExt = coverBytes == null ? null : _safeExtension(coverFileName ?? 'cover.jpg', image: true);
    final id = '${DateTime.now().microsecondsSinceEpoch}-${user.id.substring(0, 8)}';
    final audioPath = '${user.id}/uploads/$id.$audioExt';
    final originalAudioPath = originalExt == null ? null : '${user.id}/original/$id.$originalExt';
    final coverPath = coverExt == null ? null : '${user.id}/covers/$id.$coverExt';
    final uploadedPaths = <String>[];
    final rawLyrics = lyrics.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    final timestamped = RegExp(r'\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\]').hasMatch(rawLyrics);
    if (vocalSyncLines.isNotEmpty) {
      final sourceLines = rawLyrics.split('\n');
      if (vocalSyncLines.length != sourceLines.length ||
          vocalSyncLines.any((line) => !line.isValid) ||
          List.generate(sourceLines.length, (i) => vocalSyncLines[i].text)
              .asMap().entries.any((entry) => vocalSyncLines[entry.key].lineIndex != entry.key || entry.value != sourceLines[entry.key])) {
        throw ArgumentError('Exact vocal timings must match every original lyric line in order.');
      }
    }

    try {
      onStage?.call('Uploading karaoke instrumental…');
      await _client.storage.from(bucket).uploadBinary(audioPath, audioBytes,
        fileOptions: FileOptions(upsert: false, contentType: audioExt == 'mp3' ? 'audio/mpeg' : 'audio/mp4', cacheControl: '3600'));
      uploadedPaths.add(audioPath);

      if (originalAudioBytes != null && originalAudioPath != null && originalExt != null) {
        onStage?.call('Uploading original vocal guide…');
        await _client.storage.from(bucket).uploadBinary(originalAudioPath, originalAudioBytes,
          fileOptions: FileOptions(upsert: false, contentType: originalExt == 'mp3' ? 'audio/mpeg' : 'audio/mp4', cacheControl: '3600'));
        uploadedPaths.add(originalAudioPath);
      }

      if (coverBytes != null && coverPath != null) {
        onStage?.call('Uploading cover photo…');
        await _client.storage.from(bucket).uploadBinary(coverPath, coverBytes,
          fileOptions: FileOptions(upsert: false, contentType: switch (coverExt) {
            'png' => 'image/png', 'webp' => 'image/webp', _ => 'image/jpeg',
          }, cacheControl: '3600'));
        uploadedPaths.add(coverPath);
      }

      onStage?.call('Adding song to AI alignment queue…');
      final row = await _client.from('song_catalog').insert({
        'title': cleanTitle,
        'artist_name': cleanSinger,
        'language': category,
        'category': category,
        'duration_seconds': durationSeconds,
        'audio_path': audioPath,
        'lyrics': rawLyrics.trim().isEmpty ? null : rawLyrics,
        'plain_lyrics': rawLyrics.trim().isEmpty || timestamped ? null : rawLyrics,
        'lyrics_lrc': timestamped ? rawLyrics : null,
        'auto_synced_lrc': timestamped ? rawLyrics : null,
        'original_audio_path': originalAudioPath,
        'sync_status': rawLyrics.trim().isEmpty || timestamped ? 'pending' : 'processing',
        'pitch_map': [],
        if (vocalSyncLines.isNotEmpty) 'vocal_sync_lines': vocalSyncLines.map((line) => line.toJson()).toList(),
        'cover_path': coverPath,
        'uploaded_by': user.id,
        'uploaded_by_name': uploaderName.trim().isEmpty ? 'Sargam Singer' : uploaderName.trim(),
        'source': 'user_upload',
        'is_active': true,
      }).select('id').single();

      onStage?.call(timestamped ? 'Upload complete' : 'Uploaded — AI sync is queued');
      return SongUploadResult(songId: row['id'].toString(), audioPath: audioPath, coverPath: coverPath);
    } catch (_) {
      if (uploadedPaths.isNotEmpty) {
        try { await _client.storage.from(bucket).remove(uploadedPaths); } catch (_) {}
      }
      rethrow;
    }
  }
}
