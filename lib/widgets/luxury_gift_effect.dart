import 'dart:math' as math;
import 'package:flutter/material.dart';

class LuxuryGiftEffectOverlay extends StatefulWidget {
  const LuxuryGiftEffectOverlay({
    super.key, required this.sender, required this.receiver,
    required this.giftName, required this.giftIcon, this.giftCode = '', required this.quantity,
    this.senderAvatarUrl, this.receiverAvatarUrl, this.price = 10,
  });
  final String sender, receiver, giftName, giftIcon, giftCode;
  final int quantity, price;
  final String? senderAvatarUrl, receiverAvatarUrl;

  @override
  State<LuxuryGiftEffectOverlay> createState() => _LuxuryGiftEffectOverlayState();
}

class _LuxuryGiftEffectOverlayState extends State<LuxuryGiftEffectOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: Duration(milliseconds: widget.price <= 50 ? 1500 : widget.price <= 200 ? 2200 : widget.price <= 500 ? 3000 : widget.price <= 1000 ? 3800 : 5200),
  )..forward();
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: .3, end: 1.2).chain(CurveTween(curve: Curves.easeOutBack)), weight: 65),
    TweenSequenceItem(tween: Tween(begin: 1.2, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 35),
  ]).animate(_controller);
  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  Color _giftAccent() {
    switch (widget.giftCode) {
      case 'lollipop': return const Color(0xFFFF5AB5);
      case 'red_rose': return const Color(0xFFFF315D);
      case 'heart_beat': return const Color(0xFFFF4C82);
      case 'starlight': return const Color(0xFF75D9FF);
      case 'golden_mic': return const Color(0xFFFFC247);
      case 'love_letter': return const Color(0xFFFF7BA8);
      case 'perfume': return const Color(0xFFB99AFF);
      case 'teddy_bear': return const Color(0xFFFFB36B);
      case 'diamond_ring': return const Color(0xFF8CEBFF);
      case 'angel_wings': return const Color(0xFFE9E5FF);
      case 'sports_car': return const Color(0xFFFF633D);
      case 'royal_crown': return const Color(0xFFFFD84D);
      case 'love_yacht': return const Color(0xFF5BE3E8);
      case 'royal_castle': return const Color(0xFFC5A0FF);
      case 'private_jet': return const Color(0xFFB8D9FF);
      case 'dragon_throne': return const Color(0xFFFF743D);
      case 'galaxy_planet': return const Color(0xFF9B8CFF);
      case 'sargam_universe': return const Color(0xFFFFE68A);
      default: return const Color(0xFFFFD66B);
    }
  }

  Widget _giftSymbol(double t, double size) {
    final icon = Text(widget.giftIcon, style: TextStyle(
      fontSize: size,
      shadows: [Shadow(color: _giftAccent(), blurRadius: 24)],
    ));
    switch (widget.giftCode) {
      case 'lollipop':
      case 'diamond_ring':
      case 'galaxy_planet':
        return Transform.rotate(angle: t * math.pi * 2, child: icon);
      case 'red_rose':
      case 'heart_beat':
      case 'sargam_universe':
        return Transform.scale(scale: 1 + .16 * math.sin(t * math.pi * 4), child: icon);
      case 'starlight':
      case 'golden_mic':
      case 'teddy_bear':
        return Transform.translate(offset: Offset(0, math.sin(t * math.pi * 2) * 10), child: icon);
      case 'love_letter':
      case 'perfume':
      case 'dragon_throne':
        return Transform.rotate(angle: math.sin(t * math.pi * 2) * .18, child: icon);
      case 'angel_wings':
      case 'royal_castle':
        return Transform.scale(scale: .78 + .28 * Curves.easeOut.transform(t), child: icon);
      case 'sports_car':
      case 'love_yacht':
      case 'private_jet':
        return Transform.translate(offset: Offset(math.sin(t * math.pi * 2) * 24, -math.sin(t * math.pi) * 8), child: icon);
      case 'royal_crown':
        return Transform.translate(offset: Offset(0, -math.sin(t * math.pi) * 12), child: icon);
      default:
        return Transform.scale(scale: 1 + .08 * math.sin(t * math.pi * 2), child: icon);
    }
  }

  Widget _avatar(String? url, String name) => CircleAvatar(
    radius: 22, backgroundColor: const Color(0xFF76513A),
    backgroundImage: url != null && url.isNotEmpty ? NetworkImage(url) : null,
    child: url == null || url.isEmpty
      ? Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))
      : null,
  );

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Container(
      color: Colors.transparent,
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment.center, radius: 1.0,
            colors: [Color(0x44FFB347), Color(0x229B315E), Color(0x000A0718)]))),
        AnimatedBuilder(animation: _controller, builder: (context, _) =>
          CustomPaint(painter: _GiftParticlePainter(_controller.value, _giftAccent(), widget.giftCode))),
        Center(child: AnimatedBuilder(animation: _controller, builder: (context, _) =>
          Transform.scale(scale: _scale.value, child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: widget.price <= 50 ? 76 : widget.price <= 200 ? 112 : widget.price <= 500 ? 145 : widget.price <= 1000 ? 180 : 220, height: widget.price <= 50 ? 76 : widget.price <= 200 ? 112 : widget.price <= 500 ? 145 : widget.price <= 1000 ? 180 : 220, child: Stack(alignment: Alignment.center, children: [
                ...List.generate(3, (i) => Transform.rotate(
                  angle: _controller.value * math.pi * 2 * (i.isEven ? 1 : -1) + i,
                  child: Container(width: (widget.price <= 50 ? 55.0 : widget.price <= 200 ? 85.0 : widget.price <= 500 ? 120.0 : widget.price <= 1000 ? 150.0 : 185.0) + i * 10.0, height: (widget.price <= 50 ? 55.0 : widget.price <= 200 ? 85.0 : widget.price <= 500 ? 120.0 : widget.price <= 1000 ? 150.0 : 185.0) + i * 10,
                    decoration: BoxDecoration(shape: BoxShape.circle,
                      border: Border.all(color: _giftAccent().withOpacity(.75), width: 1.5),
                      boxShadow: const [BoxShadow(color: Color(0x77FFD36B), blurRadius: 18)])))),
                Container(width: widget.price <= 50 ? 55 : widget.price <= 200 ? 85 : widget.price <= 500 ? 120 : widget.price <= 1000 ? 150 : 185, height: widget.price <= 50 ? 55 : widget.price <= 200 ? 85 : widget.price <= 500 ? 120 : widget.price <= 1000 ? 150 : 185, alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: const RadialGradient(colors: [Color(0xFFFFE9A6), Color(0xFFB86A35), Color(0xFF4A173C)]),
                    boxShadow: const [BoxShadow(color: Color(0xCCFFB347), blurRadius: 35, spreadRadius: 8)]),
                  child: _giftSymbol(_controller.value, widget.price <= 50 ? 30 : widget.price <= 200 ? 48 : widget.price <= 500 ? 66 : widget.price <= 1000 ? 84 : 104)),
              ])),
              const SizedBox(height: 18),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF8F173B), Color(0xFF3B102C), Color(0xFF8B5418)]),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFFFD76A), width: 1.6),
                  boxShadow: const [BoxShadow(color: Color(0xAAFFB347), blurRadius: 25)]),
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _avatar(widget.senderAvatarUrl, widget.sender),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(Icons.double_arrow_rounded, color: Color(0xFFFFE18A), size: 27)),
                    _avatar(widget.receiverAvatarUrl, widget.receiver),
                  ]),
                  const SizedBox(height: 10),
                  Text('✨ ${widget.sender} gifted ${widget.giftName} (x${widget.quantity}) to ${widget.receiver}! ✨',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFFFE9A6), fontSize: 15, height: 1.35, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 15),
              Text(widget.price <= 50 ? 'GIFT' : widget.price <= 200 ? 'SPECIAL GIFT' : widget.price <= 500 ? 'PREMIUM GIFT' : widget.price <= 1000 ? 'LUXURY GIFT' : 'GRAND CELEBRATION', style: const TextStyle(color: Color(0xFFFFD76A), letterSpacing: 2, fontSize: 11, fontWeight: FontWeight.w900)),
            ],
          )))),
      ]),
    ),
  );
}

