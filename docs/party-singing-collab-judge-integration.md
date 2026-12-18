# Party Room collab queue and audience voting

The repository currently uses Supabase rather than Firebase/Firestore. This additive module keeps legacy song queue rows intact.

Apply migration supabase/migrations/20261218000200_party_singing_collab_judges.sql.

Files:
- lib/models/party_singing_session.dart
- lib/services/party_singing_session_service.dart
- lib/widgets/party_singing_judge_widgets.dart

Create a session after song selection with PartySingingSessionService.create(roomId: roomId, mode: 'solo' or 'collab', singerName: displayName, singerAvatar: avatarUrl, songTitle: song.title, durationSeconds: song.durationSeconds). Subscribe to watchRoom(roomId).

Call advance(sessionId) at countdown expiry and from a room-level heartbeat. Call end(sessionId) on singer finish, skip or leave. The database enforces the nine-second join deadline and song-duration deadline. The votes table primary key (session_id,user_id) guarantees one free vote total per listener per session. The SQL RPC also rejects singer self-votes.

The second singer's microphone must be connected through the app's existing LiveKit/voice transport from the successful join callback; this module does not create a parallel audio transport. Attach create/advance/end to the current Party Room queue lifecycle and keep using the existing karaoke player.
