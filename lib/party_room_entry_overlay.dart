import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'entry_effect_painters.dart';
import 'noble_entry_video_player.dart';

class PartyRoomEntryOverlay extends StatefulWidget {
  const PartyRoomEntryOverlay({super.key, required this.roomId});
  final String roomId;
  @override
  State<PartyRoomEntryOverlay> createState() => _PartyRoomEntryOverlayState();
}

class _PartyRoomEntryOverlayState extends State<PartyRoomEntryOverlay> {
  RealtimeChannel? channel;
  Map<String, dynamic>? current;
  Timer? timer;
  String? lastId;

  @override
  void initState() { super.initState(); _listen(); }

  @override
  void didUpdateWidget(covariant PartyRoomEntryOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId != widget.roomId) { _stop(); _listen(); }
  }

  void _listen() {
    channel = Supabase.instance.client
        .channel('noble-entry-' + widget.roomId)
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'noble_entry_events',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'room_id',
          value: widget.roomId,
        ),
        callback: (payload) {
          final row = payload.newRecord;
          final id = row['id']?.toString();
          if (id == null || id == lastId || !mounted) return;
          lastId = id;
          setState(() => current = Map<String, dynamic>.from(row));
          timer?.cancel();
          timer = Timer(const Duration(seconds: 8), () {
            if (mounted) setState(() => current = null);
          });
        },
      ).subscribe();
  }

  void _stop() {
    timer?.cancel();
    final oldChannel = channel;
    channel = null;
    if (oldChannel != null) Supabase.instance.client.removeChannel(oldChannel);
  }

  @override
  void dispose() { _stop(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final event = current;
    if (event == null) return const SizedBox.shrink();
    final code = event['effect_code']?.toString() ?? 'celestial_dragon';
    final name = event['display_name']?.toString() ?? 'Singer';
    final avatar = event['avatar_url']?.toString() ?? '';
    final vip = (event['vip_level'] as num?)?.toInt() ?? 0;
    final useVideo = code == 'celestial_dragon' ||
        code == 'fire_dragon' || code == 'cyber_mecha';

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (useVideo)
              NobleEntryVideoPlayer(
                key: ValueKey('noble-video-' + (event['id']?.toString() ?? '')),
                effectCode: code,
              )
            else
              NobleEntryEffectPlayer(
                key: ValueKey('noble-' + (event['id']?.toString() ?? '')),
                effectId: code,
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 75, left: 18, right: 18),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      colors: [Color(0xEE6D101C), Color(0xEE2B142E)],
                    ),
                    border: Border.all(color: const Color(0xFFFFD76A), width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Color(0xAAFFD700), blurRadius: 22),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 21,
                        backgroundImage: avatar.isEmpty ? null : CachedNetworkImageProvider(avatar, maxWidth: 100, maxHeight: 100),
                        child: avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(name, style: const TextStyle(
                              color: Color(0xFFFF526F), fontSize: 15,
                              fontWeight: FontWeight.w900,
                            )),
                            Text(
                              (nobleEffectTitles[code] ?? 'Noble Entry') +
                                  (vip > 0 ? ' • VIP $vip' : ' • NOBLE'),
                              style: const TextStyle(
                                color: Color(0xFFFFE7A0), fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xEEFFF0C2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.chat_bubble, size: 14, color: Color(0xFF7B2637)),
                            SizedBox(width: 5),
                            Text('Joined!', style: TextStyle(
                              color: Color(0xFF7B2637),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> publishNobleEntryOnRoomJoin({required String roomId}) async {
  final db = Supabase.instance.client;
  final user = db.auth.currentUser;
  if (user == null) return;

  final profile = await db.from('profiles')
      .select('display_name,avatar_url,vip_level,active_entry_effect')
      .eq('id', user.id)
      .maybeSingle();
  final code = profile?['active_entry_effect']?.toString();
  if (code == null || !nobleEffectTitles.containsKey(code)) return;

  final owned = await db.from('noble_entry_effects')
      .select('effect_code,expires_at')
      .eq('user_id', user.id)
      .eq('effect_code', code)
      .maybeSingle();
  if (owned == null || DateTime.tryParse(owned['expires_at']?.toString() ?? '')?.isAfter(DateTime.now().toUtc()) != true) return;

  final vip = (profile?['vip_level'] as num?)?.toInt() ?? 0;
  await db.from('noble_entry_events').insert({
    'room_id': roomId,
    'user_id': user.id,
    'effect_code': code,
    'display_name': profile?['display_name'] ?? 'Singer',
    'avatar_url': profile?['avatar_url'] ?? '',
    'vip_level': vip.clamp(0, 4),
  });
}
