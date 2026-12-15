import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'gift_animation_queue_manager.dart';
import 'tiny_sender_combo_pill.dart';

/// Full-screen, pointer-transparent gift spectacle. Each gift uses its own
/// icon/code and deterministic motion seed so queued gifts never share state.
class GiftAnimationOverlay extends StatefulWidget {
  const GiftAnimationOverlay({super.key, required this.event, required this.onFinished});
  final GiftEvent event;
  final VoidCallback onFinished;

  @override
  State<GiftAnimationOverlay> createState() => _GiftAnimationOverlayState();
}

class _GiftAnimationOverlayState extends State<GiftAnimationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _showSenderIntro = true;
  bool _finished = false;

  Duration get _duration => widget.event.coinPrice < 50
      ? const Duration(milliseconds: 2200)
      : widget.event.coinPrice < 500
          ? const Duration(milliseconds: 3500)
          : const Duration(milliseconds: 4800);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_finished) {
          _finished = true;
          widget.onFinished();
        }
      });
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _showSenderIntro = false);
      _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final luxury = e.coinPrice >= 500;
    final medium = e.coinPrice >= 50 && !luxury;
    final size = MediaQuery.sizeOf(context);
    final seed = e.giftCode.hashCode.abs() % 997;
    return IgnorePointer(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_showSenderIntro)
              Positioned(
                left: 14,
                bottom: 82,
                child: TinySenderComboPill(
                  sender: e.sender,
                  receiver: e.receiver,
                  quantity: e.quantity,
                  avatarUrl: e.senderAvatarUrl,
                ),
              )
            else
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;
                  final fadeIn = Curves.easeOut.transform((t / .12).clamp(0.0, 1.0));
                  final fadeOut = t > .88 ? (1 - (t - .88) / .12) : 1.0;
                  return Opacity(
                    opacity: (fadeIn * fadeOut).clamp(0.0, 1.0),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (medium || luxury)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(0, -.05 + .12 * math.sin(t * math.pi)),
                                radius: luxury ? 1.05 : .82,
                                colors: [
                                  (luxury ? const Color(0x99FFD36B) : const Color(0x668D48FF)),
                                  const Color(0x223A1C67),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        CustomPaint(
                          painter: _GiftParticlePainter(
                            progress: t,
                            seed: seed,
                            luxury: luxury,
                          ),
                        ),
                        if (luxury)
                          Positioned(
                            top: size.height * .105,
                            left: 14,
                            right: 14,
                            child: _MarqueeLabel(
                              text: '✦  ${e.giftName}  ×${e.quantity}  •  FOR ${e.receiver.toUpperCase()}  ✦',
                            ),
                          ),
                        Center(
                          child: _HeroGift3D(
                            progress: t,
                            icon: e.giftIcon,
                            name: e.giftName,
                            quantity: e.quantity,
                            seed: seed,
                            scale: luxury ? 1.0 : medium ? .82 : .67,
                            luxury: luxury,
                            showName: medium,
                          ),
                        ),
                        if (!luxury)
                          Positioned(
                            left: 22,
                            right: 22,
                            bottom: size.height * (medium ? .16 : .13),
                            child: _ReceiverTag(
                              receiver: e.receiver,
                              quantity: e.quantity,
                              prominent: medium,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroGift3D extends StatelessWidget {
  const _HeroGift3D({
    required this.progress,
    required this.icon,
    required this.name,
    required this.quantity,
    required this.seed,
    required this.scale,
    required this.luxury,
    required this.showName,
  });

  final double progress;
  final String icon;
  final String name;
  final int quantity;
  final int seed;
  final double scale;
  final bool luxury;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final entrance = Curves.easeOutBack.transform((progress / .34).clamp(0.0, 1.0));
    final bob = math.sin(progress * math.pi * 5 + seed) * (1 - progress * .35);
    final tilt = math.sin(progress * math.pi * 4 + seed * .01) * .13;
    final turn = math.sin(progress * math.pi * 2 + seed * .02) * .20;
    final pulse = 1 + .055 * math.sin(progress * math.pi * 8);
    return Transform.translate(
      offset: Offset(math.sin(progress * math.pi * 2 + seed) * 18, bob * 18),
      child: Transform.scale(
        scale: scale * entrance * pulse,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 230,
              height: 230,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 188,
                    height: 188,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        (luxury ? const Color(0xAAFFD36B) : const Color(0x887B55FF)),
                        const Color(0x337B55FF),
                        Colors.transparent,
                      ]),
                      boxShadow: [
                        BoxShadow(
                          color: (luxury ? const Color(0xAAFFC64A) : const Color(0x997A62FF)),
                          blurRadius: luxury ? 58 : 38,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  Transform.rotate(
                    angle: progress * math.pi * 2.2,
                    child: Container(
                      width: 174,
                      height: 174,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (luxury ? const Color(0xFFFFE6A0) : const Color(0xFFB8A6FF)).withValues(alpha: .65),
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .0018)
                      ..rotateY(turn)
                      ..rotateX(math.sin(progress * math.pi * 2 + seed) * .09)
                      ..rotateZ(tilt),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          icon,
                          style: TextStyle(
                            fontSize: luxury ? 118 : 104,
                            height: 1,
                            shadows: [
                              Shadow(
                                color: luxury ? const Color(0xFFFFC64A) : const Color(0xFF8D65FF),
                                blurRadius: 32,
                              ),
                              const Shadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 12)),
                              const Shadow(color: Colors.white70, blurRadius: 4, offset: Offset(-2, -2)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < 4; i++)
                    Transform.rotate(
                      angle: progress * math.pi * 2 + i * math.pi / 2,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          margin: const EdgeInsets.only(top: 5),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i.isEven ? const Color(0xFFFFF2B5) : const Color(0xFFFF83C4),
                            shape: BoxShape.circle,
                            boxShadow: const [BoxShadow(color: Color(0xFFFFD36B), blurRadius: 12)],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (showName) ...[
              const SizedBox(height: 2),
              Text(
                name,
                style: const TextStyle(
                  color: Color(0xFFFFE9B0),
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Color(0xFFFFB347), blurRadius: 16)],
                ),
              ),
            ],
            const SizedBox(height: 5),
            Text(
              '×$quantity',
              style: TextStyle(
                color: luxury ? const Color(0xFFFFE8A3) : Colors.white,
                fontSize: luxury ? 28 : 22,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Color(0xFFFFB347), blurRadius: 16)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarqueeLabel extends StatelessWidget {
  const _MarqueeLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFFF0B3),
            Color(0xFFFFB83D),
            Color(0xFFFFE7A0),
          ]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0xCCFFB52E), blurRadius: 26, spreadRadius: 2)],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: const TextStyle(color: Color(0xFF35152C), fontSize: 13, fontWeight: FontWeight.w900),
        ),
      );
}

class _ReceiverTag extends StatelessWidget {
  const _ReceiverTag({required this.receiver, required this.quantity, required this.prominent});
  final String receiver;
  final int quantity;
  final bool prominent;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: prominent ? 18 : 13, vertical: prominent ? 10 : 7),
          decoration: BoxDecoration(
            color: const Color(0xDD21142F),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xAAFFD36B)),
            boxShadow: const [BoxShadow(color: Color(0x557D4BFF), blurRadius: 18)],
          ),
          child: Text(
            'Gifted to $receiver',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white, fontSize: prominent ? 14 : 12, fontWeight: FontWeight.w800),
          ),
        ),
      );
}

