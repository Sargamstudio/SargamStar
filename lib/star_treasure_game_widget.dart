import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_state.dart';
import 'star_treasure_3d_wheel.dart';
import 'realistic_3d_planet_widget.dart';
import 'star_treasure_profit_engine.dart';
import 'star_treasure_spin_controller.dart';
import 'center_winner_planet_reveal.dart';
import 'high_bettors_strip_widget.dart';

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
 late final StarTreasureService service; late final StarTreasureSpinController spin; Timer? timer;
 Map<String,dynamic>? round; final Map<String,int> bets={}; Map<String,int> previous={}; final List<String> history=[];
 int balance=0,chip=10,seconds=15; bool loading=true,spinning=false,settling=false,revealVisible=false; int wonCoins=0; String? notice,winner;
 @override void initState(){super.initState();round={'round_no':'—','closes_at':DateTime.now().toUtc().add(const Duration(seconds:15)).toIso8601String()};service=StarTreasureService(Supabase.instance.client);spin=StarTreasureSpinController(vsync:this);spin.animation.addListener((){if(mounted)setState((){});});openRound();timer=Timer.periodic(const Duration(milliseconds:250),(_)=>tick());}
 int get remaining {final d=DateTime.tryParse(round?['closes_at']?.toString()??'');return d==null?15:d.difference(DateTime.now().toUtc()).inSeconds.clamp(0,15).toInt();}
 Future<void> openRound() async {try{final values=await Future.wait<Object?>([service.getRound().timeout(const Duration(seconds:6)),service.loadBalance().timeout(const Duration(seconds:6))]).timeout(const Duration(seconds:7));final r=Map<String,dynamic>.from(values[0] as Map);final b=values[1] as int;if(!mounted)return;setState((){round=r;balance=b;seconds=remaining;loading=false;spinning=false;settling=false;winner=null;bets.clear();notice=null;});}catch(e){if(mounted)setState((){round=null;notice='गेम सर्वर से जवाब नहीं मिला। इंटरनेट जाँचकर फिर कोशिश करें।';loading=false;spinning=false;settling=false;});}}
 void tick(){if(!mounted||round==null||loading||settling||revealVisible)return;final n=remaining;if(n!=seconds)setState(()=>seconds=n);if(n==0&&!spinning)spinRound();}
 Future<void> spinRound() async {
  if(spinning||settling||revealVisible||round==null)return;
  setState(()=>settling=true);
  try {
   // Settle on the trusted server before animating; its result and wallet credit
   // are authoritative and cannot be changed by the client animation.
   final result=await service.settle(round!['round_id'].toString());
   winner=result['winning_planet']?.toString();
   final index=winner==null?0:math.max(0,TreasurePlanet.all.indexWhere((p)=>p.id==winner)).toInt();
   previous=Map<String,int>.from(bets);
   final b=await service.loadBalance();
   wonCoins=winner==null?0:StarTreasureProfitEngine.payout(bets[winner]??0,winner!);
   if(!mounted)return;
   setState((){balance=b;spinning=true;settling=false;});
   await spin.play(index);
   if(!mounted)return;
   setState((){
    spinning=false;settling=true;revealVisible=winner!=null;
    notice=wonCoins>0?'बधाई हो! आपको $wonCoins Gold Coins मिले।':winner==null?'इस राउंड में कोई जीत नहीं।':'अगली बार किस्मत आज़माएँ!';
    if(winner!=null){history.insert(0,winner!);if(history.length>8)history.removeLast();}
   });
   SargamAppState.instance.updateProfile(gold:b);
   await Future.delayed(const Duration(milliseconds:3500));
   if(!mounted)return;
   setState(() { revealVisible = false; settling = true; });
   await Future.delayed(const Duration(milliseconds:450));
   if(mounted)await openRound();
  } catch(e) {if(mounted)setState((){notice=e.toString();round=null;loading=false;spinning=false;settling=false;});}
 }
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
 Widget planet(TreasurePlanet p,int i,double side){
  // Planet centers orbit clockwise; the planet artwork and multiplier pill stay upright.
  final a=-math.pi/2+i*math.pi/4+spin.rotationRadians;
  final r=side*.355;final stake=bets[p.id]??0;
  return Positioned(
   left:side/2+math.cos(a)*r-50,
   top:side/2+math.sin(a)*r-48,
   child:AnimatedOpacity(
    duration:const Duration(milliseconds:180),
    opacity:revealVisible&&winner==p.id?0:1,
    child:GestureDetector(
     behavior:HitTestBehavior.opaque,
     onTap:()=>bet(p),
     child:SizedBox(
      width:100,height:98,
      child:Center(child:RealisticPlanetWidget(
       planet:p,size:p.multiplier>=25?66:58,
       selected:winner==p.id,stake:stake,
      )),
     ),
    ),
   ),
  );
 }
 @override void dispose(){timer?.cancel();spin.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Container(decoration:const BoxDecoration(gradient:RadialGradient(colors:[Color(0xFF261154),Color(0xFF0E0725)])),child:SafeArea(child:loading&&round==null?const Center(child:CircularProgressIndicator()):round==null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off,color:Color(0xFFFFD76B),size:42),const SizedBox(height:12),const Text('गेम अभी लोड नहीं हो पाया',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(notice??'इंटरनेट या लॉगिन जाँचें।',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:14),ElevatedButton(onPressed:(){setState((){loading=true;notice=null;});openRound();},child:const Text('फिर कोशिश करें'))]))):Column(children:[
  Padding(
   padding:const EdgeInsets.fromLTRB(12,8,12,4),
   child:Row(children:[
    const CustomPaint(size:Size(30,30),painter:_TreasureEmblemPainter()),
    const SizedBox(width:7),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('STAR TREASURE',style:TextStyle(color:Color(0xFFFFD76B),fontWeight:FontWeight.w900,fontSize:14,letterSpacing:.8)),
     Text(loading?'Preparing round…':'Today • Round #'+(round?['round_no']?.toString()??'—'),style:const TextStyle(color:Colors.white60,fontSize:9)),
    ])),
    const Icon(Icons.monetization_on_rounded,color:Color(0xFFFFD76B),size:17),
    const SizedBox(width:4),
    Text('$balance',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:13)),
   ]),
  ),
  if(round?['round_id']!=null) Padding(
   padding:const EdgeInsets.fromLTRB(10,0,10,3),
   child:HighBettorsStripWidget(
    key:ValueKey('treasure-strip-${round!['round_id']}'),
    client:Supabase.instance.client,
    roundId:round!['round_id'].toString(),
   ),
  ),
  Expanded(child:LayoutBuilder(builder:(ctx,c){final side=math.min(c.maxWidth,c.maxHeight);return Center(child:SizedBox(width:side,height:side,child:Stack(alignment:Alignment.center,children:[Positioned.fill(child:CustomPaint(painter:StarTreasure3dWheelPainter(rotation:spin.rotationRadians,progress:spinning?spin.animation.value:0))),AnimatedOpacity(opacity:(seconds==0||settling||spinning||revealVisible)?0:1,duration:const Duration(milliseconds:140),child:Container(width:widget.compact?68:86,height:widget.compact?68:86,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:const Color(0xFFFFD76B),width:2),color:const Color(0xFF1A1035)),child:Center(child:Text(seconds.toString(),style:const TextStyle(color:Color(0xFFFFD76B),fontSize:22,fontWeight:FontWeight.w900))))),for(var i=0;i<8;i++)planet(TreasurePlanet.all[i],i,side),if(winner!=null) CenterWinnerPlanetReveal(
 planet:TreasurePlanet.byId(winner!),
 multiplier:TreasurePlanet.byId(winner!).multiplier,
 wonCoins:wonCoins,visible:revealVisible,
 orbitOffset:Offset(
  math.cos(-math.pi/2+TreasurePlanet.all.indexWhere((p)=>p.id==winner!)*math.pi/4)*side*.355,
  math.sin(-math.pi/2+TreasurePlanet.all.indexWhere((p)=>p.id==winner!)*math.pi/4)*side*.355,
 ),
)])));})),
  Wrap(alignment:WrapAlignment.center,spacing:7,runSpacing:5,children:[...StarTreasureProfitEngine.chips.map((v)=>ChoiceChip(label:Text(v.toString()),selected:chip==v,onSelected:spinning||settling?null:(_)=>setState(()=>chip=v),selectedColor:const Color(0xFFFFD76B),backgroundColor:Colors.white12)),ActionChip(avatar:const Icon(Icons.edit,color:Color(0xFFFFD76B),size:15),label:Text('Custom: $chip',style:const TextStyle(color:Colors.white)),backgroundColor:const Color(0xFF4C286B),onPressed:spinning||settling?null:chooseCustomAmount)]),
  Row(children:[TextButton(onPressed:clearBets,child:const Text('Clear')),TextButton(onPressed:repeatBets,child:const Text('Repeat')),const Spacer(),Text('Bet: '+bets.values.fold<int>(0,(a,b)=>a+b).toString(),style:const TextStyle(color:Colors.white70,fontSize:10))]),
  if(notice!=null)Padding(padding:const EdgeInsets.all(4),child:Text(notice!,textAlign:TextAlign.center,style:const TextStyle(color:Color(0xFFFFE6A0),fontSize:10))),
  const Padding(padding:EdgeInsets.all(4),child:Text('Published odds: 5x 16% each • 10x 8% • 15x 5.33% • 25x 3.2% • 50x 1.6% • No win 17.87%. Approx. 80% theoretical return; no guaranteed profit per round.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white38,fontSize:7))),
 ])));
}



