
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'party_room_screen.dart';

const _familyPink = Color(0xFFFF4D7D);
const _familyGold = Color(0xFFFFC45C);
const _familyMuted = Color(0xFF858596);
const _familyPurple = Color(0xFF7254B8);

class FamilySystemScreen extends StatefulWidget {
  const FamilySystemScreen({super.key});
  @override
  State<FamilySystemScreen> createState() => _FamilySystemScreenState();
}

class _FamilySystemScreenState extends State<FamilySystemScreen> with SingleTickerProviderStateMixin {
  final _db = Supabase.instance.client;
  late final TabController _tabs;
  Map<String,dynamic>? _family, _membership;
  List<Map<String,dynamic>> _discover = [], _members = [], _applications = [], _messages = [], _ranking = [];
  Set<String> _claimedTasks = {};
  StreamSubscription<List<Map<String,dynamic>>>? _chatSub;
  bool _loading = true;
  String get _uid => _db.auth.currentUser?.id ?? '';

  @override
  void initState() { super.initState(); _tabs = TabController(length: 3, vsync: this); _load(); }
  @override
  void dispose() { _tabs.dispose(); _chatSub?.cancel(); super.dispose(); }

  void _toast(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final mine = await _db.from('family_members').select('family_id,role,joined_at').eq('user_id', _uid).maybeSingle();
      if (mine == null) {
        final rows = await _db.from('families').select('id,name,tag,manifesto,crest_url,cover_url,invite_code,family_level,family_exp,owner_id,party_room_id').order('family_exp', ascending: false).limit(30);
        await _chatSub?.cancel();
        if (mounted) setState(() { _membership=null; _family=null; _discover=rows.map((e)=>Map<String,dynamic>.from(e)).toList(); _members=[]; _applications=[]; _messages=[]; _claimedTasks={}; _loading=false; });
        return;
      }
      final id = mine['family_id'] as String;
      final f = await _db.from('families').select('id,name,tag,manifesto,crest_url,cover_url,invite_code,family_level,family_exp,owner_id,party_room_id').eq('id', id).single();
      final todayUtc = DateTime.now().toUtc().toIso8601String().substring(0,10);
      final claimedRows = await _db.from('family_daily_claims')
          .select('claim_key')
          .eq('family_id', id)
          .eq('user_id', _uid)
          .eq('claim_date', todayUtc);
      final claimedTasks = claimedRows.map((e) => e['claim_key'] as String).toSet();
      final rawMembers = await _db.from('family_members').select('user_id,role,joined_at').eq('family_id', id).order('joined_at');
      final ids = rawMembers.map((e)=>e['user_id'] as String).toList();
      final profiles = ids.isEmpty ? <Map<String,dynamic>>[] : (await _db.from('profiles').select('id,display_name,username,avatar_url').inFilter('id', ids)).map((e)=>Map<String,dynamic>.from(e)).toList();
      final points = await _db.from('family_contributions').select('user_id,total_points,weekly_points').eq('family_id',id);
      final pm = {for(final p in profiles) p['id']:p};
      final cm = {for(final p in points) p['user_id']:p};
      final members = rawMembers.map((e) => <String,dynamic>{...Map<String,dynamic>.from(e),'profile':pm[e['user_id']] ?? {},'contribution':cm[e['user_id']] ?? {}}).toList();
      final apps = await _db.from('family_applications').select('id,user_id,message,created_at').eq('family_id',id).eq('status','pending').order('created_at',ascending:false);
      final msgs = await _db.from('family_messages').select().eq('family_id',id).order('created_at').limit(100);
      final ranks = await _db.from('family_contributions').select('user_id,weekly_points,total_points').eq('family_id',id).order('weekly_points',ascending:false).limit(20);
      await _chatSub?.cancel();
      _chatSub = _db.from('family_messages').stream(primaryKey:['id']).eq('family_id',id).order('created_at').listen((rows) {
        if(mounted) setState(()=>_messages=rows.map((e)=>Map<String,dynamic>.from(e)).toList());
      });
      if (mounted) setState(() {
        _membership=Map<String,dynamic>.from(mine); _family=Map<String,dynamic>.from(f); _claimedTasks=claimedTasks;
        _members=members; _applications=apps.map((e)=>Map<String,dynamic>.from(e)).toList();
        _messages=msgs.map((e)=>Map<String,dynamic>.from(e)).toList();
        _ranking=ranks.map((e)=>Map<String,dynamic>.from(e)).toList(); _discover=[]; _loading=false;
      });
    } catch(e) { if(mounted) setState(()=>_loading=false); _toast('Family load failed: '+e.toString()); }
  }

  Future<void> _apply(String id) async {
    final c=TextEditingController();
    final msg=await showDialog<String>(context:context,builder:(d)=>AlertDialog(
      title:const Text('Apply to join Family'),
      content:TextField(controller:c,maxLength:300,maxLines:3,decoration:const InputDecoration(hintText:'Introduce yourself to the Captain')),
      actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,c.text.trim()),child:const Text('Send'))],
    ));
    c.dispose(); if(msg==null)return;
    try { await _db.rpc('apply_to_sargam_family',params:{'p_family_id':id,'p_message':msg}); _toast('Application sent.'); }
    catch(e){_toast(e.toString());}
  }

  Future<void> _claim(String key,int exp,int points) async {
    try { await _db.rpc('claim_sargam_family_reward',params:{'p_family_id':_family!['id'],'p_claim_key':key,'p_exp':exp,'p_points':points}); _toast('Claimed +'+exp.toString()+' Family EXP and +'+points.toString()+' points.'); await _load(); }
    catch(e){_toast(e.toString());}
  }

  Future<void> _review(String id,bool approve) async {
    try { await _db.rpc('decide_sargam_family_application',params:{'p_application_id':id,'p_approve':approve}); await _load(); }
    catch(e){_toast(e.toString());}
  }

  Future<void> _manage(String id,String action) async {
    try { await _db.rpc('manage_sargam_family_member',params:{'p_target_user':id,'p_action':action}); await _load(); }
    catch(e){_toast(e.toString());}
  }

  Future<void> _transferCaptain(String id,String name) async {
    final yes=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(
      title:const Text('Transfer Captain role?'),
      content:Text('Make $name the new Family Captain? You will become a regular member. This cannot be undone automatically.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Transfer'))],
    ));
    if(yes!=true)return;
    try { await _db.rpc('transfer_sargam_family_captain',params:{'p_target_user':id}); _toast('Captain role transferred.'); await _load(); }
    catch(e){_toast(e.toString());}
  }

  Future<void> _leave() async {
    final yes=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(title:const Text('Leave Family?'),content:const Text('You will leave this Family. Captain must transfer leadership before leaving a Family with other members.'),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Leave'))]));
    if(yes!=true)return;
    try{await _db.rpc('leave_sargam_family');await _load();}catch(e){_toast(e.toString());}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xFFF7F7FB),
    appBar:AppBar(title:const Text('Sargam Star Family',style:TextStyle(fontWeight:FontWeight.w900)),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))],
      bottom:TabBar(controller:_tabs,labelColor:_familyPink,unselectedLabelColor:_familyMuted,indicatorColor:_familyPink,tabs:const[Tab(text:'Family'),Tab(text:'Members'),Tab(text:'Battle')])),
    body:_loading?const Center(child:CircularProgressIndicator()):_family==null?_discovery():TabBarView(controller:_tabs,children:[_home(),_memberPage(),_battlePage()]),
  );

  Widget _discovery()=>RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(16),children:[
    Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF30204F),Color(0xFF8057B7)]),borderRadius:BorderRadius.circular(20)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.family_restroom,color:_familyGold,size:38),SizedBox(height:10),Text('Find your singing family',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900)),Text('Sing, grow and celebrate together.',style:TextStyle(color:Colors.white70))])),
    const SizedBox(height:14),
    FilledButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CreateSargamFamilyScreen())).then((v){if(v==true)_load();}),icon:const Icon(Icons.add),label:const Text('Create Sargam Star Family'),style:FilledButton.styleFrom(backgroundColor:_familyPink,minimumSize:const Size.fromHeight(50))),
    const SizedBox(height:20),const Text('Recommended Families',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
    if(_discover.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('No Families yet. Create the first one!')),
    ..._discover.map((f)=>Card(elevation:0,child:ListTile(leading:_crest(f['crest_url'] as String?,48),title:Text(f['name'] as String? ?? 'Family',style:const TextStyle(fontWeight:FontWeight.w900)),subtitle:Text('FID: '+(f['invite_code']??'—').toString()+' · Lv.'+(f['family_level']??1).toString()+' · '+(f['tag']??'').toString()),trailing:FilledButton.tonal(onPressed:()=>_apply(f['id'] as String),child:const Text('Join / Apply'))))),
  ]));

  Widget _home(){
    final f=_family!; final level=(f['family_level'] as num?)?.toInt()??1; final exp=(f['family_exp'] as num?)?.toInt()??0; final target=10000*level;
    return RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[Color(0xFF2D1B4D),Color(0xFF9A5B99)]),image:f['cover_url']==null?null:DecorationImage(image:NetworkImage(f['cover_url'] as String),fit:BoxFit.cover,colorFilter:ColorFilter.mode(Colors.black.withValues(alpha:.5),BlendMode.darken))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[_crest(f['crest_url'] as String?,64),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(f['name'] as String,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),Text('FID: '+(f['invite_code']??'—').toString(),style:const TextStyle(color:Colors.white70)),Text((f['tag']??'').toString()+' · Lv.'+level.toString(),style:const TextStyle(color:_familyGold,fontWeight:FontWeight.w800))]))]),
        const SizedBox(height:18),Row(children:[const Expanded(child:Text('Family EXP Target',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800))),Text(exp.toString()+' / '+target.toString()+' EXP',style:const TextStyle(color:Colors.white70,fontSize:11))]),
        const SizedBox(height:8),ClipRRect(borderRadius:BorderRadius.circular(10),child:LinearProgressIndicator(value:(exp/target).clamp(0.0,1.0),minHeight:9,color:_familyGold,backgroundColor:Colors.white24)),
      ])),
      const SizedBox(height:18),const Text('Family Quick Actions',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
      GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.45,children:[
        _action(Icons.forum,'Family Chat','Group messages',_familyPurple,()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FamilyChatScreen(family:f,initial:_messages)))),
        _action(Icons.task_alt,'Tasks & Check-in','Earn Family EXP',Colors.teal,()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FamilyTasksScreen(family:f,onClaim:_claim,claimed:_claimedTasks)))),
        _action(Icons.emoji_events,'Weekly Family PK','Leaderboard',Colors.orange,()=>_tabs.animateTo(2)),
        _action(Icons.mic,'Family Party Room','Sing together',_familyPink,()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const PartyDiscoveryScreen()))),
      ]),
      const SizedBox(height:16),Row(children:[const Expanded(child:Text('Recent Family Chat',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16))),TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FamilyChatScreen(family:f,initial:_messages))),child:const Text('Open'))]),
      ..._messages.reversed.take(3).toList().reversed.map((m)=>ListTile(dense:true,leading:const CircleAvatar(radius:16,child:Icon(Icons.person,size:16)),title:Text((m['user_id'] as String? ?? 'Singer').substring(0,8),style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800)),subtitle:Text(m['body'] as String? ?? ''))),
      OutlinedButton.icon(onPressed:_leave,icon:const Icon(Icons.logout),label:const Text('Leave Family')),
    ]));
  }

  Widget _action(IconData icon,String title,String subtitle,Color color,VoidCallback tap)=>InkWell(onTap:tap,borderRadius:BorderRadius.circular(16),child:Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFECECF2))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[CircleAvatar(backgroundColor:color.withValues(alpha:.12),child:Icon(icon,color:color)),const SizedBox(height:8),Text(title,style:const TextStyle(fontWeight:FontWeight.w900)),Text(subtitle,style:const TextStyle(color:_familyMuted,fontSize:10))])));

  Widget _memberPage(){
    final role=_membership?['role'] as String? ?? 'member'; final admin=['captain','leader','co_captain'].contains(role);
    return ListView(padding:const EdgeInsets.all(14),children:[
      Row(children:[const Expanded(child:Text('Family Members',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900))),if(_applications.isNotEmpty)Chip(label:Text(_applications.length.toString()+' applications'))]),
      if(admin)..._applications.map((a)=>Card(child:ListTile(title:Text((a['user_id'] as String).substring(0,8)),subtitle:Text(a['message'] as String? ?? ''),trailing:Wrap(children:[IconButton(onPressed:()=>_review(a['id'] as String,true),icon:const Icon(Icons.check,color:Colors.green)),IconButton(onPressed:()=>_review(a['id'] as String,false),icon:const Icon(Icons.close,color:Colors.red))])))),
      ..._members.map((m){final p=m['profile'] as Map<String,dynamic>;final c=m['contribution'] as Map<String,dynamic>;final r=m['role'] as String? ?? 'member';final name=p['display_name'] as String? ?? p['username'] as String? ?? 'Singer';final id=m['user_id'] as String;final color=r=='captain'||r=='leader'?_familyPink:r=='co_captain'?Colors.blue:r=='elder'?_familyPurple:_familyMuted;return Card(elevation:0,child:ListTile(leading:CircleAvatar(backgroundImage: p['avatar_url'] is String ? NetworkImage(p['avatar_url'] as String) : null, child: p['avatar_url']==null ? Text(name.isEmpty ? 'S' : name[0].toUpperCase()) : null),title:Row(children:[Expanded(child:Text(name,style:const TextStyle(fontWeight:FontWeight.w800))),Text(r=='leader'?'Captain':r.replaceAll('_',' '),style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w900))]),subtitle:Text('Weekly '+(c['weekly_points']??0).toString()+' pts · Total '+(c['total_points']??0).toString()+' pts'),trailing:admin&&id!=_uid&&r!='captain'&&r!='leader'?PopupMenuButton<String>(onSelected:(v){if(v=='transfer_captain'){_transferCaptain(id,name);}else{_manage(id,v);}},itemBuilder:(_)=>[if(role=='captain'||role=='leader'||role=='co_captain')...[
            const PopupMenuItem(value:'appoint_co_captain',child:Text('Appoint Co-Captain')),
            const PopupMenuItem(value:'appoint_elder',child:Text('Appoint Elder')),
            const PopupMenuItem(value:'transfer_captain',child:Text('Transfer Captain role')),
          ],if(r=='member')const PopupMenuItem(value:'appoint_elder',child:Text('Appoint Elder')),
          if(r=='member'||r=='elder'||r=='co_captain')const PopupMenuItem(value:'remove',child:Text('Remove member'))]):null));}),
      const Text('Captain: 1 · Co-Captain: max 3 · Elder: max 8',style:TextStyle(color:_familyMuted,fontSize:11)),
    ]);
  }

  Widget _battlePage()=>ListView(padding:const EdgeInsets.all(16),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF342451),Color(0xFFB56A85)]),borderRadius:BorderRadius.circular(20)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.emoji_events,color:_familyGold,size:36),Text('Weekly Family Battle',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),Text('Family contribution leaderboard',style:TextStyle(color:Colors.white70))])),
    const SizedBox(height:14),const Text('Top Family Contributors',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16)),
    ..._ranking.asMap().entries.map((e){final m=_members.where((x)=>x['user_id']==e.value['user_id']).toList();final p=m.isEmpty?<String,dynamic>{}:m.first['profile'] as Map<String,dynamic>;return ListTile(leading:CircleAvatar(child:Text((e.key+1).toString())),title:Text(p['display_name'] as String? ?? 'Singer'),trailing:Text((e.value['weekly_points']??0).toString()+' pts'));}),
    const Text('Weekly PK currently ranks contribution points. Cross-family gift/song scoring and podium rewards still need a separate battle service.',style:TextStyle(color:_familyMuted,fontSize:11)),
  ]);
}

