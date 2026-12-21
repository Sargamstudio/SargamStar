import 'package:flutter/material.dart';

class ProfileBottomSheet extends StatelessWidget {
  const ProfileBottomSheet({
    super.key,
    required this.followers,
    required this.following,
    required this.rank,
    required this.gifts,
    required this.hasFamily,
    this.familyName,
    this.familyRole,
    this.familyThumbnailUrl,
    this.onFamilyTap,
    this.onAction,
    this.onTabChanged,
    this.onSing,
    this.selectedTab = 0,
  });

  final int followers, following, rank, gifts;
  final bool hasFamily;
  final String? familyName, familyRole, familyThumbnailUrl;
  final VoidCallback? onFamilyTap;
  final ValueChanged<String>? onAction;
  final ValueChanged<int>? onTabChanged;
  final VoidCallback? onSing;
  final int selectedTab;

  static const coral = Color(0xFFFF5A79);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 13),
        child: Row(children: [
          _Stat(value: _compact(followers), label: 'Followers'),
          _Stat(value: _compact(following), label: 'Following'),
          _Stat(value: _compact(rank), label: 'Rank', suffix: '+5'),
          _Stat(value: _compact(gifts), label: 'Gifts'),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: InkWell(
          onTap: onFamilyTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 70, padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0F3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              _familyImage(),
              const SizedBox(width: 10),
              Expanded(child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hasFamily ? (familyName?.trim().isNotEmpty == true ? familyName!.trim() : 'My Family') : 'Join a Family',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF332B32), fontSize: 13, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text(hasFamily ? (familyRole?.trim().isNotEmpty == true ? familyRole!.trim() : 'Member') : 'Find your music family',
                    style: const TextStyle(color: Color(0xFFCE8397), fontSize: 10, fontWeight: FontWeight.w700)),
                ],
              )),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFD68AA0)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: SizedBox(
          height: 82,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              _Action(icon: Icons.mic_none_rounded, label: 'DRAFTS', onTap: () => onAction?.call('drafts')),
              _Action(icon: Icons.library_music_outlined, label: 'MY SONGS', onTap: () => onAction?.call('my_songs')),
              _Action(icon: Icons.workspace_premium_outlined, label: 'VIP CENTER', onTap: () => onAction?.call('vip_center')),
              _Action(icon: Icons.notifications_active_outlined, label: 'DAILY TASK', onTap: () => onAction?.call('daily_task')),
              _Action(icon: Icons.sports_esports_outlined, label: 'GAME', onTap: () => onAction?.call('game')),
              _Action(icon: Icons.emoji_events_outlined, label: 'BADGE', onTap: () => onAction?.call('badge')),
              _Action(icon: Icons.monetization_on_outlined, label: 'RECHARGE', onTap: () => onAction?.call('recharge')),
              _Action(icon: Icons.people_outline_rounded, label: 'FRIENDSHIP', onTap: () => onAction?.call('friendship')),
              _Action(icon: Icons.auto_awesome_rounded, label: 'FRAME', onTap: () => onAction?.call('profile_frames')),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Stack(clipBehavior: Clip.none, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(7, 0, 7, 0),
          child: Row(children: List.generate(5, (i) {
            const labels = ['Homepage', 'Moment', 'Playlist', 'Cover', 'Duet'];
            return Expanded(child: InkWell(
              onTap: () => onTabChanged?.call(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontWeight: selectedTab == i ? FontWeight.w900 : FontWeight.w500,
                      color: selectedTab == i ? const Color(0xFF29252A) : const Color(0xFF99939A))),
                  const SizedBox(height: 5),
                  if (selectedTab == i) Container(width: 17, height: 2.5,
                    decoration: BoxDecoration(color: coral, borderRadius: BorderRadius.circular(4))),
                ]),
              ),
            ));
          })),
        ),
        Positioned(right: 9, top: -18, child: Material(
          color: coral, shape: const CircleBorder(), elevation: 4,
          child: InkWell(onTap: onSing, customBorder: const CircleBorder(),
            child: const SizedBox(width: 42, height: 42,
              child: Icon(Icons.add_rounded, color: Colors.white, size: 28)),
          ),
        )),
      ]),
    ]),
  );

  Widget _familyImage() {
    final url = familyThumbnailUrl?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: url.isNotEmpty
        ? Image.network(url, width: 46, height: 46, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _familyFallback())
        : _familyFallback(),
    );
  }

  Widget _familyFallback() => Container(
    width: 46, height: 46, color: const Color(0xFFE9D2D9),
    alignment: Alignment.center,
    child: const Icon(Icons.groups_rounded, color: Color(0xFFB66A83), size: 25),
  );

  static String _compact(int value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
    return value.toString();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.suffix});
  final String value, label;
  final String? suffix;
  @override
  Widget build(BuildContext context) => Expanded(child: Column(children: [
    Row(mainAxisSize: MainAxisSize.min, children: [
      Text(value, style: const TextStyle(color: Color(0xFF28242A), fontSize: 15, fontWeight: FontWeight.w900)),
      if (suffix != null) ...[
        const SizedBox(width: 3),
        Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(color: ProfileBottomSheet.coral, borderRadius: BorderRadius.circular(7)),
          child: Text(suffix!, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900))),
      ],
    ]),
    const SizedBox(height: 5),
    Text(label, style: const TextStyle(color: Color(0xFF5D5860), fontSize: 10)),
  ]));
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, this.onTap});
  final IconData icon; final String label; final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(
    onTap: onTap,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: ProfileBottomSheet.coral, size: 22),
      const SizedBox(height: 7),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Color(0xFF8C858D), fontSize: 9, fontWeight: FontWeight.w500)),
    ]),
  ));
}
