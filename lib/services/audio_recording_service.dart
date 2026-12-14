import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_file_access.dart';
import 'audio_recording_exception.dart';
export 'audio_recording_exception.dart';

export 'audio_recording_service_stub.dart'
    if (dart.library.io) 'audio_recording_service_io.dart'
    if (dart.library.html) 'audio_recording_service_web.dart';

class LocalRecordingDraft {
  const LocalRecordingDraft({
    required this.id,
    required this.path,
    required this.songName,
    required this.artistName,
    required this.duration,
    required this.createdAt,
  });

  final String id;
  final String path;
  final String songName;
  final String artistName;
  final String duration;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'songName': songName,
    'artistName': artistName,
    'duration': duration,
    'createdAt': createdAt.toIso8601String(),
  };

  factory LocalRecordingDraft.fromJson(Map<String, dynamic> json) =>
      LocalRecordingDraft(
        id: json['id'] as String,
        path: json['path'] as String,
        songName: json['songName'] as String? ?? 'Untitled song',
        artistName: json['artistName'] as String? ?? 'Unknown artist',
        duration: json['duration'] as String? ?? '00:00',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class LocalRecordingDrafts {
  static const _key = 'sargam_star_recording_drafts';

  static Future<void> save({
    required String path,
    required String songName,
    required String artistName,
    required String duration,
  }) async {
    if (path.startsWith('blob:')) {
      throw const AudioRecordingException(
        'Browser recordings cannot be saved as device-local drafts. Use Save private cloud draft instead.',
      );
    }
    if (!await recordingExists(path)) {
      throw const AudioRecordingException('Recording file was not found.');
    }
    final preferences = await SharedPreferences.getInstance();
    final drafts = await load();
    final now = DateTime.now();
    final entry = LocalRecordingDraft(
      id: now.microsecondsSinceEpoch.toString(),
      path: path,
      songName: songName,
      artistName: artistName,
      duration: duration,
      createdAt: now,
    );
    final updated = [entry, ...drafts].take(100).toList();
    await preferences.setStringList(
      _key,
      updated.map((draft) => jsonEncode(draft.toJson())).toList(),
    );
  }

  static Future<List<LocalRecordingDraft>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final values = preferences.getStringList(_key) ?? <String>[];
    final drafts = <LocalRecordingDraft>[];
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map<String, dynamic>) {
          drafts.add(LocalRecordingDraft.fromJson(decoded));
          continue;
        }
      } catch (_) {
        // Read legacy pipe-delimited drafts created by earlier app versions.
      }
      final parts = value.split('|');
      if (parts.length >= 5) {
        drafts.add(LocalRecordingDraft(
          id: 'legacy-$index-${parts[0]}',
          path: parts[1],
          songName: parts[2],
          artistName: parts[3],
          duration: parts[4],
          createdAt: DateTime.tryParse(parts[0]) ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ));
      }
    }
    drafts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return drafts;
  }

  static Future<void> delete(String id) async {
    final preferences = await SharedPreferences.getInstance();
    final drafts = await load();
    final selected = drafts.where((draft) => draft.id == id).toList();
    if (selected.isEmpty) return;
    final remaining = drafts.where((draft) => draft.id != id).toList();
    await preferences.setStringList(
      _key,
      remaining.map((draft) => jsonEncode(draft.toJson())).toList(),
    );
    final path = selected.first.path;
    if (!remaining.any((draft) => draft.path == path)) {
      await deleteRecordingFile(path);
    }
  }
}