class CreateSargamFamilyScreen extends StatefulWidget {
  const CreateSargamFamilyScreen({super.key});
  @override
  State<CreateSargamFamilyScreen> createState()=>_CreateSargamFamilyScreenState();
}
class _CreateSargamFamilyScreenState extends State<CreateSargamFamilyScreen>{
  final _name=TextEditingController(),_tag=TextEditingController(text:'★SARGAM★'),_bio=TextEditingController();
  XFile? _crest; bool _saving=false;
  @override
  void dispose(){_name.dispose();_tag.dispose();_bio.dispose();super.dispose();}
  Future<void> _pick()async{final f=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85,maxWidth:900);if(f!=null&&mounted)setState(()=>_crest=f);}
  Future<void> _create()async{
    if(_name.text.trim().length<2||_name.text.trim().length>16){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Family name must be 2–16 characters.')));return;}
    setState(()=>_saving=true);
    try{
      final db=Supabase.instance.client;String? url;
      if(_crest!=null){final bytes=await _crest!.readAsBytes();final ext=_crest!.name.split('.').last;final path=db.auth.currentUser!.id+'/'+DateTime.now().millisecondsSinceEpoch.toString()+'.'+ext;await db.storage.from('family-assets').uploadBinary(path,bytes,fileOptions:const FileOptions(upsert:true));url=db.storage.from('family-assets').getPublicUrl(path);}
      await db.rpc('create_sargam_family',params:{'p_name':_name.text.trim(),'p_tag':_tag.text.trim(),'p_manifesto':_bio.text.trim(),'p_crest_url':url});
      if(mounted)Navigator.pop(context,true);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Create Sargam Star Family')),body:ListView(padding:const EdgeInsets.all(20),children:[
    Center(child:InkWell(onTap:_pick,child:CircleAvatar(radius:48,backgroundColor:const Color(0xFFFFEDF2),child:Icon(_crest==null?Icons.add_a_photo:Icons.check_circle,color:_familyPink,size:34)))),
    const Center(child:Text('Upload Family Emblem / Logo')),const SizedBox(height:18),
    TextField(controller:_name,maxLength:16,decoration:const InputDecoration(labelText:'Family Name',border:OutlineInputBorder())),
    const SizedBox(height:12),TextField(controller:_tag,maxLength:16,decoration:const InputDecoration(labelText:'Family Tag',border:OutlineInputBorder())),
    const SizedBox(height:12),TextField(controller:_bio,maxLength:500,maxLines:4,decoration:const InputDecoration(labelText:'Family Manifesto / Bio',border:OutlineInputBorder())),
    const SizedBox(height:12),const Text('Family creation is open to every account level. The server securely checks your wallet and deducts 1,000 Gold Coins when you create the Family.',style:TextStyle(color:Color(0xFF8A5A13))),
    const SizedBox(height:18),FilledButton(onPressed:_saving?null:_create,style:FilledButton.styleFrom(backgroundColor:_familyPink,minimumSize:const Size.fromHeight(50)),child:_saving?const CircularProgressIndicator(color:Colors.white):const Text('Create Family · 1,000 Coins')),
  ]));
}

