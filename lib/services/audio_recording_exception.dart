class AudioRecordingException implements Exception {
  const AudioRecordingException(this.message);
  final String message;
  @override
  String toString() => message;
}
