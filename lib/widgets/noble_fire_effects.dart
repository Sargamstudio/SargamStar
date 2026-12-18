import 'dart:math' as math;
import 'package:flutter/material.dart';

const nobleTierColors = <String, List<Color>>{
  'noble_1': [Color(0xFFFFF176), Color(0xFFFFB300), Color(0xFFFF6F00), Color(0xFF9B4A08)],
  'noble_2': [Color(0xFFFFD180), Color(0xFFFF5722), Color(0xFFCE123D), Color(0xFF7A0827)],
  'noble_3': [Color(0xFFE8FFFF), Color(0xFF65E8FF), Color(0xFF168BEB), Color(0xFF173B9B)],
  'noble_4': [Color(0xFFFFD6FF), Color(0xFFD84DFF), Color(0xFF8B35D9), Color(0xFFFFC857)],
};

bool isNobleTier(String? tier) => tier != null && nobleTierColors.containsKey(tier);

String nobleTierForEffectCode(String? code) => switch (code) {
  'celestial_dragon' => 'noble_1',
  'cyber_phoenix' => 'noble_2',
  'cyber_mecha' => 'noble_3',
  'cosmic_rocket' => 'noble_4',
  _ => 'none',
};

class NobleFireNickname extends StatefulWidget {
  const NobleFireNickname({
    super.key,
    required this.name,
    this.tier = 'none',
    this.style,
    this.maxLines = 1,
    this.textAlign,
    this.showCrest = true,
  });
  final String name;
  final String tier;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;
  final bool showCrest;

  @override
  State<NobleFireNickname> createState() => _NobleFireNicknameState();
}

class _NobleFireNicknameState extends State<NobleFireNickname>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() { _clock.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final colors = nobleTierColors[widget.tier];
    final style = widget.style ?? const TextStyle(fontWeight: FontWeight.w800);
    if (colors == null) {
      return Text(widget.name, maxLines: widget.maxLines, overflow: TextOverflow.ellipsis,
        textAlign: widget.textAlign, style: style);
    }
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (widget.showCrest) ...[
          CustomPaint(size: const Size(19, 19), painter: _NobleCrestPainter(colors, _clock.value)),
          const SizedBox(width: 4),
        ],
        Flexible(child: Stack(clipBehavior: Clip.none, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.centerLeft, end: Alignment.centerRight,
                colors: colors, transform: GradientRotation(_clock.value * math.pi * 2),
              ).createShader(bounds),
              child: Text(widget.name, maxLines: widget.maxLines,
                overflow: TextOverflow.ellipsis, textAlign: widget.textAlign,
                style: style.copyWith(color: Colors.white,
                  shadows: const [Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1))])),
            ),
          ),
          Positioned(left: 0, right: 0, top: 0, height: 10,
            child: RepaintBoundary(child: IgnorePointer(child: CustomPaint(
              painter: _NicknameFlamePainter(colors, _clock.value),
            )))),
        ])),
      ]),
    );
  }
}