class FamilyChatScreen extends StatefulWidget {
  const FamilyChatScreen({super.key,required this.family,required this.initial});
  final Map<String,dynamic> family;final List<Map<String,dynamic>> initial;
  @override
  State<FamilyChatScreen> createState()=>_FamilyChatScreenState();
}
class _FamilyChatScreenState extends State<FamilyChatScreen>{
  final _db=Supabase.instance.client;final _text=TextEditingController();late List<Map<String,dynamic>> _messages;StreamSubscription<List<Map<String,dynamic>>>? _sub;bool _sending=false;
  @override
  void initState(){super.initState();_messages=widget.initial;_sub=_db.from('family_messages').stream(primaryKey:['id']).eq('family_id',widget.family['id'] as String).order('created_at').listen((r){if(mounted)setState(()=>_messages=r.map((e)=>Map<String,dynamic>.from(e)).toList());});}
  @override
  void dispose(){_sub?.cancel();_text.dispose();super.dispose();}
  Future<void> _send()async{final v=_text.text.trim();if(v.isEmpty||_sending)return;setState(()=>_sending=true);try{await _db.from('family_messages').insert({'family_id':widget.family['id'],'user_id':_db.auth.currentUser!.id,'body':v});_text.clear();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>_sending=false);}}
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text((widget.family['name']??'Family').toString()+' Chat')),body:Column(children:[
    Expanded(child:ListView.builder(padding:const EdgeInsets.all(12),itemCount:_messages.length,itemBuilder:(_,i){final m=_messages[i];final mine=m['user_id']==_db.auth.currentUser?.id;return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),constraints:const BoxConstraints(maxWidth:290),decoration:BoxDecoration(color:mine?const Color(0xFFFFE6EE):Colors.white,borderRadius:BorderRadius.circular(14)),child:Text(m['body'] as String? ?? '')));})),
    SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:TextField(controller:_text,onSubmitted:(_)=>_send(),decoration:const InputDecoration(hintText:'Message your Family',border:OutlineInputBorder()))),IconButton(onPressed:_sending?null:_send,icon:const Icon(Icons.send,color:_familyPink))]))),
  ]));
}

