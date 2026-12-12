import 'dart:typed_data';
import 'package:just_audio/just_audio.dart';

Future<bool> recordingExists(String path) async => false;
Future<Uint8List> readRecordingBytes(String path) async => throw UnsupportedError('Audio files are not supported on this platform.');
Future<void> deleteRecordingFile(String path) async {}
Future<void> playRecordingFile(AudioPlayer player, String path) async => throw UnsupportedError('Audio playback is not supported on this platform.');
Future<String> createRecordingFromBytes(Uint8List bytes) async => throw UnsupportedError('Audio recording is not supported on this platform.');
