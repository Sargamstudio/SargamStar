import 'dart:math' as math;
import 'package:flutter/material.dart';

const royalNobleColors = <String, List<Color>>{
  'noble_1': [Color(0xFF00B4D8), Color(0xFF0077B6), Color(0xFFE7F7FF)],
  'noble_2': [Color(0xFFFF2A5F), Color(0xFFFF9E00), Color(0xFFFFE6A8)],
  'noble_3': [Color(0xFF9D4EDD), Color(0xFF4CC9F0), Color(0xFFF2DFFF)],
  'noble_4': [Color(0xFFFFD166), Color(0xFFE63946), Color(0xFF06D6A0)],
  'noble_frame_gold': [Color(0xFFFFC928), Color(0xFFB66A08), Color(0xFFFFF1A8)],
  'noble_frame_red': [Color(0xFFFF4B2B), Color(0xFFB51236), Color(0xFFFFD0A0)],
  'noble_frame_purple': [Color(0xFFB34CFF), Color(0xFF6120B8), Color(0xFFE8B7FF)],
  'noble_frame_green': [Color(0xFF39D98A), Color(0xFF087A4B), Color(0xFFCAFFD9)],
  'noble_frame_blue': [Color(0xFF35A7FF), Color(0xFF164FA8), Color(0xFFC5E8FF)],
  'noble_frame_pink': [Color(0xFFFF5BC8), Color(0xFFB51A78), Color(0xFFFFD4F1)],
  'noble_frame_cyan': [Color(0xFF38E4E8), Color(0xFF087E9A), Color(0xFFC9FFFF)],
  'noble_frame_turquoise': [Color(0xFF20D7D0), Color(0xFF087E9A), Color(0xFFFFD76A)],
};
const royalNobleNames = <String, String>{
  'noble_1': 'BARON',
  'noble_2': 'PHOENIX',
  'noble_3': 'PEGASUS',
  'noble_4': 'SOVEREIGN',
  'noble_frame_gold': 'GOLD',
  'noble_frame_red': 'RUBY RED',
  'noble_frame_purple': 'ROYAL PURPLE',
  'noble_frame_green': 'EMERALD',
  'noble_frame_blue': 'SAPPHIRE',
  'noble_frame_pink': 'ROSE PINK',
  'noble_frame_cyan': 'ICE CYAN',
  'noble_frame_turquoise': 'TURQUOISE',
};
const royalNoblePrices = <String, int>{
  'noble_1': 3000,
  'noble_2': 3800,
  'noble_3': 4500,
  'noble_4': 5000,
};
bool isRoyalNoble(String? tier) => royalNobleColors.containsKey(tier);

/// Layered, bevel-shaded royal avatar ornament. The wings are vector artwork,
/// animated with a gentle hinge motion so it remains crisp at every size.
class NobleAnimatedAvatarFrame extends StatefulWidget {
  const NobleAnimatedAvatarFrame({
    super.key,
    required this.tier,
    required this.avatar,
    this.size = 92,
  });
  final String tier;
  final Widget avatar;
  final double size;

  @override
  State<NobleAnimatedAvatarFrame> createState() => _NobleAnimatedAvatarFrameState();
}

