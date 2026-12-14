import 'dart:io';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path_provider/path_provider.dart';

class AudioMixerService {
  bool get isSupported => true;

  Future<String> mix({
    required String vocalPath,
    required String instrumentalUrl,
    double voiceVolume = 1,
    double musicVolume = 0.55,
    double vocalOffsetMs = 0,
  }) async {
    final vocal = File(vocalPath);
    if (!await vocal.exists() || await vocal.length() < 44) {
      throw StateError('The vocal recording is missing or empty.');
    }
    final source = await _downloadInstrumental(instrumentalUrl);
    try {
      final directory = await getApplicationDocumentsDirectory();
      final outputDirectory = Directory('${directory.path}/sargam_recordings');
      await outputDirectory.create(recursive: true);
      final outputPath =
          '${outputDirectory.path}/mixed_${DateTime.now().microsecondsSinceEpoch}.m4a';

      final voiceGain = voiceVolume.clamp(0, 2).toStringAsFixed(3);
      final musicGain = musicVolume.clamp(0, 2).toStringAsFixed(3);
      final offset = vocalOffsetMs.round();
      final voiceFilter = offset > 0
          ? 'adelay=$offset:all=1,volume=$voiceGain'
          : offset < 0
              ? 'atrim=start=${(-offset / 1000).toStringAsFixed(3)},asetpts=PTS-STARTPTS,volume=$voiceGain'
              : 'volume=$voiceGain';
      final filter =
          '[0:a]$voiceFilter[v];[1:a]volume=$musicGain[m];'
          '[v][m]amix=inputs=2:duration=longest:dropout_transition=2,'
          'alimiter=limit=0.95[out]';

      final command = [
        '-y',
        '-i', _quote(vocalPath),
        '-i', _quote(source.path),
        '-filter_complex', _quote(filter),
        '-map', _quote('[out]'),
        '-c:a', 'aac',
        '-b:a', '192k',
        _quote(outputPath),
      ].join(' ');

      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();
      if (!ReturnCode.isSuccess(returnCode)) {
        final logs = await session.getLogs();
        final detail = logs.map((log) => log.getMessage()).join('\n');
        throw StateError('Audio mixing failed: ${detail.isEmpty ? returnCode : detail}');
      }

      final output = File(outputPath);
      if (!await output.exists() || await output.length() < 128) {
        throw StateError('FFmpeg finished without creating a valid mixed audio file.');
      }
      return outputPath;
    } finally {
      if (await source.exists()) await source.delete();
    }
  }

  Future<File> _downloadInstrumental(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const FormatException('Instrumental track must be a valid HTTP or HTTPS URL.');
    }
    final directory = await getTemporaryDirectory();
    final extension = _audioExtension(uri.path);
    final file = File('${directory.path}/sargam_track_${DateTime.now().microsecondsSinceEpoch}.$extension');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Instrumental download returned HTTP ${response.statusCode}.', uri: uri);
      }
      final sink = file.openWrite();
      await response.pipe(sink);
      if (!await file.exists() || await file.length() < 128) {
        throw StateError('Downloaded instrumental track is empty or invalid.');
      }
      return file;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  String _audioExtension(String path) {
    final extension = path.split('.').last.toLowerCase();
    const allowed = {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac'};
    return allowed.contains(extension) ? extension : 'audio';
  }

  String _quote(String value) =>
      '"${value.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';
}
