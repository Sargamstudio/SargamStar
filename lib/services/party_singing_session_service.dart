import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/party_singing_session.dart';

class PartySingingSessionService {
 PartySingingSessionService({SupabaseClient? client}):_db=client??Supabase.instance.client;
 final SupabaseClient _db;
 Stream<PartySingingSession?> watchRoom(String roomId)=>_db.from('party_singing_sessions').stream(primaryKey:['session_id']).eq('room_id',roomId).order('created_at').map((rows){
  final active=rows.where((r)=>r['status']!='ended').toList(); if(active.isEmpty)return null;
  return PartySingingSession.fromMap(Map<String,dynamic>.from(active.last));
 });
 Future<PartySingingSession> create({required String roomId,required String mode,required String singerName,String? singerAvatar,required String songTitle,int durationSeconds=180}) async{
  final row=await _db.rpc('create_party_singing_session',params:{'p_room_id':roomId,'p_mode':mode,'p_primary_singer_name':singerName,'p_primary_singer_avatar':singerAvatar,'p_song_title':songTitle,'p_duration_seconds':durationSeconds});
  return PartySingingSession.fromMap(Map<String,dynamic>.from(row as Map));
 }
 Future<bool> claimPartner(String id,{required String name,String? avatar}) async=>await _db.rpc('claim_party_collab_partner',params:{'p_session_id':id,'p_partner_singer_name':name,'p_partner_singer_avatar':avatar})==true;
 Future<String> advance(String id) async=>(await _db.rpc('advance_party_singing_session',params:{'p_session_id':id})).toString();
 Future<Map<String,dynamic>> vote(String id,String singer) async=>Map<String,dynamic>.from(await _db.rpc('cast_party_singing_vote',params:{'p_session_id':id,'p_singer':singer}) as Map);
 Future<void> end(String id) async{await _db.rpc('end_party_singing_session',params:{'p_session_id':id});}
 Future<bool> hasVoted(String id) async{final uid=_db.auth.currentUser?.id;if(uid==null)return false;return await _db.from('party_singing_votes').select('user_id').eq('session_id',id).eq('user_id',uid).maybeSingle()!=null;}
}