class FamilyTasksScreen extends StatelessWidget {
  const FamilyTasksScreen({super.key,required this.family,required this.onClaim,required this.claimed});
  final Map<String,dynamic> family;final Future<void> Function(String,int,int) onClaim;final Set<String> claimed;
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Family Tasks & Check-in')),body:ListView(padding:const EdgeInsets.all(16),children:[
    _task(context,Icons.calendar_today,'Daily Family Check-in','Once per day','checkin',100,10),
    _task(context,Icons.mic,'Sing 1 Duet with a Family Member','Share a duet','family_duet',250,25),
    _task(context,Icons.card_giftcard,'Send gifts in Family Party Room','Support a family singer','family_gift',300,30),
    _task(context,Icons.music_note,'Post 1 Cover with Family Tag','Share a cover','family_cover',200,20),
  ]));
  Widget _task(BuildContext context,IconData icon,String title,String sub,String key,int exp,int points)=>Card(child:ListTile(leading:CircleAvatar(child:Icon(icon,color:_familyPink)),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(sub+' · +'+exp.toString()+' EXP · +'+points.toString()+' points'),trailing:FilledButton.tonal(onPressed:claimed.contains(key)?null:()=>onClaim(key,exp,points),child:Text(claimed.contains(key)?'Claimed':'Claim'))));
}

Widget _crest(String? url,double size)=>Container(width:size,height:size,decoration:BoxDecoration(shape:BoxShape.circle,color:const Color(0xFFFFE9C2),border:Border.all(color:_familyGold,width:2),image:url==null||url.isEmpty?null:DecorationImage(image:NetworkImage(url),fit:BoxFit.cover)),child:url==null||url.isEmpty?Icon(Icons.shield,color:_familyPurple,size:size*.55):null);
