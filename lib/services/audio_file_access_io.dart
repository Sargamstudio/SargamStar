import 'dart:io';
import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

Future<bool> recordingExists(String path) => File(path).exists();
Future<Uint8List> readRecordingBytes(String path) => File(path).readAsBytes();
Future<void> deleteRecordingFile(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}
Future<void> playRecordingFile(AudioPlayer player, String path) => player.setFilePath(path);
Future<String> createRecordingFromBytes(Uint8List bytes) async => throw UnsupportedError('Byte-based recording is only used by the web recorder.');
