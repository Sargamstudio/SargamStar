import 'dart:math' as math;
import 'package:flutter/material.dart';

const royalNobleColors = <String, List<Color>>{
  'noble_1':[Color(0xFF00B4D8),Color(0xFF0077B6),Color(0xFFE7F7FF)],
  'noble_2':[Color(0xFFFF2A5F),Color(0xFFFF9E00),Color(0xFFFFE6A8)],
  'noble_3':[Color(0xFF9D4EDD),Color(0xFF4CC9F0),Color(0xFFF2DFFF)],
  'noble_4':[Color(0xFFFFD166),Color(0xFFE63946),Color(0xFF06D6A0)],
};
const royalNobleNames = <String,String>{'noble_1':'BARON','noble_2':'PHOENIX','noble_3':'PEGASUS','noble_4':'SOVEREIGN'};
const royalNoblePrices = <String,int>{'noble_1':3000,'noble_2':3800,'noble_3':4500,'noble_4':5000};
bool isRoyalNoble(String? tier)=>royalNobleColors.containsKey(tier);

class NobleAnimatedAvatarFrame extends StatefulWidget {
 const NobleAnimatedAvatarFrame({super.key,required this.tier,required this.avatar,this.size=92});
 final String tier; final Widget avatar; final double size;
 @override State<NobleAnimatedAvatarFrame> createState()=>_NobleAnimatedAvatarFrameState();
}
class _NobleAnimatedAvatarFrameState extends State<NobleAnimatedAvatarFrame> with SingleTickerProviderStateMixin {
 late final AnimationController _motion=AnimationController(vsync:this,duration:const Duration(milliseconds:2200))..repeat();
 @override void dispose(){_motion.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final colors=royalNobleColors[widget.tier];
  if(colors==null)return SizedBox.square(dimension:widget.size,child:ClipOval(child:widget.avatar));
  final d=widget.size;
  return RepaintBoundary(child:SizedBox(width:d*1.30,height:d*1.12,child:AnimatedBuilder(animation:_motion,builder:(context,_)=>
   Stack(alignment:Alignment.center,children:[
    CustomPaint(size:Size(d*1.30,d*1.12),painter:_RoyalWingsPainter(colors,_motion.value,widget.tier)),
    Container(width:d*.66,height:d*.66,padding:const EdgeInsets.all(2.5),decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:colors),boxShadow:[BoxShadow(color:colors.first.withOpacity(.65),blurRadius:13,spreadRadius:2)]),child:ClipOval(child:widget.avatar)),
    Positioned(top:0,child:Icon(Icons.workspace_premium_rounded,size:d*.22,color:colors.last,shadows:[Shadow(color:colors.first,blurRadius:9)])),
   ]))));
 }
}
class _RoyalWingsPainter extends CustomPainter{
 _RoyalWingsPainter(this.colors,this.t,this.tier);final List<Color> colors;final double t;final String tier;
 @override void paint(Canvas c,Size s){
  final cx=s.width/2,cy=s.height*.55,flap=math.sin(t*math.pi*2)*.16;
  for(var side=0;side<2;side++){
   c.save();c.translate(cx,cy);if(side==1)c.scale(-1,1);c.rotate(-.12+flap);
   final wing=Path()..moveTo(-s.width*.08,0)..cubicTo(-s.width*.28,-s.height*.52,-s.width*.48,-s.height*.38,-s.width*.49,-s.height*.05)..cubicTo(-s.width*.42,s.height*.12,-s.width*.22,s.height*.25,-s.width*.06,s.height*.16)..close();
   c.drawShadow(wing,colors.first.withOpacity(.8),10,true);
   c.drawPath(wing,Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[colors.last,colors.first,colors[1]]).createShader(Rect.fromLTWH(-s.width*.5,-s.height*.5,s.width*.5,s.height)));
   final feather=Paint()..color=Colors.white.withOpacity(.65)..style=PaintingStyle.stroke..strokeWidth=1;
   for(var i=0;i<7;i++){final x=-s.width*(.12+i*.045),y=-s.height*(.28-i*.035);final p=Path()..moveTo(-s.width*.07,0)..quadraticBezierTo(x-s.width*.12,y,x,y+s.height*.08);c.drawPath(p,feather);}
   c.restore();
  }
  final ring=Paint()..shader=SweepGradient(colors:[colors.first,colors.last,colors[1],colors.first]).createShader(Rect.fromCircle(center:Offset(cx,cy),radius:s.width*.29))..style=PaintingStyle.stroke..strokeWidth=2.4;
  c.drawCircle(Offset(cx,cy),s.width*.285,ring);
  for(var i=0;i<10;i++){final a=i*math.pi/5+t*math.pi*2;final p=Offset(cx+math.cos(a)*s.width*.43,cy+math.sin(a)*s.height*.38);c.drawCircle(p,1.1+(i%3)*.45,Paint()..color=colors.last.withOpacity(.75));}
 }
 @override bool shouldRepaint(covariant _RoyalWingsPainter old)=>old.t!=t||old.tier!=tier;
}
