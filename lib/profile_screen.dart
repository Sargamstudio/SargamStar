import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/profile_service.dart';
import 'services/recording_cloud_service.dart';

String generate16DigitSid() {
  final r = Random.secure();
  return (r.nextInt(9) + 1).toString() +
      List.generate(15, (_) => r.nextInt(10).toString()).join();
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const coral = Color(0xFFFF5A79);
  static const ink = Color(0xFF25232B);
  static const muted = Color(0xFF9997A0);
  static const gold = Color(0xFFFFD700);

  String name = 'Sargam Singer';
  String sid = '';
  String bio = 'Music is my passion';
  String? avatarUrl;
  String? coverUrl;
  int level = 1, exp = 0, coins = 0, diamonds = 0;
  int followers = 0, following = 0, gifts = 0;
  bool checkedIn = false;
  int tab = 0;
  bool busy = true;
  List<Map<String, dynamic>> songs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic>? profile;
    Map<String, int>? stats;
    Map<String, int>? progress;
    List<Map<String, dynamic>>? recordings;
    try {
      final service = ProfileService();
      profile = await service.loadProfileDetails();
      stats = await service.loadAccountStats();
      progress = await service.loadProgress();
      recordings = await RecordingCloudService().loadMyRecordings();
    } catch (_) {}
    var savedSid = profile?['sid'] as String?;
    if (savedSid == null || !RegExp(r'^[0-9]{16}$').hasMatch(savedSid)) {
      savedSid = prefs.getString('sargam_profile_sid');
      if (savedSid == null || !RegExp(r'^[0-9]{16}$').hasMatch(savedSid)) {
        savedSid = generate16DigitSid();
        await prefs.setString('sargam_profile_sid', savedSid);
      }
    }
    if (!mounted) return;
    setState(() {
      sid = savedSid!;
      name = profile?['display_name'] as String? ??
          Supabase.instance.client.auth.currentUser?.userMetadata?['display_name'] as String? ??
          'Sargam Singer';
      bio = profile?['bio'] as String? ?? bio;
      avatarUrl = profile?['avatar_url'] as String?;
      coverUrl = profile?['cover_url'] as String?;
      followers = stats?['followers'] ?? 0;
      following = stats?['following'] ?? 0;
      gifts = stats?['gift_value'] ?? 0;
      coins = stats?['coins'] ?? 0;
      diamonds = stats?['diamonds'] ?? 0;
      level = progress?['level'] ?? 1;
      exp = progress?['exp'] ?? 0;
      checkedIn = progress?['checkin'] == 1;
      songs = recordings ?? [];
      busy = false;
    });
  }

  void _notice(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _copySid() async {
    await Clipboard.setData(ClipboardData(text: sid));
    _notice('16-Digit SID Copied!');
  }

  Future<void> _editProfile() async {
    final n = TextEditingController(text: name);
    final b = TextEditingController(text: bio);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(c).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Edit Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextField(controller: n, maxLength: 28, decoration: const InputDecoration(labelText: 'Username')),
          TextField(controller: b, maxLength: 160, decoration: const InputDecoration(labelText: 'Bio')),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
          ]),
        ]),
      ),
    );
    if (ok == true) {
      try {
        await ProfileService().saveProfileDetails(
          displayName: n.text.trim(), bio: b.text.trim(), gender: 'Prefer not to say', age: null,
        );
        if (mounted) setState(() { name = n.text.trim(); bio = b.text.trim(); });
        _notice('Profile updated');
      } catch (e) { _notice('Could not save profile: ' + e.toString()); }
    }
    n.dispose();
    b.dispose();
  }

  Future<void> _sheet(String title, String description, {Widget? child}) async {
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(5)))),
          const SizedBox(height: 18),
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ink)),
          const SizedBox(height: 8),
          Text(description, style: const TextStyle(color: muted, height: 1.4)),
          if (child != null) ...[const SizedBox(height: 16), child],
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))),
        ]),
      )),
    );
  }

  Future<void> _levelSheet() => _sheet('User Level & EXP',
      'Level ' + level.toString() + ' • ' + exp.toString() + ' / 2000 EXP to reach the next level.',
      child: _progress(exp / 2000));
  Future<void> _vipSheet() => _sheet('VIP Privileges', 'VIP status and paid privileges are account-dependent. Your current VIP membership is not connected to this profile yet.');
  Future<void> _wealthSheet() => _sheet('Wealth Level', 'Your wealth level is calculated from verified gift transactions. Current wallet: ' + diamonds.toString() + ' diamonds.');
  Future<void> _verifiedSheet() => _sheet('Verified Singer', 'Verification should be granted only after the account meets the platform’s published eligibility and identity checks. This profile does not claim external StarMaker verification.');
  Future<void> _friendshipSheet() => _sheet('Friendship / CP', 'Bestie and Couple (CP) slots are not connected to a live friendship service yet.');
  Future<void> _familySheet() => _sheet('Family Hub & EXP', 'Family membership, captain role, family rank and family EXP require a connected family backend. The card shown is a visual sample, not a real membership.');
  Future<void> _applicationsSheet() => _sheet('Applications', 'Pending friend and family applications will appear here when request services are connected.');
  Future<void> _addTag() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      title: const Text('Add interest tag'),
      content: TextField(controller: controller, maxLength: 24, decoration: const InputDecoration(hintText: 'e.g. Classical music')),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Add'))],
    ));
    if (value != null && value.isNotEmpty && mounted) setState(() => tags.add(value));
    controller.dispose();
  }

  final List<String> tags = ['Singing', 'Music', 'Sensitive, Romantic'];

  Widget _progress(double value) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: LinearProgressIndicator(value: value.clamp(0.0, 1.0), minHeight: 9, color: coral, backgroundColor: const Color(0xFFFFE4EA)),
  );

  Widget _pill(String text, Color color, Color foreground, VoidCallback action) => InkWell(
    onTap: action, borderRadius: BorderRadius.circular(14),
    child: Container(margin: const EdgeInsets.only(right: 5), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
      child: Text(text, style: TextStyle(color: foreground, fontSize: 10, fontWeight: FontWeight.w900))),
  );

  Widget _avatar(double radius) => CircleAvatar(
    radius: radius, backgroundColor: const Color(0xFF51435F),
    backgroundImage: avatarUrl == null || avatarUrl!.isEmpty ? null : NetworkImage(avatarUrl!),
    child: avatarUrl == null || avatarUrl!.isEmpty ? Icon(Icons.person, size: radius, color: Colors.white70) : null,
  );

  Widget _cover() => Container(
    height: 390, width: double.infinity,
    decoration: BoxDecoration(
      image: coverUrl != null && coverUrl!.isNotEmpty
        ? DecorationImage(image: NetworkImage(coverUrl!), fit: BoxFit.cover)
        : null,
      gradient: coverUrl == null || coverUrl!.isEmpty
        ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF30283D), Color(0xFF11111C)])
        : null,
    ),
    child: Stack(fit: StackFit.expand, children: [
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black26, Colors.black87]))),
      SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: Row(children: [
          IconButton(onPressed: () { if (Navigator.canPop(context)) Navigator.pop(context); }, icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20)),
          const Spacer(),
          _topIcon(Icons.person_add_alt_1_outlined, () => _sheet('Add Friend', 'Search and send friend requests after the friend service is connected.')),
          const SizedBox(width: 8),
          InkWell(onTap: () => _sheet('Facebook', 'Facebook account linking is not configured.'), child: const CircleAvatar(radius: 14, backgroundColor: Colors.white, child: Icon(Icons.facebook, color: Color(0xFF1877F2), size: 20))),
          const SizedBox(width: 12),
          _topIcon(Icons.ios_share, () async { await Clipboard.setData(ClipboardData(text: 'SargamStar: ' + name + ' • ID: ' + sid)); _notice('Profile link details copied.'); }),
          const SizedBox(width: 12),
          _topIcon(Icons.settings_outlined, () => _sheet('Settings', 'Account settings are managed by your SargamStar account.')),
        ]),
      )),
      Positioned(left: 20, right: 16, top: 88, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
          Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: gold, width: 3), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10)]), child: _avatar(35)),
          Positioned(bottom: -7, child: Transform.rotate(angle: .785, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: const Color(0xFF25C8E8), border: Border.all(color: gold, width: 1.5), borderRadius: BorderRadius.circular(2)))))
        ]),
        const SizedBox(height: 13),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900))),
          const SizedBox(width: 7),
          InkWell(onTap: _editProfile, borderRadius: BorderRadius.circular(6), child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.edit_note, color: Colors.white, size: 18))),
        ]),
        const SizedBox(height: 4),
        InkWell(onTap: _copySid, child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('ID: ' + sid, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 5), const Icon(Icons.copy, color: Colors.white70, size: 13),
        ])),
        const SizedBox(height: 9),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          _pill('🎙 ' + level.toString(), const Color(0xFFFF5722), Colors.white, _levelSheet),
          _pill('👍 VIP 4', const Color(0xFF3E2723), gold, _vipSheet),
          _pill('💎 17', const Color(0xFF00BCD4), Colors.white, _wealthSheet),
          _pill('🔥 FB ✨', const Color(0xFF673AB7), Colors.white, () => _sheet('Event tag', 'Event and clan labels are decorative until connected to events.')),
        ])),
        const SizedBox(height: 8),
        InkWell(onTap: _verifiedSheet, borderRadius: BorderRadius.circular(20), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFFF6B4A), borderRadius: BorderRadius.circular(20)), child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.verified_user, color: Colors.white, size: 15), SizedBox(width: 6),
          Flexible(child: Text('Verified Singer ; Party Guru of Room 1264095', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
        ]))),
        const SizedBox(height: 8),
        Wrap(spacing: 5, runSpacing: 5, children: [
          ...tags.map((t) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withOpacity(.18), borderRadius: BorderRadius.circular(16)), child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10)))),
          InkWell(onTap: _addTag, child: Container(width: 25, height: 25, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white24, shape: BoxShape.circle), child: const Icon(Icons.add, color: Colors.white, size: 16))),
        ]),
        const SizedBox(height: 8),
        InkWell(onTap: _friendshipSheet, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withOpacity(.18), borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [
          const CircleAvatar(radius: 8, backgroundColor: Color(0xFFFFB7C9), child: Icon(Icons.person, size: 10, color: Colors.white)),
          Transform.translate(offset: const Offset(-4, 0), child: const CircleAvatar(radius: 8, backgroundColor: Color(0xFF8ABCEB), child: Icon(Icons.person, size: 10, color: Colors.white))),
          const Text('Friendship', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ]))),
      ])),
    ]),
  );

  Widget _topIcon(IconData icon, VoidCallback action) => IconButton(onPressed: action, icon: Icon(icon, color: Colors.white, size: 21), padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 28, minHeight: 34));

  Widget _stat(String value, String label, {bool rank = false, required VoidCallback onTap}) => Expanded(child: InkWell(onTap: onTap, child: Column(children: [
    Stack(clipBehavior: Clip.none, children: [
      Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
      if (rank) Positioned(right: -18, top: -5, child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFFF4081), borderRadius: BorderRadius.circular(7)), child: const Text('+5', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)))),
    ]),
    const SizedBox(height: 4), Text(label, style: const TextStyle(color: muted, fontSize: 11)),
  ])));

  Widget _familyCard() => InkWell(onTap: _familySheet, child: Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFFFFF0F3), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFFFC9D7), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.groups_rounded, color: Color(0xFFDF5278), size: 29)),
        Positioned(right: -4, top: -5, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: coral, borderRadius: BorderRadius.circular(8)), child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)))),
      ]),
      const SizedBox(width: 11),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("🔥 FireBee's 🐝", style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
        SizedBox(height: 6),
        Row(children: [
          _tinyTag('Captain', Color(0xFFFFD6E0), Color(0xFFD94B73)),
          SizedBox(width: 5), _tinyTag('Boss', Color(0xFFD6ECFF), Color(0xFF3987C8)),
        ]),
      ])),
      const Icon(Icons.chevron_right, color: Color(0xFFAAA6AD), size: 25),
    ]),
  ));

  Widget _gridItem(String label, IconData icon, VoidCallback action) => InkWell(
    onTap: action, borderRadius: BorderRadius.circular(12),
    child: SizedBox(height: 78, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: coral, size: 26),
      const SizedBox(height: 7),
      Text(label, maxLines: 1, style: const TextStyle(color: Color(0xFF77747C), fontSize: 10, letterSpacing: .3, fontWeight: FontWeight.w700)),
    ])),
  );

  Widget _shortcutGrid() => Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Column(children: [
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4, mainAxisSpacing: 2, childAspectRatio: 1.12, children: [
      _gridItem('DRAFTS', Icons.mic_none_outlined, () => _sheet('Drafts', 'Local unfinished recordings saved on this device will appear here.')),
      _gridItem('MY SONGS', Icons.audio_file_outlined, () => _sheet('My Songs', songs.isEmpty ? 'No cloud recordings found.' : songs.map((s) => (s['title'] ?? 'Recording').toString()).join('\n'))),
      _gridItem('RINGTONES', Icons.notifications_active_outlined, () => _sheet('Ringtones', 'Ringtone trimming and setting as a phone ringtone require audio editing and device permissions; this feature is not enabled yet.')),
      _gridItem('DAILY TASK', Icons.event_available_outlined, _dailyTask),
      _gridItem('GAME', Icons.sports_esports_outlined, () => _sheet('Mini-Games', 'Mini-games are not connected yet.')),
      _gridItem('BADGE', Icons.military_tech_outlined, () => _sheet('Achievement Badges', 'Badges will be awarded from verified SargamStar achievements. No unearned badges are shown.')),
      _gridItem('RECHARGE', Icons.monetization_on_outlined, () => _sheet('Coins & Diamonds Wallet', 'Coins: ' + coins.toString() + '\nDiamonds: ' + diamonds.toString() + '\nRecharge payment is not started from this preview.')),
      _gridItem('FRIENDSHIP', Icons.diversity_1_outlined, _friendshipSheet),
    ]),
    const SizedBox(height: 4),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text('•', style: TextStyle(color: coral, fontSize: 20)),
      Text('  •  •', style: TextStyle(color: Colors.grey.shade300, fontSize: 20)),
    ]),
  ]));

  Future<void> _dailyTask() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, refresh) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Daily Check-in & EXP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8), Text(exp.toString() + ' / 2000 EXP'),
          const SizedBox(height: 8), _progress(exp / 2000),
          const SizedBox(height: 16),
          ListTile(leading: const Icon(Icons.calendar_today, color: coral), title: const Text('Daily Check-in'), trailing: checkedIn ? const Icon(Icons.check_circle, color: Colors.green) : FilledButton(onPressed: () async {
            try {
              final result = await ProfileService().completeDailyTask('checkin');
              if (!mounted) return;
              setState(() { exp = result['exp'] ?? exp; level = result['level'] ?? level; checkedIn = true; });
              refresh(() {});
              _notice('Daily check-in completed');
            } catch (e) { _notice('Check-in failed: ' + e.toString()); }
          }, child: const Text('Check in'))),
          const Text('Target: 1650 / 2000 EXP is the sample shown in the requested design; your actual progress is displayed above.', style: TextStyle(color: muted, fontSize: 11)),
        ]),
      ))));
  }

  Widget _tabs() => Container(color: Colors.white, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: List.generate(6, (i) {
    const labels = ['Homepage', 'Moment', 'Playlist', 'Cover', 'Duet', 'Short'];
    final active = tab == i;
    return InkWell(onTap: () => setState(() => tab = i), child: Container(padding: const EdgeInsets.fromLTRB(17, 13, 17, 11), decoration: BoxDecoration(border: Border(bottom: BorderSide(color: active ? coral : Colors.transparent, width: 2))), child: Text(labels[i], style: TextStyle(color: active ? ink : muted, fontSize: 12, fontWeight: active ? FontWeight.w900 : FontWeight.w600))));
  }))));

  Widget _tabContent() {
    if (busy) return const Padding(padding: EdgeInsets.all(35), child: Center(child: CircularProgressIndicator()));
    if (tab == 0 || tab == 3 || tab == 4) {
      if (songs.isEmpty) return _empty('No covers yet', 'Your uploaded or published performances will appear here.');
      return Column(children: songs.map((s) => ListTile(leading: const CircleAvatar(backgroundColor: Color(0xFFFFE5EB), child: Icon(Icons.music_note, color: coral)), title: Text((s['title'] ?? 'My song').toString()), subtitle: const Text('Private recording'), trailing: const Icon(Icons.lock_outline, color: muted))).toList());
    }
    if (tab == 2) return _empty('No playlists yet', 'Create a playlist after adding songs.');
    if (tab == 1 || tab == 5) return _empty('Nothing here yet', 'Your moments and short videos will appear here.');
    return _empty('No content', 'Start by recording a song.');
  }

  Widget _empty(String title, String subtitle) => Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.fromLTRB(20, 28, 20, 40), child: Column(children: [
    const Icon(Icons.music_note, size: 42, color: Color(0xFFD4D1D8)),
    const SizedBox(height: 9), Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 11)),
  ]));

  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: const Color(0xFFF7F7F9), body: Stack(children: [
      CustomScrollView( slivers: [
        SliverToBoxAdapter(child: _cover()),
        SliverToBoxAdapter(child: Container(
          margin: const EdgeInsets.only(top: -35),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(12, 20, 12, 14), child: Row(children: [
              _stat(_format(followers), 'Followers', onTap: () => _sheet('Followers', followers.toString() + ' followers')),
              _stat(_format(following), 'Following', onTap: () => _sheet('Following', following.toString() + ' following')),
              _stat('—', 'Rank', rank: true, onTap: () => _sheet('Rank', 'Ranking data is not available yet.')),
              _stat(_format(gifts), 'Gifts', onTap: () => _sheet('Gifts', gifts.toString() + ' gift value received')),
            ])),
            InkWell(onTap: _applicationsSheet, child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5), decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [
              const CircleAvatar(radius: 8, backgroundColor: Color(0xFFFFD6E0), child: Icon(Icons.person, size: 10, color: coral)),
              const SizedBox(width: 6), const Text('1 application', style: TextStyle(color: muted, fontSize: 10)),
            ]))),
            _familyCard(),
            _shortcutGrid(),
            const SizedBox(height: 4),
          ]),
        )),
        SliverPersistentHeader(pinned: true, delegate: _TabDelegate(_tabs())),
        SliverToBoxAdapter(child: _tabContent()),
      ]),
      Positioned(right: 17, bottom: 22, child: FloatingActionButton(
        heroTag: 'profileCreatePost', backgroundColor: coral, elevation: 5, onPressed: () => _sheet('Create', 'Choose a post, moment or cover type after publishing tools are connected.'),
        child: const Icon(Icons.add, color: Colors.white, size: 29),
      )),
    ]));
  }

  String _format(int n) {
    if (n >= 1000000) return (n / 1000000).toStringAsFixed(1) + 'M';
    if (n >= 1000) return (n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1) + 'K';
    return n.toString();
  }
}

class _tinyTag extends StatelessWidget {
  const _tinyTag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800)));
}

class _TabDelegate extends SliverPersistentHeaderDelegate {
  _TabDelegate(this.child);
  final Widget child;
  @override
  double get minExtent => 43;
  @override
  double get maxExtent => 43;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  bool shouldRebuild(covariant _TabDelegate oldDelegate) => oldDelegate.child != child;
}
