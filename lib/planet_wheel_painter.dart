import 'dart:math' as math;
import 'package:flutter/material.dart';

class PlanetWheelPainter extends CustomPainter {
  const PlanetWheelPainter({required this.rotation}); final double rotation;
  @override void paint(Canvas canvas,Size size){
    final c=Offset(size.width/2,size.height/2),r=math.min(size.width,size.height)*.39;
    final ring=Paint()..style=PaintingStyle.stroke..strokeWidth=1.6..shader=const SweepGradient(colors:[Color(0x008C6BFF),Color(0xFF8C6BFF),Color(0xFFFFD76B),Color(0x008C6BFF)]).createShader(Offset.zero&size);
    canvas.drawCircle(c,r,ring);canvas.drawCircle(c,r*.78,Paint()..style=PaintingStyle.stroke..strokeWidth=1..color=const Color(0x338C76FF));
    for(var i=0;i<8;i++){final a=-math.pi/2+i*math.pi/4+rotation;final p=c+Offset(math.cos(a),math.sin(a))*r;canvas.drawCircle(p,22,Paint()..color=const Color(0x668D69FF)..maskFilter=const MaskFilter.blur(BlurStyle.normal,12));canvas.drawCircle(p,2.5,Paint()..color=i.isEven?const Color(0xFFB8A4FF):const Color(0xFF6FE9FF));}
  }
  @override bool shouldRepaint(covariant PlanetWheelPainter old)=>old.rotation!=rotation;
}
