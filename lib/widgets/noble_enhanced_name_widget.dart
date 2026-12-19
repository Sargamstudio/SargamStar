import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'noble_animated_avatar_frame.dart';

class NobleEnhancedNameWidget extends StatefulWidget{
 const NobleEnhancedNameWidget({super.key,required this.name,this.tier='none',this.style,this.showCrest=true,this.maxLines=1,this.textAlign});
 final String name,tier;final TextStyle? style;final bool showCrest;final int maxLines;final TextAlign? textAlign;
 @override State<NobleEnhancedNameWidget> createState()=>_NobleEnhancedNameWidgetState();
}
class _NobleEnhancedNameWidgetState extends State<NobleEnhancedNameWidget> with SingleTickerProviderStateMixin{
 late final AnimationController _shine=AnimationController(vsync:this,duration:const Duration(milliseconds:2600))..repeat();
 @override void dispose(){_shine.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final colors=royalNobleColors[widget.tier];final style=widget.style??const TextStyle(fontWeight:FontWeight.w800);
  if(colors==null)return Text(widget.name,maxLines:widget.maxLines,overflow:TextOverflow.ellipsis,textAlign:widget.textAlign,style:style);
  return AnimatedBuilder(animation:_shine,builder:(context,_)=>Row(mainAxisSize:MainAxisSize.min,children:[
   if(widget.showCrest)Padding(padding:const EdgeInsets.only(right:5),child:CustomPaint(size:const Size(19,19),painter:_RoyalCrest(colors,_shine.value))),
   Flexible(child:ShaderMask(blendMode:BlendMode.srcIn,shaderCallback:(r)=>LinearGradient(begin:Alignment(-1+2*_shine.value,0),end:Alignment(1+2*_shine.value,0),colors:[colors[1],colors.last,Colors.white,colors.first,colors[1]]).createShader(r),child:Text(widget.name,maxLines:widget.maxLines,overflow:TextOverflow.ellipsis,textAlign:widget.textAlign,style:style.copyWith(color:Colors.white,shadows:[Shadow(color:colors.first.withOpacity(.85),blurRadius:7),const Shadow(color:Colors.black54,blurRadius:2)])))),
  ]));
 }
}
class _RoyalCrest extends CustomPainter{_RoyalCrest(this.c,this.t);final List<Color> c;final double t;
 @override void paint(Canvas canvas,Size s){final p=Path()..moveTo(s.width*.5,1)..lineTo(s.width*.95,s.height*.38)..lineTo(s.width*.78,s.height*.94)..lineTo(s.width*.22,s.height*.94)..lineTo(s.width*.05,s.height*.38)..close();canvas.drawShadow(p,c.first,4,true);canvas.drawPath(p,Paint()..shader=LinearGradient(colors:[Colors.white,c.first,c[1],c.last]).createShader(Offset.zero&s));canvas.drawPath(p,Paint()..color=Colors.white70..style=PaintingStyle.stroke..strokeWidth=.7);canvas.drawCircle(Offset(s.width*.5,s.height*.48),2+math.sin(t*math.pi*2)*.5,Paint()..color=Colors.white);}
 @override bool shouldRepaint(covariant _RoyalCrest old)=>old.t!=t;
}
