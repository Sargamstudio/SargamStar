import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'gift_animation_queue_manager.dart';
import 'gift_combo_banner.dart';

enum _GiftVisualType { roseBurst, royalCrown, sportsCar, goldenDragon, grandFireworks, classic }

_GiftVisualType _giftVisualType(GiftEvent event) {
  switch (event.giftCode.toLowerCase()) {
    case 'red_rose':
    case 'rose_bouquet':
      return _GiftVisualType.roseBurst;
    case 'royal_crown':
      return _GiftVisualType.royalCrown;
    case 'sports_car':
      return _GiftVisualType.sportsCar;
    case 'golden_dragon':
      return _GiftVisualType.goldenDragon;
    case 'fireworks':
      return _GiftVisualType.grandFireworks;
    default:
      return _GiftVisualType.classic;
  }
}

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

  // Gifts above 50 coins get a visible premium VFX sequence. Higher tiers
  // receive a longer celebration while the 1–50 coin gifts stay lightweight.
  Duration get _duration {
    final price = widget.event.coinPrice;
    if (price >= 5000) return const Duration(milliseconds: 6200);
    if (price >= 500) return const Duration(milliseconds: 4800);
    if (price > 50) return const Duration(milliseconds: 3000);
    return const Duration(milliseconds: 1900);
  }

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
    final visualType = _giftVisualType(e);
    final luxury = e.coinPrice >= 500;
    final medium = e.coinPrice > 50 && e.coinPrice < 500;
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
                child: GiftComboBanner(
                  sender: e.sender,
                  receiver: e.receiver,
                  giftIcon: e.giftIcon,
                  comboCount: e.quantity * e.comboCount,
                  senderAvatarUrl: e.senderAvatarUrl,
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
                            visualType: visualType,
                          ),
                        ),
                        if (medium || luxury)
                          Positioned(
                            top: size.height * .105,
                            left: 14,
                            right: 14,
                            child: _MarqueeLabel(
                              text: luxury
                                  ? '✦  ${e.giftName}  ×${e.quantity}  •  FOR ${e.receiver.toUpperCase()}  ✦'
                                  : '✦  SPECIAL GIFT  •  ${e.giftName.toUpperCase()}  ×${e.quantity}  ✦',
                            ),
                          ),
                        if (luxury)
                          Center(
                            child: _HeroGift3D(
                              progress: t,
                              icon: e.giftIcon,
                              name: e.giftName,
                              quantity: e.quantity,
                              seed: seed,
                              scale: 1.0,
                              luxury: true,
                              showName: true,
                            ),
                          )
                        else
                          _CurvedSeatGiftFlight(
                            progress: t,
                            size: size,
                            icon: e.giftIcon,
                            receiver: e.receiver,
                            receiverAvatarUrl: e.receiverAvatarUrl,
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


class _CurvedSeatGiftFlight extends StatelessWidget {
  const _CurvedSeatGiftFlight({
    required this.progress, required this.size, required this.icon,
    required this.receiver, this.receiverAvatarUrl,
  });
  final double progress;
  final Size size;
  final String icon, receiver;
  final String? receiverAvatarUrl;

  @override
  Widget build(BuildContext context) {
    final start = Offset(42, size.height - 145);
    final control1 = Offset(size.width * .18, size.height * .35);
    final control2 = Offset(size.width * .72, size.height * .20);
    final end = Offset(size.width - 58, size.height * .34);
    final t = Curves.easeInOutCubic.transform(progress);
    final point = _cubic(start, control1, control2, end, t);
    final burst = (progress > .82 ? (progress - .82) / .18 : 0.0).clamp(0.0, 1.0);
    return Stack(children: [
      Positioned.fill(child: CustomPaint(
        painter: _CurvedGiftTrailPainter(start:start, control1:control1, control2:control2, end:end, progress:t),
      )),
      Positioned(
        left: point.dx - 30, top: point.dy - 30,
        child: Transform.rotate(
          angle: (1-t) * -.32,
          child: Transform.scale(
            scale: .65 + .45 * Curves.easeOutBack.transform(t),
            child: Text(icon, style: const TextStyle(fontSize: 52,
              shadows:[Shadow(color:Color(0xFFFFD700),blurRadius:22)])),
          ),
        ),
      ),
      if (burst > 0)
        Positioned(
          left:end.dx-27, top:end.dy-27,
          child: Opacity(opacity:burst, child: Container(
            width:54,height:54,decoration:BoxDecoration(shape:BoxShape.circle,
              border:Border.all(color:const Color(0xFFFFD700),width:2),
              boxShadow:const [BoxShadow(color:Color(0xFFFFD700),blurRadius:24,spreadRadius:5)]),
            alignment:Alignment.center,child:const Icon(Icons.auto_awesome,color:Color(0xFFFFE58A),size:30))),
        ),
      Positioned(left:end.dx-24,top:end.dy+35,child:Column(children:[
        CircleAvatar(radius:18,backgroundImage:receiverAvatarUrl!=null&&receiverAvatarUrl!.isNotEmpty?NetworkImage(receiverAvatarUrl!):null,
          child:receiverAvatarUrl==null||receiverAvatarUrl!.isEmpty?const Icon(Icons.person,size:18):null),
        const SizedBox(height:3),
        Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:2),
          decoration:BoxDecoration(color:const Color(0xCC1A1625),borderRadius:BorderRadius.circular(9)),
          child:Text(receiver,maxLines:1,overflow:TextOverflow.ellipsis,
            style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w700))),
      ])),
    ]);
  }

  Offset _cubic(Offset a, Offset b, Offset c, Offset d, double t) {
    final u=1-t;
    return a*(u*u*u)+b*(3*u*u*t)+c*(3*u*t*t)+d*(t*t*t);
  }
}

