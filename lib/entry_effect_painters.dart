import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'noble_entry_video_player.dart';

const nobleEffectTitles={'celestial_dragon':'Celestial Golden Dragon','cosmic_rocket':'Cosmic Rocket','cyber_mecha':'Cyber Mecha Titan','cyber_phoenix':'Quantum Cyber Phoenix'};
class NobleEntryEffectPlayer extends StatefulWidget{
 const NobleEntryEffectPlayer({super.key,required this.effectId,this.onFinished});final String effectId;final VoidCallback? onFinished;
 @override State<NobleEntryEffectPlayer> createState()=>_NobleEntryEffectPlayerState();
}
class _NobleEntryEffectPlayerState extends State<NobleEntryEffectPlayer> with SingleTickerProviderStateMixin{
 late final c=AnimationController(vsync:this,duration:const Duration(seconds:4))..forward();
 @override void initState(){super.initState();c.addStatusListener((s){if(s==AnimationStatus.completed)widget.onFinished?.call();});}
 @override void dispose(){c.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  if(widget.effectId=='celestial_dragon'||widget.effectId=='fire_dragon'||widget.effectId=='cyber_mecha'){
   return IgnorePointer(child:NobleEntryVideoPlayer(effectCode:widget.effectId));
  }
  return IgnorePointer(child:AnimatedBuilder(animation:c,builder:(_,__)=>CustomPaint(
   painter:switch(widget.effectId){'cosmic_rocket'=>CosmicRocketPainter(c.value),'cyber_phoenix'=>CyberPhoenixPainter(c.value),_=>DragonFirePainter(c.value)},child:const SizedBox.expand())));
 }
}
abstract class NoblePainter extends CustomPainter{
 NoblePainter(this.t);final double t;double get a=>t*m.pi*2;
 double part(double x,double y)=>Curves.easeInOutCubic.transform(((t-x)/(y-x)).clamp(0.0,1.0));
 void bg(Canvas c,Size s,Color color){c.drawRect(Offset.zero&s,Paint()..shader=RadialGradient(colors:[color,const Color(0xFF080713),Colors.black]).createShader(Offset.zero&s));for(var i=0;i<80;i++){c.drawCircle(Offset(i*73.13% s.width,i*151.7% s.height),.6+i%3,Paint()..color=Colors.white.withOpacity(.4));}}
 void glow(Canvas c,Offset p,double r,Color color,double op){c.drawCircle(p,r,Paint()..color=color.withOpacity(.22*op)..maskFilter=const MaskFilter.blur(BlurStyle.normal,15));c.drawCircle(p,r*.2,Paint()..color=Colors.white.withOpacity(op));}
 @override bool shouldRepaint(covariant NoblePainter o)=>o.t!=t;
}
class DragonFirePainter extends NoblePainter{
 DragonFirePainter(super.t);
 @override void paint(Canvas c,Size s){bg(c,s,const Color(0xFF28100A));final w=s.width,h=s.height,entry=part(0,.3),fade=1-part(.87,1),x=t<.3?w*(1.12-.72*entry):w*(.42+.12*part(.75,1)),y=t<.3?h*(.08+.3*entry):h*(.38-.48*part(.75,1));
 final body=Path();for(var i=0;i<=44;i++){final u=i/44,px=x-w*(.04+u*.6),py=y+h*(u*.1+m.sin(u*m.pi*2.5-t*.8)*(.035+.025*u));if(i==0)body.moveTo(px,py);else body.lineTo(px,py);}
 c.drawPath(body,Paint()..color=const Color(0xFFFFB52E).withOpacity(.3*fade)..style=PaintingStyle.stroke..strokeWidth=28..maskFilter=const MaskFilter.blur(BlurStyle.normal,15));
 c.drawPath(body,Paint()..shader=const LinearGradient(colors:[Color(0xFFFFF1A8),Color(0xFFFFB300),Color(0xFF8B4108)]).createShader(Offset.zero&s)..style=PaintingStyle.stroke..strokeWidth=17..strokeCap=StrokeCap.round);
 for(var i=0;i<40;i++){final u=i/40,px=x-w*(.04+u*.6),py=y+h*(u*.1+m.sin(u*m.pi*2.5-t*.8)*(.035+.025*u));c.drawOval(Rect.fromCenter(center:Offset(px,py),width:12,height:7),Paint()..color=const Color(0xFFFFE7A0).withOpacity(fade));}
 c.save();c.translate(x,y);final head=Path()..moveTo(-42,-12)..quadraticBezierTo(-30,-48,12,-34)..quadraticBezierTo(43,-28,55,-7)..lineTo(25,10)..lineTo(-28,17)..close();c.drawShadow(head,const Color(0xFFFFB300),18,true);c.drawPath(head,Paint()..shader=const LinearGradient(colors:[Color(0xFFFFF4B5),Color(0xFFFFB300),Color(0xFF8B3E06)]).createShader(const Rect.fromLTWH(-60,-50,120,80)));
 for(var side=-1;side<=1;side+=2){final horn=Path()..moveTo(-14,-22.0*side)..quadraticBezierTo(-40,-58.0*side,-55,-73.0*side)..quadraticBezierTo(-43,-34.0*side,-4,-14.0*side)..close();c.drawPath(horn,Paint()..color=const Color(0xFFFFD76A));final whisk=Path()..moveTo(25,4.0*side)..quadraticBezierTo(58,18.0*side,74,4.0*side);c.drawPath(whisk,Paint()..color=const Color(0xFFFFD76A)..style=PaintingStyle.stroke..strokeWidth=2);}
 c.drawCircle(const Offset(20,-13),5,Paint()..color=const Color(0xFFFF3D00));c.drawCircle(const Offset(20,-13),2,Paint()..color=Colors.white);c.drawPath(Path()..moveTo(8,5)..quadraticBezierTo(35,32,60,4)..lineTo(20,15)..close(),Paint()..color=const Color(0xFF8B3E06));c.restore();
 if(t>=.3&&t<.78){final b=part(.3,.4)*(1-part(.7,.78)),o=Offset(x-24,y+7),reach=w*.9;final flame=Path()..moveTo(o.dx,o.dy-10)..cubicTo(o.dx-reach*.25,o.dy-h*.2,o.dx-reach*.7,o.dy-h*.14,o.dx-reach,o.dy)..cubicTo(o.dx-reach*.7,o.dy+h*.17,o.dx-reach*.25,o.dy+h*.13,o.dx,o.dy+12)..close();c.drawPath(flame,Paint()..color=const Color(0xFFFF3D00).withOpacity(.7*b)..maskFilter=const MaskFilter.blur(BlurStyle.normal,16));c.drawPath(flame,Paint()..shader=const LinearGradient(colors:[Colors.white,Color(0xFFFFF176),Color(0xFFFF9800),Color(0xFFB71C1C)]).createShader(Rect.fromLTWH(o.dx-reach,o.dy-h*.2,reach,h*.4))..color=Colors.white.withOpacity(b));for(var i=0;i<70;i++){final u=i/70;glow(c,Offset(o.dx-reach*u,o.dy+m.sin(i*9+a*2)*h*(.03+.1*u)),2+i%4,i%2==0?const Color(0xFFFFF59D):const Color(0xFFFF6D00),b);}}
 if(t>.75){final center=Offset(w*.5,h*(.55-.4*part(.75,1)));for(var i=0;i<60;i++){final an=i*.4+a*2,r=(1-part(.75,1))*w*(.04+i%12*.015);glow(c,center+Offset(m.cos(an)*r,m.sin(an)*r*.7),2,const Color(0xFFFFD54F),fade);}}
 }
}
class CosmicRocketPainter extends NoblePainter{
 CosmicRocketPainter(super.t);
 @override void paint(Canvas c,Size s){bg(c,s,const Color(0xFF071A3A));final w=s.width,h=s.height,p=part(.18,.76),fade=part(.76,1),x=w*(.12+.78*p),y=h*(.83-.76*p);
 for(var i=0;i<70;i++){final xx=i*97.3%w,yy=(i*157.9+t*h*4)%h;c.drawLine(Offset(xx,yy),Offset(xx,yy+8+i%18*3),Paint()..color=const Color(0xFF9EDBFF).withOpacity(.35)..strokeWidth=1+i%2);}
 if(t<.25)for(var i=0;i<5;i++){c.drawCircle(Offset(w*.14,h*.82),t/.25*(i+1)*20,Paint()..color=const Color(0xFFB7E7FF).withOpacity((1-t/.25)*.25)..style=PaintingStyle.stroke..strokeWidth=2);}
 if(t>.15&&t<.9){final trail=Path()..moveTo(x+10,y+20)..cubicTo(x+w*.15,y+h*.18,x+w*.28,y+h*.28,x+w*.43,y+h*.42);c.drawPath(trail,Paint()..color=const Color(0xFFFF5A1F).withOpacity(1-fade)..style=PaintingStyle.stroke..strokeWidth=46..maskFilter=const MaskFilter.blur(BlurStyle.normal,22));c.drawPath(trail,Paint()..color=const Color(0xFFFFC247).withOpacity(1-fade)..style=PaintingStyle.stroke..strokeWidth=18);for(var i=0;i<40;i++){final u=i/40;glow(c,Offset(x+u*w*.38+m.sin(a+i)*10,y+u*h*.36),2+i%4,const Color(0xFFFF9B36),1-fade);}}
 if(t<.9){c.save();c.translate(x,y);c.rotate(-m.pi/4);final rocket=Path()..moveTo(0,-65)..quadraticBezierTo(24,-35,18,24)..lineTo(0,58)..lineTo(-18,24)..quadraticBezierTo(-24,-35,0,-65)..close();c.drawShadow(rocket,const Color(0xFF7CEBFF),18,true);c.drawPath(rocket,Paint()..shader=const LinearGradient(colors:[Colors.white,Color(0xFF8EA7C0),Color(0xFFFFD56A),Color(0xFF46566E)]).createShader(const Rect.fromLTWH(-24,-65,48,125)));c.drawPath(Path()..moveTo(0,-65)..lineTo(13,-36)..lineTo(-13,-36)..close(),Paint()..color=const Color(0xFFFFD76A));c.drawRect(const Rect.fromLTWH(-8,-18,16,28),Paint()..color=const Color(0xFF42D9FF)..maskFilter=const MaskFilter.blur(BlurStyle.normal,7));c.restore();}
 if(t>.72){final center=Offset(w*.88,h*.12),r=fade*m.min(w,h)*.75;c.drawCircle(center,r,Paint()..color=const Color(0xFFBDEBFF).withOpacity(1-fade)..style=PaintingStyle.stroke..strokeWidth=5);glow(c,center,80*(1-fade),const Color(0xFFBDEBFF),1-fade);}
 }
}
class CyberMechaPainter extends NoblePainter{
 CyberMechaPainter(super.t);
 @override void paint(Canvas c,Size s){bg(c,s,const Color(0xFF061A2A));final w=s.width,h=s.height,drop=part(0,.25),fade=part(.7,1),alpha=1-fade,cx=w*.5,cy=h*(.45+.36*(1-drop));
 for(var i=0;i<9;i++)c.drawLine(Offset(w*i/8,0),Offset(w*i/8,h),Paint()..color=const Color(0xFF00D9FF).withOpacity(.1));for(var i=0;i<13;i++)c.drawLine(Offset(0,h*i/12),Offset(w,h*i/12),Paint()..color=const Color(0xFF00D9FF).withOpacity(.08));
 for(var i=0;i<4;i++)c.drawCircle(Offset(cx,h*.5),(1-drop)*(.2+i*.12)*w,Paint()..color=const Color(0xFF00E5FF).withOpacity(.45*(1-drop))..style=PaintingStyle.stroke);
 c.save();c.translate(cx,cy);c.scale(.82+.18*part(.22,.36));final metal=Paint()..shader=const LinearGradient(colors:[Color(0xFFDBF7FF),Color(0xFF477D9A),Color(0xFF102A48)]).createShader(const Rect.fromLTWH(-100,-150,200,310));void plate(Rect r){final rr=RRect.fromRectAndRadius(r,const Radius.circular(13));c.drawShadow(Path()..addRRect(rr),const Color(0xFF00BDEB),14,true);c.drawRRect(rr,metal);}
 plate(const Rect.fromLTWH(-76,-145,152,75));plate(const Rect.fromLTWH(-75,-65,150,150));plate(Rect.fromLTWH(-108,-75,42,100+m.sin(a)*5));plate(Rect.fromLTWH(66,-75,42,100-m.sin(a)*5));plate(const Rect.fromLTWH(-58,45,44,100));plate(const Rect.fromLTWH(14,45,44,100));
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-52,-126,104,31),const Radius.circular(12)),Paint()..color=const Color(0xFF00DFFF)..maskFilter=const MaskFilter.blur(BlurStyle.normal,10));glow(c,const Offset(0,-18),29,const Color(0xFF00E5FF),alpha);
 if(t>.36&&t<.74){final yy=-20+m.sin((t-.36)/.38*m.pi*2)*80;c.drawRect(Rect.fromLTWH(-w*.55,yy,w*1.1,7),Paint()..color=const Color(0xFF00E5FF).withOpacity(.45)..maskFilter=const MaskFilter.blur(BlurStyle.normal,12));c.drawRect(Rect.fromLTWH(-w*.55,yy,w*1.1,2),Paint()..color=Colors.white);}c.restore();
 if(t>.22&&t<.75){final p=part(.22,.35)*(1-part(.67,.75));for(var i=0;i<4;i++)c.drawOval(Rect.fromCenter(center:Offset(cx,h*.83),width:w*(.2+i*.24)*p,height:20+i*7),Paint()..color=(i.isEven?const Color(0xFFFFC857):const Color(0xFF00E5FF)).withOpacity(.65*p)..style=PaintingStyle.stroke..strokeWidth=3);for(var i=0;i<30;i++){final an=i*m.pi*2/30+a;glow(c,Offset(cx+m.cos(an)*w*.36*p,h*.83+m.sin(an)*h*.08*p),2,const Color(0xFFFFB74D),p);}}
 if(t>.7)for(var i=0;i<35;i++){final yy=(i/35*h+(t-.7)*h*1.8)%h;c.drawRect(Rect.fromLTWH(0,yy,w,2),Paint()..color=const Color(0xFF00DFFF).withOpacity(.15*alpha));}
 }
}
class CyberPhoenixPainter extends NoblePainter{
 CyberPhoenixPainter(super.t);
 @override void paint(Canvas c,Size s){bg(c,s,const Color(0xFF160A35));final w=s.width,h=s.height,rise=part(0,.38),spread=part(.35,.7),fade=part(.8,1),cx=w*.5,cy=h*(.78-.43*rise-.12*fade),flap=m.sin(t*m.pi*8),alpha=1-fade;
 for(var i=0;i<60;i++){final u=i/60,an=u*m.pi*5-t*m.pi*7,r=(1-u)*w*.25;glow(c,Offset(cx+m.cos(an)*r,cy+u*h*.65+m.sin(an)*r*.45),2,const Color(0xFFB86BFF),alpha*.7);}
 c.save();c.translate(cx,cy);c.rotate((1-spread)*-.22);for(var side=-1;side<=1;side+=2){c.save();c.scale(side.toDouble());final wing=Path()..moveTo(0,-5)..cubicTo(45,-65,100+spread*65,-125+flap*18,w*.48,-85+flap*25)..cubicTo(w*.35,-10,w*.24,28,12,22)..close();c.drawPath(wing,Paint()..color=const Color(0xFF8A2BE2).withOpacity(.3*alpha)..maskFilter=const MaskFilter.blur(BlurStyle.normal,18));c.drawPath(wing,Paint()..shader=const LinearGradient(colors:[Color(0xFFFCB8FF),Color(0xFF9D4EDD),Color(0xFF00E5FF)]).createShader(Rect.fromLTWH(0,-140,w*.5,180))..color=Colors.white.withOpacity(alpha));for(var i=0;i<12;i++){final xx=18.0+i*w*.034,yy=-22.0-i*7+flap*9,feather=Path()..moveTo(0,0)..quadraticBezierTo(xx-12,yy-25,xx+14,yy-76)..quadraticBezierTo(xx+25,yy-28,xx+7,yy+10)..close();c.drawPath(feather,Paint()..color=(i.isEven?const Color(0xFF00E5FF):const Color(0xFFE8A7FF)).withOpacity(.9*alpha));}c.restore();}
 final body=Path()..moveTo(0,-55)..quadraticBezierTo(28,-15,4,45)..quadraticBezierTo(-10,78,-36,95)..quadraticBezierTo(-8,48,-13,25)..quadraticBezierTo(-38,5,-18,-42)..close();c.drawPath(body,Paint()..shader=const LinearGradient(colors:[Colors.white,Color(0xFFB64CFF),Color(0xFF00E5FF)]).createShader(const Rect.fromLTWH(-40,-60,80,170)));glow(c,const Offset(0,-35),15,const Color(0xFF00E5FF),alpha);c.restore();
 if(t>.35&&t<.84){final p=spread*(1-part(.78,.84));for(var i=0;i<3;i++)c.drawCircle(Offset(cx,cy),w*(.12+i*.12)*p,Paint()..color=const Color(0xFFB56BFF).withOpacity(.32*p)..style=PaintingStyle.stroke..strokeWidth=3);for(var i=0;i<40;i++){final xx=i*67.7%w,yy=i*97.3%h+m.sin(a+i)*18;c.drawLine(Offset(xx,yy),Offset(xx+8,yy-14),Paint()..color=(i.isEven?const Color(0xFF00E5FF):const Color(0xFFD88BFF)).withOpacity(.6*p)..strokeWidth=3);}}
 }
}
