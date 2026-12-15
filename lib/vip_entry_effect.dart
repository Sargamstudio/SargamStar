import 'dart:math' as math;
import 'package:flutter/material.dart';

class VipRoomEntryOverlay extends StatefulWidget {
  const VipRoomEntryOverlay({super.key, required this.name, required this.avatarUrl, required this.vipLevel, required this.onFinished});
  final String name;
  final String avatarUrl;
  final int vipLevel;
  final VoidCallback onFinished;
  @override State<VipRoomEntryOverlay> createState() => _VipRoomEntryOverlayState();
}

class _VipRoomEntryOverlayState extends State<VipRoomEntryOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: Duration(milliseconds: widget.vipLevel >= 4 ? 4500 : widget.vipLevel == 3 ? 3500 : widget.vipLevel == 2 ? 3000 : 2500))..forward().whenComplete(widget.onFinished);
  @override void dispose() { controller.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final v = widget.vipLevel.clamp(1,4);
    final gold = const Color(0xFFFFD36B);
    final red = const Color(0xFF8E102D);
    final colors = switch(v) {
      1 => const [Color(0xFF7D172B), Color(0xFFE14A4F)],
      2 => const [Color(0xFF425A78), Color(0xFFB7D4E9)],
      3 => const [Color(0xFF70430B), Color(0xFFFFD36B)],
      _ => const [Color(0xFF4A071B), Color(0xFFD49A32), Color(0xFF8B1028)],
    };
    final fade = CurvedAnimation(parent: controller, curve: const Interval(0,1,curve: Curves.easeInOut));
    final slide = Tween<Offset>(begin: const Offset(1.2,0), end: Offset.zero).animate(CurvedAnimation(parent: controller, curve: const Interval(0,.28,curve: Curves.easeOutBack)));
    if(v < 4) {
      return IgnorePointer(child: SafeArea(child: Align(alignment: Alignment.topCenter, child: SlideTransition(position: slide, child: FadeTransition(opacity: fade, child: Container(
        margin: const EdgeInsets.only(top: 18), padding: const EdgeInsets.symmetric(horizontal: 14,vertical: 10),
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors),borderRadius: BorderRadius.circular(18),border: Border.all(color: gold.withOpacity(.8)),boxShadow:[BoxShadow(color: colors.first.withOpacity(.45),blurRadius:18)]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 22,backgroundImage: widget.avatarUrl.isEmpty?null:NetworkImage(widget.avatarUrl),child: widget.avatarUrl.isEmpty?const Icon(Icons.person):null),
          const SizedBox(width:10), Column(crossAxisAlignment: CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
            Text(widget.name,style:TextStyle(color:v==1?const Color(0xFFFF2E4D):Colors.white,fontWeight:FontWeight.w900,fontSize:14)),
            Text('VIP $v  ·  entered the room',style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w700)),
          ]),
          const SizedBox(width:8),Icon(Icons.workspace_premium,color:gold,size:25),
        ]),
      ))))));
    }
    return IgnorePointer(child: AnimatedBuilder(animation:controller,builder:(context,_) {
      final t=controller.value;
      final opacity = t < .78 ? 1.0 : (1-(t-.78)/.22).clamp(0.0,1.0);
      final scale = .55 + .45*Curves.easeOutBack.transform((t/.28).clamp(0.0,1.0));
      return Opacity(opacity:opacity,child:Stack(children:[
        Positioned.fill(child: CustomPaint(painter:_RoyalRaysPainter(progress:t))),
        ...List.generate(26,(i){
          final angle=(i*2.399)+t*1.5; final radius=30+((i*37)%150)*((t*1.5).clamp(0,1));
          return Positioned(left:MediaQuery.of(context).size.width/2+math.cos(angle)*radius-2,top:150+math.sin(angle)*radius-2,
            child: Opacity(opacity:(1-t*.55).clamp(0,1),child:Icon(i%3==0?Icons.auto_awesome:Icons.star,color:i.isEven?gold:const Color(0xFFFF526B),size:i%4==0?12:7)));
        }),
        Positioned(top:MediaQuery.of(context).size.height*.12,left:0,right:0,child:Transform.scale(scale:scale,child:Column(children:[
          Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            Transform.rotate(angle:-.18,child:Icon(Icons.air,color:gold,size:68)),
            Container(width:116,height:116,decoration:BoxDecoration(shape:BoxShape.circle,gradient:const LinearGradient(colors:[Color(0xFF9A1735),Color(0xFFFFC85A)]),border:Border.all(color:gold,width:4),boxShadow:[BoxShadow(color:gold.withOpacity(.7),blurRadius:30,spreadRadius:5)]),
              padding:const EdgeInsets.all(6),child:CircleAvatar(backgroundColor:red,backgroundImage:widget.avatarUrl.isEmpty?null:NetworkImage(widget.avatarUrl),child:widget.avatarUrl.isEmpty?const Icon(Icons.person,color:Colors.white,size:45):null)),
            Transform.flip(flipX:true,child:Transform.rotate(angle:-.18,child:Icon(Icons.air,color:gold,size:68))),
          ]),
          const SizedBox(height:8),
          Container(padding:const EdgeInsets.symmetric(horizontal:28,vertical:8),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF6E071F),Color(0xFFE3AC42),Color(0xFF6E071F)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0xFFFFE7A2),width:2),boxShadow:[BoxShadow(color:gold.withOpacity(.5),blurRadius:22)]),
            child:const Text('♛  VIP 4  ♛',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900,letterSpacing:2))),
          const SizedBox(height:12),
          Text(widget.name,style:const TextStyle(color:Color(0xFFFF2E4D),fontSize:22,fontWeight:FontWeight.w900,shadows:[Shadow(color:Colors.black,blurRadius:12)])),
          const SizedBox(height:4),
          const Text('VIP 4 NOBLE ARRIVED  ·  ENTERED THE ROOM',textAlign:TextAlign.center,style:TextStyle(color:Color(0xFFFFE7A2),fontSize:11,fontWeight:FontWeight.w900,letterSpacing:1.2)),
        ]))),
      ]));
    }));
  }
}

class _RoyalRaysPainter extends CustomPainter {
  _RoyalRaysPainter({required this.progress});
  final double progress;
  @override void paint(Canvas canvas,Size size) {
    final center=Offset(size.width/2,size.height*.25);
    final p=Paint()..shader=RadialGradient(colors:[const Color(0x66FFD36B),Colors.transparent]).createShader(Rect.fromCircle(center:center,radius:size.width*.72));
    canvas.drawCircle(center,size.width*.72,p);
    final ray=Paint()..color=const Color(0x55FFD36B)..strokeWidth=2;
    for(var i=0;i<32;i++){final a=i*math.pi/16;final r1=55.0;final r2=size.width*.65*(.35+.65*progress);canvas.drawLine(center+Offset(math.cos(a)*r1,math.sin(a)*r1),center+Offset(math.cos(a)*r2,math.sin(a)*r2),ray);}
  }
  @override bool shouldRepaint(covariant _RoyalRaysPainter old)=>old.progress!=progress;
}
