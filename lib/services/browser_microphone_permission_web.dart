import 'dart:html' as html;

Future<void> requestBrowserMicrophonePermission() async {
  final devices = html.window.navigator.mediaDevices;
  if (devices == null) {
    throw StateError('This browser does not provide microphone access. Open SargamStar in a supported browser over HTTPS.');
  }
  final stream = await devices.getUserMedia({'audio': true});
  for (final track in stream.getTracks()) {
    track.stop();
  }
}
