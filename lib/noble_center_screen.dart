import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'widgets/noble_animated_avatar_frame.dart';
import 'widgets/noble_honor_wall_bar.dart';

class NobleCenterScreen extends StatefulWidget{const NobleCenterScreen({super.key});@override State<NobleCenterScreen> createState()=>_NobleCenterScreenState();}
class _NobleCenterScreenState extends State<NobleCenterScreen>{
 final db=Supabase.instance.client;bool loading=true;bool busy=false;int coins=0;String? equipped;String selectedFrame='none';final Set<String> owned={};
 static const codes={'noble_1':'celestial_dragon','noble_2':'cyber_phoenix','noble_3':'cyber_mecha','noble_4':'cosmic_rocket'};
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{final u=db.auth.currentUser;if(u==null){if(mounted)setState(()=>loading=false);return;}try{final rows=await db.from('noble_entry_effects').select('effect_code,expires_at').eq('user_id',u.id);final w=await db.from('wallets').select('coin_balance').eq('user_id',u.id).maybeSingle();final p=await db.from('profiles').select('equipped_noble_tier,equipped_noble_profile_frame').eq('id',u.id).maybeSingle();final now=DateTime.now().toUtc();final valid=rows.where((r)=>DateTime.tryParse(r['expires_at']?.toString()??'')?.isAfter(now)==true);if(!mounted)return;setState((){owned.clear();for(final row in valid){final code=row['effect_code'].toString();final tier=codes.entries.where((e)=>e.value==code).map((e)=>e.key).firstOrNull;if(tier!=null)owned.add(tier);}coins=(w?['coin_balance'] as num?)?.toInt()??0;equipped=p?['equipped_noble_tier']?.toString();selectedFrame=p?['equipped_noble_profile_frame']?.toString()??'none';loading=false;});}catch(e){if(mounted)setState(()=>loading=false);_message('Noble load failed: $e');}}
 Future<void> _equipFrame(String frame)async{if(busy)return;if(owned.isEmpty){_message('Noble membership active hone par frames unlock honge');return;}setState(()=>busy=true);try{await db.from('profiles').update({'equipped_noble_profile_frame':frame}).eq('id',db.auth.currentUser!.id);if(mounted)setState(()=>selectedFrame=frame);_message('Noble profile frame updated');}catch(e){_message('Frame update failed: $e');}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> _buy(String tier)async{if(busy)return;final code=codes[tier];if(code==null)return;setState(()=>busy=true);try{await db.rpc('purchase_or_equip_noble_entry_effect',params:{'p_effect_code':code});await db.from('profiles').update({'equipped_noble_tier':tier}).eq('id',db.auth.currentUser!.id);await _load();_message('Royal ${royalNobleNames[tier]} activated');}catch(e){_message('Purchase failed: $e');}finally{if(mounted)setState(()=>busy=false);}}
 void _message(String m){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m)));}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFF100D1C),appBar:AppBar(backgroundColor:const Color(0xFF171321),foregroundColor:Colors.white,title:const Text('Royal Noble Center')),body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(14),children:[
  Row(children:[const Icon(Icons.workspace_premium,color:Color(0xFFFFD76A)),const SizedBox(width:8),const Expanded(child:Text('ROYAL NOBLE TIERS',style:TextStyle(color:Color(0xFFFFE2A0),fontWeight:FontWeight.w900))),Text('$coins 🪙',style:const TextStyle(color:Color(0xFFFFD76A),fontWeight:FontWeight.w900))]),
  const SizedBox(height:12),NobleHonorWallBar(unlockedTiers:owned.toList()),
  const SizedBox(height:12),  const SizedBox(height:18),
  const Text('NOBLE PROFILE FRAMES',style:TextStyle(color:Color(0xFFFFE2A0),fontWeight:FontWeight.w900,fontSize:13)),
  const SizedBox(height:5),
  const Text('7 exclusive frames • Select one for your profile photo',style:TextStyle(color:Colors.white60,fontSize:11)),
  const SizedBox(height:10),
  if(owned.isEmpty) const Text('Active Noble membership required to equip these frames.',style:TextStyle(color:Colors.white54,fontSize:11)),
  Wrap(spacing:10,runSpacing:12,children:[
   for(final item in const [
    ['noble_frame_turquoise','Turquoise'],['noble_frame_pink','Pink'],['noble_frame_blue','Blue'],['noble_frame_gold','Gold'],['noble_frame_red','Red'],['noble_frame_purple','Purple'],['noble_frame_green','Green']
   ]) Container(width:104,padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:const Color(0xFF211B2E),borderRadius:BorderRadius.circular(13),border:Border.all(color:selectedFrame==item[0]?const Color(0xFFFFD76A):Colors.white12,width:selectedFrame==item[0]?2:1)),child:Column(children:[
    SizedBox(height:82,width:82,child:NobleAnimatedAvatarFrame(tier:item[0],size:54,avatar:const CircleAvatar(backgroundColor:Color(0xFF51435F),child:Icon(Icons.person,color:Colors.white,size:25)))),
    const SizedBox(height:4),
    Text(item[1],style:TextStyle(color:selectedFrame==item[0]?const Color(0xFFFFD76A):Colors.white,fontSize:11,fontWeight:FontWeight.w800)),
    if(selectedFrame==item[0])const Text('SELECTED',style:TextStyle(color:Color(0xFFFFD76A),fontSize:8,fontWeight:FontWeight.w900)),
    const SizedBox(height:4),
    SizedBox(height:27,width:double.infinity,child:OutlinedButton(
      onPressed:owned.isEmpty||busy?null:()=>_equipFrame(selectedFrame==item[0]?'none':item[0]),
      style:OutlinedButton.styleFrom(foregroundColor:selectedFrame==item[0]?const Color(0xFFFF9B9B):const Color(0xFFFFD76A),side:BorderSide(color:selectedFrame==item[0]?const Color(0xFFFF9B9B):const Color(0xFFFFD76A)),padding:EdgeInsets.zero,tapTargetSize:MaterialTapTargetSize.shrinkWrap),
      child:Text(selectedFrame==item[0]?'UNSELECT':'SELECT',style:const TextStyle(fontSize:9,fontWeight:FontWeight.w900)),
    )),
   ])),
  ]),
  const SizedBox(height:16),
