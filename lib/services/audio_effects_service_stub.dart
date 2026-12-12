class AudioEffectsService {
  bool get isSupported => false;
  Future<String> process({
    required String inputPath,
    required String preset,
    required double reverbMix,
  }) async {
    throw UnsupportedError('Offline voice effects are available in the Android app. Web audio processing is not enabled yet.');
  }
}