class _CurvedGiftTrailPainter extends CustomPainter {
  const _CurvedGiftTrailPainter({required this.start,required this.control1,required this.control2,required this.end,required this.progress});
  final Offset start,control1,control2,end;
  final double progress;
  @override
  void paint(Canvas canvas,Size size) {
    final path=Path()..moveTo(start.dx,start.dy)..cubicTo(control1.dx,control1.dy,control2.dx,control2.dy,end.dx,end.dy);
    final metric=path.computeMetrics().first;
    final partial=metric.extractPath(0,metric.length*progress);
    canvas.drawPath(partial,Paint()..color=const Color(0x99FFD700)..style=PaintingStyle.stroke..strokeWidth=3..strokeCap=StrokeCap.round..maskFilter=const MaskFilter.blur(BlurStyle.normal,3));
  }
  @override
  bool shouldRepaint(covariant _CurvedGiftTrailPainter old) => old.progress!=progress;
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
  const _GiftParticlePainter({required this.progress, required this.seed, required this.luxury, required this.visualType});
  final double progress;
  final int seed;
  final bool luxury;
  final _GiftVisualType visualType;

  void _paintSignatureEffect(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .43);
    final p = progress.clamp(0.0, 1.0);
    final fade = (1 - p * .72).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;
    switch (visualType) {
      case _GiftVisualType.roseBurst:
        // Soft falling rose petals around the normal gift flight.
        for (var i = 0; i < 34; i++) {
          final phase = i * 2.399;
          final x = (center.dx + math.sin(phase) * (35 + (i % 7) * 15) + math.sin(p * 5 + phase) * 18) % size.width;
          final y = ((p * (size.height + 80) * (0.55 + (i % 5) * .12) + i * 29) % (size.height + 50)) - 25;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(math.sin(p * 7 + phase) * .9);
          paint.color = (i.isEven ? const Color(0xFFFF668F) : const Color(0xFFFFC0D0)).withValues(alpha: fade);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 7 + i % 4, height: 13 + i % 5), paint);
          canvas.restore();
        }
        break;
      case _GiftVisualType.royalCrown:
        // A rotating royal halo with bright jewel points.
        final halo = Paint()..style = PaintingStyle.stroke..strokeWidth = 2
          ..color = const Color(0xFFFFD76B).withValues(alpha: fade);
        canvas.drawCircle(center, 72 + 12 * math.sin(p * math.pi * 2), halo);
        for (var i = 0; i < 8; i++) {
          final a = p * math.pi * 2 + i * math.pi / 4;
          final point = center + Offset(math.cos(a) * 86, math.sin(a) * 86);
          paint.color = i.isEven ? const Color(0xFFFFF1AE) : const Color(0xFFFF9B3D);
          canvas.drawCircle(point, 2.5 + 1.5 * math.sin(p * math.pi * 4).abs(), paint);
        }
        break;
      case _GiftVisualType.sportsCar:
        // Fast horizontal speed lanes, kept behind the moving car icon.
        for (var i = 0; i < 12; i++) {
          final y = size.height * (.24 + i * .045);
          final x = (p * size.width * 2.2 + i * 83) % (size.width + 100) - 50;
          final streak = Paint()..color = const Color(0xFFFF754A).withValues(alpha: .12 + .24 * fade)
            ..strokeWidth = 1.2 + (i % 3);
          canvas.drawLine(Offset(x - 46, y), Offset(x + 12, y), streak);
        }
        break;
      case _GiftVisualType.goldenDragon:
        // Warm flame arcs and embers frame the dragon without covering room UI.
        for (var i = 0; i < 26; i++) {
          final a = i * math.pi * 2 / 26 + p * 1.7;
          final radius = 88 + 18 * math.sin(p * math.pi * 3 + i);
          final point = center + Offset(math.cos(a) * radius, math.sin(a) * radius);
          paint.color = (i.isEven ? const Color(0xFFFFD36B) : const Color(0xFFFF713D)).withValues(alpha: fade);
          canvas.drawCircle(point, 2 + (i % 4) * .7, paint);
        }
        final flame = Paint()..style = PaintingStyle.stroke..strokeWidth = 3
          ..color = const Color(0xFFFF9A45).withValues(alpha: .35 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
        canvas.drawOval(Rect.fromCenter(center: center, width: 230 + p * 30, height: 290 + p * 30), flame);
        break;
      case _GiftVisualType.grandFireworks:
        // Three staggered radial firework bursts.
        for (var burst = 0; burst < 3; burst++) {
          final local = ((p * 1.35 - burst * .28) / .72).clamp(0.0, 1.0);
          if (local <= 0 || local >= 1) continue;
          final origin = center + Offset((burst - 1) * size.width * .22, (burst - 1) * -48.0);
          final radius = 18 + local * (72 + burst * 18);
          final alpha = (1 - local) * fade;
          for (var ray = 0; ray < 18; ray++) {
            final a = ray * math.pi * 2 / 18 + burst * .3;
            final end = origin + Offset(math.cos(a) * radius, math.sin(a) * radius);
            final rayPaint = Paint()..color = (ray.isEven ? const Color(0xFFFFE9A6) : const Color(0xFFFF70B5)).withValues(alpha: alpha)
              ..strokeWidth = 1.6..strokeCap = StrokeCap.round;
            canvas.drawLine(origin, end, rayPaint);
            canvas.drawCircle(end, 2.1, Paint()..color = rayPaint.color);
          }
        }
        break;
      case _GiftVisualType.classic:
        break;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    _paintSignatureEffect(canvas, size);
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
      oldDelegate.progress != progress || oldDelegate.seed != seed || oldDelegate.luxury != luxury || oldDelegate.visualType != visualType;
}
