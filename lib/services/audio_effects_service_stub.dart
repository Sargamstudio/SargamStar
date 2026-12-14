class AudioEffectsService {
  bool get isSupported => false;
  Future<String> process({
    required String inputPath,
    required String preset,
    required double reverbMix,
    double voiceVolume = 1,
    double syncMs = 0,
    double denoiseStrength = 0,
    double eqTone = 0.5,
    int pitchShiftSemitones = 0,
  }) async {
    throw UnsupportedError('Offline voice effects are available in the Android app. Web audio processing is not enabled yet.');
  }
}
