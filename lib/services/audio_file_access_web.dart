import 'dart:html' as html;
import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

final Set<String> _activeRecordingUrls = <String>{};

Future<bool> recordingExists(String path) async =>
    path.startsWith('blob:') || _activeRecordingUrls.contains(path);

Future<Uint8List> readRecordingBytes(String path) async {
  if (!path.startsWith('blob:') && !_activeRecordingUrls.contains(path)) {
    throw StateError('This browser recording is no longer available. Save it to your cloud account before closing this tab.');
  }
  final response = await html.HttpRequest.request(path, responseType: 'arraybuffer');
  final data = response.response;
  if (data is ByteBuffer) return data.asUint8List();
  throw StateError('Could not read the browser recording.');
}

Future<void> deleteRecordingFile(String path) async {
  if (path.startsWith('blob:') || _activeRecordingUrls.remove(path)) {
    html.Url.revokeObjectUrl(path);
    _activeRecordingUrls.remove(path);
  }
}

Future<void> playRecordingFile(AudioPlayer player, String path) =>
    player.setUrl(path);

Future<String> createRecordingFromBytes(Uint8List bytes) async {
  final blob = html.Blob(<Object>[bytes], 'audio/webm');
  final url = html.Url.createObjectUrlFromBlob(blob);
  _activeRecordingUrls.add(url);
  return url;
}
