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
 Future<void> openRound() async {try{final r=await service.getRound();final b=await service.loadBalance();if(!mounted)return;setState((){round=r;balance=b;seconds=remaining;loading=false;spinning=false;settling=false;winner=null;bets.clear();});}catch(e){if(mounted)setState((){notice=e.toString();loading=false;});}}
 void tick(){if(!mounted||round==null||loading||settling)return;final n=remaining;if(n!=seconds)setState(()=>seconds=n);if(n==0&&!spinning)spinRound();}
 Future<void> spinRound() async {if(spinning||settling||round==null)return;setState(()=>spinning=true);await spin.forward(from:0);if(!mounted)return;setState(()=>settling=true);try{final result=await service.settle(round!['round_id'].toString());winner=result['winning_planet']?.toString();previous=Map<String,int>.from(bets);final b=await service.loadBalance();final win=winner==null?0:StarTreasureProfitEngine.payout(bets[winner]??0,winner!);if(!mounted)return;setState((){balance=b;notice=win>0?'बधाई हो! आपको $win Gold Coins मिले।':winner==null?'इस राउंड में कोई जीत नहीं।':'अगली बार किस्मत आज़माएँ!';if(winner!=null){history.insert(0,winner!);if(history.length>8)history.removeLast();}});SargamAppState.instance.updateProfile(gold:b);await Future.delayed(const Duration(seconds:3));if(mounted)await openRound();}catch(e){if(mounted)setState((){notice=e.toString();round=null;loading=false;});}}
 Future<void> clearBets() async {if(round==null||spinning||settling)return;try{final b=await service.clearBets(round!['round_id'].toString());if(!mounted)return;setState((){balance=b;bets.clear();notice='इस राउंड के सभी बेट वापस कर दिए गए।';});SargamAppState.instance.updateProfile(gold:b);}catch(e){if(mounted)setState(()=>notice=e.toString());}}
 Future<void> repeatBets() async {if(previous.isEmpty||spinning||settling||seconds<=0)return;for(final entry in previous.entries){var left=entry.value;for(final c in [100,50,10,5,1]){while(left>=c&&balance>=c){final b=await service.placeBet(entry.key,c,widget.roomId);if(!mounted)return;setState((){balance=b;bets[entry.key]=(bets[entry.key]??0)+c;});left-=c;}}}if(mounted)SargamAppState.instance.updateProfile(gold:balance);}
 Future<void> bet(TreasurePlanet p) async {if(loading||spinning||settling||seconds<=0)return;if(balance<chip){setState(()=>notice='पर्याप्त Gold Coins नहीं हैं।');return;}try{final b=await service.placeBet(p.id,chip,widget.roomId);if(!mounted)return;setState((){balance=b;bets[p.id]=(bets[p.id]??0)+chip;notice=chip.toString()+' Coins '+p.name+' ग्रह पर लगाए गए।';});SargamAppState.instance.updateProfile(gold:b);}catch(e){if(mounted)setState(()=>notice=e.toString());}}
 Widget planet(TreasurePlanet p,int i,double side){final a=-math.pi/2+i*math.pi/4;final r=side*.36;final stake=bets[p.id]??0;return Positioned(left:side/2+math.cos(a)*r-31,top:side/2+math.sin(a)*r-31,child:GestureDetector(onTap:()=>bet(p),child:Container(width:62,height:62,decoration:BoxDecoration(shape:BoxShape.circle,color:Color(p.color).withOpacity(.2),border:Border.all(color:winner==p.id?const Color(0xFFFFE58A):Color(p.color),width:2),boxShadow:[BoxShadow(color:Color(p.color).withOpacity(.4),blurRadius:12)]),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(p.emoji),Text(p.multiplier.toString()+'x',style:TextStyle(color:Color(p.color),fontWeight:FontWeight.w900,fontSize:10)),if(stake>0)Text('🪙'+stake.toString(),style:const TextStyle(color:Colors.white,fontSize:8))]))));}
 @override void dispose(){timer?.cancel();spin.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Container(decoration:const BoxDecoration(gradient:RadialGradient(colors:[Color(0xFF261154),Color(0xFF0E0725)])),child:SafeArea(child:loading&&round==null?const Center(child:CircularProgressIndicator()):round==null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off,color:Color(0xFFFFD76B),size:42),const SizedBox(height:12),const Text('गेम अभी लोड नहीं हो पाया',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(notice??'इंटरनेट या लॉगिन जाँचें।',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:14),ElevatedButton(onPressed:(){setState((){loading=true;notice=null;});openRound();},child:const Text('फिर कोशिश करें'))]))):Column(children:[
  Padding(padding:const EdgeInsets.all(10),child:Row(children:[const Expanded(child:Text('✦ STAR TREASURE ✦',style:TextStyle(color:Color(0xFFFFD76B),fontWeight:FontWeight.w900))),Text('🪙 $balance',style:const TextStyle(color:Colors.white))])),
  Text(loading?'गेम तैयार हो रहा है…':'आज का राउंड #'+(round?['round_no']?.toString()??'—'),style:const TextStyle(color:Colors.white60,fontSize:10)),
  SizedBox(height:30,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(8,(i)=>Padding(padding:const EdgeInsets.all(3),child:Text(i<history.length?TreasurePlanet.byId(history[i]).emoji:'✦'))))),
  Expanded(child:LayoutBuilder(builder:(ctx,c){final side=math.min(c.maxWidth,c.maxHeight);return Center(child:SizedBox(width:side,height:side,child:Stack(alignment:Alignment.center,children:[Positioned.fill(child:CustomPaint(painter:PlanetWheelPainter(rotation:spin.value*31.4))),Container(width:widget.compact?68:86,height:widget.compact?68:86,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:const Color(0xFFFFD76B),width:2),color:const Color(0xFF1A1035)),child:Center(child:Text(spinning?'SPIN':seconds.toString(),style:const TextStyle(color:Color(0xFFFFD76B),fontSize:22,fontWeight:FontWeight.w900)))),for(var i=0;i<8;i++)planet(TreasurePlanet.all[i],i,side)])));})),
  Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:StarTreasureProfitEngine.chips.map((v)=>ChoiceChip(label:Text(v.toString()),selected:chip==v,onSelected:spinning?null:(_)=>setState(()=>chip=v),selectedColor:const Color(0xFFFFD76B),backgroundColor:Colors.white12)).toList()),
  Row(children:[TextButton(onPressed:clearBets,child:const Text('Clear')),TextButton(onPressed:repeatBets,child:const Text('Repeat')),const Spacer(),Text('Bet: '+bets.values.fold<int>(0,(a,b)=>a+b).toString(),style:const TextStyle(color:Colors.white70,fontSize:10))]),
  if(notice!=null)Padding(padding:const EdgeInsets.all(4),child:Text(notice!,textAlign:TextAlign.center,style:const TextStyle(color:Color(0xFFFFE6A0),fontSize:10))),
  const Padding(padding:EdgeInsets.all(4),child:Text('सर्वर पर स्वतंत्र रैंडम नतीजा। नो-विन संभावना लागू है; एक राउंड में लाभ की गारंटी नहीं।',textAlign:TextAlign.center,style:TextStyle(color:Colors.white38,fontSize:7))),
 ])));
}