class _NobleCrestPainter extends CustomPainter {
  _NobleCrestPainter(this.colors, this.t);
  final List<Color> colors; final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final w=size.width,h=size.height,cx=w/2;
    final top=Path()..moveTo(cx,1.5)..lineTo(w-2,6.5)..lineTo(cx,11.5)..lineTo(2,6.5)..close();
    final left=Path()..moveTo(2,6.5)..lineTo(cx,11.5)..lineTo(cx, h-1.5)..lineTo(2, h-6)..close();
    final right=Path()..moveTo(w-2,6.5)..lineTo(cx,11.5)..lineTo(cx,h-1.5)..lineTo(w-2,h-6)..close();
    canvas.drawShadow(Path()..addPath(top,Offset.zero)..addPath(left,Offset.zero)..addPath(right,Offset.zero),
      colors.last,4,true);
    canvas.drawPath(top,Paint()..shader=LinearGradient(
      begin:Alignment.topCenter,end:Alignment.bottomCenter,
      colors:[Colors.white,colors.first,colors[1%colors.length]],
    ).createShader(top.getBounds()));
    canvas.drawPath(left,Paint()..shader=LinearGradient(
      begin:Alignment.topLeft,end:Alignment.bottomRight,
      colors:[colors.first,colors.last],
    ).createShader(left.getBounds()));
    canvas.drawPath(right,Paint()..shader=LinearGradient(
      begin:Alignment.topRight,end:Alignment.bottomLeft,
      colors:[colors[1%colors.length],colors.last],
    ).createShader(right.getBounds()));
    final edge=Paint()..color=Colors.white.withOpacity(.78)
      ..style=PaintingStyle.stroke..strokeWidth=.55;
    canvas.drawPath(top,edge); canvas.drawPath(left,edge); canvas.drawPath(right,edge);
    final glint=Path()..moveTo(cx,2.5)..lineTo(w-4,6.5);
    canvas.drawPath(glint,Paint()..color=Colors.white.withOpacity(.65)
      ..style=PaintingStyle.stroke..strokeWidth=.7);
    canvas.drawCircle(Offset(cx, h*.64), 1.25+math.sin(t*math.pi*2)*.25,
      Paint()..color=Colors.white.withOpacity(.95));
  }
  @override bool shouldRepaint(covariant _NobleCrestPainter old) => old.t != t || old.colors != colors;
}

class _NicknameFlamePainter extends CustomPainter {
  _NicknameFlamePainter(this.colors, this.t);
  final List<Color> colors; final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 1;
    final path = Path()..moveTo(0, base);
    for (var i=0; i<=28; i++) {
      final x = size.width * i / 28;
      final wave = math.sin(i*1.72 + t*math.pi*2);
      final tip = base - (3.2 + (wave+1)*2.0);
      path.lineTo(x, tip);
    }
    path.lineTo(size.width, base);
    path.close();
    canvas.drawPath(path, Paint()
      ..shader=LinearGradient(colors: colors.reversed.toList())
        .createShader(Offset.zero & size)
      ..maskFilter=const MaskFilter.blur(BlurStyle.normal, 1.2));
    for (var i=0; i<8; i++) {
      final phase = (t + i*.137) % 1.0;
      final x = ((i*37.0 + phase*size.width*.28) % size.width);
      final y = base - 2 - phase*8;
      canvas.drawCircle(Offset(x,y), .7 + (1-phase)*.45,
        Paint()..color=colors[i%colors.length].withOpacity(1-phase));
    }
  }
  @override bool shouldRepaint(covariant _NicknameFlamePainter old) => old.t != t || old.colors != colors;
}

class NobleFireAvatarFrame extends StatefulWidget {
  const NobleFireAvatarFrame({
    super.key, required this.tier, required this.avatar, this.size = 84,
  });
  final String tier; final Widget avatar; final double size;
  @override State<NobleFireAvatarFrame> createState() => _NobleFireAvatarFrameState();
}
class _NobleFireAvatarFrameState extends State<NobleFireAvatarFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 2800),
  )..repeat();
  @override void dispose(){_clock.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final colors=nobleTierColors[widget.tier];
    if(colors==null) return SizedBox(width:widget.size,height:widget.size,child:ClipOval(child:widget.avatar));
    return SizedBox(width:widget.size,height:widget.size,
      child:AnimatedBuilder(animation:_clock,
        child:SizedBox(width:widget.size*.61,height:widget.size*.61,
          child:ClipOval(child:widget.avatar)),
        builder:(context,avatar)=>Stack(
          alignment:Alignment.center,clipBehavior:Clip.none,children:[
            RepaintBoundary(child:IgnorePointer(child:CustomPaint(size:Size.square(widget.size),
              painter:_AvatarFireFramePainter(colors,_clock.value,widget.tier)))),
            avatar!,
          ],
        )),
    );
  }
}

