import 'package:flutter_webrtc/flutter_webrtc.dart' show MediaStreamTrack;
import 'package:livekit_client/livekit_client.dart';
import 'package:web/web.dart' as web;

/// Browser-side Web Audio processor. LiveKit publishes this processed track,
/// so every subscribed room member hears the selected effect.
class PartyVoiceEffectProcessor implements TrackProcessor<AudioProcessorOptions> {
  dynamic _context;
  dynamic _source;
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

  @override
  String get name => 'sargam-party-voice-effects';

  @override
  MediaStreamTrack? get processedTrack => _processedTrack as MediaStreamTrack?;

  void setEffect(String effect) {
    _selectedEffect = effect;
    _applyEffect();
  }

  @override
  Future<void> init(AudioProcessorOptions options) async {
    final context = options.audioContext;
    if (context == null) {
      throw StateError('Live voice effects are unavailable in this browser session.');
    }
    _context = context;
    final inputStream = web.MediaStream();
    inputStream.addTrack(options.track as dynamic);
    _source = _context.createMediaStreamSource(inputStream);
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

    _source.connect(_filter);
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
    for (final node in [_source, _filter, _delay, _feedback, _dry, _wet, _oscillator, _modulator]) {
      try { node?.disconnect(); } catch (_) {}
    }
    _context = null;
    _source = null;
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
