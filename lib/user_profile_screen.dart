import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'me_profile_screen.dart';

/// Public profile opened from chat avatars and names.
class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.userId});

  final String userId;

  Future<Map<String, dynamic>?> _loadProfile() async {
    final client = Supabase.instance.client;
    final row = await client.from('profiles').select('*').eq('id', userId).maybeSingle();
    if (row == null) return null;

    String? familyName;
    try {
      final member = await client.from('family_members')
          .select('families(tag)').eq('user_id', userId).maybeSingle();
      final family = member?['families'];
      if (family is Map) familyName = family['tag']?.toString();
    } catch (_) {
      // Family details are optional; keep the public profile available.
    }

    return <String, dynamic>{...row, 'public_family_name': familyName};
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _loadProfile(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError || snapshot.data == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('This profile is unavailable.')),
        );
      }

      final p = snapshot.data!;
      final nickname = (p['display_name'] ?? p['username'] ?? 'Sargam Singer').toString();
      final expiryRaw = p['vip_expires_at']?.toString();
      final expiry = expiryRaw == null ? null : DateTime.tryParse(expiryRaw);
      final vipLevel = (p['vip_level'] as num?)?.toInt() ?? 0;
      final vipActive = vipLevel > 0 && (expiry == null || expiry.isAfter(DateTime.now()));
      return MeProfileScreen(
        nickname: nickname,
        userUid: (p['sid'] ?? p['id'] ?? userId).toString(),
        level: (p['level'] as num?)?.toInt() ?? 1,
        vipLevel: vipLevel,
        vipActive: vipActive,
        hasFamily: (p['public_family_name'] as String?)?.trim().isNotEmpty == true,
        familyName: p['public_family_name'] as String?,
        avatarUrl: p['avatar_url'] as String?,
        coverUrl: p['cover_url'] as String?,
        hasActiveAvatarFrame: p['has_active_avatar_frame'] == true ||
            p['has_active_room_level_frame'] == true,
        followers: (p['followers_count'] as num?)?.toInt() ?? 0,
        following: (p['following_count'] as num?)?.toInt() ?? 0,
        rank: (p['rank'] as num?)?.toInt() ?? 0,
        gifts: (p['gift_count'] as num?)?.toInt() ?? 0,
        isDeveloper: p['is_developer'] == true,
        isOfficial: p['is_official'] == true,
        hasTrendingSong: p['has_trending_song'] == true,
        isTopSpender: p['is_top_spender'] == true,
      );
    },
  );
}
