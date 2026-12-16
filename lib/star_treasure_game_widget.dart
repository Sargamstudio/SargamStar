import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_state.dart';
import 'planet_wheel_painter.dart';
import 'star_treasure_profit_engine.dart';

class StarTreasureGameScreen extends StatelessWidget {
 const StarTreasureGameScreen({super.key});
 @override Widget build(BuildContext context)=>const Scaffold(body:StarTreasureGameWidget());
}
class StarTreasureGameWidget extends StatefulWidget {
 const StarTreasureGameWidget({super.key,this.roomId,this.compact=false});
 final String? roomId; final bool compact;
 @override State<StarTreasureGameWidget> createState()=>_StarTreasureGameWidgetState();
}
class _StarTreasureGameWidgetState extends State<StarTreasureGameWidget> with SingleTickerProviderStateMixin {
 late final StarTreasureService service; late final AnimationController spin; Timer? timer;
 Map<String,dynamic>? round; final Map<String,int> bets={}; Map<String,int> previous={}; final List<String> history=[];
 int balance=0,chip=10,seconds=15; bool loading=true,spinning=false,settling=false; String? notice,winner;
 @override void initState(){super.initState();round={'round_no':'—','closes_at':DateTime.now().toUtc().add(const Duration(seconds:15)).toIso8601String()};service=StarTreasureService(Supabase.instance.client);spin=AnimationController(vsync:this,duration:const Duration(seconds:3));spin.addListener((){if(mounted)setState((){});});openRound();timer=Timer.periodic(const Duration(milliseconds:250),(_)=>tick());}
 int get remaining {final d=DateTime.tryParse(round?['closes_at']?.toString()??'');return d==null?15:d.difference(DateTime.now().toUtc()).inSeconds.clamp(0,15);}
 Future<void> openRound() async {try{final values=await Future.wait<Object?>([service.getRound().timeout(const Duration(seconds:6)),service.loadBalance().timeout(const Duration(seconds:6))]).timeout(const Duration(seconds:7));final r=Map<String,dynamic>.from(values[0] as Map);final b=values[1] as int;if(!mounted)return;setState((){round=r;balance=b;seconds=remaining;loading=false;spinning=false;settling=false;winner=null;bets.clear();notice=null;});}catch(e){if(mounted)setState((){round=null;notice='गेम सर्वर से जवाब नहीं मिला। इंटरनेट जाँचकर फिर कोशिश करें।';loading=false;spinning=false;settling=false;});}}
 void tick(){if(!mounted||round==null||loading||settling)return;final n=remaining;if(n!=seconds)setState(()=>seconds=n);if(n==0&&!spinning)spinRound();}
 Future<void> spinRound() async {if(spinning||settling||round==null)return;setState(()=>spinning=true);await spin.forward(from:0);if(!mounted)return;setState(()=>settling=true);try{final result=await service.settle(round!['round_id'].toString());winner=result['winning_planet']?.toString();previous=Map<String,int>.from(bets);final b=await service.loadBalance();final win=winner==null?0:StarTreasureProfitEngine.payout(bets[winner]??0,winner!);if(!mounted)return;setState((){balance=b;notice=win>0?'बधाई हो! आपको $win Gold Coins मिले।':winner==null?'इस राउंड में कोई जीत नहीं।':'अगली बार किस्मत आज़माएँ!';if(winner!=null){history.insert(0,winner!);if(history.length>8)history.removeLast();}});SargamAppState.instance.updateProfile(gold:b);await Future.delayed(const Duration(seconds:3));if(mounted)await openRound();}catch(e){if(mounted)setState((){notice=e.toString();round=null;loading=false;});}}
 Future<void> clearBets() async {if(round==null||spinning||settling)return;try{final b=await service.clearBets(round!['round_id'].toString());if(!mounted)return;setState((){balance=b;bets.clear();notice='इस राउंड के सभी बेट वापस कर दिए गए।';});SargamAppState.instance.updateProfile(gold:b);}catch(e){if(mounted)setState(()=>notice=e.toString());}}
 Future<void> repeatBets() async {if(previous.isEmpty||spinning||settling||seconds<=0)return;for(final entry in previous.entries){var left=entry.value;for(final c in [100,50,10,5,1]){while(left>=c&&balance>=c){final b=await service.placeBet(entry.key,c,widget.roomId);if(!mounted)return;setState((){balance=b;bets[entry.key]=(bets[entry.key]??0)+c;});left-=c;}}}if(mounted)SargamAppState.instance.updateProfile(gold:balance);}
 Future<void> chooseCustomAmount() async {
  final controller=TextEditingController(text:chip.toString());
  final amount=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(
   backgroundColor:const Color(0xFF21133D),title:const Text('Custom Bet Amount',style:TextStyle(color:Colors.white)),
   content:TextField(controller:controller,autofocus:true,keyboardType:TextInputType.number,style:const TextStyle(color:Colors.white),decoration:const InputDecoration(hintText:'Enter Gold Coins',hintStyle:TextStyle(color:Colors.white54),enabledBorder:UnderlineInputBorder(borderSide:BorderSide(color:Color(0xFFFFD76B))),focusedBorder:UnderlineInputBorder(borderSide:BorderSide(color:Color(0xFFFFD76B))))),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:(){final n=int.tryParse(controller.text.trim());if(n!=null&&n>0&&n<=balance)Navigator.pop(ctx,n);},child:const Text('Set Amount'))]));
  controller.dispose();
  if(amount!=null&&mounted)setState(()=>chip=amount);
 }
 Future<void> bet(TreasurePlanet p) async {if(loading||spinning||settling||seconds<=0)return;if(chip<1||chip>balance){setState(()=>notice='कृपया balance के अंदर सही bet amount चुनें।');return;}try{final amount=chip;final b=await service.placeBet(p.id,amount,widget.roomId);if(!mounted)return;setState((){balance=b;bets[p.id]=(bets[p.id]??0)+amount;notice=amount.toString()+' Gold Coins '+p.name+' plant पर लगाए गए।';});SargamAppState.instance.updateProfile(gold:b);}catch(e){if(mounted)setState(()=>notice=e.toString());}}
 Widget planet(TreasurePlanet p,int i,double side){final a=-math.pi/2+i*math.pi/4;final r=side*.355;final stake=bets[p.id]??0;return Positioned(left:side/2+math.cos(a)*r-39,top:side/2+math.sin(a)*r-42,child:GestureDetector(onTap:()=>bet(p),child:Container(width:78,height:84,decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),color:Color(p.color).withOpacity(.10),border:Border.all(color:winner==p.id?const Color(0xFFFFE58A):Color(p.color).withOpacity(.75),width:winner==p.id?2.5:1),boxShadow:[BoxShadow(color:Color(p.color).withOpacity(.28),blurRadius:15,spreadRadius:1)]),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[SizedBox(width:57,height:52,child:CustomPaint(painter:_TreasurePlantPainter(p.color))),Text(p.multiplier.toString()+'x',style:TextStyle(color:Color(p.color),fontWeight:FontWeight.w900,fontSize:10)),if(stake>0)Text('🪙'+stake.toString(),style:const TextStyle(color:Colors.white,fontSize:8,fontWeight:FontWeight.bold))]))));}
 @override void dispose(){timer?.cancel();spin.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Container(decoration:const BoxDecoration(gradient:RadialGradient(colors:[Color(0xFF261154),Color(0xFF0E0725)])),child:SafeArea(child:loading&&round==null?const Center(child:CircularProgressIndicator()):round==null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off,color:Color(0xFFFFD76B),size:42),const SizedBox(height:12),const Text('गेम अभी लोड नहीं हो पाया',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(notice??'इंटरनेट या लॉगिन जाँचें।',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:14),ElevatedButton(onPressed:(){setState((){loading=true;notice=null;});openRound();},child:const Text('फिर कोशिश करें'))]))):Column(children:[
  Padding(padding:const EdgeInsets.all(10),child:Row(children:[const Expanded(child:Text('✦ STAR TREASURE ✦',style:TextStyle(color:Color(0xFFFFD76B),fontWeight:FontWeight.w900))),Text('🪙 $balance',style:const TextStyle(color:Colors.white))])),
  Text(loading?'गेम तैयार हो रहा है…':'आज का राउंड #'+(round?['round_no']?.toString()??'—'),style:const TextStyle(color:Colors.white60,fontSize:10)),
  SizedBox(height:30,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(8,(i)=>Padding(padding:const EdgeInsets.all(3),child:Text(i<history.length?TreasurePlanet.byId(history[i]).emoji:'✦'))))),
  Expanded(child:LayoutBuilder(builder:(ctx,c){final side=math.min(c.maxWidth,c.maxHeight);return Center(child:SizedBox(width:side,height:side,child:Stack(alignment:Alignment.center,children:[Positioned.fill(child:CustomPaint(painter:PlanetWheelPainter(rotation:spin.value*31.4))),Container(width:widget.compact?68:86,height:widget.compact?68:86,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:const Color(0xFFFFD76B),width:2),color:const Color(0xFF1A1035)),child:Center(child:Text(spinning?'SPIN':seconds.toString(),style:const TextStyle(color:Color(0xFFFFD76B),fontSize:22,fontWeight:FontWeight.w900)))),for(var i=0;i<8;i++)planet(TreasurePlanet.all[i],i,side)])));})),
  Wrap(alignment:WrapAlignment.center,spacing:7,runSpacing:5,children:[...StarTreasureProfitEngine.chips.map((v)=>ChoiceChip(label:Text(v.toString()),selected:chip==v,onSelected:spinning||settling?null:(_)=>setState(()=>chip=v),selectedColor:const Color(0xFFFFD76B),backgroundColor:Colors.white12)),ActionChip(avatar:const Icon(Icons.edit,color:Color(0xFFFFD76B),size:15),label:Text('Custom: $chip',style:const TextStyle(color:Colors.white)),backgroundColor:const Color(0xFF4C286B),onPressed:spinning||settling?null:chooseCustomAmount)]),
  Row(children:[TextButton(onPressed:clearBets,child:const Text('Clear')),TextButton(onPressed:repeatBets,child:const Text('Repeat')),const Spacer(),Text('Bet: '+bets.values.fold<int>(0,(a,b)=>a+b).toString(),style:const TextStyle(color:Colors.white70,fontSize:10))]),
  if(notice!=null)Padding(padding:const EdgeInsets.all(4),child:Text(notice!,textAlign:TextAlign.center,style:const TextStyle(color:Color(0xFFFFE6A0),fontSize:10))),
  const Padding(padding:EdgeInsets.all(4),child:Text('सर्वर पर स्वतंत्र रैंडम नतीजा। नो-विन संभावना लागू है; एक राउंड में लाभ की गारंटी नहीं।',textAlign:TextAlign.center,style:TextStyle(color:Colors.white38,fontSize:7))),
 ])));
}