class _TreasureEmblemPainter extends CustomPainter {
  const _TreasureEmblemPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final radius = i.isEven ? size.width * .48 : size.width * .22;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0) {
        outer.moveTo(point.dx, point.dy);
      } else {
        outer.lineTo(point.dx, point.dy);
      }
    }
    outer.close();
    canvas.drawShadow(outer, const Color(0xFFFFA33D), 5, true);
    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF5B5), Color(0xFFFFC247), Color(0xFFFF72B7), Color(0xFF9C3D9E)],
        ).createShader(Offset.zero & size),
    );
    final gem = Path()
      ..moveTo(center.dx, size.height * .19)
      ..lineTo(size.width * .78, center.dy)
      ..lineTo(center.dx, size.height * .82)
      ..lineTo(size.width * .22, center.dy)
      ..close();
    canvas.drawPath(gem, Paint()..color = const Color(0xFFFFF2B0));
    final facet = Paint()
      ..color = const Color(0xFFFF8DCE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    canvas.drawLine(Offset(center.dx, size.height * .19), Offset(center.dx, size.height * .82), facet);
    canvas.drawLine(Offset(size.width * .22, center.dy), Offset(size.width * .78, center.dy), facet);
    canvas.drawCircle(Offset(size.width * .34, size.height * .25), 1.1, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _TreasureEmblemPainter oldDelegate) => false;
}
