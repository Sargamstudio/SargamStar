import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auto_lyrics_sync_service.dart';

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
    if (cleanTitle.isEmpty || cleanSinger.isEmpty) {
      throw ArgumentError('Song title and singer name are required.');
    }
    if (audioBytes.isEmpty) throw ArgumentError('Selected audio file is empty.');
    if (durationSeconds < 1 || durationSeconds > 3600) {
      throw ArgumentError('Audio duration must be between 1 second and 60 minutes.');
    }

    final audioExt = _safeExtension(audioFileName, image: false);
    final coverExt = coverBytes == null ? null : _safeExtension(coverFileName ?? 'cover.jpg', image: true);
    final id = DateTime.now().microsecondsSinceEpoch.toString() + '-' + user.id.substring(0, 8);
    final audioPath = '${user.id}/uploads/$id.$audioExt';
    final originalExt = originalAudioBytes == null ? null : _safeExtension(originalAudioFileName ?? 'original.mp3', image: false);
    final originalAudioPath = originalAudioBytes == null ? null : '${user.id}/original/$id.$originalExt';
    final coverPath = coverBytes == null ? null : '${user.id}/covers/$id.$coverExt';
    final uploadedPaths = <String>[];
    final rawLyrics = lyrics.replaceAll('\\r\\n', '\\n').replaceAll('\\r', '\\n').trim();
    final hasTimestampedLyrics = RegExp(r'\\[\\d{1,2}:\\d{2}(?:[.:]\\d{1,3})?\\]').hasMatch(rawLyrics);

    try {
      onStage?.call('Uploading audio…');
      await _client.storage.from(bucket).uploadBinary(
        audioPath,
        audioBytes,
        fileOptions: FileOptions(
          upsert: false,
          contentType: audioExt == 'mp3' ? 'audio/mpeg' : 'audio/mp4',
          cacheControl: '3600',
        ),
      );
      uploadedPaths.add(audioPath);

      if (originalAudioBytes != null && originalAudioPath != null && originalExt != null) {\n        onStage?.call('Uploading original vocal guide…');\n        await _client.storage.from(bucket).uploadBinary(originalAudioPath, originalAudioBytes, fileOptions: FileOptions(\n          upsert: false, contentType: originalExt == 'mp3' ? 'audio/mpeg' : 'audio/mp4', cacheControl: '3600'));\n        uploadedPaths.add(originalAudioPath);\n      }\n\n      if (coverBytes != null && coverPath != null) {
        onStage?.call('Uploading cover photo…');
        await _client.storage.from(bucket).uploadBinary(
          coverPath,
          coverBytes,
          fileOptions: FileOptions(
            upsert: false,
            contentType: switch (coverExt) {
              'png' => 'image/png',
              'webp' => 'image/webp',
              _ => 'image/jpeg',
            },
            cacheControl: '3600',
          ),
        );
        uploadedPaths.add(coverPath);
      }

      onStage?.call('Publishing song…');
      final row = await _client.from('song_catalog').insert({
        'title': cleanTitle,
        'artist_name': cleanSinger,
        'language': category,
        'category': category,
        'duration_seconds': durationSeconds,
        'audio_path': audioPath,
        'lyrics': rawLyrics.isEmpty ? null : rawLyrics,
        'lyrics_lrc': hasTimestampedLyrics ? rawLyrics : null,\n        'auto_synced_lrc': hasTimestampedLyrics ? rawLyrics : null,\n        'plain_lyrics': rawLyrics.isEmpty || hasTimestampedLyrics ? null : rawLyrics,\n        'original_audio_path': originalAudioPath,\n        'sync_status': rawLyrics.isEmpty || hasTimestampedLyrics ? 'pending' : 'processing',\n        'cover_path': coverPath,
        'uploaded_by': user.id,
        'uploaded_by_name': uploaderName.trim().isEmpty ? 'Sargam Singer' : uploaderName.trim(),
        'source': 'user_upload',
        'is_active': true,
      }).select('id').single();

      onStage?.call('Upload complete');
      return SongUploadResult(
        songId: row['id'].toString(),
        audioPath: audioPath,
        coverPath: coverPath,\n      );
    } catch (_) {
      if (uploadedPaths.isNotEmpty) {
        try {
          await _client.storage.from(bucket).remove(uploadedPaths);
        } catch (_) {
          // Keep the original upload error; orphan cleanup can be retried later.
        }
      }
      rethrow;
    }
  }
}
