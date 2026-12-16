import 'dart:math' as math;
import 'package:flutter/material.dart';

class StarTreasure3dWheelPainter extends CustomPainter {
  const StarTreasure3dWheelPainter({required this.rotation,this.progress=0});
  final double rotation,progress;
  @override void paint(Canvas canvas,Size size) {
    final center=Offset(size.width/2,size.height/2),radius=math.min(size.width,size.height)*.405;
    canvas.drawRect(Offset.zero&size,Paint()..shader=const RadialGradient(center:Alignment(-.08,-.12),radius:.9,colors:[Color(0xFF241044),Color(0xFF100821),Color(0xFF070314)],stops:[0,.55,1]).createShader(Offset.zero&size));
    for(var i=0;i<64;i++){final x=((i*73+19)%997)/997*size.width,y=((i*137+41)%991)/991*size.height,twinkle=.35+.65*((math.sin(rotation*1.7+i*1.91)+1)/2);canvas.drawCircle(Offset(x,y),i%9==0?1.5:.7,Paint()..color=Colors.white.withOpacity(twinkle*.72));}
    final track=Paint()..style=PaintingStyle.stroke..strokeWidth=1.2..shader=const SweepGradient(colors:[Color(0x006B5CFF),Color(0xFF6D57B8),Color(0xFFFFD76B),Color(0x006B5CFF)]).createShader(Rect.fromCircle(center:center,radius:radius));
    canvas.drawOval(Rect.fromCenter(center:center,width:radius*2,height:radius*1.68),track);
    canvas.drawOval(Rect.fromCenter(center:center,width:radius*1.55,height:radius*1.3),Paint()..style=PaintingStyle.stroke..strokeWidth=.7..color=const Color(0x557E65C8));
    for(var i=0;i<8;i++){final a=-math.pi/2+i*math.pi/4+rotation,p=center+Offset(math.cos(a),math.sin(a))*(radius*.94);canvas.drawCircle(p,13,Paint()..color=const Color(0x557E69FF)..maskFilter=const MaskFilter.blur(BlurStyle.normal,9));canvas.drawCircle(p,2,Paint()..color=i.isEven?const Color(0xFFFFD76B):const Color(0xFF8DEBFF));}
    if(progress>0) canvas.drawCircle(center,radius*(.2+progress*.8),Paint()..style=PaintingStyle.stroke..strokeWidth=3*(1-progress)..color=const Color(0xFFFFD76B).withOpacity(1-progress));
  }
  @override bool shouldRepaint(covariant StarTreasure3dWheelPainter old)=>old.rotation!=rotation||old.progress!=progress;
}
