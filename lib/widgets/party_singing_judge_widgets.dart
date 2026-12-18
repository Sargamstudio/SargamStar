import 'dart:async';
import 'package:flutter/material.dart';
import '../models/party_singing_session.dart';
import '../services/party_singing_session_service.dart';

/// Render above the room gift/chat layer. Active singers never see audience controls.
class PartySingingAudienceOverlay extends StatefulWidget {
 const PartySingingAudienceOverlay({super.key,required this.session,required this.currentUserId,required this.service,this.currentUserName='Singer',this.currentUserAvatar,this.onJoin});
 final PartySingingSession session; final String currentUserId,currentUserName;
 final String? currentUserAvatar;
 final PartySingingSessionService service; final Future<void> Function()? onJoin;
 @override State<PartySingingAudienceOverlay> createState()=>_PartySingingAudienceOverlayState();
}
class _PartySingingAudienceOverlayState extends State<PartySingingAudienceOverlay>{
 Timer? _timer,_performanceTimer,_resultTimer; int _seconds=9; bool _busy=false,_voted=false,_showResult=true,_hideResult=false; String? _votedFor;
 @override void initState(){super.initState();_refreshVote();_tick();_startPerformanceTimer();if(widget.session.isEnded){_resultTimer=Timer(const Duration(seconds:3),(){if(mounted)setState(()=>_showResult=false);});}}
 @override void didUpdateWidget(covariant PartySingingAudienceOverlay old){
  super.didUpdateWidget(old);
  if(old.session.sessionId!=widget.session.sessionId){_voted=false;_votedFor=null;_showResult=true;_hideResult=false;_resultTimer?.cancel();_refreshVote();}
  if(widget.session.isEnded && !old.session.isEnded){_showResult=true;_resultTimer=Timer(const Duration(seconds:3),(){if(mounted)setState(()=>_showResult=false);});}
  _tick();
  _startPerformanceTimer();
 }
 void _startPerformanceTimer(){
  _performanceTimer?.cancel();
  final started=widget.session.singingStartedAt;
  if(!widget.session.isSinging||started==null)return;
  void check(){
   if(DateTime.now().toUtc().difference(started).inSeconds>=widget.session.durationSeconds){
    _performanceTimer?.cancel();
    widget.service.advance(widget.session.sessionId).catchError((_){return 'singing';});
   }
  }
  check();_performanceTimer=Timer.periodic(const Duration(milliseconds:500),(_)=>check());
 }
 Widget _buildResultCard(PartySingingSession s,String? winner,bool visible){
  return Align(alignment:Alignment.bottomCenter,child:Padding(padding:const EdgeInsets.only(bottom:188,left:18,right:18),
   child:AnimatedOpacity(opacity:visible?1:0,duration:const Duration(milliseconds:150),child:AnimatedScale(scale:visible?1:.92,duration:const Duration(milliseconds:150),child:Container(
    padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xF2211930),borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFFFD36A))),
    child:Column(mainAxisSize:MainAxisSize.min,children:[
     const Text('PERFORMANCE RESULT',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.w900)),
     Text(s.songTitle,style:const TextStyle(color:Colors.white,fontSize:11)),
      Text(s.isCollab ? (s.primarySingerName + ': ' + s.primaryVotes.toString() + ' • ' + (s.partnerSingerName ?? 'Partner') + ': ' + s.partnerVotes.toString()) : ('Votes: ' + s.primaryVotes.toString()),style:const TextStyle(color:Colors.white70,fontSize:10)),
      if(winner!=null)Text('♛ ' + winner + ' WINS',style:const TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.w900)),
    ]))))));
 }
 void _tick(){
  _timer?.cancel(); final s=widget.session;
  if(!s.isCountdown||s.countdownStartTime==null)return;
  void update(){
   final elapsed=DateTime.now().toUtc().difference(s.countdownStartTime!).inMilliseconds;
   final remain=(9000-elapsed).clamp(0,9000);
   if(mounted)setState(()=>_seconds=(remain/1000).ceil());
   if(remain==0)widget.service.advance(s.sessionId).catchError((_){return 'countdown_9s';});
  }
  update();_timer=Timer.periodic(const Duration(milliseconds:200),(_)=>update());
 }
 Future<void> _refreshVote()async{try{final v=await widget.service.hasVoted(widget.session.sessionId);if(mounted)setState(()=>_voted=v);}catch(_){}}
 Future<void> _vote(String singer)async{
  if(_busy||_voted)return;setState(()=>_busy=true);
  try{await widget.service.vote(widget.session.sessionId,singer);if(mounted)setState((){_voted=true;_votedFor=singer;});}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));await _refreshVote();}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _join()async{
  if(_busy)return;setState(()=>_busy=true);
  try{
   final u=widget.service;
   final ok=await u.claimPartner(widget.session.sessionId,name:widget.currentUserName,avatar:widget.currentUserAvatar);
   if(ok)await widget.onJoin?.call();
   else if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Collab spot is no longer available')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Join failed: $e')));}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 @override void dispose(){_timer?.cancel();_performanceTimer?.cancel();_resultTimer?.cancel();super.dispose();}
 @override Widget build(BuildContext context){
  final s=widget.session,uid=widget.currentUserId;
  if(uid==s.primarySingerId||uid==s.partnerSingerId||s.status=='waiting')return const SizedBox.shrink();
   if(s.isEnded){if(_hideResult)return const SizedBox.shrink();final winner=s.primaryVotes==s.partnerVotes?null:(s.primaryVotes>s.partnerVotes?s.primarySingerName:(s.partnerSingerName??'Partner'));return _buildResultCard(s,winner,_showResult);}
  if(s.isCountdown){
   if(!s.isCollab||s.partnerSingerId!=null||uid==s.primarySingerId)return const SizedBox.shrink();
   return Align(alignment:Alignment.bottomRight,child:Padding(padding:const EdgeInsets.only(right:16,bottom:194),
    child:GestureDetector(onTap:_busy?null:_join,child:Container(
     padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:const Color(0xEE241A35),borderRadius:BorderRadius.circular(28),
      border:Border.all(color:const Color(0xFFFFD36A),width:1.5),boxShadow:const [BoxShadow(color:Color(0x88FFB52E),blurRadius:15)]),
     child:Row(mainAxisSize:MainAxisSize.min,children:[
      SizedBox(width:38,height:38,child:Stack(alignment:Alignment.center,children:[
       CircularProgressIndicator(value:_seconds/9,strokeWidth:3,color:const Color(0xFFFFD36A),backgroundColor:Colors.white24),
       const Icon(Icons.mic,color:Colors.white,size:18)])),
      const SizedBox(width:8),Text(_busy?'Joining…':'JOIN COLLAB · $_seconds',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:10))
     ])))));
  }
  if(!s.isSinging)return const SizedBox.shrink();
  return Align(alignment:Alignment.bottomRight,child:Padding(padding:const EdgeInsets.only(right:14,bottom:190),
   child:s.isCollab?_CollabJudge(session:s,voted:_voted,votedFor:_votedFor,busy:_busy,onVote:_vote)
    :_SingleJudge(votes:s.primaryVotes,voted:_voted,busy:_busy,onVote:()=>_vote('primary'))));
 }
}
class _SingleJudge extends StatelessWidget{
 const _SingleJudge({required this.votes,required this.voted,required this.busy,required this.onVote});
 final int votes;final bool voted,busy;final VoidCallback onVote;
 @override Widget build(BuildContext context)=>_CrestButton(title:voted?'VOTED ✓':'VOTE',votes:votes,disabled:voted||busy,onTap:onVote);
}
class _CrestButton extends StatelessWidget {
 const _CrestButton({required this.title,required this.votes,required this.disabled,required this.onTap});
 final String title; final int votes; final bool disabled; final VoidCallback onTap;
 @override
 Widget build(BuildContext context) {
  return GestureDetector(
   onTap: disabled ? null : onTap,
   child: AnimatedScale(
    scale: disabled ? 1 : .97,
    duration: const Duration(milliseconds:140),
    child: Container(
     padding: const EdgeInsets.symmetric(horizontal:18,vertical:12),
     decoration: BoxDecoration(
      gradient: const LinearGradient(colors:[Color(0xFFFFE49A),Color(0xFFB86B19),Color(0xFF7D1739)]),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color:const Color(0xFFFFE6A2),width:1.5),
      boxShadow: const [BoxShadow(color:Color(0x88FFB52E),blurRadius:14)],
     ),
     child: Column(mainAxisSize:MainAxisSize.min,children:[
      const Icon(Icons.stars_rounded,color:Color(0xFFFFF0B8),size:20),
      Text(title,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:12)),
      Text('★ $votes',style:const TextStyle(color:Color(0xFFFFF0B8),fontWeight:FontWeight.w800,fontSize:10)),
     ]),
    ),
   ),
  );
 }
}
class _CollabJudge extends StatelessWidget{
 const _CollabJudge({required this.session,required this.voted,required this.votedFor,required this.busy,required this.onVote});
 final PartySingingSession session;final bool voted,busy;final String? votedFor;final ValueChanged<String> onVote;
 @override Widget build(BuildContext context){
  final s=session;final lead=s.primaryVotes==s.partnerVotes?null:(s.primaryVotes>s.partnerVotes?'primary':'partner');
  return Container(width:222,padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:const Color(0xF21B1728),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFFFD36A),width:1.1)),
   child:Column(mainAxisSize:MainAxisSize.min,children:[
    Row(children:[Expanded(child:_SingerVote(name:s.primarySingerName,avatar:s.primarySingerAvatar,votes:s.primaryVotes,id:'primary',lead:lead,voted:voted,votedFor:votedFor,busy:busy,onVote:onVote)),
     const Padding(padding:EdgeInsets.symmetric(horizontal:3),child:Text('VS',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.w900,fontSize:9))),
     Expanded(child:_SingerVote(name:s.partnerSingerName??'Partner',avatar:s.partnerSingerAvatar,votes:s.partnerVotes,id:'partner',lead:lead,voted:voted,votedFor:votedFor,busy:busy,onVote:onVote))]),
    const SizedBox(height:7),ClipRRect(borderRadius:BorderRadius.circular(8),child:Row(children:[
     Expanded(flex:s.primaryVotes+1,child:Container(height:6,color:const Color(0xFFFFD36A))),
     Expanded(flex:s.partnerVotes+1,child:Container(height:6,color:const Color(0xFFFF4F83)))
    ]))
   ]));
 }
}
class _SingerVote extends StatelessWidget{
 const _SingerVote({required this.name,required this.avatar,required this.votes,required this.id,required this.lead,required this.voted,required this.votedFor,required this.busy,required this.onVote});
 final String name,id;final String? avatar,lead,votedFor;final int votes;final bool voted,busy;final ValueChanged<String> onVote;
 @override Widget build(BuildContext context)=>Column(children:[
  Stack(clipBehavior:Clip.none,children:[
   CircleAvatar(radius:18,backgroundImage:avatar==null?null:NetworkImage(avatar!),child:avatar==null?const Icon(Icons.person,size:17):null),
   if(lead==id)const Positioned(right:-5,top:-7,child:Icon(Icons.workspace_premium,color:Color(0xFFFFD36A),size:17))
  ]),
  Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w800)),
  Text('★ $votes',style:const TextStyle(color:Color(0xFFFFE6A2),fontSize:10)),
  const SizedBox(height:3),
  SizedBox(width:90,child:_CrestButton(title:voted?(votedFor==id?'VOTED ✓':'LOCKED'):'VOTE',votes:0,disabled:voted||busy,onTap:()=>onVote(id)))
 ]);
}