...codes.keys.map((tier){final c=royalNobleColors[tier]!;final title=royalNobleNames[tier]!;final price=royalNoblePrices[tier]!;return Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFF211B2E),borderRadius:BorderRadius.circular(17),border:Border.all(color:c.first.withOpacity(.7))),child:Row(children:[
   SizedBox(width:102,height:102,child:NobleAnimatedAvatarFrame(tier:tier,size:78,avatar:const CircleAvatar(backgroundColor:Color(0xFF51435F),child:Icon(Icons.person,color:Colors.white,size:35)))),
   const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('TIER ${codes.keys.toList().indexOf(tier)+1}: $title',style:TextStyle(color:c.last,fontWeight:FontWeight.w900,fontSize:13)),Text('$price Gold Coins',style:const TextStyle(color:Color(0xFFFFD76A),fontWeight:FontWeight.w800,fontSize:11)),const SizedBox(height:5),Text(tier=='noble_1'?'Baron • Sapphire Wings & Shield':tier=='noble_2'?'Phoenix • Ruby Fire Wings & Medal':tier=='noble_3'?'Pegasus • Amethyst Crystal Wings': 'Sovereign • Imperial Dragon Wings',style:const TextStyle(color:Colors.white70,fontSize:10)),const SizedBox(height:7),SizedBox(height:34,child:FilledButton(onPressed:busy?null:()=>_buy(tier),style:FilledButton.styleFrom(backgroundColor:c[1]),child:Text(owned.contains(tier)?(equipped==tier?'EQUIPPED':'EQUIP'):'UNLOCK • $price',style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w900))))]))]));}),
 ]));
}
