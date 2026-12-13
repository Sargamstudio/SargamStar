import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'onboarding_auth_screen.dart';

class _SargamGift {
  const _SargamGift(this.code,this.name,this.emoji,this.price,{this.silver=false});
  final String code,name,emoji; final int price; final bool silver;
}
const _silverGifts=[_SargamGift('lollipop','Lollipop','🍭',10,silver:true),_SargamGift('red_rose','Red Rose','🌹',10,silver:true)];
const _goldGifts=[
 _SargamGift('starlight','Starlight','✨',5),_SargamGift('heart_beat','Heart Beat','💓',15),
 _SargamGift('love_letter','Love Letter','💌',30),_SargamGift('perfume','Perfume','🧴',50),
 _SargamGift('golden_mic','Golden Mic','🎤',99),_SargamGift('diamond_ring','Diamond Ring','💍',199),
 _SargamGift('fireworks','Fireworks','🎆',299),_SargamGift('royal_crown','Royal Crown','👑',499),
 _SargamGift('love_yacht','Love Yacht','🛥️',799),_SargamGift('sports_car','Sports Car','🏎️',999),
 _SargamGift('private_jet','Private Jet','🛩️',1500),_SargamGift('angel_wings','Angel Wings','👼',2000),
 _SargamGift('royal_castle','Royal Castle','🏰',2999),_SargamGift('dragon_throne','Dragon Throne','🐉',4999),
 _SargamGift('galaxy_planet','Galaxy Planet','🪐',7999),_SargamGift('sargam_universe','Sargam Universe','🌌',10000),
];