class _AvatarFireFramePainter extends CustomPainter {
  _AvatarFireFramePainter(this.colors,this.t,this.tier);
  final List<Color> colors; final double t; final String tier;
  @override
  void paint(Canvas c,Size s) {
    final center=Offset(s.width/2,s.height*.55);
    final breath=1.0+.02*(1+math.sin(t*math.pi*2));
    final flap=math.sin(t*math.pi*2)*.105;
    final radius=s.width*.30*breath;
    final ring=Rect.fromCircle(center:center,radius:radius);
    c.drawCircle(center,radius,Paint()..color=colors.first.withOpacity(.35)
      ..style=PaintingStyle.stroke..strokeWidth=8
      ..maskFilter=const MaskFilter.blur(BlurStyle.normal,7));
    c.drawArc(ring,t*math.pi*2,math.pi*1.99,false,Paint()
      ..shader=SweepGradient(colors:colors,transform:GradientRotation(t*math.pi*2))
        .createShader(ring)
      ..style=PaintingStyle.stroke..strokeWidth=3.2..strokeCap=StrokeCap.round);
    for(var side=-1;side<=1;side+=2) {
      final wingSide=-side.toDouble();
      c.save();
      c.translate(center.dx+wingSide*radius*.55,center.dy-radius*.25);
      c.rotate(wingSide*flap);
      c.scale(side.toDouble()*breath,breath);
      final wing=Path()..moveTo(-radius*.65,-radius*.35)
        ..cubicTo(-radius*1.25,-radius*1.35,-radius*1.65,-radius*.9,-radius*1.5,-radius*.1)
        ..cubicTo(-radius*1.2,radius*.05,-radius*.9,radius*.1,-radius*.6,radius*.15)
        ..close();
      c.drawPath(wing,Paint()..shader=LinearGradient(
        begin:Alignment.topCenter,end:Alignment.bottomCenter,
        colors:[Colors.white.withOpacity(.9),colors.first,colors.last],
      ).createShader(Rect.fromLTWH(-radius*1.7,-radius*1.4,radius*1.3,radius*1.6)));
      c.drawPath(wing,Paint()..color=Colors.white.withOpacity(.55)
        ..style=PaintingStyle.stroke..strokeWidth=.7);
      c.restore();
    }
    if (tier == 'noble_2') {
      // Phoenix feather tips: three tapered ruby-gold feathers on each wing.
      for (var side=-1; side<=1; side+=2) {
        c.save(); c.translate(center.dx,center.dy); c.scale(side.toDouble());
        for (var i=0;i<3;i++) {
          final x=-radius*(.72+i*.22), y=-radius*(.42+i*.20);
          final feather=Path()..moveTo(x,y)
            ..quadraticBezierTo(x-radius*.30,y-radius*.48,x-radius*.10,y-radius*.82)
            ..quadraticBezierTo(x+radius*.06,y-radius*.42,x+radius*.16,y+radius*.02)
            ..close();
          c.drawPath(feather,Paint()..shader=LinearGradient(colors:[Colors.white,colors[i%colors.length],colors.last]).createShader(feather.getBounds()));
        }
        c.restore();
      }
    } else if (tier == 'noble_3') {
      // Sapphire cyber wings use crisp circuit traces and glowing node points.
      for (var side=-1; side<=1; side+=2) {
        final p=Path()..moveTo(center.dx+side*radius*.55,center.dy-radius*.22)
          ..lineTo(center.dx+side*radius*1.05,center.dy-radius*.60)
          ..lineTo(center.dx+side*radius*1.40,center.dy-radius*.32);
        c.drawPath(p,Paint()..color=colors.first.withOpacity(.9)
          ..style=PaintingStyle.stroke..strokeWidth=1.3);
        c.drawCircle(Offset(center.dx+side*radius*1.40,center.dy-radius*.32),2,
          Paint()..color=Colors.white);
      }
    } else if (tier == 'noble_4') {
      // Imperial celestial frame: a violet-gold orbit and four star points.
      c.drawArc(Rect.fromCircle(center:center,radius:radius*1.48),
        math.pi*1.08,math.pi*.84,false,Paint()..color=colors.last.withOpacity(.9)
          ..style=PaintingStyle.stroke..strokeWidth=1.1);
      for (var i=0;i<4;i++) {
        final a=-math.pi*.85+i*math.pi*.56+t*.08;
        final p=center+Offset(math.cos(a)*radius*1.48,math.sin(a)*radius*1.48);
        c.drawCircle(p,1.8,Paint()..color=colors.last);
        c.drawCircle(p,3.4,Paint()..color=colors.last.withOpacity(.2));
      }
    }
    final crown=Path()..moveTo(center.dx-radius*.55,center.dy-radius*1.0)
      ..lineTo(center.dx-radius*.38,center.dy-radius*1.36)
      ..lineTo(center.dx,center.dy-radius*1.12)
      ..lineTo(center.dx+radius*.38,center.dy-radius*1.36)
      ..lineTo(center.dx+radius*.55,center.dy-radius*1.0)..close();
    c.drawPath(crown,Paint()..shader=LinearGradient(colors:[Colors.white,colors.first,colors.last])
      .createShader(crown.getBounds()));
    c.drawPath(crown,Paint()..color=Colors.white.withOpacity(.7)
      ..style=PaintingStyle.stroke..strokeWidth=.8);
    // Faceted lower gemstone crest attached to the avatar ring.
    final gemY=center.dy+radius*1.08;
    final gem=Path()..moveTo(center.dx,gemY-radius*.13)
      ..lineTo(center.dx+radius*.18,gemY)
      ..lineTo(center.dx,gemY+radius*.23)
      ..lineTo(center.dx-radius*.18,gemY)..close();
    c.drawPath(gem,Paint()..shader=LinearGradient(
      begin:Alignment.topLeft,end:Alignment.bottomRight,
      colors:[Colors.white,colors.first,colors.last],
    ).createShader(gem.getBounds()));
    c.drawPath(gem,Paint()..color=Colors.white.withOpacity(.85)
      ..style=PaintingStyle.stroke..strokeWidth=.65);
    // Fixed budget: ten orbiting embers and five rising sparks (15 total).
    for(var i=0;i<15;i++) {
      Offset p;
      if (i < 10) {
        final a=(i/10)*math.pi*2+t*math.pi*2;
        final r=radius+2+(i%3)*2;
        p=center+Offset(math.cos(a)*r,math.sin(a)*r);
      } else {
        final side=i.isEven?-1.0:1.0;
        final progress=(t*1.25+(i-10)*.20)%1.0;
        p=center+Offset(side*radius*(.78+progress*.72),
          -radius*(.48-progress*.45)+math.sin(t*math.pi*4+i)*2.2);
        c.drawLine(p,p+Offset(side*3.2,-3.8),
          Paint()..color=colors[i%colors.length].withOpacity(.72)
            ..strokeWidth=1.1..strokeCap=StrokeCap.round);
      }
      c.drawCircle(p,1+(i%2)*.35,Paint()..color=colors[i%colors.length].withOpacity(.9));
    }
  }
  @override bool shouldRepaint(covariant _AvatarFireFramePainter old)=>old.t!=t||old.colors!=colors;
}

