import 'browser_microphone_permission_stub.dart'
    if (dart.library.html) 'browser_microphone_permission_web.dart' as platform;

Future<void> requestBrowserMicrophonePermission() =>
    platform.requestBrowserMicrophonePermission();
