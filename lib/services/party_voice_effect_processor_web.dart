import 'package:flutter_webrtc/flutter_webrtc.dart' show MediaStreamTrack;
import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;

/// Browser-side Web Audio processor. LiveKit publishes this processed track,
/// so every subscribed room member hears the selected effect.
class PartyVoiceEffectProcessor implements TrackProcessor<AudioProcessorOptions> {
  dynamic _context;
  dynamic _source;
  dynamic _inputGain;
  dynamic _filter;
  dynamic _delay;
  dynamic _feedback;
  dynamic _dry;
  dynamic _wet;
  dynamic _destination;
  dynamic _oscillator;
  dynamic _modulator;
  dynamic _processedTrack;
  String _selectedEffect = 'original';
  double _voiceVolume = 1.0;

  @override
  String get name => 'sargam-party-voice-effects';

  @override
  MediaStreamTrack? get processedTrack => _processedTrack as MediaStreamTrack?;

  void setEffect(String effect) {
    _selectedEffect = effect.toLowerCase();
    _applyEffect();
  }

  void setVoiceVolume(double volume) {
    _voiceVolume = volume.clamp(0.0, 1.0).toDouble();
    if (_inputGain != null) _inputGain.gain.value = _voiceVolume;
  }

  /// Create/resume Web Audio while the user's microphone tap still has
  /// browser user activation. LiveKit may connect over the network afterward.
  Future<void> prepare() async {
    _context ??= web.AudioContext();
    await _context.resume();
  }

  @override
  Future<void> init(AudioProcessorOptions options) async {
    _context ??= web.AudioContext();
    final inputStream = web.MediaStream();
    // flutter_webrtc wraps the browser's native MediaStreamTrack in
    // MediaStreamTrackWeb. Pass its underlying JS track to package:web;
    // passing the Dart wrapper directly makes the browser reject addTrack().
    final rtcTrack = options.track as dynamic;
    final nativeTrack = rtcTrack.jsTrack as web.MediaStreamTrack;
    if (nativeTrack.kind != 'audio' || nativeTrack.readyState == 'ended') {
      throw StateError('The microphone audio track is unavailable. Please try singing again.');
    }
    inputStream.addTrack(nativeTrack);
    _source = _context.createMediaStreamSource(inputStream);
    _inputGain = _context.createGain();
    _inputGain.gain.value = _voiceVolume;
    _filter = _context.createBiquadFilter();
    _delay = _context.createDelay(1.0);
    _feedback = _context.createGain();
    _dry = _context.createGain();
    _wet = _context.createGain();
    _destination = _context.createMediaStreamDestination();
    _oscillator = _context.createOscillator();
    _modulator = _context.createGain();

    _filter.type = 'allpass';
    _filter.frequency.value = 12000;
    _filter.Q.value = 0.0001;
    _delay.delayTime.value = 0.22;
    _feedback.gain.value = 0;
    _dry.gain.value = 1;
    _wet.gain.value = 0;

    _source.connect(_inputGain);
    _inputGain.connect(_filter);
    _filter.connect(_dry);
    _dry.connect(_destination);
    _filter.connect(_delay);
    _delay.connect(_feedback);
    _feedback.connect(_delay);
    _delay.connect(_wet);
    _wet.connect(_destination);

    // A low-rate amplitude modulation gives the Robot preset its characteristic
    // synthetic pulse. The oscillator is local to the sender's audio graph.
    _oscillator.frequency.value = 34;
    _modulator.gain.value = 0;
    _oscillator.connect(_modulator);
    _modulator.connect(_dry.gain);
    _oscillator.start();

    _processedTrack = _destination.stream.getAudioTracks()[0];
    await _context.resume();
    _applyEffect();
  }

  void _applyEffect() {
    if (_filter == null) return;
    _filter.type = 'allpass';
    _filter.frequency.value = 12000;
    _filter.Q.value = 0.0001;
    _delay.delayTime.value = 0.22;
    _feedback.gain.value = 0;
    _dry.gain.value = 1;
    _wet.gain.value = 0;
    _modulator.gain.value = 0;

    switch (_selectedEffect) {
      case 'studio':
        _delay.delayTime.value = 0.065;
        _feedback.gain.value = 0.24;
        _dry.gain.value = 0.94;
        _wet.gain.value = 0.24;
        break;
      case 'ktv':
        _delay.delayTime.value = 0.12;
        _feedback.gain.value = 0.42;
        _dry.gain.value = 0.84;
        _wet.gain.value = 0.38;
        break;
      case 'concert':
        _delay.delayTime.value = 0.24;
        _feedback.gain.value = 0.58;
        _dry.gain.value = 0.78;
        _wet.gain.value = 0.68;
        break;
      case 'hall':
        _delay.delayTime.value = 0.19;
        _feedback.gain.value = 0.62;
        _dry.gain.value = 0.82;
        _wet.gain.value = 0.58;
        break;
      case 'warm':
        _filter.type = 'lowshelf';
        _filter.frequency.value = 260;
        _filter.Q.value = 0.7;
        _dry.gain.value = 1;
        break;
      case 'echo':
        _delay.delayTime.value = 0.28;
        _feedback.gain.value = 0.38;
        _dry.gain.value = 0.88;
        _wet.gain.value = 0.52;
        break;
      case 'reverb':
        _delay.delayTime.value = 0.075;
        _feedback.gain.value = 0.58;
        _dry.gain.value = 0.82;
        _wet.gain.value = 0.62;
        break;
      case 'radio':
        _filter.type = 'bandpass';
        _filter.frequency.value = 1450;
        _filter.Q.value = 0.9;
        _dry.gain.value = 0.95;
        _delay.delayTime.value = 0.025;
        _feedback.gain.value = 0.08;
        _wet.gain.value = 0.12;
        break;
      case 'robot':
        _filter.type = 'bandpass';
        _filter.frequency.value = 1050;
        _filter.Q.value = 0.75;
        _delay.delayTime.value = 0.035;
        _feedback.gain.value = 0.22;
        _dry.gain.value = 0.72;
        _wet.gain.value = 0.28;
        _modulator.gain.value = 0.42;
        break;
      case 'original':
      default:
        break;
    }
  }

  @override
  Future<void> restart(AudioProcessorOptions options) async {
    await destroy();
    await init(options);
  }

  @override
  Future<void> onPublish(Room room) async {}

  @override
  Future<void> onUnpublish() async {}

  @override
  Future<void> destroy() async {
    try { _oscillator?.stop(); } catch (_) {}
    for (final node in [_source, _inputGain, _filter, _delay, _feedback, _dry, _wet, _oscillator, _modulator]) {
      try { node?.disconnect(); } catch (_) {}
    }
    _context = null;
    _source = null;
    _inputGain = null;
    _filter = null;
    _delay = null;
    _feedback = null;
    _dry = null;
    _wet = null;
    _destination = null;
    _oscillator = null;
    _modulator = null;
    _processedTrack = null;
  }
}