class _GiftParticlePainter extends CustomPainter {
  const _GiftParticlePainter({required this.progress, required this.seed, required this.luxury});
  final double progress;
  final int seed;
  final bool luxury;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final count = luxury ? 110 : 58;
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < count; i++) {
      final a = i * 2.399 + seed * .013;
      final radius = (24 + (i % 17) * 10) * (1 + progress * (luxury ? 2.8 : 1.8));
      final drift = progress * (i.isEven ? 92 : -74);
      final point = Offset(
        center.dx + math.cos(a) * radius + drift,
        center.dy + math.sin(a) * radius - progress * (30 + i % 80),
      );
      final alpha = (.85 * (1 - progress * .65)).clamp(0.0, 1.0);
      paint.color = (i % 3 == 0
              ? const Color(0xFFFFF0B0)
              : i % 3 == 1
                  ? const Color(0xFFFF6FB5)
                  : const Color(0xFF9D8CFF))
          .withValues(alpha: alpha);
      final r = 1.3 + (i % 4) * .8;
      canvas.drawCircle(point, r, paint);
      if (i % 9 == 0) {
        paint.style = PaintingStyle.stroke;
        paint.strokeWidth = 1.2;
        canvas.drawLine(point + Offset(-r * 2, 0), point + Offset(r * 2, 0), paint);
        canvas.drawLine(point + Offset(0, -r * 2), point + Offset(0, r * 2), paint);
        paint.style = PaintingStyle.fill;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GiftParticlePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.seed != seed || oldDelegate.luxury != luxury;
}
