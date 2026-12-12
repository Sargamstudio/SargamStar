import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

import 'audio_file_access_stub.dart'
    if (dart.library.io) 'audio_file_access_io.dart'
    if (dart.library.html) 'audio_file_access_web.dart' as platform;

Future<bool> recordingExists(String path) => platform.recordingExists(path);
Future<Uint8List> readRecordingBytes(String path) => platform.readRecordingBytes(path);
Future<void> deleteRecordingFile(String path) => platform.deleteRecordingFile(path);
Future<void> playRecordingFile(AudioPlayer player, String path) => platform.playRecordingFile(player, path);
Future<String> createRecordingFromBytes(Uint8List bytes) => platform.createRecordingFromBytes(bytes);