class NobleMiniProfilePopup extends StatefulWidget {
  const NobleMiniProfilePopup({super.key,required this.tier,required this.child});
  final String tier; final Widget child;
  @override State<NobleMiniProfilePopup> createState()=>_NobleMiniProfilePopupState();
}
class _NobleMiniProfilePopupState extends State<NobleMiniProfilePopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock=AnimationController(
    vsync:this,duration:const Duration(milliseconds:3200),
  )..repeat();
  @override void dispose(){_clock.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final colors=nobleTierColors[widget.tier];
    final content = DecoratedBox(
      decoration:BoxDecoration(color:const Color(0xFF21172D),
        borderRadius:BorderRadius.circular(20)),
      child:widget.child,
    );
    if(colors==null) return content;
    return Padding(padding:const EdgeInsets.all(28),child:AnimatedBuilder(animation:_clock,child:content,builder:(context,card)=>Stack(
      clipBehavior:Clip.none,children:[
        Positioned.fill(child:RepaintBoundary(child:IgnorePointer(child:CustomPaint(
          painter:PopupPerimeterFirePainter(colors,_clock.value),
          child:const SizedBox.expand(),
        )))),
        Padding(padding:const EdgeInsets.all(9),child:card!),
      ],
    )));
  }
}

class PopupPerimeterFirePainter extends CustomPainter {
  PopupPerimeterFirePainter(this.colors,this.t);
  final List<Color> colors; final double t;
  @override
  void paint(Canvas c,Size s) {
    final rect=Rect.fromLTWH(7,7,s.width-14,s.height-14);
    final rrect=RRect.fromRectAndRadius(rect,const Radius.circular(22));
    c.drawRRect(rrect,Paint()..color=colors.first.withOpacity(.42)
      ..style=PaintingStyle.stroke..strokeWidth=7
      ..maskFilter=const MaskFilter.blur(BlurStyle.normal,8));
    c.drawRRect(rrect,Paint()..shader=SweepGradient(colors:colors,
      transform:GradientRotation(t*math.pi*2)).createShader(rect)
      ..style=PaintingStyle.stroke..strokeWidth=2.2);
    // Flames are sampled around the whole rounded perimeter, not just the top.
    final perimeter=2*(rect.width+rect.height-4*22)+2*math.pi*22;
    final count=44;
    for(var i=0;i<count;i++) {
      final d=(i/count)*perimeter;
      Offset p, n;
      final w=rect.width-44,h=rect.height-44,corner=math.pi*22/2;
      final straightW=w,straightH=h;
      if(d<straightW){p=Offset(rect.left+22+d,rect.top+1);n=const Offset(0,-1);}
      else if(d<straightW+corner){final a=-math.pi/2+(d-straightW)/22;p=Offset(rect.right-22+22*math.cos(a),rect.top+22+22*math.sin(a));n=Offset(math.cos(a),math.sin(a));}
      else if(d<straightW+corner+straightH){final q=d-straightW-corner;p=Offset(rect.right-1,rect.top+22+q);n=const Offset(1,0);}
      else if(d<2*straightW+corner+straightH){final q=d-straightW-corner-straightH;p=Offset(rect.right-22-q,rect.bottom-1);n=const Offset(0,1);}
      else if(d<2*straightW+2*corner+straightH){final q=d-2*straightW-corner-straightH;final a=math.pi/2+q/22;p=Offset(rect.left+22+22*math.cos(a),rect.bottom-22+22*math.sin(a));n=Offset(math.cos(a),math.sin(a));}
      else if(d<2*straightW+2*corner+2*straightH){final q=d-2*straightW-2*corner-straightH;p=Offset(rect.left+1,rect.bottom-22-q);n=const Offset(-1,0);}
      else {final q=d-2*straightW-2*corner-2*straightH;final a=math.pi+q/22;p=Offset(rect.left+22+22*math.cos(a),rect.top+22+22*math.sin(a));n=Offset(math.cos(a),math.sin(a));}
      final corners=[
        Offset(rect.left+22,rect.top+22),
        Offset(rect.right-22,rect.top+22),
        Offset(rect.left+22,rect.bottom-22),
        Offset(rect.right-22,rect.bottom-22),
      ];
      if (corners.every((cornerPoint)=>(p-cornerPoint).distance>42)) continue;
      final flicker=.55+.45*math.sin(i*1.7+t*math.pi*2);
      final length=3+4*flicker;
      final tangent=Offset(-n.dy,n.dx);
      final tip=p+n*length+tangent*(math.sin(i*2+t*math.pi*2)*1.8);
      final flame=Path()..moveTo(p.dx-tangent.dx*1.8,p.dy-tangent.dy*1.8)
        ..quadraticBezierTo(tip.dx+tangent.dx*1.2,tip.dy+tangent.dy*1.2,tip.dx,tip.dy)
        ..quadraticBezierTo(tip.dx-tangent.dx*1.2,tip.dy-tangent.dy*1.2,p.dx+tangent.dx*1.8,p.dy+tangent.dy*1.8)
        ..close();
      c.drawPath(flame,Paint()..color=colors[i%colors.length].withOpacity(.75)
        ..maskFilter=const MaskFilter.blur(BlurStyle.normal,1.2));
    }
  }
  @override bool shouldRepaint(covariant PopupPerimeterFirePainter old)=>old.t!=t||old.colors!=colors;
}
