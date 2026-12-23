import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'starmaker_badge_row.dart';
import 'verified_singer_banner.dart';
import 'profile_bottom_sheet.dart';
import 'widgets/galaxy_cover_background.dart';
import 'widgets/noble_fire_effects.dart';
import 'widgets/noble_enhanced_name_widget.dart';
import 'widgets/noble_animated_avatar_frame.dart';
import 'widgets/noble_honor_badges.dart';
import 'widgets/profile_frame_avatar.dart';

/// Reusable 2020–2021-style Me screen. Connect these properties to the signed-in
/// account/profile service; it deliberately contains no Firebase dependency.
class MeProfileScreen extends StatelessWidget {
  const MeProfileScreen({
    super.key,
    required this.nickname,
    required this.userUid,
    required this.level,
    required this.vipLevel,
    required this.vipActive,
    required this.hasFamily,
    this.familyName,
    this.familyRole,
    this.familyThumbnailUrl,
    this.avatarUrl,
    this.coverUrl,
    this.bio = '',
    this.nobleTier = 'none',
    this.nobleProfileFrame = 'none',
    this.profileFrameId = '01',
    this.profileId = '',
    this.honorBadges = const [],
    this.hasActiveAvatarFrame = false,
    this.isVerifiedSinger = false,
    this.isDeveloper = false,
    this.isAppDeveloper = false,
    this.isOwnProfile = false,
    this.isOfficial = false,
    this.hasTrendingSong = false,
    this.isTopSpender = false,
    this.verifiedDetail,
    this.followers = 0,
    this.following = 0,
    this.rank = 0,
    this.gifts = 0,
    this.onEditNickname,
    this.onEditAvatar,
    this.onOpenFrameCenter,
    this.onAction,
    this.onFamilyTap,
    this.onTabChanged,
    this.onSing,
    this.selectedTab = 0,
  });

  final String nickname, userUid;
  final int level, vipLevel;
  final bool vipActive, hasFamily, hasActiveAvatarFrame, isVerifiedSinger;
  final bool isDeveloper, isOfficial, hasTrendingSong, isTopSpender, isAppDeveloper, isOwnProfile;
  final String? familyName, familyRole, familyThumbnailUrl, avatarUrl, coverUrl, verifiedDetail;
  final String bio, nobleTier, profileId, nobleProfileFrame, profileFrameId;
  final List<dynamic> honorBadges;
  final int followers, following, rank, gifts, selectedTab;
  final VoidCallback? onEditNickname, onEditAvatar, onOpenFrameCenter, onFamilyTap, onSing;
  final ValueChanged<String>? onAction;
  final ValueChanged<int>? onTabChanged;

  static const vipRed = Color(0xFFFF3B5C);

