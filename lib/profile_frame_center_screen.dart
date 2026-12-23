import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'widgets/profile_frame_avatar.dart';

class ProfileFrameCenterScreen extends StatefulWidget {
  const ProfileFrameCenterScreen({super.key, required this.avatarUrl, required this.nickname});
  final String? avatarUrl;
  final String nickname;
  @override
  State<ProfileFrameCenterScreen> createState() => _ProfileFrameCenterScreenState();
}

class _ProfileFrameCenterScreenState extends State<ProfileFrameCenterScreen> {
  static const _bg=Color(0xFF100D1C), _panel=Color(0xFF211A31), _gold=Color(0xFFFFD36A), _pink=Color(0xFFFF6FAE);
  final _client=Supabase.instance.client;
  String _filter='All', _selected='01', _equipped='01';
  int _level=1, _vip=0, _goldCoins=0, _silverCoins=0;
  DateTime? _vipExpiry;
  bool _loading=true, _busy=false;
  final Map<String,DateTime?> _owned={};
  static const List<Map<String,String>> _frames=[
    {'id':'01','name':'Classic Silver Ring','type':'Free','tag':'FREE','unlock':'Unlocked by default'},
    {'id':'02','name':'Pink Melody Note','type':'Free','tag':'FREE','unlock':'Unlocked by default'},
    {'id':'03','name':'Emerald Leaf Wreath','type':'Level','tag':'Lv. 5','unlock':'Unlocks free at Lv. 5'},
    {'id':'04','name':'Cyan Starlight Aura','type':'Level','tag':'Lv. 10','unlock':'Unlocks free at Lv. 10'},
    {'id':'05','name':'Neon Equalizer Pulse','type':'Store','tag':'300 Silver','unlock':'300 Silver Coins / 7 Days or 1,000 Silver Coins Permanent'},
    {'id':'06','name':'Golden Mic Halo','type':'Level','tag':'Lv. 16','unlock':'Unlocks free at Lv. 16'},
    {'id':'07','name':'Purple Galaxy Swirl','type':'Store','tag':'150 Gold','unlock':'150 Gold Coins / 30 Days'},
    {'id':'08','name':'Rose Sakura Petals','type':'Store','tag':'300 Gold','unlock':'300 Gold Coins / 30 Days'},
    {'id':'09','name':'Royal Dragon Crest','type':'Level','tag':'Lv. 30','unlock':'Unlocks free at Lv. 30'},
    {'id':'10','name':'Fiery Phoenix Wings','type':'Store','tag':'600 Gold','unlock':'600 Gold Coins / 30 Days'},
    {'id':'11','name':'VIP 1 Gold Crown','type':'VIP','tag':'VIP 1+','unlock':'Active VIP 1+ members only'},
    {'id':'12','name':'VIP 2 Sapphire Wings','type':'VIP','tag':'VIP 2+','unlock':'Active VIP 2+ members only'},
    {'id':'13','name':'VIP 3 Crimson Phoenix','type':'VIP','tag':'VIP 3+','unlock':'Active VIP 3+ members only'},
    {'id':'14','name':'VIP 4 Supreme Royal Angel Wings','type':'VIP','tag':'VIP 4','unlock':'Active VIP 4 members only'},
    {'id':'15','name':'Eternal Diamond Halo','type':'Level','tag':'Lv. 50','unlock':'Unlocks free at Lv. 50'},
    {'id':'16','name':'Cosmic Universe Sovereign','type':'Store','tag':'1,500 Gold','unlock':'1,500 Gold Coins permanent or Special Event'},
  ];
  bool get _vipActive=>_vip>0&&(_vipExpiry==null||_vipExpiry!.isAfter(DateTime.now()));
  Map<String,String> get _current=>_frames.firstWhere((f)=>f['id']==_selected);
  bool _hasAccess(String id){
    final f=_frames.firstWhere((x)=>x['id']==id);
    switch(f['type']){
      case 'Free': return true;
      case 'Level': return _level>=int.parse(f['tag']!.replaceAll('Lv. ',''));
      case 'VIP':
        final required=id=='14'?4:int.parse(id)-10;
        return _vipActive&&(id=='14'?_vip==4:_vip>=required);
      case 'Store':
        final expiry=_owned[id];
        return _owned.containsKey(id)&&(expiry==null||expiry.isAfter(DateTime.now()));
      default:return false;
    }
  }
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    try{
      final uid=_client.auth.currentUser?.id;
      if(uid==null)throw StateError('Please sign in first.');
      final results=await Future.wait<dynamic>([
        _client.from('profiles').select('equipped_profile_frame_id,vip_level,vip_expires_at').eq('id',uid).maybeSingle(),
        _client.from('singer_progress').select('level').eq('user_id',uid).maybeSingle(),
        _client.from('wallets').select('coin_balance,silver_coin_balance').eq('user_id',uid).maybeSingle(),
        _client.from('user_profile_frame_inventory').select('frame_id,expires_at').eq('user_id',uid),
      ]);
      final p=results[0] as Map<String,dynamic>? ?? <String,dynamic>{};
      final progress=results[1] as Map<String,dynamic>? ?? <String,dynamic>{};
      final wallet=results[2] as Map<String,dynamic>? ?? <String,dynamic>{};
      final rows=results[3] as List;
      if(!mounted)return;
      setState((){
        _equipped=p['equipped_profile_frame_id']?.toString()??'01';_selected=_equipped;
        _level=(progress['level'] as num?)?.toInt()??1;
        _vip=(p['vip_level'] as num?)?.toInt()??0;
        _vipExpiry=DateTime.tryParse(p['vip_expires_at']?.toString()??'');
        _goldCoins=(wallet['coin_balance'] as num?)?.toInt()??0;
        _silverCoins=(wallet['silver_coin_balance'] as num?)?.toInt()??0;
        _owned.clear();
        for(final row in rows){final id=row['frame_id'].toString();final raw=row['expires_at']?.toString();_owned[id]=raw==null?null:DateTime.tryParse(raw);}
        _loading=false;
      });
    }catch(e){if(mounted)setState(()=>_loading=false);_message('Could not load frames: $e');}
  }
  void _message(String value){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value),behavior:SnackBarBehavior.floating));}
  Future<void> _equip() async {
    if(_busy||!_hasAccess(_selected))return;
    setState(()=>_busy=true);
    try{await _client.rpc('equip_profile_frame',params:{'p_frame_id':_selected});if(!mounted)return;setState(()=>_equipped=_selected);_message('Frame #'+_selected+' equipped successfully.');}
    catch(e){_message(e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _buy() async {
    if(_busy)return;
    final id=_selected;int? days;var permanent=false;
    if(id=='05'){
      final choice=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
        backgroundColor:_panel,title:const Text('Neon Equalizer Pulse',style:TextStyle(color:Colors.white)),
        content:const Text('Choose your purchase:',style:TextStyle(color:Colors.white70)),
        actions:[TextButton(onPressed:()=>Navigator.pop(c,'7'),child:const Text('300 Silver · 7 Days')),
          FilledButton(onPressed:()=>Navigator.pop(c,'permanent'),child:const Text('1,000 · Permanent'))]));
      if(choice==null)return;permanent=choice=='permanent';days=permanent?null:7;
    }else{permanent=id=='16';days=permanent?null:30;}
    setState(()=>_busy=true);
    try{
      await _client.rpc('purchase_profile_frame',params:{'p_frame_id':id,'p_duration_days':days,'p_permanent':permanent});
      await _load();if(!mounted)return;setState(()=>_selected=id);_message('Frame #'+id+' purchased. Tap Equip to apply it.');
    }catch(e){_message(e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  List<Map<String,String>> get _visible{
    final list=_frames.where((f)=>_filter=='All'||(_filter=='Free'&&f['type']=='Free')||
      (_filter=='Level'&&f['type']=='Level')||(_filter=='VIP'&&f['type']=='VIP')||
      (_filter=='Store (Coins)'&&f['type']=='Store')).toList();
    list.sort((a,b)=>int.parse(a['id']!).compareTo(int.parse(b['id']!)));return list;
  }
  Widget _photo(){
    final url=widget.avatarUrl?.trim()??'';
    return url.isEmpty?const CircleAvatar(backgroundColor:Color(0xFF51435F),child:Icon(Icons.person,color:Colors.white,size:40)):
      ClipOval(child:CachedNetworkImage(imageUrl:url,fit:BoxFit.cover,alignment:Alignment.topCenter,
        errorWidget:(_,__,___)=>const ColoredBox(color:Color(0xFF51435F),child:Icon(Icons.person,color:Colors.white))));
  }
  @override Widget build(BuildContext context){
    final current=_current,owned=_hasAccess(_selected),isStore=_current['type']=='Store',selectedEquipped=_selected==_equipped;
    return Scaffold(backgroundColor:_bg,
      appBar:AppBar(backgroundColor:_bg,foregroundColor:Colors.white,elevation:0,title:const Text('← Profile Frame',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900))),
      body:_loading?const Center(child:CircularProgressIndicator(color:_gold)):
      RefreshIndicator(color:_gold,onRefresh:_load,child:ListView(padding:const EdgeInsets.fromLTRB(14,8,14,28),children:[
        Container(padding:const EdgeInsets.fromLTRB(16,18,16,16),decoration:BoxDecoration(
          borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF29234A),Color(0xFF151426),Color(0xFF30203C)]),
          border:Border.all(color:_gold.withOpacity(.35))),
          child:Column(children:[
            ProfileFrameAvatar(frameId:_selected,avatar:_photo(),size:110),const SizedBox(height:7),
            Text('#'+_selected+'  ·  '+current['name']!,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:16)),
            const SizedBox(height:5),Text(current['unlock']!,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:11)),
            const SizedBox(height:12),SizedBox(width:190,child:FilledButton(
              style:FilledButton.styleFrom(backgroundColor:owned?_gold:_pink,foregroundColor:const Color(0xFF21172A)),
              onPressed:_busy?null:owned?(selectedEquipped?null:_equip):isStore?_buy:null,
              child:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):
                Text(selectedEquipped?'EQUIPPED':owned?'EQUIP':isStore?'BUY / UNLOCK':'LOCKED',style:const TextStyle(fontWeight:FontWeight.w900)))) ,
            const SizedBox(height:8),Text('Lv. $_level  ·  VIP $_vip  ·  Gold $_goldCoins  ·  Silver $_silverCoins',style:const TextStyle(color:Colors.white54,fontSize:10)),
          ])),
        const SizedBox(height:18),
        SizedBox(height:38,child:ListView(scrollDirection:Axis.horizontal,children:[
          for(final f in ['All','Free','Level','VIP','Store (Coins)'])
            Padding(padding:const EdgeInsets.only(right:7),child:ChoiceChip(label:Text(f),selected:_filter==f,onSelected:(_)=>setState(()=>_filter=f),
              selectedColor:_gold,backgroundColor:_panel,labelStyle:TextStyle(color:_filter==f?const Color(0xFF21172A):Colors.white,fontWeight:FontWeight.w800,fontSize:12),
              side:BorderSide(color:_filter==f?_gold:Colors.white12))),
        ])),
        const SizedBox(height:12),
        GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),
          gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,crossAxisSpacing:10,mainAxisSpacing:10,childAspectRatio:.73),
          itemCount:_visible.length,itemBuilder:(context,index){
            final f=_visible[index],id=f['id']!,active=_selected==id,access=_hasAccess(id),equipped=_equipped==id;
            return InkWell(onTap:()=>setState(()=>_selected=id),borderRadius:BorderRadius.circular(14),
              child:Container(padding:const EdgeInsets.fromLTRB(7,8,7,7),decoration:BoxDecoration(color:_panel,borderRadius:BorderRadius.circular(14),
                border:Border.all(color:active?_gold:equipped?Colors.greenAccent.withOpacity(.7):Colors.white12,width:active?1.5:1)),
                child:Column(children:[
                  Row(children:[Text('#'+id,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w900)),const Spacer(),
                    Flexible(child:Text(f['tag']!,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:f['type']=='Free'?Colors.greenAccent:f['type']=='VIP'?_pink:_gold,fontSize:8,fontWeight:FontWeight.w900)))]),
                  const Spacer(),SizedBox(width:68,height:68,child:ProfileFrameAvatar(frameId:id,avatar:const CircleAvatar(backgroundColor:Color(0xFF6B607C)),size:55)),
                  const Spacer(),Text(f['name']!,maxLines:2,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w800,height:1.15)),
                  const SizedBox(height:5),Text(equipped?'EQUIPPED':access?'EQUIP':f['type']=='Store'?'BUY':'LOCKED',
                    style:TextStyle(color:equipped?Colors.greenAccent:access?_gold:f['type']=='Store'?_pink:Colors.white38,fontSize:8,fontWeight:FontWeight.w900)),
                ])));
          }),
      ])));
  }
}
