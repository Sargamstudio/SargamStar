import 'dart:async';

/// Prevents duplicate navigation actions during a short transition window.
class TapThrottle {
  TapThrottle({this.window = const Duration(milliseconds: 450)});
  final Duration window;
  DateTime? _lastTap;
  bool tryAcquire() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) < window) return false;
    _lastTap = now;
    return true;
  }
}

/// Lets the first room frame paint before network and voice initialization.
class PartyRoomEntryManager {
  bool _started = false;
  bool _disposed = false;

  Future<void> start({
    required Future<void> Function() connect,
    required Future<void> Function() afterLayout,
  }) async {
    if (_started || _disposed) return;
    _started = true;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (_disposed) return;
    try {
      await connect();
    } catch (_) {
      // The screen owns user-visible connection errors.
    }
    if (_disposed) return;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (_disposed) return;
    await afterLayout();
  }

  void dispose() => _disposed = true;
}
