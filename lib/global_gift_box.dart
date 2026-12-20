import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'onboarding_auth_screen.dart';

class _SargamGift {
  const _SargamGift(this.code,this.name,this.emoji,this.price,{this.silver=false,this.category='Popular'});
  final String code,name,emoji,category;
  final int price;
  final bool silver;
}
const _catalog=< _SargamGift>[
 _SargamGift('red_rose','Red Rose','🌹',1,category:'Hot'),
 _SargamGift('heart','Heart','💗',2,category:'Hot'),
 _SargamGift('golden_mic','Golden Mic','🎤',5,category:'Hot'),
 _SargamGift('lollipop','Lollipop','🍭',10,category:'Hot'),
 _SargamGift('teddy_bear','Cute Teddy','🧸',50,category:'Classic'),
 _SargamGift('rose_bouquet','Rose Bouquet','💐',99,category:'Classic'),
 _SargamGift('love_perfume','Love Perfume','🧴',199,category:'Classic'),
 _SargamGift('sports_car','Sports Car','🏎️',500,category:'Luxury'),
 _SargamGift('love_yacht','Luxury Yacht','🛥️',1000,category:'Luxury'),
 _SargamGift('love_ferris_wheel','Love Ferris Wheel','🎡',2000,category:'Luxury'),
 _SargamGift('royal_castle','Royal Castle','🏰',5000,category:'Lucky'),
 _SargamGift('golden_dragon','Golden Dragon','🐉',8000,category:'Lucky'),
 _SargamGift('galaxy_phoenix','Galaxy Phoenix','🦅',10000,category:'Lucky'),
];
const _giftTabs=['Hot','Classic','Luxury','Lucky','Baggage'];
const _golden=Color(0xFFFFD36B),_pink=Color(0xFFFF5C91);

Future<void> showStarMakerGiftBox(BuildContext context,{
 required String recipientId,required String recipientName,
 List<String>? recipientIds,List<String>? recipientNames,
 String? roomId,String? contextType,String? contextId,String roomMode='solo',
 List<Map<String,dynamic>> availableRecipients=const [],
}) async {
 final ids=recipientIds?.where((e)=>e.isNotEmpty).toSet().toList()??[recipientId];
 if(ids.isEmpty)return;
 if(Supabase.instance.client.auth.currentUser==null){
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please sign in to send gifts.')));return;
 }
 await showModalBottomSheet<void>(context:context,isScrollControlled:true,barrierColor:const Color(0x66000000),backgroundColor:const Color(0xEB1A1625),
  shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
  builder:(_)=>_StarMakerGiftSheet(parentContext:context,recipientIds:ids,
   recipientNames:recipientNames??[recipientName],roomId:roomId,contextType:contextType,contextId:contextId,roomMode:roomMode,availableRecipients:availableRecipients));
}