  @override
  Widget build(BuildContext context) {
    final name = nickname.trim().isEmpty ? 'Sargam Singer' : nickname.trim();
    final uid = userUid.trim();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(children: [
        Positioned(top: 0, left: 0, right: 0, height: 250, child: _cover()),
        SafeArea(child: Column(children: [
          Expanded(child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 132, height: 132, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    InkWell(onTap: onEditAvatar, borderRadius: BorderRadius.circular(60),
                      child: ProfileFrameAvatar(frameId: profileFrameId, size: 104, avatar: _avatarPhoto())),
                    if (isOwnProfile && onOpenFrameCenter != null)
                      Positioned(right: 1, bottom: 3, child: Material(
                        color: const Color(0xFF211A31), shape: const CircleBorder(),
                        child: InkWell(customBorder: const CircleBorder(), onTap: onOpenFrameCenter,
                          child: const Padding(padding: EdgeInsets.all(9),
                            child: Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD36A), size: 19))),
                      )),
                  ])),
                  const SizedBox(height: 13),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: NobleEnhancedNameWidget(name: name, tier: nobleTier,
                      style: TextStyle(color: vipActive && vipLevel >= 1 ? vipRed : Colors.white,
                        fontSize: 19, fontWeight: FontWeight.w900))),
                    const SizedBox(width: 7),
                    InkWell(onTap: onEditNickname, child: const Icon(Icons.edit_rounded, size: 15, color: Colors.white)),
                  ]),
                  const SizedBox(height: 3),
                  InkWell(
                    onTap: uid.isEmpty ? null : () async {
                      await Clipboard.setData(ClipboardData(text: uid));
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('UID copied')),
                      );
                    },
                    child: Text('ID: $uid', style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                  ),
                  const SizedBox(height: 6),
                  StarMakerBadgeRow(level: level, vipLevel: vipLevel, vipActive: vipActive,
                    hasFamily: hasFamily, familyName: familyName),
                  VerifiedSingerBanner(isVerifiedSinger: isVerifiedSinger, detail: verifiedDetail),
                  if (isOwnProfile && !isOfficial)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFF172B63),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          try {
                            final response = await Supabase.instance.client.functions.invoke(
                              'sargam-account-admin',
                              body: {'action': 'activate_my_official'},
                            );
                            final data = response.data;
                            if (!context.mounted) return;
                            final ok = data is Map && data['success'] == true && data['official'] == true;
                            final message = ok
                                ? 'Official status activated. Profile is updating.'
                                : (data is Map ? (data['error']?.toString() ?? 'Could not activate Official status.') : 'Could not activate Official status.');
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Official activation failed: $e')),
                            );
                          }
                        },
                        icon: const Icon(Icons.verified, size: 17),
                        label: const Text('Activate Official ID'),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 20),
              ProfileBottomSheet(
                followers: followers, following: following, rank: rank, gifts: gifts,
                hasFamily: hasFamily, familyName: familyName, familyRole: familyRole,
                familyThumbnailUrl: familyThumbnailUrl, onFamilyTap: onFamilyTap,
                onAction: onAction, onTabChanged: onTabChanged, onSing: onSing,
                selectedTab: selectedTab,
              ),
              if (profileId.isNotEmpty)
                NobleHonorBadges(
                  profileId: profileId,
                  initialBadges: honorBadges,
                  equippedTier: nobleTier,
                  isOwner: isOwnProfile,
                ),
            ]),
          )),
        ])),
      ]),
    );
  }

  Widget _cover() {
    if (isDeveloper || isAppDeveloper || isOfficial || hasTrendingSong || isTopSpender) {
      return RepaintBoundary(child: GalaxyCoverBackground(
        isDeveloper: isDeveloper || isAppDeveloper, isOfficial: isOfficial,
        hasTrendingSong: hasTrendingSong, isTopSpender: isTopSpender,
        height: 250,
      ));
    }
    final url = coverUrl?.trim() ?? '';
    if (url.isNotEmpty) return CachedNetworkImage(imageUrl: url, fit: BoxFit.cover,
      memCacheWidth: 800, memCacheHeight: 1200,
      placeholder: (_, __) => _coverFallback(),
      errorWidget: (_, __, ___) => _coverFallback());
    return _coverFallback();
  }

  Widget _coverFallback() => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF35313A), Color(0xFF15131A)],
    )),
  );

  Widget _avatarPhoto() {
    final url = avatarUrl?.trim() ?? '';
    return url.isEmpty
      ? const CircleAvatar(radius: 36, backgroundColor: Color(0xFF51435F),
          child: Icon(Icons.person, color: Colors.white, size: 38))
      : SizedBox(width: 72, height: 72, child: ClipOval(child: CachedNetworkImage(
          imageUrl: url, fit: BoxFit.cover, alignment: Alignment.topCenter,
          memCacheWidth: 180, memCacheHeight: 180,
          errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF51435F),
            child: Icon(Icons.person, color: Colors.white, size: 38)))));
  }

  Widget _avatar() {
    final photo = _avatarPhoto();
    if (!hasActiveAvatarFrame) return InkWell(onTap: onEditAvatar, child: photo);
    return InkWell(onTap: onEditAvatar, child: Stack(alignment: Alignment.center, children: [
      Container(width: 92, height: 92, decoration: const BoxDecoration(shape: BoxShape.circle,
        gradient: SweepGradient(colors: [Color(0xFFFFE7A0), Color(0xFFB77B20), Color(0xFFFFF0B5), Color(0xFFB77B20), Color(0xFFFFE7A0)]))),
      Container(width: 78, height: 78, padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF5A3D17)),
        child: ClipOval(child: photo)),
    ]));
  }
}
