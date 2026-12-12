import 'dart:html' as html;
import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

Future<bool> recordingExists(String path) async => path.startsWith('blob:');
Future<Uint8List> readRecordingBytes(String path) async {
  final response = await html.HttpRequest.request(path, responseType: 'arraybuffer');
  final data = response.response;
  if (data is ByteBuffer) return data.asUint8List();
  throw StateError('Could not read the browser recording.');
}
Future<void> deleteRecordingFile(String path) async {
  if (path.startsWith('blob:')) html.Url.revokeObjectUrl(path);
}
Future<void> playRecordingFile(AudioPlayer player, String path) => player.setUrl(path);
Future<String> createRecordingFromBytes(Uint8List bytes) async {
  final blob = html.Blob(<Object>[bytes], 'audio/webm');
  return html.Url.createObjectUrlFromBlob(blob);
}
