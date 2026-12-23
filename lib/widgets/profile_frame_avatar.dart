import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Transparent avatar stage shared by the profile, level page and room seats.
class ProfileFrameAvatar extends StatelessWidget {
  const ProfileFrameAvatar({
    super.key,
    required this.frameId,
    required this.avatar,
    this.size = 96,
  });

  final String frameId;
  final Widget avatar;
  final double size;

  @override
  Widget build(BuildContext context) {
    final legacyAssets = <String, String>{
      '14': 'assets/profile_frames/dc905bdf-5d98-40de-9118-7f9400afc133.gif',
      '13': 'assets/profile_frames/b9407ec5-5c89-4502-8285-1b957d5bdbba.gif',
      '12': 'assets/profile_frames/a2ee66c4-7baf-4359-8aaa-a8bb448dd7ab.gif',
    };
    final asset = legacyAssets[frameId];
    final d = size;
    return SizedBox(
      width: d * 1.22,
      height: d * 1.22,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (asset != null)
            ColorFiltered(
              // Key near-black pixels to alpha so the starry cover shows through.
              colorFilter: const ColorFilter.matrix(<double>[
                1, 0, 0, 0, 0,
                0, 1, 0, 0, 0,
                0, 0, 1, 0, 0,
                .333, .333, .333, 0, 0,
              ]),
              child: Image.asset(asset, width: d * 1.22, height: d * 1.22,
                fit: BoxFit.contain, filterQuality: FilterQuality.high,
                gaplessPlayback: true),
            )
          else
            CustomPaint(
              size: Size(d * 1.22, d * 1.22),
              painter: _ProfileFramePainter(frameId),
            ),
          // Always paint the photo after the frame: the centre can never be filled by artwork.
          SizedBox(
            width: d * .68,
            height: d * .68,
            child: ClipOval(child: avatar),
          ),
          if (asset == null)
            IgnorePointer(
              child: CustomPaint(
                size: Size(d * 1.22, d * 1.22),
                painter: _ProfileFrameSparklePainter(frameId),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileFramePainter extends CustomPainter {
  const _ProfileFramePainter(this.id);
  final String id;

  static const _gold = Color(0xFFFFD56A);
  static const _cyan = Color(0xFF63E8FF);
  static const _pink = Color(0xFFFF72B8);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * .365;
    final palette = _palette(id);
    final p = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    // No background fill: the centre and all four outer corners remain transparent.
    p.strokeWidth = size.width * .035;
    p.shader = SweepGradient(colors: [palette[0], palette[1], palette[2], palette[0]])
        .createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, p);
    p.shader = null;
    p.color = Colors.white.withOpacity(.88);
    p.strokeWidth = size.width * .009;
    canvas.drawCircle(c, r - size.width * .027, p);

    final n = int.tryParse(id) ?? 1;
    final ornament = Paint()..style = PaintingStyle.fill;
    if (n == 3) {
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi * 2 / 12;
        final pos = c + Offset(math.cos(a), math.sin(a)) * (r + size.width * .04);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(a + math.pi / 2);
        final leaf = Path()..moveTo(0, -size.width * .055)
          ..quadraticBezierTo(size.width * .075, 0, 0, size.width * .055)
          ..quadraticBezierTo(-size.width * .075, 0, 0, -size.width * .055);
        ornament.color = palette[i % 3];
        canvas.drawPath(leaf, ornament);
        canvas.restore();
      }
    } else if (n == 9 || n == 10 || n == 12 || n == 13 || n == 14) {
      for (var side = 0; side < 2; side++) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.scale(side == 0 ? 1 : -1, 1);
        final wing = Path()..moveTo(size.width * .20, -size.height * .04)
          ..cubicTo(size.width * .42, -size.height * .40, size.width * .52, -size.height * .30, size.width * .49, -size.height * .05)
          ..cubicTo(size.width * .45, size.height * .12, size.width * .30, size.height * .16, size.width * .20, size.height * .08)
          ..close();
        ornament.shader = LinearGradient(colors: [palette[2], palette[0], palette[1]])
            .createShader(Rect.fromLTWH(0, -size.height * .4, size.width * .55, size.height * .6));
        canvas.drawShadow(wing, Colors.black.withOpacity(.55), 5, true);
        canvas.drawPath(wing, ornament);
        ornament.shader = null;
        ornament.color = Colors.white.withOpacity(.7);
        ornament.style = PaintingStyle.stroke;
        ornament.strokeWidth = size.width * .009;
        canvas.drawPath(wing, ornament);
        ornament.style = PaintingStyle.fill;
        canvas.restore();
      }
    } else if (n == 11) {
      final crown = Path()..moveTo(c.dx-r*.65,c.dy-r*.55)..lineTo(c.dx-r*.55,c.dy-r*1.05)
        ..lineTo(c.dx-r*.15,c.dy-r*.72)..lineTo(c.dx,c.dy-r*1.18)
        ..lineTo(c.dx+r*.15,c.dy-r*.72)..lineTo(c.dx+r*.55,c.dy-r*1.05)
        ..lineTo(c.dx+r*.65,c.dy-r*.55)..close();
      ornament.shader = LinearGradient(colors: [palette[2], palette[0], palette[1]])
          .createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawShadow(crown, Colors.black.withOpacity(.6), 4, true);
      canvas.drawPath(crown, ornament);
      ornament.shader = null;
    } else if (n == 5) {
      for (var i=0;i<32;i++) {
        final a=i*math.pi*2/32;
        final h=size.width*(.035 + (i%4)*.012);
        final pos=c+Offset(math.cos(a),math.sin(a))*(r+size.width*.065);
        final bar=Rect.fromCenter(center:pos,width:size.width*.018,height:h);
        ornament.color=palette[i%3];
        canvas.save(); canvas.translate(pos.dx,pos.dy); canvas.rotate(a);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center:Offset.zero,width:size.width*.018,height:h),Radius.circular(2)),ornament);
        canvas.restore();
      }
    } else if (n == 2 || n == 8) {
      for (var i=0;i<10;i++) {
        final a=i*math.pi*2/10;
        final pos=c+Offset(math.cos(a),math.sin(a))*(r+size.width*.06);
        ornament.color=palette[i%3].withOpacity(.9);
        canvas.drawCircle(pos,size.width*.025,ornament);
      }
    } else {
      for (var i=0;i<8;i++) {
        final a=i*math.pi/4;
        final pos=c+Offset(math.cos(a),math.sin(a))*(r+size.width*.045);
        ornament.color=palette[i%3];
        canvas.drawCircle(pos,size.width*.026,ornament);
        canvas.drawCircle(pos,size.width*.012,Paint()..color=Colors.white);
      }
    }
    // Small top gem, kept outside the photo opening.
    final gem = Path()..moveTo(c.dx,c.dy-r-size.width*.09)
      ..lineTo(c.dx+size.width*.055,c.dy-r-size.width*.025)
      ..lineTo(c.dx,c.dy-r+size.width*.04)
      ..lineTo(c.dx-size.width*.055,c.dy-r-size.width*.025)..close();
    ornament.color = palette[2];
    canvas.drawPath(gem, ornament);
  }

  List<Color> _palette(String id) {
    const palettes = <String, List<Color>>{
      '01':[Color(0xFFE7EDF5),Color(0xFF7C8A9B),Color(0xFFFFFFFF)],
      '02':[Color(0xFFFF8DBB),Color(0xFFDA3D8A),Color(0xFFFFD7E8)],
      '03':[Color(0xFF62D99A),Color(0xFF167B50),Color(0xFFD7FFE5)],
      '04':[Color(0xFF8CF4FF),Color(0xFF1488C5),Color(0xFFE4FFFF)],
      '05':[Color(0xFF48F5FF),Color(0xFF7C48FF),Color(0xFFFF54B8)],
      '06':[Color(0xFFFFE58A),Color(0xFFB87917),Color(0xFFFFF5C5)],
      '07':[Color(0xFFBD8BFF),Color(0xFF6034C7),Color(0xFFF1D7FF)],
      '08':[Color(0xFFFFA3C8),Color(0xFFD84A8A),Color(0xFFFFE5F0)],
      '09':[Color(0xFFFFD86B),Color(0xFFB83B32),Color(0xFFFFF0A8)],
      '10':[Color(0xFFFFB34D),Color(0xFFDD342B),Color(0xFFFFE7A5)],
      '11':[Color(0xFFFFE18B),Color(0xFFB67A16),Color(0xFFFFF4C7)],
      '12':[Color(0xFF8DEBFF),Color(0xFF2567C9),Color(0xFFE5FCFF)],
      '13':[Color(0xFFFF7B91),Color(0xFF9F183F),Color(0xFFFFD4A3)],
      '14':[Color(0xFFFFE8A3),Color(0xFF72C8FF),Color(0xFFFFF7D6)],
      '15':[Color(0xFFB9F6FF),Color(0xFF4B75DD),Color(0xFFFFFFFF)],
      '16':[Color(0xFF80F0FF),Color(0xFF633DCE),Color(0xFFFF72C8)],
    };
    return palettes[id] ?? const [_gold,_cyan,_pink];
  }

  @override
  bool shouldRepaint(covariant _ProfileFramePainter oldDelegate) => oldDelegate.id != id;
}

class _ProfileFrameSparklePainter extends CustomPainter {
  const _ProfileFrameSparklePainter(this.id);
  final String id;
  @override
  void paint(Canvas canvas, Size size) {
    final c=Offset(size.width/2,size.height/2);
    final color = id == '05' || id == '16' ? const Color(0xFF75EFFF) : const Color(0xFFFFE4A0);
    final p=Paint()..color=color.withOpacity(.8);
    for(var i=0;i<12;i++){
      final a=i*math.pi*2/12;
      final point=c+Offset(math.cos(a),math.sin(a))*size.width*.49;
      canvas.drawCircle(point,size.width*.012,p);
    }
  }
  @override
  bool shouldRepaint(covariant _ProfileFrameSparklePainter oldDelegate)=>oldDelegate.id!=id;
}
