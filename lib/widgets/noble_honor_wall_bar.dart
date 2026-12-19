import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'noble_animated_avatar_frame.dart';

class NobleHonorWallBar extends StatelessWidget{
 const NobleHonorWallBar({super.key,required this.unlockedTiers,this.compact=false});
 final List<String> unlockedTiers;final bool compact;
 @override Widget build(BuildContext context){
  final tiers=royalNobleColors.keys.where(unlockedTiers.contains).toList();
  if(tiers.isEmpty)return const SizedBox.shrink();
  return Container(padding:EdgeInsets.all(compact?9:13),decoration:BoxDecoration(color:const Color(0xFF171321),borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFB98B43).withOpacity(.55))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Row(children:[Icon(Icons.military_tech_rounded,color:Color(0xFFFFD77A),size:18),SizedBox(width:6),Text('ROYAL HONOR WALL',style:TextStyle(color:Color(0xFFFFE2A0),fontWeight:FontWeight.w900,fontSize:12))]),
   const SizedBox(height:10),Wrap(spacing:9,runSpacing:8,children:tiers.map((tier)=>_Medal(tier:tier,compact:compact)).toList()),
  ]));
 }
}
class _Medal extends StatelessWidget{const _Medal({required this.tier,required this.compact});final String tier;final bool compact;
 @override Widget build(BuildContext context){final c=royalNobleColors[tier]!;return Container(width:compact?64:78,padding:const EdgeInsets.symmetric(vertical:7),decoration:BoxDecoration(color:c[1].withOpacity(.15),borderRadius:BorderRadius.circular(11),border:Border.all(color:c.first.withOpacity(.65))),child:Column(children:[
  Icon(Icons.shield_moon_rounded,size:compact?27:35,color:c.first,shadows:[Shadow(color:c.first,blurRadius:8)]),
  const SizedBox(height:3),Text(royalNobleNames[tier]!,style:TextStyle(color:c.last,fontSize:compact?7:8,fontWeight:FontWeight.w900)),
 ]));}
}

class NobleOwnedHonorWall extends StatefulWidget{
 const NobleOwnedHonorWall({super.key,required this.profileId});final String profileId;
 @override State<NobleOwnedHonorWall> createState()=>_NobleOwnedHonorWallState();
}
class _NobleOwnedHonorWallState extends State<NobleOwnedHonorWall>{
 List<String> _tiers=const [];bool _loading=true;
 @override void initState(){super.initState();_load();}
 @override void didUpdateWidget(covariant NobleOwnedHonorWall old){super.didUpdateWidget(old);if(old.profileId!=widget.profileId)_load();}
 Future<void> _load()async{try{final rows=await Supabase.instance.client.from('noble_entry_effects').select('effect_code,expires_at').eq('user_id',widget.profileId);final now=DateTime.now().toUtc();final found=<String>{};for(final row in rows){if(DateTime.tryParse(row['expires_at']?.toString()??'')?.isAfter(now)!=true)continue;final code=row['effect_code']?.toString();final tier=switch(code){'celestial_dragon'=>'noble_1','cyber_phoenix'=>'noble_2','cyber_mecha'=>'noble_3','cosmic_rocket'=>'noble_4',_=>null};if(tier!=null)found.add(tier);}if(mounted)setState(()=>_tiers=found.toList());}catch(_){}finally{if(mounted)setState(()=>_loading=false);}}
 @override Widget build(BuildContext context)=>_loading&&_tiers.isEmpty?const SizedBox.shrink():NobleHonorWallBar(unlockedTiers:_tiers);
}