class _GiftParticlePainter extends CustomPainter {
  _GiftParticlePainter(this.progress, this.accent, this.giftCode);
  final double progress;
  final Color accent;
  final String giftCode;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final isPetal = giftCode == 'red_rose' || giftCode == 'angel_wings';
    final isVehicle = giftCode == 'sports_car' || giftCode == 'love_yacht' || giftCode == 'private_jet';
    final isGalaxy = giftCode == 'galaxy_planet' || giftCode == 'sargam_universe';
    final isHeart = giftCode == 'heart_beat' || giftCode == 'love_letter';
    final count = giftCode == 'lollipop' ? 24 : giftCode == 'red_rose' ? 72 : isVehicle ? 34 : isGalaxy ? 110 : 58;
    for (var i = 0; i < count; i++) {
      final seed = i * 37.7;
      final phase = progress * math.pi * 2;
      final baseX = (math.sin(seed) * .5 + .5) * size.width;
      final baseY = (math.cos(seed * .7) * .5 + .5) * size.height;
      final drift = isVehicle ? progress * (i.isEven ? 240 : -240) : progress * (i.isEven ? 65 : -65);
      final x = (baseX + drift + size.width) % size.width;
      final y = (baseY - progress * (isPetal ? 180 : 55 + (i % 5) * 20) + size.height) % size.height;
      final radius = isGalaxy ? 1.0 + (i % 5) * 1.1 : 1.2 + (i % 4) * .8;
      paint.color = (i % 3 == 0 ? accent : i % 3 == 1 ? Colors.white : accent.withOpacity(.55))
          .withValues(alpha: .25 + .65 * (1 - (progress - .5).abs()));
      if (isHeart) {
        final heart = Path()
          ..moveTo(x, y + radius)
          ..cubicTo(x - radius * 2.2, y - radius, x - radius * 2.2, y - radius * 2.6, x, y - radius * .6)
          ..cubicTo(x + radius * 2.2, y - radius * 2.6, x + radius * 2.2, y - radius, x, y + radius);
        canvas.drawPath(heart, paint);
      } else if (isPetal) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(math.sin(phase + seed) * .9);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: radius * 1.5, height: radius * 3.6), paint);
        canvas.restore();
      } else if (isVehicle) {
        final streak = Paint()..color = accent.withOpacity(.35)..strokeWidth = radius;
        canvas.drawLine(Offset(x - 16, y), Offset(x + 16, y), streak);
      } else if (isGalaxy) {
        final orbit = Offset(x + math.cos(phase + seed) * 5, y + math.sin(phase + seed) * 5);
        canvas.drawCircle(orbit, radius, paint);
        if (i % 8 == 0) {
          final orbitPaint = Paint()..color = accent.withOpacity(.22)..style = PaintingStyle.stroke..strokeWidth = 1;
          canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: radius * 7, height: radius * 2), orbitPaint);
        }
      } else {
        canvas.drawCircle(Offset(x, y), radius, paint);
        if (i % 5 == 0) {
          final path = Path()..moveTo(x, y - radius * 2.4)..lineTo(x + radius * .55, y)
            ..lineTo(x, y + radius * 2.4)..lineTo(x - radius * .55, y)..close();
          canvas.drawPath(path, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GiftParticlePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.giftCode != giftCode || oldDelegate.accent != accent;
}

class SideComboGiftBanner extends StatelessWidget {
  const SideComboGiftBanner({super.key, required this.message, required this.combo});
  final String message;
  final int combo;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(begin: const Offset(-1.2, 0), end: Offset.zero),
    duration: const Duration(milliseconds: 420), curve: Curves.easeOutBack,
    builder: (context, offset, child) => FractionalTranslation(translation: offset, child: child),
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xEE292034), Color(0xEE6C294E)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD36B)),
        boxShadow: const [BoxShadow(color: Color(0x88FFB347), blurRadius: 16)]),
      child: Row(children: [
        const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFFD36B), size: 22),
        const SizedBox(width: 9),
        Expanded(child: Text(message, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
        TweenAnimationBuilder<double>(tween: Tween(begin: .5, end: 1), duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut, builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: const BoxDecoration(color: Color(0xFFFFD36B), shape: BoxShape.circle),
              child: Text('x$combo', style: const TextStyle(color: Color(0xFF542C12), fontSize: 11, fontWeight: FontWeight.w900))))),
      ]),
    ),
  );
}
