import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'services/profile_service.dart';
import 'upload_song_screen.dart';
import 'widgets/profile_frame_avatar.dart';

class MyLevelScreen extends StatefulWidget {
  const MyLevelScreen({
    super.key,
    required this.name,
    required this.level,
    required this.exp,
    this.avatarUrl,
    this.frameId = '01',
    this.onPartyRooms,
    this.onLiveRooms,
  });
  final String name;
  final int level;
  final int exp;
  final String? avatarUrl;
  final String frameId;
  final VoidCallback? onPartyRooms;
  final VoidCallback? onLiveRooms;

  @override
  State<MyLevelScreen> createState() => _MyLevelScreenState();
}

class _MyLevelScreenState extends State<MyLevelScreen> {
  static const _bg = Color(0xFF100D1C);
  static const _panel = Color(0xFF211A31);
  static const _gold = Color(0xFFFFD36A);
  static const _pink = Color(0xFFFF5A91);
  final _service = ProfileService();
  late int _level = widget.level;
  late int _exp = widget.exp;
  int _totalExp = 0;
  int _checkin = 0, _songs = 0, _shares = 0, _partyExp = 0;
  bool _loading = true, _busy = false;
  Set<int> _claimed = {};

  static const _milestones = <Map<String, dynamic>>[
    {'level':1,'title':'Level Medal','detail':'Emerald diamond-cut badge','icon':Icons.diamond_rounded},
    {'level':5,'title':'Gift Package','detail':'Free Star/Rose Gift Pack + 200 Silver Coins','icon':Icons.card_giftcard_rounded},
    {'level':10,'title':'Cyan Diamond','detail':'Cyan badge + Duet Priority','icon':Icons.diamond_outlined},
    {'level':16,'title':'Dynamic Frame & Pendant','detail':'Exclusive Level Frame for 7 days','icon':Icons.auto_awesome},
    {'level':17,'title':'Party Room Entry','detail':'Sparkle entrance banner when joining rooms','icon':Icons.meeting_room_rounded},
    {'level':20,'title':'Super Gift Package','detail':'Purple Hexagon Badge + 500 Silver Coins','icon':Icons.redeem_rounded},
    {'level':30,'title':'Upgrade Accelerator','detail':'Permanent +40% EXP boost + Ruby Octagon Badge','icon':Icons.bolt_rounded},
    {'level':45,'title':'Create Party Room','detail':'Create your own Party Room + Crown Gold Badge','icon':Icons.groups_rounded},
    {'level':50,'title':'Royal Collection','detail':'Fiery Copper & Prismatic Badges, permanent frame and Royal Entrance','icon':Icons.workspace_premium_rounded},
  ];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _service.loadProgress();
      final c = await _service.loadLevelRewardClaims();
      if (!mounted) return;
      setState(() {
        _level = p['level'] ?? _level; _exp = p['exp'] ?? _exp;
        _totalExp = p['total_exp'] ?? 0;
        _checkin = p['checkin'] ?? 0; _songs = p['record_count'] ?? 0;
        _shares = p['share_count'] ?? 0; _partyExp = p['party_exp'] ?? 0;
        _claimed = c.map((e) => (e['milestone_level'] as num).toInt()).toSet();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _snack('Could not load level progress: $e');
    }
  }

