import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/profile_service.dart';
import 'services/audio_file_access.dart';
import 'services/recording_cloud_service.dart';
import 'services/coin_payment_service.dart';

/// Profile identity, follow counts, coin balance and cloud recordings load from Supabase.
/// Level progression, daily tasks, coin and diamond balances are read from Supabase.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color ink = Color(0xFF252536);
  static const Color muted = Color(0xFF89899A);
  static const Color pink = Color(0xFFFF4D7D);
  static const Color purple = Color(0xFF8065D8);
  static const int expTarget = 2000;
  String get userId => Supabase.instance.client.auth.currentUser?.id ?? 'Not signed in';

  int level = 1, exp = 0, coins = 0, diamonds = 0, wealthLevel = 1;
  int coinsSpent = 0, tab = 0;
  int followerCount = 0, followingCount = 0;
  bool vip = false, loading = true, checkedIn = false, recorded = false, gifted = false;
  String name = 'Sargam Singer';
  String bio = 'Music is my passion 🎵 Keep singing, keep smiling!';
  List<String> drafts = <String>[];
  List<Map<String, dynamic>> cloudRecordings = <Map<String, dynamic>>[];
  final AudioPlayer draftPlayer = AudioPlayer();
  final CoinPaymentService _coinPayment = CoinPaymentService();
  String? playingPath;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  @override
  void dispose() {
    draftPlayer.dispose();
    _coinPayment.dispose();
    super.dispose();
  }

  Future<void> loadProfile() async {
    final p = await SharedPreferences.getInstance();
    String? remoteName;
    Map<String, int>? accountStats;
    Map<String, int>? remoteProgress;
    List<Map<String, dynamic>>? remoteRecordings;
    try {
      final service = ProfileService();
      remoteName = await service.loadDisplayName();
      accountStats = await service.loadAccountStats();
      remoteProgress = await service.loadProgress();
      remoteRecordings = await RecordingCloudService().loadMyRecordings();
    } catch (_) {
      // Keep the locally saved profile available if the network is offline.
    }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (p.getString('profile_task_day') != today) {
      await p.setString('profile_task_day', today);
      await p.setBool('profile_checkin_done', false);
      await p.setBool('profile_record_done', false);
      await p.setBool('profile_gift_done', false);
    }
    if (!mounted) return;
    setState(() {
      level = remoteProgress?['level'] ?? 1;
      exp = remoteProgress?['exp'] ?? 0;
      coins = accountStats?['coins'] ?? 0;
      followerCount = accountStats?['followers'] ?? 0;
      followingCount = accountStats?['following'] ?? 0;
      diamonds = accountStats?['diamonds'] ?? 0;
      wealthLevel = p.getInt('profile_wealth_level') ?? 1;
      coinsSpent = p.getInt('profile_coins_spent_total') ?? 0;
      vip = p.getBool('profile_vip') ?? false;
      name = remoteName ?? p.getString('profile_name') ??
          (Supabase.instance.client.auth.currentUser?.userMetadata?['display_name'] as String? ?? 'Sargam Singer');
      bio = p.getString('profile_bio') ?? bio;
      checkedIn = remoteProgress?['checkin'] == 1;
      recorded = remoteProgress?['record'] == 1;
      gifted = p.getBool('profile_gift_done') ?? false;
      drafts = p.getStringList('sargam_star_recording_drafts') ?? <String>[];
      cloudRecordings = remoteRecordings ?? <Map<String, dynamic>>[];
      loading = false;
    });
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('profile_user_level', level);
    await p.setInt('profile_user_exp', exp);
    await p.setInt('profile_coins', coins);
    await p.setInt('profile_diamonds', diamonds);
    await p.setInt('profile_wealth_level', wealthLevel);
    await p.setInt('profile_coins_spent_total', coinsSpent);
    await p.setBool('profile_vip', vip);
    await p.setString('profile_name', name);
    await p.setString('profile_bio', bio);
    await p.setBool('profile_checkin_done', checkedIn);
    await p.setBool('profile_record_done', recorded);
    await p.setBool('profile_gift_done', gifted);
  }

  void notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
  }

  Future<void> addExp(int amount) async {
    setState(() {
      exp += amount;
      while (exp >= expTarget) {
        exp -= expTarget;
        level++;
      }
    });
    await save();
  }

  Future<void> completeTask(String task) async {
    if (task == 'gift') {
      notice('Gift task will unlock when real gift sending is connected.');
      return;
    }
    if ((task == 'checkin' && checkedIn) || (task == 'record' && recorded)) {
      notice('This daily task is already completed.');
      return;
    }
    try {
      final progress = await ProfileService().completeDailyTask(task);
      if (!mounted) return;
      setState(() {
        level = progress['level'] ?? level;
        exp = progress['exp'] ?? exp;
        checkedIn = progress['checkin'] == 1;
        recorded = progress['record'] == 1;
      });
      notice(task == 'record'
        ? 'Recording task completed! +150 EXP'
        : 'Daily check-in completed! +100 EXP');
    } catch (e) {
      notice('Task could not be completed: ${e.toString()}');
    }
  }

  Future<void> copyId() async {
    await Clipboard.setData(ClipboardData(text: userId));
    notice('ID Copied');
  }

  Future<void> editProfile() async {
    final n = TextEditingController(text: name);
    final b = TextEditingController(text: bio);
    final ok = await showDialog<bool>(context: context, builder: (d) =>
      AlertDialog(title: const Text('Edit profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, maxLength: 28, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: b, maxLength: 100, maxLines: 3, decoration: const InputDecoration(labelText: 'Bio')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ]));
    if (ok == true) {
      setState(() {
        if (n.text.trim().isNotEmpty) name = n.text.trim();
        bio = b.text.trim();
      });
      await save();
      try {
        await ProfileService().saveDisplayName(name);
        if (mounted) notice('Profile name saved to your SargamStar account.');
      } catch (e) {
        if (mounted) notice('Saved on this device. Online profile update failed: ${e.toString()}');
      }
    }
    n.dispose();
    b.dispose();
  }

  Widget progressBar() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Text(exp.toString() + ' / ' + expTarget.toString() + ' EXP',
        style: const TextStyle(color: purple, fontWeight: FontWeight.w800)),
      const Spacer(),
      Text('Next: Lv.' + (level + 1).toString(),
        style: const TextStyle(color: muted, fontSize: 11)),
    ]),
    const SizedBox(height: 7),
    ClipRRect(borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(value: exp / expTarget, minHeight: 9,
        backgroundColor: const Color(0xFFECE8F8), color: purple)),
  ]);

  Widget taskTile(String title, String reward, IconData icon, bool done, VoidCallback action) =>
    ListTile(contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(backgroundColor: const Color(0xFFFFEDF2),
        child: Icon(icon, color: pink)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(reward),
      trailing: done ? const Icon(Icons.check_circle, color: Colors.green)
        : TextButton(onPressed: action, child: const Text('Do')));

  Future<void> showLevelDetails() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => StatefulBuilder(builder: (context, refresh) =>
        SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(
              color: Colors.black12, borderRadius: BorderRadius.circular(8)))),
            const SizedBox(height: 18),
            Text('User Level  Lv.' + level.toString(),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            progressBar(),
            const SizedBox(height: 18),
            const Text('DAILY TASKS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
            taskTile('Daily check-in', 'Earn 100 EXP', Icons.calendar_today, checkedIn, () async {
              await completeTask('checkin'); refresh(() {});
            }),
            taskTile('Record a song', 'Earn 150 EXP', Icons.mic, recorded, () async {
              await completeTask('record'); refresh(() {});
            }),
            const Text('Daily check-in and recording rewards are saved to your account. Recording reward requires a cloud upload.',
              style: TextStyle(color: muted, fontSize: 11)),
          ])))));
  }

  Future<void> showGiftSheet() async {
    final gifts = <Map<String, Object>>[
      {'name': 'Rose', 'cost': 100, 'icon': Icons.local_florist},
      {'name': 'Heart', 'cost': 300, 'icon': Icons.favorite},
      {'name': 'Star', 'cost': 500, 'icon': Icons.star},
    ];
    await showModalBottomSheet<void>(context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(child: Padding(padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Send a gift', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ...gifts.map((gift) => ListTile(
            leading: Icon(gift['icon'] as IconData, color: pink),
            title: Text(gift['name'] as String),
            trailing: Text(gift['cost'].toString() + ' coins'),
            onTap: () async {
              Navigator.pop(sheet);
              await spendCoins(gift['cost'] as int);
            })),
        ]))));
  }

  Future<void> spendCoins(int amount) async {
    notice('Gift sending is not enabled yet. Coins will not be deducted.');
  }

  Future<void> rechargeCoins(int amount) async {
    try {
      notice('Opening secure payment checkout…');
      await _coinPayment.startRecharge(amount);
      final stats = await ProfileService().loadAccountStats();
      if (!mounted) return;
      setState(() => coins = stats['coins'] ?? coins);
      notice('Payment verified. Your coin balance has been updated.');
    } catch (e) {
      if (!mounted) return;
      notice('Recharge not completed: ${e.toString()}');
    }
  }

  Future<void> showWallet(bool diamondWallet) async {
    await showModalBottomSheet<void>(context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(diamondWallet ? 'Diamonds & Rewards' : 'Recharge Coins',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(diamondWallet ? 'Balance: ' + diamonds.toString() + ' diamonds'
            : 'Balance: ' + coins.toString() + ' coins',
            style: const TextStyle(color: muted)),
          if (diamondWallet) ...[
            const Text('Diamonds are credited when another singer sends you a gift. There is no manual diamond claim.',
              style: TextStyle(color: muted, fontSize: 11)),
          ] else if (!_coinPayment.isSupported) ...[
            const SizedBox(height: 14),
            const Text('Coin recharge checkout is available in the Android app. The web preview cannot start a payment.',
              style: TextStyle(color: muted, fontSize: 11)),
          ] else ...[
            const SizedBox(height: 14),
            const Text('Choose a recharge amount. Coins are credited only after the payment provider confirms the payment.',
              style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [10, 50, 100, 200, 500].map((amount) =>
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  rechargeCoins(amount);
                },
                child: Text('₹$amount · $amount coins'),
              )).toList()),
            const SizedBox(height: 6),
            const Text('Secure checkout is enabled after the owner adds Razorpay test/live API keys to Supabase. Test keys do not charge real money.',
              style: TextStyle(color: muted, fontSize: 10)),
          ],
        ]))));
  }

  Future<void> refreshDrafts() async {
    final p = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> remote = cloudRecordings;
    try { remote = await RecordingCloudService().loadMyRecordings(); } catch (_) {}
    if (mounted) setState(() {
      drafts = p.getStringList('sargam_star_recording_drafts') ?? <String>[];
      cloudRecordings = remote;
    });
  }

  Future<void> playCloudRecording(Map<String, dynamic> row) async {
    final key = 'cloud:' + (row['id'] as String);
    try {
      if (playingPath == key) {
        await draftPlayer.pause();
        if (mounted) setState(() => playingPath = null);
      } else {
        final url = await RecordingCloudService().createPlaybackUrl(row['audio_path'] as String);
        await draftPlayer.setUrl(url);
        if (mounted) setState(() => playingPath = key);
        await draftPlayer.play();
      }
    } catch (e) { notice('Cloud recording playback failed: ' + e.toString()); }
  }

  Future<void> deleteCloudRecording(Map<String, dynamic> row) async {
    try {
      await RecordingCloudService().deleteRecording(row);
      if (!mounted) return;
      setState(() => cloudRecordings.removeWhere((item) => item['id'] == row['id']));
      notice('Cloud recording deleted.');
    } catch (e) { notice('Could not delete cloud recording: ' + e.toString()); }
  }

  List<_Draft> get parsedDrafts => drafts.map((entry) {
    final parts = entry.split('|');
    if (parts.length < 5) return null;
    return _Draft(parts[0], parts[1], parts[2], parts[3], parts.sublist(4).join('|'));
  }).whereType<_Draft>().toList();

  Future<void> playDraft(_Draft draft) async {
    if (!await recordingExists(draft.path)) {
      notice('Recording file is missing on this device.');
      await refreshDrafts();
      return;
    }
    try {
      if (playingPath == draft.path) {
        await draftPlayer.pause();
        setState(() => playingPath = null);
      } else {
        await playRecordingFile(draftPlayer, draft.path);
        setState(() => playingPath = draft.path);
        await draftPlayer.play();
      }
    } catch (e) {
      notice('Could not play recording: ' + e.toString());
    }
  }

  Future<void> deleteDraft(_Draft draft) async {
    final p = await SharedPreferences.getInstance();
    final updated = List<String>.from(drafts)
      ..removeWhere((entry) => entry.contains('|' + draft.path + '|'));
    await p.setStringList('sargam_star_recording_drafts', updated);
    try {
      await deleteRecordingFile(draft.path);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      drafts = updated;
      if (playingPath == draft.path) playingPath = null;
    });
    notice('Draft deleted from this device.');
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: pink));
    return SafeArea(child: RefreshIndicator(onRefresh: loadProfile,
      child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: profileHeader()),
        SliverToBoxAdapter(child: levelWalletSection()),
        SliverToBoxAdapter(child: contentTabs()),
        SliverToBoxAdapter(child: selectedContent()),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ])));
  }

  Widget profileHeader() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    SizedBox(height: 218, child: Stack(clipBehavior: Clip.none, children: [
      Container(height: 174, width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(
          colors: [Color(0xFF44366F), Color(0xFFB65D83), Color(0xFFFFA77B)],
          begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Stack(children: [
          Positioned(right: 20, top: 35, child: Icon(Icons.graphic_eq, size: 120, color: Colors.white.withValues(alpha: .13))),
          Positioned(left: 20, top: 20, child: Text('SARGAMSTAR', style: TextStyle(color: Colors.white70, letterSpacing: 3, fontWeight: FontWeight.w900, fontSize: 11))),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: .38)])))),
          Positioned(right: 8, top: 5, child: Row(children: [
            IconButton(tooltip: 'Edit cover', onPressed: editProfile, icon: const Icon(Icons.edit, color: Colors.white)),
            IconButton(tooltip: 'Settings', onPressed: showSettings, icon: const Icon(Icons.settings, color: Colors.white)),
          ])),
        ])),
      Positioned(left: 18, top: 122, child: Stack(clipBehavior: Clip.none, children: [
        Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Color(0xFFFFE6A1), Color(0xFFCE8B25)]),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 8)]),
          child: const CircleAvatar(radius: 46, backgroundColor: Color(0xFFFFE8EF), child: Icon(Icons.person, size: 52, color: pink))),
        Positioned(right: -1, bottom: 1, child: InkWell(onTap: () => notice('Photo upload will be enabled when profile image storage is connected.'),
          child: Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: pink, shape: BoxShape.circle,
            border: Border.fromBorderSide(BorderSide(color: Colors.white, width: 2))),
            child: const Icon(Icons.camera_alt, size: 14, color: Colors.white)))),
      ])),
      Positioned(left: 124, right: 14, top: 148, child: Row(children: [
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w900))),
        OutlinedButton(onPressed: editProfile, style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white70), padding: const EdgeInsets.symmetric(horizontal: 13), minimumSize: const Size(0, 32)),
          child: const Text('Edit', style: TextStyle(fontSize: 11))),
        IconButton(tooltip: 'Share profile', onPressed: shareProfile, icon: const Icon(Icons.share, color: Colors.white, size: 20)),
      ])),
    ])),
    Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('ID: $userId', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(width: 5),
        InkWell(onTap: copyId, child: const Row(children: [Icon(Icons.copy, size: 13, color: muted), SizedBox(width: 3), Text('Copy', style: TextStyle(color: muted, fontSize: 10))])),
        const Spacer(), _smallBadge('SINGER', purple),
      ]),
      const SizedBox(height: 9),
      Wrap(spacing: 6, runSpacing: 6, children: [
        _smallBadge(vip ? 'VIP' : 'VIP not active', const Color(0xFFC18A25)),
        _smallBadge('♪ Lv.$level', purple),
        _smallBadge('♢ Wealth Lv.$wealthLevel', const Color(0xFFBD8A31)),
        InkWell(onTap: openFamilyHub, child: _smallBadge('[★ FAMILY ★]', const Color(0xFF4C9C82))),
      ]),
      const SizedBox(height: 9),
      Text(bio.isEmpty ? 'Add a short bio about yourself.' : bio, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: muted, fontSize: 12, height: 1.35)),
      const SizedBox(height: 15),
      Row(children: [
        countItem('Following', followingCount.toString()), verticalDivider(),
        countItem('Followers', followerCount.toString()), verticalDivider(),
        countItem('Friends', '—'), verticalDivider(), countItem('Gifts', '—'),
      ]),
    ])),
  ]);

  Widget _smallBadge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(5),
      border: Border.all(color: color.withValues(alpha: .28))),
    child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900)));

  Future<void> showSettings() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const ListTile(title: Text('Settings', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19))),
        ListTile(leading: const Icon(Icons.person_outline), title: const Text('Edit profile'), onTap: () { Navigator.pop(sheet); editProfile(); }),
        ListTile(leading: const Icon(Icons.notifications_outlined), title: const Text('Notifications'), onTap: () { Navigator.pop(sheet); notice('Notification preferences are not connected yet.'); }),
        ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Privacy & security'), onTap: () { Navigator.pop(sheet); notice('Account security is managed by your sign-in provider.'); }),
        ListTile(leading: const Icon(Icons.logout, color: pink), title: const Text('Sign out'), onTap: () async { Navigator.pop(sheet); await Supabase.instance.client.auth.signOut(); }),
      ])));
  }

  Future<void> shareProfile() async {
    await Clipboard.setData(ClipboardData(text: 'SargamStar profile: $name • ID: $userId'));
    notice('Profile details copied to share.');
  }

  void openFamilyHub() => notice('Family Hub will open when family membership is connected to this profile.');

  Widget countItem(String label, String value) => Expanded(child: Column(children: [
    Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
    const SizedBox(height: 2),
    Text(label, style: const TextStyle(color: muted, fontSize: 10)),
  ]));

  Widget verticalDivider() => Container(height: 28, width: 1, color: const Color(0xFFECECF2));

  Widget levelWalletSection() => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    child: Column(children: [
      InkWell(onTap: showLevelDetails, borderRadius: BorderRadius.circular(15),
        child: Container(padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFECECF2))),
          child: Column(children: [
            Row(children: [_smallBadge('Lv.$level', purple), const SizedBox(width: 9),
              const Expanded(child: Text('Level Progress', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: ink))),
              Text('Lv.${level + 1}', style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w800)),
              const Icon(Icons.chevron_right, color: muted)]),
            const SizedBox(height: 12), progressBar(),
          ]))),
      const SizedBox(height: 13),
      Row(children: [
        Expanded(child: _quickMenu(Icons.account_balance_wallet_outlined, 'Wallet', 'Coins & diamonds', () => showWallet(false))),
        Expanded(child: _quickMenu(Icons.calendar_month_outlined, 'Daily Task', 'Earn EXP', showLevelDetails)),
        Expanded(child: _quickMenu(Icons.mic_none_rounded, 'Drafts', '${drafts.length}', () async { setState(() => tab = 3); await refreshDrafts(); })),
        Expanded(child: _quickMenu(Icons.meeting_room_outlined, 'My Room', 'Party room', () => notice('Open Party tab to enter or create your room.'))),
      ]),
    ]));

  Widget _quickMenu(IconData icon, String label, String subtitle, VoidCallback action) =>
    InkWell(onTap: action, borderRadius: BorderRadius.circular(12),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Column(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xFFFFEFF3), borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: pink, size: 23)),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800)),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 9)),
        ])));

  Widget walletCard(IconData icon, String title, String value, Color color, VoidCallback action) =>
    InkWell(onTap: action, borderRadius: BorderRadius.circular(14),
      child: Container(padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFECECF2))),
        child: Row(children: [
          Icon(icon, color: color, size: 25), const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: muted, fontSize: 10)),
            Text(value, style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
          ])),
          Icon(title == 'Coins' ? Icons.add_circle : Icons.card_giftcard, color: color, size: 18),
        ])));

  Widget contentTabs() {
    const labels = ['Covers', 'Moments', 'Albums'];
    return Container(
      color: Colors.white,
      child: Row(
        children: List.generate(labels.length, (i) {
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => tab = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  children: [
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 12,
                        color: tab == i ? pink : muted,
                        fontWeight: tab == i ? FontWeight.w900 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 2,
                      width: 38,
                      decoration: BoxDecoration(
                        color: tab == i ? pink : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget selectedContent() {
    if (tab == 3) return draftsContent();
    final title = tab == 0 ? 'No covers published yet' : tab == 1 ? 'No moments yet' : 'No albums yet';
    final subtitle = tab == 0 ? 'Your published solo and duet performances will appear here.'
      : tab == 1 ? 'Your photo and status timeline will appear here.'
      : 'Your photo albums will appear here. Add photos when gallery upload is enabled.';
    final icon = tab == 0 ? Icons.mic_none : tab == 1 ? Icons.auto_awesome_outlined : Icons.photo_library_outlined;
    return Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.fromLTRB(22, 35, 22, 42),
      child: Column(children: [
        Icon(icon, size: 46, color: const Color(0xFFD0CFD9)), const SizedBox(height: 12),
        Text(title, style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 11)),
        if (tab == 2) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: () => notice('Album photo upload is not connected yet.'), icon: const Icon(Icons.add), label: const Text('Add photos')),
        ],
      ]));
  }

  Widget draftsContent() {
    final list = parsedDrafts;
    if (list.isEmpty && cloudRecordings.isEmpty) {
      return Container(width: double.infinity, color: Colors.white,
        padding: const EdgeInsets.fromLTRB(24, 38, 24, 44),
        child: Column(children: [
          const Icon(Icons.drafts_outlined, size: 48, color: Color(0xFFD0CFD9)),
          const SizedBox(height: 12),
          const Text('No recordings found', style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          const Text('Save a draft on this device or upload a recording to your private cloud library.',
            textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: refreshDrafts, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
        ]));
    }
    return Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          const Expanded(child: Text('My cloud recordings (private)', style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w900))),
          Text(cloudRecordings.length.toString(), style: const TextStyle(color: muted, fontSize: 10)),
          IconButton(onPressed: refreshDrafts, icon: const Icon(Icons.refresh, size: 18, color: muted)),
        ])),
      if (cloudRecordings.isEmpty)
        const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 12), child: Text('No cloud recordings uploaded yet.', style: TextStyle(color: muted, fontSize: 11))),
      ...cloudRecordings.map((row) {
        final id = row['id'] as String;
        final key = 'cloud:' + id;
        final title = row['title'] as String? ?? 'My recording';
        final duration = (row['duration_seconds'] as num?)?.toInt() ?? 0;
        return ListTile(
          leading: Container(width: 42, height: 42, decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFF789D), Color(0xFF8D70D9)]),
            borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.cloud_done, color: Colors.white)),
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          subtitle: Text('${duration ~/ 60}:${(duration % 60).toString().padLeft(2, '0')} • Private cloud', style: const TextStyle(fontSize: 10, color: muted)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(onPressed: () => playCloudRecording(row), icon: Icon(playingPath == key ? Icons.pause_circle : Icons.play_circle, color: pink, size: 27)),
            IconButton(onPressed: () => deleteCloudRecording(row), icon: const Icon(Icons.delete_outline, color: muted, size: 21)),
          ]),
        );
      }),
      const Divider(height: 1),
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text('Saved on this device • ${list.length} drafts', style: const TextStyle(color: muted, fontSize: 10))),
      ...list.map((draft) => ListTile(
        leading: Container(width: 42, height: 42, decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFF789D), Color(0xFF8D70D9)]),
          borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.music_note, color: Colors.white)),
        title: Text(draft.song, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
        subtitle: Text(draft.artist + ' • ' + draft.duration, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: muted)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(onPressed: () => playDraft(draft), icon: Icon(playingPath == draft.path ? Icons.pause_circle : Icons.play_circle, color: pink, size: 27)),
          IconButton(onPressed: () => deleteDraft(draft), icon: const Icon(Icons.delete_outline, color: muted, size: 21)),
        ]),
      )),
    ]));
  }
}

class _Draft {
  const _Draft(this.date, this.path, this.song, this.artist, this.duration);
  final String date, path, song, artist, duration;
}
