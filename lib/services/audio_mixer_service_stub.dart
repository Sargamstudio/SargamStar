class AudioMixerService {
  bool get isSupported => false;

  Future<String> mix({
    required String vocalPath,
    required String instrumentalUrl,
    double voiceVolume = 1,
    double musicVolume = 0.55,
    double vocalOffsetMs = 0,
  }) async {
    throw UnsupportedError(
      'Offline FFmpeg mixing is not available in this browser build yet.',
    );
  }
}
