import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'gift_animation_queue_manager.dart';
import 'tiny_sender_combo_pill.dart';
import 'seat_fly_particle_effect.dart';

class GiftAnimationOverlay extends StatefulWidget {
  const GiftAnimationOverlay({super.key, required this.event, required this.onFinished});
  final GiftEvent event;
  final VoidCallback onFinished;
  @override
  State<GiftAnimationOverlay> createState() => _GiftAnimationOverlayState();
}

class _GiftAnimationOverlayState extends State<GiftAnimationOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _showSenderIntro = true;
  Duration get _duration => widget.event.coinPrice < 50
    ? const Duration(milliseconds: 1500)
    : widget.event.coinPrice < 500
      ? const Duration(milliseconds: 3500)
      : const Duration(milliseconds: 4800);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener((status) { if (status == AnimationStatus.completed) widget.onFinished(); });
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _showSenderIntro = false);
      _controller.forward();
    });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final low = e.coinPrice < 50;
    final medium = e.coinPrice >= 50 && e.coinPrice < 500;
    return IgnorePointer(
      child: Material(
        color: Colors.transparent,
        child: LayoutBuilder(builder: (context, bounds) => Stack(
          fit: StackFit.expand,
          children: [
            if (_showSenderIntro)
              Positioned(left: 14, bottom: 82, child: TinySenderComboPill(
                sender: e.sender, receiver: e.receiver, quantity: e.quantity, avatarUrl: e.senderAvatarUrl))
            else ...[
            if (!low) DecoratedBox(decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment.center, radius: 1,
                colors: [const Color(0x44FFB347), const Color(0x229B315E), Colors.transparent]),
            )),
            AnimatedBuilder(animation: _controller, builder: (context, _) =>
              CustomPaint(painter: _GiftSparkPainter(_controller.value, e.coinPrice >= 500), size: Size.infinite)),
            if (low) ...[
              Positioned(left: 14, bottom: 82, child: TinySenderComboPill(
                sender: e.sender, receiver: e.receiver, quantity: e.quantity, avatarUrl: e.senderAvatarUrl)),
              Positioned(left: bounds.maxWidth * .12, right: bounds.maxWidth * .12, bottom: bounds.maxHeight * .16, height: 120,
                child: const SeatFlyParticleEffect()),
              Positioned(left: 18, bottom: 128, child: AnimatedBuilder(animation: _controller, builder: (_, __) =>
                Transform.scale(scale: .7 + .45 * math.sin(_controller.value * math.pi),
                  child: Text(e.giftIcon, style: const TextStyle(fontSize: 48,
                    shadows: [Shadow(color: Color(0xFFFFD66B), blurRadius: 18)]))))),
              Positioned(right: 22, bottom: 138, child: Text('×${e.quantity}',
                style: const TextStyle(color: Color(0xFFFFD66B), fontSize: 18, fontWeight: FontWeight.w900))),
            ] else if (medium) ...[
              Center(child: FractionallySizedBox(widthFactor: .78, heightFactor: .65,
                child: AnimatedBuilder(animation: _controller, builder: (_, child) =>
                  Transform.scale(scale: .82 + .18 * Curves.easeOutBack.transform(_controller.value), child: child),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                        colors: [Color(0xEE4D194E), Color(0xEE211A3D), Color(0xEE8B4B20)]),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFFFD66B), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x88FFB347), blurRadius: 28, spreadRadius: 3)],
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(e.giftIcon, style: const TextStyle(fontSize: 76, shadows: [Shadow(color: Color(0xFFFFD66B), blurRadius: 22)])),
                      const SizedBox(height: 10),
                      Text('✨ ${e.giftName} x${e.quantity} gifted to ${e.receiver} ✨',
                        textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFE9A6), fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 14),
                      TinySenderComboPill(sender: e.sender, receiver: e.receiver, quantity: e.quantity, avatarUrl: e.senderAvatarUrl),
                    ]),
                  )))),
            ] else ...[
              Positioned(top: 48, left: 12, right: 12, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFF6D77A), Color(0xFF9D5A1C), Color(0xFFF6D77A)]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFFF0B4), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0xAAFFB347), blurRadius: 24)],
                ),
                child: Text('✨ ${e.sender} gifted ${e.giftName} to ${e.receiver}! ✨',
                  textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF32152B), fontWeight: FontWeight.w900, fontSize: 15)),
              )),
              Center(child: AnimatedBuilder(animation: _controller, builder: (_, __) =>
                Transform.scale(scale: .7 + .35 * math.sin(_controller.value * math.pi),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(e.giftIcon, style: const TextStyle(fontSize: 116, shadows: [Shadow(color: Color(0xFFFFD66B), blurRadius: 35)])),
                    Text('×${e.quantity}', style: const TextStyle(color: Color(0xFFFFE9A6), fontSize: 24, fontWeight: FontWeight.w900)),
                  ])))),
              Positioned(left: 14, bottom: 82, child: TinySenderComboPill(
                sender: e.sender, receiver: e.receiver, quantity: e.quantity, avatarUrl: e.senderAvatarUrl)),
            ],
          ],
        )),
      ),
    );
  }
}

class _GiftSparkPainter extends CustomPainter {
  const _GiftSparkPainter(this.progress, this.luxury);
  final double progress;
  final bool luxury;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..strokeWidth = 2;
    final count = luxury ? 100 : 44;
    for (var i = 0; i < count; i++) {
      final seed = i * 17.31;
      final x = (math.sin(seed) * .5 + .5) * size.width;
      final y = (math.cos(seed * .73) * .5 + .5) * size.height;
      final drift = progress * (luxury ? 150 : 70);
      p.color = (i % 2 == 0 ? const Color(0xFFFFD66B) : const Color(0xFFFF6FA5)).withValues(alpha: .7 * (1 - progress * .55));
      canvas.drawCircle(Offset((x + drift) % size.width, (y - drift + size.height) % size.height), 1.4 + (i % 3), p);
    }
  }
  @override
  bool shouldRepaint(covariant _GiftSparkPainter oldDelegate) => oldDelegate.progress != progress || oldDelegate.luxury != luxury;
}
