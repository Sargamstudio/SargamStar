import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'star_treasure_profit_engine.dart';

/// Asset-free 3D-style celestial sphere with per-planet surface treatment.
class RealisticPlanetWidget extends StatelessWidget {
  const RealisticPlanetWidget({super.key, required this.planet, this.size=76, this.selected=false, this.stake=0});
  final TreasurePlanet planet; final double size; final bool selected; final int stake;
  @override Widget build(BuildContext context) {
    final c=Color(planet.color);
    return SizedBox(width:size+24,height:size+34,child:Stack(clipBehavior:Clip.none,alignment:Alignment.topCenter,children:[
      if(selected) Positioned(top:2,child:Container(width:size*1.4,height:size*1.4,decoration:BoxDecoration(shape:BoxShape.circle,boxShadow:[BoxShadow(color:const Color(0xFFFFD76B).withOpacity(.85),blurRadius:24,spreadRadius:3)]))),
      CustomPaint(size:Size(size+24,size+8),painter:_RealisticPlanetPainter(planet,selected)),
      Positioned(top:size+5,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:3),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF59436F),Color(0xFF171027)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:selected?const Color(0xFFFFE18A):c.withOpacity(.8))),child:Text('${planet.multiplier}x',style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w900)))),
      if(stake>0) Positioned(right:-1,top:0,child:Container(padding:const EdgeInsets.symmetric(horizontal:5,vertical:3),decoration:BoxDecoration(color:const Color(0xFF21152E),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFFFFD76B))),child:Text('◈ $stake',style:const TextStyle(color:Color(0xFFFFE7A0),fontSize:8,fontWeight:FontWeight.bold))))
    ]));
  }
}
class _RealisticPlanetPainter extends CustomPainter {
  _RealisticPlanetPainter(this.planet,this.selected);
  final TreasurePlanet planet; final bool selected;
  @override void paint(Canvas canvas,Size size) {
    final c=Offset(size.width/2,size.height*.48),r=math.min(size.width*.39,size.height*.43),rect=Rect.fromCircle(center:c,radius:r);
    final base=Color(planet.color),id=planet.id;
    canvas.drawCircle(c,r*1.3,Paint()..shader=RadialGradient(colors:[base.withOpacity(.3),base.withOpacity(.07),Colors.transparent]).createShader(Rect.fromCircle(center:c,radius:r*1.3)));
    canvas.drawCircle(c,r*1.12,Paint()..style=PaintingStyle.stroke..strokeWidth=r*.1..color=base.withOpacity(.22)..maskFilter=const MaskFilter.blur(BlurStyle.normal,5));
    final ring=id=='yellow'||id=='small_purple'||id=='pink';
    if(ring) _drawRing(canvas,c,r,id,false);
    canvas.save();canvas.clipPath(Path()..addOval(rect));
    canvas.drawCircle(c,r,Paint()..shader=RadialGradient(center:const Alignment(-.38,-.48),radius:1.05,colors:[Color.lerp(base,Colors.white,.8)!,Color.lerp(base,Colors.white,.2)!,base,Color.lerp(base,Colors.black,.52)!,const Color(0xFF02020A)],stops:const [0,.2,.56,.84,1]).createShader(rect));
    _drawSurface(canvas,c,r,id);
    canvas.drawOval(Rect.fromCenter(center:c+Offset(-r*.31,-r*.38),width:r*.48,height:r*.22),Paint()..color=Colors.white.withOpacity(.2)..maskFilter=const MaskFilter.blur(BlurStyle.normal,5));
    canvas.restore();
    if(ring) _drawRing(canvas,c,r,id,true);
    canvas.drawArc(rect.deflate(1),math.pi*1.08,math.pi*.82,false,Paint()..style=PaintingStyle.stroke..strokeWidth=1.8..color=Color.lerp(base,Colors.white,.55)!.withOpacity(.8));
    if(id=='pink'||id=='cyan') for(var i=0;i<8;i++){final a=i*math.pi/4,p=c+Offset(math.cos(a),math.sin(a))*r*1.28;canvas.drawLine(p-Offset(3,3),p+Offset(3,3),Paint()..color=Colors.white.withOpacity(.8));}
    if(selected) canvas.drawCircle(c,r*1.23,Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=const Color(0xFFFFE28B)..maskFilter=const MaskFilter.blur(BlurStyle.normal,3));
  }
  void _drawRing(Canvas canvas,Offset c,double r,String id,bool front) {
    canvas.save();canvas.translate(c.dx,c.dy);canvas.rotate(id=='pink'?-.34:-.28);
    final rect=Rect.fromCenter(center:Offset.zero,width:r*(id=='pink'?3.25:2.9),height:r*.68);
    final p=Paint()..style=PaintingStyle.stroke..strokeWidth=r*(id=='pink' ? .10 : .14)..shader=const SweepGradient(colors:[Color(0x00E8B65E),Color(0xFFFFF0B8),Color(0xFF9C6CBA),Color(0xFFFFD76B),Color(0x00E8B65E)]).createShader(rect);
    canvas.drawArc(rect,front?0:math.pi,math.pi,false,p);
    if(id=='pink') canvas.drawArc(rect.inflate(r*.17),front?0:math.pi,math.pi,false,Paint()..style=PaintingStyle.stroke..strokeWidth=r*.04..color=const Color(0xFFFFD76B));
    canvas.restore();
  }
  void _drawSurface(Canvas canvas,Offset c,double r,String id) {
    final stroke=Paint()..style=PaintingStyle.stroke..strokeCap=StrokeCap.round;
    if(id=='small_blue'||id=='cyan') {
      for(var i=0;i<7;i++){final y=c.dy-r*.72+i*r*.23,p=Path()..moveTo(c.dx-r,y)..cubicTo(c.dx-r*.45,y-r*.13,c.dx+r*.15,y+r*.12,c.dx+r,y-r*.02);canvas.drawPath(p,stroke..strokeWidth=r*(i.isEven ? .09 : .045)..color=(i.isEven?Colors.white:const Color(0xFF76D9FF)).withOpacity(.26));}
      if(id=='cyan') for(var i=0;i<16;i++){final a=i*math.pi/8;canvas.drawCircle(c+Offset(math.cos(a),math.sin(a))*r*.82,r*.025,Paint()..color=Colors.white.withOpacity(.8));}
    } else if(id=='small_green') {
      for(final p in [Offset(-.42,-.25),Offset(.25,-.1),Offset(-.08,.42),Offset(.53,.35)]){final path=Path()..moveTo(c.dx+p.dx*r,c.dy+p.dy*r)..quadraticBezierTo(c.dx+(p.dx+.22)*r,c.dy+(p.dy-.18)*r,c.dx+(p.dx+.28)*r,c.dy+(p.dy+.13)*r)..quadraticBezierTo(c.dx+(p.dx+.05)*r,c.dy+(p.dy+.3)*r,c.dx+p.dx*r,c.dy+p.dy*r);canvas.drawPath(path,Paint()..color=const Color(0xFF39B86A).withOpacity(.8));}
      for(var i=0;i<5;i++) canvas.drawArc(Rect.fromCenter(center:Offset(c.dx,c.dy+r*(i*.13-.25)),width:r*1.6,height:r*.28),0,math.pi,false,stroke..strokeWidth=r*.035..color=Colors.white.withOpacity(.4));
    } else if(id=='small_orange') {
      for(var i=0;i<8;i++){final p=c+Offset(math.sin(i*7.1)*r*.7,math.cos(i*4.3)*r*.65);canvas.drawCircle(p,r*(.045+(i%3)*.018),Paint()..color=const Color(0xFF541C19).withOpacity(.48));}
      for(var i=0;i<3;i++) canvas.drawLine(c+Offset(-r*.55+i*r*.35,r*.2-i*r*.12),c+Offset(-r*.2+i*r*.32,r*.05-i*r*.12),stroke..strokeWidth=1.3..color=Colors.orangeAccent.withOpacity(.65));
    } else if(id=='small_purple'||id=='yellow'||id=='pink') {
      for(var i=0;i<7;i++){final y=c.dy-r*.7+i*r*.21,p=Path()..moveTo(c.dx-r,y)..cubicTo(c.dx-r*.3,y-r*.25,c.dx+r*.2,y+r*.25,c.dx+r,y-r*.05);canvas.drawPath(p,stroke..strokeWidth=r*(id=='yellow' ? .11 : .08)..color=(id=='yellow'?const Color(0xFFFFE19A):id=='pink'?const Color(0xFFFFD5F4):const Color(0xFFE3C2FF)).withOpacity(.36));}
    } else if(id=='light_green') {
      for(var i=0;i<4;i++){final p=Path()..moveTo(c.dx-r,c.dy+r*(i*.36-.55))..cubicTo(c.dx-r*.3,c.dy-r*.6,c.dx+r*.2,c.dy+r*.6,c.dx+r,c.dy+r*(i*.36-.2));canvas.drawPath(p,stroke..strokeWidth=r*.11..color=const Color(0xFFB9FFB4).withOpacity(.55)..maskFilter=const MaskFilter.blur(BlurStyle.normal,3));}
      for(var i=0;i<3;i++){final a=i*2.1;canvas.drawCircle(c+Offset(math.cos(a),math.sin(a))*r*1.2,r*.035,Paint()..color=const Color(0xFFDAFFD4));}
    }
  }
  @override bool shouldRepaint(covariant _RealisticPlanetPainter old)=>old.planet.id!=planet.id||old.selected!=selected;
}