/// Rich, leaf-by-leaf plant illustration used in the eight galaxy slots.
class _TreasurePlantPainter extends CustomPainter {
 _TreasurePlantPainter(this.color); final int color;
 @override void paint(Canvas canvas,Size size){
  final base=Color(color); final cx=size.width/2; final ground=size.height*.91;
  final stem=Paint()..color=const Color(0xFF5EAD69)..strokeWidth=2.2..strokeCap=StrokeCap.round;
  canvas.drawLine(Offset(cx,ground),Offset(cx,size.height*.24),stem);
  final leafPaint=Paint()..style=PaintingStyle.fill;
  final vein=Paint()..color=Colors.white.withOpacity(.68)..strokeWidth=.8..strokeCap=StrokeCap.round;
  final specs=<List<double>>[
   [-1.05,.48,.30],[-.68,.35,.28],[-.28,.24,.31],[.25,.23,.30],[.68,.36,.28],[1.02,.49,.27],
   [-.82,.68,.23],[.82,.68,.23]
  ];
  for(var i=0;i<specs.length;i++){
   final angle=specs[i][0];final length=specs[i][1]*size.height;final width=specs[i][2]*size.width;
   final start=Offset(cx,ground-(i%3)*size.height*.045);
   final end=Offset(cx+math.sin(angle)*length,ground-math.cos(angle)*length);
   final side=Offset(-math.cos(angle)*width*.5,math.sin(angle)*width*.5);
   final path=Path()..moveTo(start.dx,start.dy)..quadraticBezierTo(start.dx+side.dx*1.1,start.dy+side.dy*1.1,end.dx,end.dy)..quadraticBezierTo(end.dx-side.dx*1.1,end.dy-side.dy*1.1,start.dx,start.dy)..close();
   leafPaint.shader=LinearGradient(colors:[Color.lerp(base,Colors.white,.48)!,base,Color.lerp(base,Colors.black,.32)!],begin:Alignment.topLeft,end:Alignment.bottomRight).createShader(Rect.fromPoints(start,end));
   canvas.drawPath(path,leafPaint);
   canvas.drawLine(start,end,vein);
   canvas.drawLine(Offset.lerp(start,end,.45)!,Offset.lerp(start,end,.45)!+side*.38,vein..color=Colors.white.withOpacity(.28));
  }
  final bud=Paint()..shader=RadialGradient(colors:[Colors.white,base,Color.lerp(base,Colors.black,.3)!]).createShader(Rect.fromCircle(center:Offset(cx,size.height*.22),radius:5));
  canvas.drawCircle(Offset(cx,size.height*.22),4.5,bud);
  final glow=Paint()..color=base.withOpacity(.12)..maskFilter=const MaskFilter.blur(BlurStyle.normal,5);
  canvas.drawCircle(Offset(cx,ground),size.width*.27,glow);
 }
 @override bool shouldRepaint(covariant _TreasurePlantPainter oldDelegate)=>oldDelegate.color!=color;
}
