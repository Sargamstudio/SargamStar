import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'audio_file_access.dart';

class RecordingCloudService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<Map<String, dynamic>> publish({
    required String localPath,
    required String title,
    required String duration,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in before publishing a recording.');
    final bytes = await readRecordingBytes(localPath);
    if (bytes.isEmpty) throw StateError('The recording is empty.');
    final isWebm = localPath.startsWith('blob:');
    final isWav = !isWebm && localPath.toLowerCase().endsWith('.wav');
    final extension = isWebm ? 'webm' : isWav ? 'wav' : 'm4a';
    final mimeType = isWebm ? 'audio/webm' : isWav ? 'audio/wav' : 'audio/mp4';
    final safeTitle = title.trim().isEmpty ? 'My song recording' : title.trim();
    if (safeTitle.length > 100) throw const FormatException('Song title must be 100 characters or fewer.');
    final seconds = _durationSeconds(duration);
    final objectPath = '${user.id}/recording_${DateTime.now().microsecondsSinceEpoch}.$extension';

    await _client.storage.from('recordings').uploadBinary(
      objectPath,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );

    try {
      final row = await _client.from('recordings').insert({
        'user_id': user.id,
        'title': safeTitle,
        'audio_path': objectPath,
        'mime_type': mimeType,
        'duration_seconds': seconds,
        'visibility': 'private',
      }).select().single();
      return Map<String, dynamic>.from(row);
    } catch (_) {
      await _client.storage.from('recordings').remove([objectPath]);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> publishAsMoment({
    required String recordingId,
    required String caption,
    required String authorName,
    required int score,
    String? videoPath,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in before publishing a Moment.');
    final result = await _client.rpc('publish_recording_as_moment', params: {
      'p_recording_id': recordingId,
      'p_caption': caption.trim(),
      'p_author_name': authorName.trim().isEmpty ? 'Singer' : authorName.trim(),
      'p_score': score,
      'p_video_path': videoPath,
    });
    return Map<String, dynamic>.from(result as Map);
  }

  Future<String> uploadMomentVideo(XFile video) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in before uploading a video.');
    final bytes = await video.readAsBytes();
    if (bytes.isEmpty) throw StateError('The camera video is empty.');
    if (bytes.length > 100 * 1024 * 1024) throw StateError('The camera video must be 100 MB or smaller.');
    final path = '${user.id}/moment_video_${DateTime.now().microsecondsSinceEpoch}.mp4';
    await _client.storage.from('recordings').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'video/mp4', upsert: false));
    return path;
  }

  Future<List<Map<String, dynamic>>> loadMyRecordings() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in to view cloud recordings.');
    final rows = await _client.from('recordings').select()
        .eq('user_id', user.id).order('created_at', ascending: false).limit(100);
    final posts = await _client.from('moment_posts').select('recording_id')
        .eq('user_id', user.id).not('recording_id', 'is', null);
    final publishedIds = posts
        .map((row) => row['recording_id'] as String?)
        .whereType<String>()
        .toSet();
    return rows
        .where((row) => !publishedIds.contains(row['id'] as String))
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<String> createPlaybackUrl(String objectPath) {
    return _client.storage.from('recordings').createSignedUrl(objectPath, 3600);
  }

  Future<void> deleteRecording(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final path = row['audio_path'] as String;
    await _client.storage.from('recordings').remove([path]);
    await _client.from('recordings').delete().eq('id', id);
  }

  int _durationSeconds(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }
}