class _StarMakerGiftSheet extends StatefulWidget {
 const _StarMakerGiftSheet({required this.parentContext,required this.recipientIds,required this.recipientNames,
  this.roomId,this.contextType,this.contextId,required this.roomMode,required this.availableRecipients});
 final BuildContext parentContext;
 final List<String> recipientIds,recipientNames;
 final String? roomId,contextType,contextId;
 final String roomMode;
 final List<Map<String,dynamic>> availableRecipients;
 @override State<_StarMakerGiftSheet> createState()=>_StarMakerGiftSheetState();
}
class _StarMakerGiftSheetState extends State<_StarMakerGiftSheet>{
 int tab=0,quantity=1,gold=0,silver=0,page=0,combo=0;
 bool loading=true,sending=false,founder=false;
 Map<String,int> baggage={};
 String? selectedCode;
 final Set<String> selectedRecipientIds = <String>{};
 DateTime? lastSent;
 String? lastGiftCode;
 Timer? comboTimer;
 final PageController pageController=PageController();
 @override void initState(){super.initState(); selectedRecipientIds.addAll(widget.recipientIds); _loadWallet();}
 @override void dispose(){comboTimer?.cancel();pageController.dispose();super.dispose();}
 Future<void> _loadWallet() async{
  try{
   final c=Supabase.instance.client;
   // Refresh the signed-in JWT so newly granted trusted app_metadata is visible
   // to the gift UI immediately; do not rely on a stale cached session.
   try { await c.auth.refreshSession(); } catch (_) {}
   final user=c.auth.currentUser;
   if(user==null) throw StateError('Please sign in again.');
   final uid=user.id;
   final rows=await Future.wait<dynamic>([
    c.from('wallets').select('coin_balance,silver_coin_balance').eq('user_id',uid).maybeSingle(),
    c.from('user_gift_baggage').select('gift_code,item_count').eq('user_id',uid),
   ]);
   final w=rows[0] as Map<String,dynamic>?;final bag=rows[1] as List;
   if(!mounted)return;
   setState((){
    gold=(w?['coin_balance'] as num?)?.toInt()??0;
    silver=(w?['silver_coin_balance'] as num?)?.toInt()??0;
    founder=c.auth.currentUser?.appMetadata['isAppDeveloper'] == true || c.auth.currentUser?.appMetadata['isAppDeveloper']?.toString().toLowerCase() == 'true' || c.auth.currentUser?.appMetadata['isFounder'] == true || c.auth.currentUser?.appMetadata['isFounder']?.toString().toLowerCase() == 'true';
    baggage={for(final row in bag) row['gift_code'].toString():(row['item_count'] as num).toInt()};
    loading=false;
   });
   UserSession.instance.updateWalletBalances(goldCoins:gold,silverCoinBalance:silver);
  }catch(_){if(mounted)setState(()=>loading=false);}
 }
 List<_SargamGift> get _visibleGifts{
  if(tab==4)return _catalog.where((g)=>(baggage[g.code]??0)>0).toList();
  if(tab==0)return _catalog;
  return _catalog.where((g)=>g.category==_giftTabs[tab]).toList();
 }
 Future<void> _send(_SargamGift g) async{
  if(sending)return;
  final fromBag=tab==4;
  final recipients=_selectedRecipientIds;
  if(recipients.isEmpty){_notice('Select at least one recipient.');return;}
  final total=g.price*quantity*recipients.length;
  if(fromBag&&(baggage[g.code]??0)<quantity*recipients.length){
   _notice('Not enough items in Baggage.');return;
  }
  if(!fromBag&&!founder&&(g.silver?silver:gold)<total){
   _notice(g.silver?'Not enough Silver Coins.':'Not enough Gold Coins.');return;
  }
  setState(()=>sending=true);
  try{
   final response=await Supabase.instance.client.functions.invoke('send-virtual-gift',body:{
    'room_id':widget.roomId,'recipient_ids':recipients,'recipient_id':recipients.first,
    'gift_code':g.code,'quantity':quantity,'context_type':widget.contextType,'context_id':widget.contextId,
    'source':fromBag?'baggage':'wallet',
   });
   if(response.status!=200){final d=response.data;throw StateError(d is Map?(d['error']?.toString()??'Gift could not be sent.'):'Gift could not be sent.');}
   final result=Map<String,dynamic>.from(response.data as Map);
   final results=(result['results'] as List?)?.whereType<Map>().toList()??[];
   final lastResult=results.isNotEmpty ? Map<String,dynamic>.from(results.last)
      : (result.containsKey('remaining_coins') ? result : <String,dynamic>{});
   if(lastResult.isNotEmpty){
    final last=lastResult;
    gold=(last['remaining_coins'] as num?)?.toInt()??gold;
    silver=(last['remaining_silver_coins'] as num?)?.toInt()??silver;
    final now=DateTime.now();
    if(lastGiftCode==g.code&&lastSent!=null&&now.difference(lastSent!)<const Duration(seconds:3))combo++;
    else combo=1;
    lastGiftCode=g.code;
    lastSent=now;
    comboTimer?.cancel();comboTimer=Timer(const Duration(seconds:3),(){if(mounted)setState(()=>combo=0);});
    if(fromBag)baggage[g.code]=(baggage[g.code]??0)-quantity*recipients.length;
    UserSession.instance.updateWalletBalances(goldCoins:gold,silverCoinBalance:silver);
   }
   if(widget.contextType=='reel' && widget.contextId!=null){
    await Supabase.instance.client.rpc('increment_reel_gift_coins',params:{'p_reel_id':widget.contextId,'p_coins':g.price*quantity*recipients.length});
   }
   if(!mounted)return;
   setState(()=>selectedCode=g.code);
   final names=_selectedRecipientNames.join(', ');
   ScaffoldMessenger.of(widget.parentContext).showSnackBar(SnackBar(
    content:Text('${g.name} ×$quantity sent to $names'),
    duration:const Duration(seconds:2)));
   // Close the gift panel after a successful send so the room remains visible.
   if (mounted) Navigator.of(context).pop();
  }catch(e){
   if(widget.parentContext.mounted)ScaffoldMessenger.of(widget.parentContext).showSnackBar(
    SnackBar(content:Text(e.toString().replaceFirst('StateError: ',''))));
  }finally{if(mounted)setState(()=>sending=false);}
 }
 void _notice(String message){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
 @override Widget build(BuildContext context){
  final gifts=_visibleGifts;
  final pages=(gifts.length/8).ceil().clamp(1,99).toInt();
  return SafeArea(child:SizedBox(height:(MediaQuery.of(context).size.height*.64).clamp(430.0,650.0).toDouble(),
   child:Padding(padding:const EdgeInsets.fromLTRB(13,10,13,10),child:Column(children:[
    Container(width:42,height:4,decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(5))),
    const SizedBox(height:5),
    Row(children:[
     const Icon(Icons.card_giftcard,color:_pink),const SizedBox(width:8),
     const Expanded(child:Text('Gift Box',style:TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w900))),
     Flexible(child:Text(_selectedRecipientNames.length==1?_selectedRecipientNames.first:'${_selectedRecipientNames.length} recipients',
      maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:10))),
    ]),
    if(widget.roomMode=='multi' && widget.availableRecipients.isNotEmpty)
     SizedBox(height:36,child:ListView(scrollDirection:Axis.horizontal,children:[
      Padding(padding:const EdgeInsets.only(right:5),child:ChoiceChip(label:const Text('All',style:TextStyle(fontSize:9)),
       selected:selectedRecipientIds.length==widget.availableRecipients.length,
       onSelected:(v)=>setState(() {selectedRecipientIds.clear();if(v)selectedRecipientIds.addAll(widget.availableRecipients.map((r)=>r['user_id'].toString()));}),
       selectedColor:const Color(0xFF8B3D91),backgroundColor:const Color(0xFF292035),labelStyle:const TextStyle(color:Colors.white))),
      for(final r in widget.availableRecipients)
       Padding(padding:const EdgeInsets.only(right:5),child:ChoiceChip(
        avatar:CircleAvatar(radius:9,backgroundImage:(r['avatar_url'] as String?)?.isNotEmpty==true?NetworkImage(r['avatar_url'] as String):null,
         child:(r['avatar_url'] as String?)?.isNotEmpty==true?null:const Icon(Icons.person,size:12)),
        label:Text((r['seat_number'] as num?)?.toInt()==0?'Host':'Seat ${r['seat_number']}',style:const TextStyle(fontSize:9)),
        selected:selectedRecipientIds.contains(r['user_id'].toString()),
        onSelected:(v)=>setState(() {if(v)selectedRecipientIds.add(r['user_id'].toString());else selectedRecipientIds.remove(r['user_id'].toString());}),
        selectedColor:const Color(0xFF8B3D91),backgroundColor:const Color(0xFF292035),labelStyle:const TextStyle(color:Colors.white))),
     ])),
    const SizedBox(height:4),
    SizedBox(height:38,child:Row(children:[
     for(var i=0;i<_giftTabs.length;i++)Expanded(child:InkWell(
      onTap:(){setState((){tab=i;page=0;selectedCode=null;});if(pageController.hasClients)pageController.jumpToPage(0);},
      child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
       Text(_giftTabs[i],style:TextStyle(color:tab==i?const Color(0xFFFFD700):Colors.white60,fontSize:11,fontWeight:FontWeight.w800)),
       const SizedBox(height:7),
       Container(height:2,width:34,decoration:BoxDecoration(color:tab==i?const Color(0xFFFFD700):Colors.transparent,borderRadius:BorderRadius.circular(2))),
      ]),
     )),
    ])),
    const SizedBox(height:8),
    Expanded(child:loading?const Center(child:CircularProgressIndicator(color:_pink)):
     PageView.builder(
      controller:pageController,
      itemCount:pages,
      onPageChanged:(next)=>setState(()=>page=next),
      itemBuilder:(pageContext,pageIndex){
       final pageGifts=gifts.skip(pageIndex*8).take(8).toList();
       return GridView.builder(
        physics:const NeverScrollableScrollPhysics(),
        itemCount:pageGifts.length,
        gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(
         crossAxisCount:4,mainAxisSpacing:8,crossAxisSpacing:8,childAspectRatio:.88),
        itemBuilder:(c,i){
         final g=pageGifts[i];final active=selectedCode==g.code;final price=g.price*quantity;
         return InkWell(onTap:()=>setState(()=>selectedCode=g.code),borderRadius:BorderRadius.circular(13),
          child:Container(decoration:BoxDecoration(color:const Color(0xFF242139),borderRadius:BorderRadius.circular(13),
           border:Border.all(color:active?const Color(0xFFFFD700):Colors.white12,width:active?2:1),boxShadow:active?[BoxShadow(color:const Color(0x99FFD700),blurRadius:14,spreadRadius:1)]:const []),
           padding:const EdgeInsets.all(5),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
            Text(g.emoji,style:const TextStyle(fontSize:22)),const SizedBox(height:3),
            Text(g.name,textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis,
             style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w800)),
            const SizedBox(height:3),
            Text(tab==4?'×${baggage[g.code]??0}':(founder?'FREE':'$price ${g.silver?'Silver':'Gold'}'),
             style:const TextStyle(color:_golden,fontSize:9,fontWeight:FontWeight.w900)),
           ])));
        });
      })),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:[
     for(var i=0;i<pages;i++)Container(width:6,height:6,margin:const EdgeInsets.symmetric(horizontal:3,vertical:5),
      decoration:BoxDecoration(shape:BoxShape.circle,color:page==i?_pink:Colors.white24)),
    ]),
    Row(children:[
     Flexible(child:Text('🟡$gold  ⚪$silver',style:const TextStyle(color:Colors.white70,fontSize:9,fontWeight:FontWeight.w800))),
     const SizedBox(width:5),
     const Text('Qty',style:TextStyle(color:Colors.white70,fontSize:9)),
     const SizedBox(width:4),
     DropdownButton<int>(
      value:quantity,isDense:true,dropdownColor:const Color(0xFF292035),
      underline:const SizedBox.shrink(),
      style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w800),
      items:[1,10,66,99,520].map((n)=>DropdownMenuItem<int>(value:n,child:Text('$n'))).toList(),
      onChanged:(n){if(n!=null)setState(()=>quantity=n);},
     ),
     const Spacer(),
     InkWell(onTap:selectedCode==null||sending||_selectedRecipientIds.isEmpty?null:()=>_send(_catalog.firstWhere((g)=>g.code==selectedCode)),
      borderRadius:BorderRadius.circular(18),
      child:Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:8),
       decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFFFF4F91),Color(0xFFFF9B35)]),borderRadius:BorderRadius.circular(18)),
       child:sending?const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Text('SEND',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w900)))),
    ]),
    if(combo>0)Align(alignment:Alignment.centerRight,child:Container(margin:const EdgeInsets.only(top:4),
     width:46,height:46,decoration:BoxDecoration(shape:BoxShape.circle,
      gradient:const LinearGradient(colors:[Color(0xFFFF4F91),Color(0xFFFF9B35)]),
      boxShadow:[BoxShadow(color:_pink.withOpacity(.35),blurRadius:12)]),
     alignment:Alignment.center,child:Text('×$combo',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:14)))),
   ]))));
 }
 List<String> get _selectedRecipientIds => widget.availableRecipients.isEmpty ? widget.recipientIds : widget.availableRecipients.where((r)=>selectedRecipientIds.contains(r['user_id'].toString())).map((r)=>r['user_id'].toString()).toList();
List<String> get _selectedRecipientNames => widget.availableRecipients.isEmpty ? widget.recipientNames : widget.availableRecipients.where((r)=>selectedRecipientIds.contains(r['user_id'].toString())).map((r)=>r['display_name'].toString()).toList();

}
