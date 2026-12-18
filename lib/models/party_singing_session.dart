class PartySingingSession {
 const PartySingingSession({required this.sessionId,required this.roomId,required this.mode,required this.primarySingerId,required this.primarySingerName,this.primarySingerAvatar,this.partnerSingerId,this.partnerSingerName,this.partnerSingerAvatar,required this.songTitle,required this.status,this.countdownStartTime,this.singingStartedAt,this.endedAt,required this.durationSeconds,required this.primaryVotes,required this.partnerVotes});
 final String sessionId,roomId,mode,primarySingerId,primarySingerName,songTitle,status;
 final String? primarySingerAvatar,partnerSingerId,partnerSingerName,partnerSingerAvatar;
 final DateTime? countdownStartTime,singingStartedAt,endedAt;
 final int durationSeconds,primaryVotes,partnerVotes;
 bool get isCollab=>mode=='collab'; bool get isSinging=>status=='singing'; bool get isCountdown=>status=='countdown_9s'; bool get isEnded=>status=='ended';
 factory PartySingingSession.fromMap(Map<String,dynamic> m)=>PartySingingSession(
 sessionId:m['session_id'].toString(),roomId:m['room_id'].toString(),mode:m['mode'] as String? ?? 'solo',
 primarySingerId:m['primary_singer_id'].toString(),primarySingerName:m['primary_singer_name'] as String? ?? 'Singer',
 primarySingerAvatar:m['primary_singer_avatar'] as String?,partnerSingerId:m['partner_singer_id'] as String?,
 partnerSingerName:m['partner_singer_name'] as String?,partnerSingerAvatar:m['partner_singer_avatar'] as String?,
 songTitle:m['song_title'] as String? ?? 'Song',status:m['status'] as String? ?? 'waiting',
 countdownStartTime:DateTime.tryParse(m['countdown_start_time']?.toString() ?? '')?.toUtc(),
 singingStartedAt:DateTime.tryParse(m['singing_started_at']?.toString() ?? '')?.toUtc(),
 endedAt:DateTime.tryParse(m['ended_at']?.toString() ?? '')?.toUtc(),
 durationSeconds:(m['duration_seconds'] as num?)?.toInt() ?? 180,
 primaryVotes:(m['primary_votes'] as num?)?.toInt() ?? 0,partnerVotes:(m['partner_votes'] as num?)?.toInt() ?? 0);
}