class _NobleAnimatedAvatarFrameState extends State<NobleAnimatedAvatarFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gifFrames = <String, String>{
      'noble_frame_turquoise': 'assets/profile_frames/a2ee66c4-7baf-4359-8aaa-a8bb448dd7ab.gif',
      'noble_frame_pink': 'assets/profile_frames/b9407ec5-5c89-4502-8285-1b957d5bdbba.gif',
      'noble_frame_blue': 'assets/profile_frames/dc905bdf-5d98-40de-9118-7f9400afc133.gif',
    };
    final gifAsset = gifFrames[widget.tier];
    final d = widget.size;
    if (gifAsset != null) {
      return RepaintBoundary(
        child: SizedBox(
          width: d * 1.48,
          height: d * 1.42,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: d * .62,
                child: ClipOval(child: widget.avatar),
              ),
              Image.asset(
                gifAsset,
                width: d * 1.48,
                height: d * 1.42,
                fit: BoxFit.contain,
                color: Colors.white,
                colorBlendMode: BlendMode.screen,
                filterQuality: FilterQuality.high,
              ),
            ],
          ),
        ),
      );
    }
    final colors = royalNobleColors[widget.tier];
    if (colors == null) {
      return SizedBox.square(
        dimension: d,
        child: ClipOval(child: widget.avatar),
      );
    }
    return RepaintBoundary(
      child: SizedBox(
        width: d * 1.48,
        height: d * 1.42,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: Size(d * 1.48, d * 1.42),
                painter: _RoyalWingsPainter(colors, _motion.value, widget.tier),
              ),
              Container(
                width: d * .69,
                height: d * .69,
                padding: EdgeInsets.all(d * .035),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.last, colors.first, colors[1], colors.last],
                  ),
                  boxShadow: [
                    BoxShadow(color: colors.first.withOpacity(.8), blurRadius: d * .20, spreadRadius: 1),
                    BoxShadow(color: Colors.black.withOpacity(.65), blurRadius: d * .10, offset: Offset(0, d * .045)),
                    BoxShadow(color: colors.last.withOpacity(.75), blurRadius: 3, spreadRadius: -1),
                  ],
                ),
                child: Container(
                  padding: EdgeInsets.all(d * .018),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.white, colors.first, colors[1], Colors.black87],
                    ),
                  ),
                  child: ClipOval(child: widget.avatar),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoyalWingsPainter extends CustomPainter {
  _RoyalWingsPainter(this.colors, this.t, this.tier);
  final List<Color> colors;
  final double t;
  final String tier;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * .59;
    final flap = math.sin(t * math.pi * 2) * .105;
    final pulse = .72 + (math.sin(t * math.pi * 2) + 1) * .14;

    // Soft aura behind the metalwork.
    canvas.drawCircle(
      Offset(cx, cy),
      size.width * .34,
      Paint()
        ..shader = RadialGradient(
          colors: [colors.first.withOpacity(.30 * pulse), colors.first.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: size.width * .34)),
    );

    for (var side = 0; side < 2; side++) {
      canvas.save();
      canvas.translate(cx, cy);
      if (side == 1) canvas.scale(-1, 1);
      canvas.rotate(-.10 + flap);

      final wing = Path()
        ..moveTo(-size.width * .09, size.height * .08)
        ..cubicTo(-size.width * .26, -size.height * .18, -size.width * .35, -size.height * .52, -size.width * .48, -size.height * .47)
        ..cubicTo(-size.width * .48, -size.height * .18, -size.width * .39, size.height * .13, -size.width * .08, size.height * .22)
        ..close();
      canvas.drawShadow(wing, Colors.black.withOpacity(.65), 12, true);
      canvas.drawPath(
        wing,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFBFC9D9), Color(0xFF46536D), Color(0xFF101827)],
            stops: [0, .20, .70, 1],
          ).createShader(Rect.fromLTWH(-size.width * .5, -size.height * .5, size.width * .5, size.height)),
      );
      canvas.drawPath(
        wing,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = colors.last.withOpacity(.95),
      );

      // Individually bevelled feather plates with dark undersides and bright rims.
      for (var i = 0; i < 9; i++) {
        final u = i / 8;
        final start = Offset(-size.width * (.10 + u * .13), size.height * (.12 - u * .10));
        final tip = Offset(-size.width * (.23 + u * .29), -size.height * (.18 + (1 - u) * .27));
        final base = Offset(-size.width * (.06 + u * .12), size.height * (.02 + u * .13));
        final feather = Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(tip.dx + size.width * .035, tip.dy + size.height * .06, tip.dx, tip.dy)
          ..quadraticBezierTo(tip.dx + size.width * .10, tip.dy + size.height * .14, base.dx, base.dy)
          ..close();
        canvas.drawShadow(feather, Colors.black.withOpacity(.55), 4, true);
        canvas.drawPath(
          feather,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.last, colors.first, colors[1], Colors.black.withOpacity(.75)],
              stops: const [0, .24, .68, 1],
            ).createShader(Rect.fromPoints(tip, start)),
        );
        canvas.drawPath(
          feather,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.05
            ..color = Colors.white.withOpacity(.78),
        );
        final ridge = Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(tip.dx + size.width * .045, tip.dy + size.height * .06, tip.dx, tip.dy);
        canvas.drawPath(
          ridge,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = colors.last.withOpacity(.9),
        );
      }
      canvas.restore();
    }

    // Three-dimensional outer ring: shadow, dark edge, metallic face and highlight.
    final center = Offset(cx, cy);
    final radius = size.width * .265;
    canvas.drawCircle(center.translate(0, 2), radius + 3,
        Paint()..color = Colors.black.withOpacity(.75)..style = PaintingStyle.stroke..strokeWidth = 7);
    canvas.drawCircle(center, radius + 1,
        Paint()..shader = LinearGradient(colors: [colors.last, colors[1], Colors.black87, colors.first]).createShader(Rect.fromCircle(center: center, radius: radius + 5))..style = PaintingStyle.stroke..strokeWidth = 7);
    canvas.drawCircle(center, radius - 2,
        Paint()..color = colors.last.withOpacity(.95)..style = PaintingStyle.stroke..strokeWidth = 1.5);

    // Faceted crown with a raised gold/colour lip and jewel points.
    final crown = Path()
      ..moveTo(cx - size.width * .19, cy - radius * .70)
      ..lineTo(cx - size.width * .17, cy - size.height * .48)
      ..lineTo(cx - size.width * .07, cy - size.height * .39)
      ..lineTo(cx, cy - size.height * .57)
      ..lineTo(cx + size.width * .07, cy - size.height * .39)
      ..lineTo(cx + size.width * .17, cy - size.height * .48)
      ..lineTo(cx + size.width * .19, cy - radius * .70)
      ..lineTo(cx, cy - radius * .48)
      ..close();
    canvas.drawShadow(crown, Colors.black.withOpacity(.85), 7, true);
    canvas.drawPath(crown, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [colors.last, colors.first, colors[1], Colors.black87],
    ).createShader(Rect.fromLTWH(cx - size.width * .2, cy - size.height * .6, size.width * .4, size.height * .25)));
    canvas.drawPath(crown, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = colors.last);
    for (final p in [
      Offset(cx - size.width * .17, cy - size.height * .48),
      Offset(cx, cy - size.height * .57),
      Offset(cx + size.width * .17, cy - size.height * .48),
    ]) {
      canvas.drawCircle(p, 3.2, Paint()..color = colors.last..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawCircle(p, 1.7, Paint()..color = Colors.white);
    }

    // Floating jewels / glints.
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi * 2 / 14 + t * math.pi * 2;
      final p = Offset(cx + math.cos(a) * size.width * .43, cy + math.sin(a) * size.height * .38);
      final r = 1.2 + (i % 3) * .55;
      canvas.drawCircle(p, r * 2.2, Paint()..color = colors.last.withOpacity(.18 * pulse)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawCircle(p, r, Paint()..color = colors.last.withOpacity(.95));
      canvas.drawCircle(p.translate(-.35, -.35), r * .35, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _RoyalWingsPainter old) => old.t != t || old.tier != tier;
}