  void _snack(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value), behavior: SnackBarBehavior.floating));
  }

  Future<void> _claimTask(String key) async {
    if (_busy) return;
    final oldLevel = _level;
    setState(() => _busy = true);
    try {
      await _service.completeDailyTask(key);
      await _load();
      if (mounted && _level > oldLevel) {
        await showDialog<void>(context: context, builder: (c) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Level Up! Congratulations 🎉', style: TextStyle(color: _gold, fontWeight: FontWeight.w900)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.diamond_rounded, color: _gold, size: 66),
            Text('Your new Diamond-Cut Badge is Lv. $_level', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Continue'))],
        ));
      }
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _claimReward(int level) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.claimLevelReward(level);
      await _load();
      _snack('Level $level reward claimed and added to your reward inventory.');
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _preview(Map<String, dynamic> item) async {
    final n = item['level'] as int;
    final unlocked = _level >= n;
    final claimed = _claimed.contains(n);
    await showDialog<void>(context: context, builder: (c) => AlertDialog(
      backgroundColor: _panel,
      title: Text('Lv. $n · ${item['title']}', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900)),
      content: Text('${item['detail']}\n\n${claimed ? 'Already claimed.' : unlocked ? 'Unlocked — you can claim this reward.' : 'Locked until you reach Lv. $n.'}', style: const TextStyle(color: Colors.white70, height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
        if (unlocked && !claimed) FilledButton(onPressed: () { Navigator.pop(c); _claimReward(n); }, child: const Text('Claim')),
      ],
    ));
  }

  Future<void> _goSing() async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const UploadSongScreen()));
    await _claimTask('record');
  }

  Future<void> _share() async {
    final result = await Share.share('Join me on Sargam Star! My singer level is Lv. $_level.');
    if (result.status == ShareResultStatus.success) {
      await _claimTask('share');
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (2000 - _exp).clamp(0, 2000);
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _bg, elevation: 0, foregroundColor: Colors.white, title: const Text('← My Level', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
      body: _loading ? const Center(child: CircularProgressIndicator(color: _gold)) : RefreshIndicator(
        color: _gold, onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          _hero(remaining),
          const SizedBox(height: 22),
          _sectionTitle('Level Rewards & Privileges'),
          const SizedBox(height: 10),
          SizedBox(height: 168, child: ListView.separated(
            scrollDirection: Axis.horizontal, itemCount: _milestones.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (c, i) {
              final item = _milestones[i]; final n = item['level'] as int;
              final unlocked = _level >= n; final claimed = _claimed.contains(n);
              return InkWell(onTap: () => _preview(item), borderRadius: BorderRadius.circular(16), child: Container(
                width: 152, padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: claimed ? Colors.greenAccent.withOpacity(.55) : unlocked ? _gold.withOpacity(.65) : Colors.white12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Icon(item['icon'] as IconData, color: unlocked ? _gold : Colors.white38, size: 25), const Spacer(), Text('Lv. $n', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold))]),
                  const Spacer(),
                  Text(item['title'] as String, maxLines: 2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(claimed ? 'CLAIMED' : unlocked ? 'UNLOCKED · CLAIM' : '🔒 Lv. $n', style: TextStyle(color: claimed ? Colors.greenAccent : unlocked ? _gold : Colors.white38, fontSize: 9, fontWeight: FontWeight.w900)),
                ]),
              ));
            },
          )),
          const SizedBox(height: 22),
          _sectionTitle('How to Upgrade'),
          const SizedBox(height: 6),
          const Text('Daily EXP tasks · caps reset each day (IST)', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 10),
          _task('Daily Check-in / Login', '+20 EXP', 'Once per day · $_checkin/1 claimed', _checkin == 1, 'Claim', () => _claimTask('checkin')),
          _task('Sing & Publish a Song', '+50 EXP / post', 'Up to 150 EXP/day · $_songs/3 posts', _songs >= 3, 'Go', _goSing),
          _task('Stay in Party Room / On Mic', '+10 EXP / minute', 'Up to 200 EXP/day · $_partyExp/200 EXP', _partyExp >= 200, 'Go', () { Navigator.pop(context); widget.onPartyRooms?.call(); }),
          _task('Send Gifts to Singers', '+2 EXP / coin', 'Unlimited · tracked from verified gift spend', false, 'Go', () { Navigator.pop(context); widget.onLiveRooms?.call(); }),
          _task('Share Songs / Invite Friends', '+30 EXP / share', 'Up to 90 EXP/day · $_shares/3 shares', _shares >= 3, 'Share', _share),
          const SizedBox(height: 12),
          Text('Total earned EXP: $_totalExp', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _hero(int remaining) {
    return Container(padding: const EdgeInsets.fromLTRB(18, 22, 18, 18), decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF42304F), Color(0xFF1C1930), Color(0xFF171326)]),
      border: Border.all(color: _gold.withOpacity(.38)),
    ), child: Column(children: [
      ProfileFrameAvatar(frameId: widget.frameId, size: 78, avatar: widget.avatarUrl?.isNotEmpty == true ? Container(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white12, image: DecorationImage(image: NetworkImage(widget.avatarUrl!), fit: BoxFit.cover, alignment: Alignment.topCenter))) : const CircleAvatar(backgroundColor: Colors.white12, child: Icon(Icons.person, color: Colors.white70, size: 38))),
      const SizedBox(height: 8),
      Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF16B879), Color(0xFF087C69)]), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white70)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.diamond, color: Colors.white, size: 15), const SizedBox(width: 5), Text('Lv. $_level', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))])),
      const SizedBox(height: 12),
      Text(widget.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
      const SizedBox(height: 15),
      Row(children: [const Text('EXP Progress', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)), const Spacer(), Text('Lv. $_level → Lv. ${_level+1}', style: const TextStyle(color: _gold, fontWeight: FontWeight.w800))]),
      const SizedBox(height: 8),
      ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: _exp/2000, minHeight: 11, backgroundColor: Colors.white12, valueColor: const AlwaysStoppedAnimation(_gold))),
      const SizedBox(height: 8),
      Row(children: [Text('EXP: $_exp / 2,000', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)), const Spacer(), Text('$remaining EXP left', style: const TextStyle(color: _gold, fontSize: 12, fontWeight: FontWeight.w800))]),
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(child: Text('Higher levels unlock rarer diamond-cut badges, gifts, frames and Party Room privileges.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4))),
        IconButton(onPressed: () => showDialog<void>(context: context, builder: (c) => AlertDialog(backgroundColor: _panel, title: const Text('Level Benefits', style: TextStyle(color: _gold)), content: const Text('Earn EXP through daily activities. Higher levels unlock milestone badges, gifts, frames and Party Room privileges.', style: TextStyle(color: Colors.white70)), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))])), icon: const Icon(Icons.info_outline, color: _gold)),
      ]),
    ]));
  }

  Widget _sectionTitle(String value) => Text(value, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900));
  Widget _task(String title, String reward, String subtitle, bool done, String action, VoidCallback onTap) => Container(
    margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
    child: Row(children: [
      const Icon(Icons.bolt_rounded, color: _gold, size: 22), const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)), const SizedBox(height: 3), Text('$reward · $subtitle', style: const TextStyle(color: Colors.white54, fontSize: 10))])),
      const SizedBox(width: 7),
      SizedBox(height: 32, child: FilledButton(onPressed: done || _busy ? null : onTap, style: FilledButton.styleFrom(backgroundColor: _pink, disabledBackgroundColor: Colors.white12, padding: const EdgeInsets.symmetric(horizontal: 12)), child: Text(done ? 'Done' : action, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)))),
    ]),
  );
}
