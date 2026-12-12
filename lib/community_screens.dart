import 'dart:async';
import 'package:flutter/material.dart';
import 'services/community_service.dart';

class FamilyHubScreen extends StatefulWidget {
  const FamilyHubScreen({super.key});
  @override
  State<FamilyHubScreen> createState() => _FamilyHubScreenState();
}
class _FamilyHubScreenState extends State<FamilyHubScreen> {
  final CommunityService service = CommunityService();
  final TextEditingController chat = TextEditingController();
  Map<String,dynamic>? family;
  List<Map<String,dynamic>> members = [], messages = [];
  StreamSubscription<List<Map<String,dynamic>>>? subscription;
  bool loading = true, sending = false;
  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { subscription?.cancel(); chat.dispose(); super.dispose(); }
  void notice(String s) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }
  Future<void> load() async {
    try {
      final f = await service.myFamily();
      if(f == null) { if(mounted) setState(() { family=null; loading=false; }); return; }
      final id=f['id'] as String;
      final m=await service.familyMembers(id);
      final msgs=await service.familyMessages(id);
      await subscription?.cancel();
      subscription=service.watchFamilyMessages(id).listen((v){if(mounted)setState(()=>messages=v);});
      if(mounted)setState((){family=f;members=m;messages=msgs;loading=false;});
    } catch(e) { if(mounted)setState(()=>loading=false); notice('Family load failed: '+e.toString()); }
  }
  Future<void> create() async {
    final c=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(title:const Text('Create family'),content:TextField(controller:c,decoration:const InputDecoration(labelText:'Family name')),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Create'))]));
    if(ok==true){try{await service.createFamily(c.text);await load();}catch(e){notice(e.toString());}} c.dispose();
  }
  Future<void> join() async {
    final c=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(title:const Text('Join family'),content:TextField(controller:c,maxLength:8,textCapitalization:TextCapitalization.characters,decoration:const InputDecoration(labelText:'Invite code')),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Join'))]));
    if(ok==true){try{await service.joinFamily(c.text);await load();}catch(e){notice(e.toString());}} c.dispose();
  }
  Future<void> send() async {
    if(family==null||sending||chat.text.trim().isEmpty)return;
    setState(()=>sending=true);
    try{await service.sendFamilyMessage(family!['id'] as String,chat.text);chat.clear();}
    catch(e){notice(e.toString());}finally{if(mounted)setState(()=>sending=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Family Hub'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),body:loading?const Center(child:CircularProgressIndicator()):family==null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.family_restroom,size:60),const Text('You are not in a family yet'),FilledButton(onPressed:create,child:const Text('Create Family')),TextButton(onPressed:join,child:const Text('Join with Invite Code'))])):ListView(padding:const EdgeInsets.all(16),children:[
    Card(color:const Color(0xFF7659B7),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(family!['name'] as String,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.bold)),Text('Invite code: '+(family!['invite_code'] as String? ?? ''),style:const TextStyle(color:Colors.white)),Text('Family level: '+(family!['family_level']??1).toString()+' · EXP: '+(family!['family_exp']??0).toString(),style:const TextStyle(color:Colors.white))]))),
    const Text('Family Members',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    ...members.map((m)=>ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(m['role']=='leader'?'Family Leader':'Family Member'),subtitle:Text((m['user_id'] as String).substring(0,8)+'…'))),
    const Text('Family Group Chat',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    SizedBox(height:300,child:Column(children:[Expanded(child:ListView(children:messages.map((m)=>ListTile(title:Text(m['body'] as String))).toList())),Row(children:[Expanded(child:TextField(controller:chat,onSubmitted:(_)=>send(),decoration:const InputDecoration(hintText:'Message family…'))),IconButton(onPressed:sending?null:send,icon:const Icon(Icons.send))])]))
  ]));
}

class OfficialEventsScreen extends StatefulWidget {
  const OfficialEventsScreen({super.key});
  @override
  State<OfficialEventsScreen> createState()=>_OfficialEventsScreenState();
}
class _OfficialEventsScreenState extends State<OfficialEventsScreen>{
  final CommunityService service=CommunityService();
  List<Map<String,dynamic>> events=[];
  bool loading=true;
  @override
  void initState(){super.initState();load();}
  Future<void> load() async {try{final rows=await service.loadEvents();if(mounted)setState((){events=rows;loading=false;});}catch(e){if(mounted)setState(()=>loading=false);}}
  Future<void> toggle(Map<String,dynamic> e) async {try{if(e['joined_by_me']==true){await service.leaveEvent(e['id'] as String);}else{await service.joinEvent(e['id'] as String);}await load();}catch(err){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(err.toString())));}}
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Official Events'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),body:loading?const Center(child:CircularProgressIndicator()):events.isEmpty?const Center(child:Text('No events announced yet.')):RefreshIndicator(onRefresh:load,child:ListView.builder(padding:const EdgeInsets.all(14),itemCount:events.length,itemBuilder:(context,i){final e=events[i];final joined=e['joined_by_me']==true;return Card(child:ListTile(leading:const Icon(Icons.emoji_events,color:Colors.amber),title:Text(e['title'] as String),subtitle:Text(e['description'] as String? ?? ''),trailing:FilledButton.tonal(onPressed:e['status']=='open'?()=>toggle(e):null,child:Text(joined?'Joined':'Join'))));})));
}
