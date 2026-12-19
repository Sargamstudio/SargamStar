import 'dart:collection';
import 'package:flutter/foundation.dart';

@immutable
class GiftEvent {
  const GiftEvent({
    required this.id, required this.sender, required this.receiver,
    required this.giftName, required this.giftIcon, required this.giftCode,
    required this.quantity, required this.coinPrice,
    this.senderAvatarUrl, this.receiverAvatarUrl, this.animationVideoUrl, this.comboCount = 1,
  });
  final String id, sender, receiver, giftName, giftIcon, giftCode;
  final int quantity, coinPrice;
  final String? senderAvatarUrl, receiverAvatarUrl, animationVideoUrl;
  final int comboCount;

  GiftEvent copyWith({int? comboCount}) => GiftEvent(
    id:id,sender:sender,receiver:receiver,giftName:giftName,giftIcon:giftIcon,
    giftCode:giftCode,quantity:quantity,coinPrice:coinPrice,
    senderAvatarUrl:senderAvatarUrl,receiverAvatarUrl:receiverAvatarUrl,animationVideoUrl:animationVideoUrl,
    comboCount:comboCount ?? this.comboCount,
  );

  factory GiftEvent.fromPayload(Map<String, dynamic> payload, {required String id, required int fallbackPrice}) {
    int readInt(dynamic v, int fallback) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
    return GiftEvent(
      id: id,
      sender: payload['sender']?.toString() ?? 'A singer',
      receiver: payload['receiver']?.toString() ?? 'a room member',
      giftName: payload['giftName']?.toString() ?? payload['gift_name']?.toString() ?? payload['gift_code']?.toString() ?? 'Gift',
      giftIcon: payload['giftIcon']?.toString() ?? payload['gift_icon']?.toString() ?? '🎁',
      giftCode: payload['gift_code']?.toString() ?? '',
      quantity: readInt(payload['quantity'], 1).clamp(1, 9999),
      coinPrice: readInt(payload['coin_price'], readInt(payload['gift_star_value'], fallbackPrice)).clamp(0, 100000000),
      senderAvatarUrl: payload['sender_avatar_url']?.toString(),
      receiverAvatarUrl: payload['receiver_avatar_url']?.toString(),
      animationVideoUrl: payload['animation_video_url']?.toString(),
    );
  }
}

class GiftAnimationQueueManager extends ChangeNotifier {
  final Queue<GiftEvent> _queue = Queue<GiftEvent>();
  GiftEvent? _active;
  bool _disposed = false;
  GiftEvent? _lastEnqueued;
  DateTime? _lastEnqueuedAt;
  int _comboCount = 0;
  GiftEvent? get active => _active;
  int get pendingCount => _queue.length;

  void enqueue(GiftEvent event) {
    if (_disposed) return;
    final now = DateTime.now();
    final previous = _lastEnqueued;
    final sameCombo = previous != null && _lastEnqueuedAt != null &&
        now.difference(_lastEnqueuedAt!) <= const Duration(seconds: 3) &&
        previous.sender == event.sender && previous.receiver == event.receiver &&
        previous.giftCode == event.giftCode;
    _comboCount = sameCombo ? _comboCount + 1 : 1;
    final queued = event.copyWith(comboCount: _comboCount);
    _lastEnqueued = queued;
    _lastEnqueuedAt = now;
    _queue.addLast(queued);
    _startNext();
  }

  void _startNext() {
    if (_disposed || _active != null || _queue.isEmpty) return;
    _active = _queue.removeFirst();
    notifyListeners();
  }

  void complete(String eventId) {
    if (_disposed || _active?.id != eventId) return;
    _active = null;
    _startNext();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _queue.clear();
    _active = null;
    _lastEnqueued = null;
    _lastEnqueuedAt = null;
    super.dispose();
  }
}
