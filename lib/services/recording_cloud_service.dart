import 'package:supabase_flutter/supabase_flutter.dart';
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
    final extension = isWebm ? 'webm' : 'm4a';
    final mimeType = isWebm ? 'audio/webm' : 'audio/mp4';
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

  int _durationSeconds(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }
}
