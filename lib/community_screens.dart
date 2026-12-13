import 'dart:async';
import 'package:flutter/material.dart';
import 'services/community_service.dart';
import 'family_system_screen.dart';

class FamilyHubScreen extends StatelessWidget {
  const FamilyHubScreen({super.key});
  @override
  Widget build(BuildContext context) => const FamilySystemScreen();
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