Future<void> showStarMakerGiftBox(BuildContext context,{required String recipientId,required String recipientName,String? roomId,String? contextType,String? contextId}) async {
 if(recipientId.isEmpty)return;
 if(Supabase.instance.client.auth.currentUser==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please sign in to send gifts.')));return;}
 await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFF18162B),
  shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
  builder:(_)=>_StarMakerGiftSheet(parentContext:context,recipientId:recipientId,recipientName:recipientName,roomId:roomId,contextType:contextType,contextId:contextId));
}
class _StarMakerGiftSheet extends StatefulWidget {
 const _StarMakerGiftSheet({required this.parentContext,required this.recipientId,required this.recipientName,this.roomId,this.contextType,this.contextId});
 final BuildContext parentContext;
 final String recipientId,recipientName; final String? roomId,contextType,contextId;
 @override State<_StarMakerGiftSheet> createState()=>_StarMakerGiftSheetState();
}
class _StarMakerGiftSheetState extends State<_StarMakerGiftSheet>{
 int tab=1,multiplier=1,gold=0,silver=0; bool loading=true,sending=false,founder=false;
 @override void initState(){super.initState();_loadWallet();}
 Future<void> _loadWallet() async{
  try{
   final c=Supabase.instance.client;final uid=c.auth.currentUser!.id;
   final rows=await Future.wait<dynamic>([c.from('wallets').select('coin_balance,silver_coin_balance').eq('user_id',uid).maybeSingle(),c.from('user_roles').select('role').eq('user_id',uid)]);
   final w=rows[0] as Map<String,dynamic>?;final roles=rows[1] as List;
   if(!mounted)return;setState(() { gold=(w?['coin_balance'] as num?)?.toInt()??0; silver=(w?['silver_coin_balance'] as num?)?.toInt()??0; founder=roles.any((r)=>['admin','founder'].contains(r['role'])); loading=false; });
   UserSession.instance.userCoins=gold;UserSession.instance.silverCoins=silver;UserSession.instance.notifyListeners();
  }catch(_){if(mounted)setState(()=>loading=false);}
 }
 Future<void> _send(_SargamGift g) async{
  if(sending)return;final total=g.price*multiplier;
  if(!founder&&(g.silver?silver:gold)<total){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(g.silver?'Not enough Silver Coins. Balance: $silver.':'Not enough Gold Coins. Balance: $gold.')));return;}
  setState(()=>sending=true);
  try{
   final response=await Supabase.instance.client.functions.invoke('send-virtual-gift',body:{'room_id':widget.roomId,'recipient_id':widget.recipientId,'gift_code':g.code,'quantity':multiplier,'context_type':widget.contextType,'context_id':widget.contextId});
   if(response.status!=200){final d=response.data;throw StateError(d is Map?(d['error']?.toString()??'Gift could not be sent.'):'Gift could not be sent.');}
   final result=Map<String,dynamic>.from(response.data as Map);
   final ng=(result['remaining_coins'] as num?)?.toInt();final ns=(result['remaining_silver_coins'] as num?)?.toInt();
   if(ng!=null)gold=ng;if(ns!=null)silver=ns;
   UserSession.instance.userCoins=gold;UserSession.instance.silverCoins=silver;UserSession.instance.notifyListeners();
   final stars=(result['gift_star_value'] as num?)?.toInt()??total;
   if(!mounted)return;final messenger=ScaffoldMessenger.of(widget.parentContext);final parentContext=widget.parentContext;Navigator.pop(context);
   messenger.showSnackBar(SnackBar(content:Text('Gift sent to ${widget.recipientName} · +$stars Stars')));
   if(result['luxury_animation']==true&&parentContext.mounted){await showDialog<void>(context:parentContext,builder:(c)=>Dialog(backgroundColor:const Color(0xFF211638),child:Padding(padding:const EdgeInsets.all(26),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('✨🌌',style:TextStyle(fontSize:54)),Text('${g.emoji} ${g.name}',style:const TextStyle(color:Color(0xFFFFD36B),fontSize:22,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text('×$multiplier · +$stars Stars',style:const TextStyle(color:Colors.white)),const SizedBox(height:12),const Text('Luxury gift animation',style:TextStyle(color:Colors.white70))]))));}
  }catch(e){if(widget.parentContext.mounted)ScaffoldMessenger.of(widget.parentContext).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('StateError: ',''))));}
  finally{if(mounted)setState(()=>sending=false);}
 }
 @override Widget build(BuildContext context){
  final gifts=tab==0?_silverGifts:_goldGifts;
  return SafeArea(child:SizedBox(height:MediaQuery.of(context).size.height*.62,child:Padding(padding:const EdgeInsets.fromLTRB(14,12,14,10),child:Column(children:[
   Container(width:42,height:4,decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(5))),const SizedBox(height:10),
   Row(children:[const Icon(Icons.card_giftcard,color:Color(0xFFFF5C91)),const SizedBox(width:8),const Expanded(child:Text('Send a Gift',style:TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w900))),Text(widget.recipientName,style:const TextStyle(color:Colors.white70,fontSize:11))]),
   const SizedBox(height:10),Row(children:[Expanded(child:_balance('🟡 Gold',gold)),const SizedBox(width:8),Expanded(child:_balance('⚪ Silver',silver))]),
   const SizedBox(height:10),Row(children:[_tabButton('Silver',0),const SizedBox(width:8),_tabButton('Gold',1),const Spacer(),if(founder)const Text('FOUNDER · FREE',style:TextStyle(color:Color(0xFFFFD36B),fontSize:9,fontWeight:FontWeight.w900))]),
   const SizedBox(height:8),Row(children:[const Text('Quantity',style:TextStyle(color:Colors.white70,fontSize:11)),const Spacer(),for(final n in [1,10,66,99])Padding(padding:const EdgeInsets.only(left:5),child:ChoiceChip(label:Text('x$n',style:const TextStyle(fontSize:10)),selected:multiplier==n,onSelected:(_)=>setState(()=>multiplier=n),selectedColor:const Color(0xFF8B3D91),backgroundColor:const Color(0xFF28253D),labelStyle:TextStyle(color:multiplier==n?Colors.white:Colors.white70),visualDensity:VisualDensity.compact))]),
   const SizedBox(height:6),Expanded(child:loading?const Center(child:CircularProgressIndicator(color:Color(0xFFFF5C91))):GridView.builder(itemCount:gifts.length,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:4,mainAxisSpacing:8,crossAxisSpacing:8,childAspectRatio:.88),itemBuilder:(c,i){
    final g=gifts[i];final price=g.price*multiplier;final enough=founder||(g.silver?silver:gold)>=price;
    return InkWell(onTap:sending?null:()=>_send(g),borderRadius:BorderRadius.circular(13),child:Container(decoration:BoxDecoration(color:const Color(0xFF242139),borderRadius:BorderRadius.circular(13),border:Border.all(color:enough?Colors.white12:Colors.redAccent.withOpacity(.5))),padding:const EdgeInsets.all(5),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(g.emoji,style:const TextStyle(fontSize:29)),const SizedBox(height:3),Text(g.name,textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w800)),const SizedBox(height:3),Text('$price ${g.silver?'Silver':'Gold'}',style:TextStyle(color:enough?const Color(0xFFFFD36B):Colors.redAccent,fontSize:9,fontWeight:FontWeight.w900))])));
   })),
   if(sending)const LinearProgressIndicator(color:Color(0xFFFF5C91),backgroundColor:Colors.white12),
  ])))));
 }
 Widget _balance(String title,int value)=>Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),decoration:BoxDecoration(color:const Color(0xFF242139),borderRadius:BorderRadius.circular(10)),child:Row(children:[Text(title,style:const TextStyle(color:Colors.white70,fontSize:10)),const Spacer(),Text(value.toString(),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:12))]));
 Widget _tabButton(String title,int v)=>InkWell(onTap:()=>setState(()=>tab=v),child:Container(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),decoration:BoxDecoration(color:tab==v?const Color(0xFF8B3D91):const Color(0xFF242139),borderRadius:BorderRadius.circular(18)),child:Text(title,style:TextStyle(color:tab==v?Colors.white:Colors.white60,fontWeight:FontWeight.w800,fontSize:11))));
}
