import 'package:flutter/material.dart';
import 'widgets/noble_animated_avatar_frame.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'me_profile_screen.dart';
import 'profile_frame_center_screen.dart';
import 'widgets/noble_fire_effects.dart';

/// Public profile stays synchronized with the canonical Supabase profile row.
class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;

  Future<String?> _loadFamilyName() async {
    try {
      final member = await Supabase.instance.client.from('family_members')
          .select('families(tag)').eq('user_id', userId).maybeSingle();
      final family = member?['families'];
      return family is Map ? family['tag']?.toString() : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Map<String, dynamic>>>(
    stream: Supabase.instance.client.from('profiles')
        .stream(primaryKey: ['id']).eq('id', userId),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(appBar: AppBar(),
          body: const Center(child: Text('This profile is unavailable.')));
      }
      if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }

      final p = snapshot.data!.first;
      final expiryRaw = p['vip_expires_at']?.toString();
      final expiry = expiryRaw == null ? null : DateTime.tryParse(expiryRaw);
      final vipLevel = (p['vip_level'] as num?)?.toInt() ?? 0;
      final vipActive = vipLevel > 0 && (expiry == null || expiry.isAfter(DateTime.now()));

      return FutureBuilder<String?>(
        future: _loadFamilyName(),
        builder: (context, familySnapshot) {
          final familyName = familySnapshot.data;
          final currentUser = Supabase.instance.client.auth.currentUser;
          final isOwnProfile = currentUser != null && currentUser.id == userId;
          final isOwnDeveloperProfile = isOwnProfile &&
              currentUser.appMetadata['isAppDeveloper'] == true;
          return MeProfileScreen(
            isOwnProfile: isOwnProfile,
            nickname: (p['display_name'] ?? p['username'] ?? 'Sargam Singer').toString(),
            userUid: (p['sid'] ?? p['id'] ?? userId).toString(),
            level: (p['level'] as num?)?.toInt() ?? 1,
            vipLevel: vipLevel,
            vipActive: vipActive,
            hasFamily: familyName?.trim().isNotEmpty == true,
            familyName: familyName,
            avatarUrl: p['avatar_url'] as String?,
            coverUrl: p['cover_url'] as String?,
            bio: p['bio'] as String? ?? '',
            profileId: (p['id'] ?? userId).toString(),
            honorBadges: p['profile_honor_badges'] is List
                ? List<dynamic>.from(p['profile_honor_badges'] as List)
                : const [],
            nobleProfileFrame: royalNobleColors.containsKey(p['equipped_noble_profile_frame']?.toString()) ? p['equipped_noble_profile_frame'].toString() : 'none',
            profileFrameId: p['equipped_profile_frame_id']?.toString() ?? '01',
            onOpenFrameCenter: isOwnProfile ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProfileFrameCenterScreen(avatarUrl: p['avatar_url'] as String?, nickname: (p['display_name'] ?? p['username'] ?? 'Sargam Singer').toString()))) : null,
            nobleTier: isNobleTier(p['equipped_noble_tier']?.toString())
                ? p['equipped_noble_tier'].toString() : 'none',
            hasActiveAvatarFrame: p['has_active_avatar_frame'] == true ||
                p['has_active_room_level_frame'] == true,
            followers: (p['followers_count'] as num?)?.toInt() ?? 0,
            following: (p['following_count'] as num?)?.toInt() ?? 0,
            rank: (p['rank'] as num?)?.toInt() ?? 0,
            gifts: (p['gift_count'] as num?)?.toInt() ?? 0,
            isDeveloper: p['is_developer'] == true || isOwnDeveloperProfile,
            isAppDeveloper: isOwnDeveloperProfile,
            isOfficial: p['is_official'] == true,
            hasTrendingSong: p['has_trending_song'] == true,
            isTopSpender: p['is_top_spender'] == true,
          );
        },
      );
    },
  );
}
