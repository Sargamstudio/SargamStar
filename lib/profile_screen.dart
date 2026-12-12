import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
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
  int coverPresetIndex = 0;
  int level = 1, exp = 0, coins = 0, diamonds = 0;
  int followers = 0, following = 0, gifts = 0;
  bool checkedIn = false;
  int tab = 0;
  bool busy = true;
  List<Map<String, dynamic>> songs = [];
  final List<Map<String, dynamic>> moments = [
    {'caption':'Aaj dil se ek naya geet ❤️', 'time':'2 hours ago', 'likes':128, 'liked':false, 'comments':<String>[], 'tone':0},
    {'caption':'Music makes every moment beautiful 🎶', 'time':'Yesterday', 'likes':86, 'liked':false, 'comments':<String>[], 'tone':1},
  ];
  final List<Map<String, dynamic>> playlists = [
    {'title':'My Romantic Hits', 'count':14, 'plays':'8.2K', 'tone':0},
    {'title':'90s Bollywood Classics', 'count':22, 'plays':'12.6K', 'tone':1},
    {'title':'Best Duet Collabs', 'count':9, 'plays':'3.4K', 'tone':2},
  ];
  final List<Map<String, dynamic>> coverItems = [
    {'title':'Tum Hi Ho','date':'12 Dec 2026','grade':'SSS','listeners':'4.8K','hearts':'326','solo':true},
    {'title':'Kesariya','date':'10 Dec 2026','grade':'SS','listeners':'2.1K','hearts':'184','solo':true},
    {'title':'Raabta','date':'08 Dec 2026','grade':'SSS','listeners':'6.3K','hearts':'512','solo':false},
    {'title':'Tera Ban Jaunga','date':'05 Dec 2026','grade':'SSS','listeners':'3.7K','hearts':'291','solo':true},
    {'title':'Pehla Nasha','date':'01 Dec 2026','grade':'SS','listeners':'1.9K','hearts':'147','solo':false},
  ];
  int coverFilter = 0;
  String? playingTitle;
  bool playerPlaying = true;
  final List<Map<String, dynamic>> duetInvites = [
    {'song':'Shayad','host':'Aarav Singer','joined':false},
    {'song':'Tujh Mein Rab Dikhta Hai','host':'MelodyQueen','joined':false},
  ];
  final List<Map<String, String>> completedDuets = [
    {'song':'Raataan Lambiyan','a':'You','b':'MelodyQueen','score':'98.6'},
    {'song':'Dil Diyan Gallan','a':'You','b':'Aarav Singer','score':'96.2'},
  ];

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

  Future<void> _changeProfileImage({required bool cover}) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: cover ? 1800 : 900);
    if (picked == null) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw StateError('Please sign in to change your photo.');
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : 'jpg';
      final path = user.id + '/' + (cover ? 'cover_' : 'avatar_') + DateTime.now().millisecondsSinceEpoch.toString() + '.' + ext;
      final storage = Supabase.instance.client.storage.from('profile-media');
      await storage.uploadBinary(path, bytes, fileOptions: FileOptions(upsert: true, contentType: 'image/' + ext));
      final url = storage.getPublicUrl(path);
      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id,
        if (cover) 'cover_url': url else 'avatar_url': url,
      }, onConflict: 'id');
      if (!mounted) return;
      setState(() { if (cover) { coverUrl = url; } else { avatarUrl = url; } });
      _notice(cover ? 'Background photo updated.' : 'Profile photo updated.');
    } catch (e) {
      _notice('Photo upload failed. Check that the public profile-media storage bucket exists. ' + e.toString());
    }
  }

  Future<void> _showPhotoViewer({required bool cover}) async {
    if (cover) {
      await _showCoverChangeSheet();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Change Profile Photo', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          CircleAvatar(radius: 48, backgroundColor: const Color(0xFF51435F),
            backgroundImage: avatarUrl == null || avatarUrl!.isEmpty ? null : NetworkImage(avatarUrl!),
            child: avatarUrl == null || avatarUrl!.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 48) : null),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: coral, foregroundColor: Colors.white),
            onPressed: () { Navigator.pop(c); _changeProfileImage(cover: false); },
            icon: const Icon(Icons.photo_library_outlined), label: const Text('Choose from Gallery'),
          )),
        ]),
      )),
    );
  }

  Future<void> _showCoverChangeSheet() async {
    const presets = <List<Color>>[
      [Color(0xFF30283D), Color(0xFF11111C)],
      [Color(0xFF143B5A), Color(0xFF5B9DB2)],
      [Color(0xFF5A244B), Color(0xFFD77B91)],
      [Color(0xFF75512C), Color(0xFFE2B96B)],
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => StatefulBuilder(builder: (c, refresh) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Change Background Cover Photo', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          const Text('Choose a preset cover', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(children: List.generate(presets.length, (i) => Expanded(child: GestureDetector(
            onTap: () {
              setState(() { coverPresetIndex = i; coverUrl = null; });
              refresh(() {});
              Navigator.pop(c);
              _notice('Background cover updated.');
            },
            child: Container(
              height: 76,
              margin: EdgeInsets.only(right: i == presets.length - 1 ? 0 : 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: coverPresetIndex == i && coverUrl == null ? coral : Colors.transparent, width: 3),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: presets[i]),
              ),
              child: coverPresetIndex == i && coverUrl == null ? const Icon(Icons.check_circle, color: Colors.white) : null,
            ),
          )))),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () { Navigator.pop(c); _changeProfileImage(cover: true); },
            icon: const Icon(Icons.photo_library_outlined), label: const Text('Choose from Gallery'),
          )),
        ]),
      ))),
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

  Widget _cover() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => _showPhotoViewer(cover: true),
    child: Container(
    height: 380, width: double.infinity,
    decoration: BoxDecoration(
      image: coverUrl != null && coverUrl!.isNotEmpty
        ? DecorationImage(image: NetworkImage(coverUrl!), fit: BoxFit.cover)
        : null,
      gradient: coverUrl == null || coverUrl!.isEmpty
        ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: <List<Color>>[[const Color(0xFF30283D), const Color(0xFF11111C)], [const Color(0xFF143B5A), const Color(0xFF5B9DB2)], [const Color(0xFF5A244B), const Color(0xFFD77B91)], [const Color(0xFF75512C), const Color(0xFFE2B96B)]][coverPresetIndex.clamp(0, 3).toInt()])
        : null,
    ),
    child: Stack(fit: StackFit.expand, children: [
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black26, Colors.black87]))),
      SafeArea(child: Stack(children: [
        Positioned(
          left: 8, top: 8,
          child: IconButton(
            onPressed: () { if (Navigator.canPop(context)) Navigator.pop(context); },
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          ),
        ),
        Positioned(
          top: 10, right: 12,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _topIcon(Icons.person_add_alt_1_outlined, _showFindFriendsSheet, size: 20),
            const SizedBox(width: 12),
            InkWell(
              onTap: _showLinkedSocialDialog,
              borderRadius: BorderRadius.circular(20),
              child: const SizedBox(width: 22, height: 28, child: Center(
                child: Icon(Icons.facebook, color: Colors.white, size: 21),
              )),
            ),
            const SizedBox(width: 12),
            _topIcon(Icons.ios_share, _showShareProfileSheet, size: 20),
            const SizedBox(width: 12),
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(
                userCoins: coins,
                userDiamonds: diamonds,
                onCoinsChanged: (value) => setState(() => coins = value),
                onDiamondsChanged: (value) => setState(() => diamonds = value),
              ))),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 30, height: 30, alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white54, width: 1),
                  borderRadius: BorderRadius.circular(9),
                  color: Colors.white.withOpacity(.10),
                ),
                child: const Icon(Icons.settings_outlined, color: Colors.white, size: 20),
              ),
            ),
          ]),
        ),
      ])),
      Positioned(left: 20, right: 16, top: 88, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
          Positioned(left: -13, child: Icon(Icons.air, color: const Color(0xFF55C9E8).withOpacity(.9), size: 34)),
          Positioned(right: -13, child: Transform.flip(flipX: true, child: Icon(Icons.air, color: const Color(0xFF55C9E8).withOpacity(.9), size: 34))),
          InkWell(onTap: () => _showPhotoViewer(cover: false), borderRadius: BorderRadius.circular(50), child: Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: gold, width: 3), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10)]), child: _avatar(36))),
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
        const SizedBox(height: 5),
        InkWell(onTap: _levelSheet, borderRadius: BorderRadius.circular(8), child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.track_changes_rounded, color: Colors.white, size: 13),
            const SizedBox(width: 4),
            SizedBox(width: 72, child: ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: (exp / 2000).clamp(0.0, 1.0), minHeight: 4, color: gold, backgroundColor: Colors.white30))),
            const SizedBox(width: 5),
            Text('$exp / 2000 EXP', style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700)),
          ]),
        )),
        const SizedBox(height: 6),
        InkWell(onTap: _verifiedSheet, borderRadius: BorderRadius.circular(20), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFFF6B4A), borderRadius: BorderRadius.circular(20)), child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.verified_user, color: Colors.white, size: 15), SizedBox(width: 6),
          Flexible(child: Text('Verified Singer ; Party Guru of Room 1264095', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
        ]))),
        const SizedBox(height: 8),
        Wrap(spacing: 5, runSpacing: 5, children: [
          ...tags.map((t) => InkWell(
            onLongPress: () => setState(() => tags.remove(t)),
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withOpacity(.18), borderRadius: BorderRadius.circular(16)), child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10))),
          )),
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
  ));

  Future<void> _showFindFriendsSheet() async {
    final controller = TextEditingController();
    Map<String, dynamic>? foundProfile;
    bool searching = false;
    String? error;
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(builder: (sheetContext, refresh) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Find Friends & Search by 16-Digit SID', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ink)),
            const SizedBox(height: 8),
            const Text('Enter a 16-digit numeric SID to find an account.', style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 14),
            TextField(controller: controller, keyboardType: TextInputType.number, maxLength: 16, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: '16-Digit SID', prefixIcon: Icon(Icons.search), border: OutlineInputBorder())),
            SizedBox(width: double.infinity, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: coral),
              onPressed: searching ? null : () async {
                final query = controller.text.trim();
                if (query.length != 16) { refresh(() { error = 'Please enter exactly 16 digits.'; foundProfile = null; }); return; }
                refresh(() { searching = true; error = null; foundProfile = null; });
                try {
                  final rows = await Supabase.instance.client.from('profiles').select('id, display_name, sid, avatar_url').eq('sid', query).limit(1);
                  refresh(() { foundProfile = rows.isEmpty ? null : Map<String, dynamic>.from(rows.first); searching = false; if (foundProfile == null) error = 'No account found with this SID.'; });
                } catch (e) { refresh(() { searching = false; error = 'SID search unavailable: ' + e.toString(); }); }
              },
              child: Text(searching ? 'Searching…' : 'Search SID'),
            )),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: coral, fontSize: 12))),
            if (foundProfile != null) ...[
              const SizedBox(height: 12),
              ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.person)), title: Text((foundProfile!['display_name'] ?? 'Sargam Singer').toString()), subtitle: Text('ID: ' + (foundProfile!['sid'] ?? controller.text).toString()), trailing: const Icon(Icons.person_add_alt_1, color: coral)),
              const Text('Account found. Sending friend requests requires the friend-request service.', style: TextStyle(color: muted, fontSize: 11)),
            ],
          ]),
        ),
      )),
    );
    controller.dispose();
  }

  Future<void> _showLinkedSocialDialog() async {
    await showDialog<void>(context: context, builder: (c) => AlertDialog(
      title: const Text('Linked Social Accounts'),
      content: const Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: Icon(Icons.facebook, color: Color(0xFF1877F2)), title: Text('Facebook'), subtitle: Text('Not linked')),
        ListTile(leading: Icon(Icons.g_mobiledata, color: Color(0xFF4285F4), size: 30), title: Text('Google'), subtitle: Text('Not linked')),
        Divider(), Text('Invite friends by sharing your profile card.', style: TextStyle(fontSize: 12)),
      ]),
      actions: [TextButton(onPressed: () { Navigator.pop(c); _showShareProfileSheet(); }, child: const Text('Share Invite')), TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
    ));
  }

  Future<void> _showShareProfileSheet() async {
    final profileText = 'Join me on SargamStar! ' + name + ' | 16-Digit SID: ' + sid;
    await showModalBottomSheet<void>(context: context, backgroundColor: Colors.white, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (c) => SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Share Profile Card', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF30283D), Color(0xFF5A244B)]), borderRadius: BorderRadius.circular(18)), child: Column(children: [_avatar(34), const SizedBox(height: 9), Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)), const SizedBox(height: 5), Text('SargamStar ID: ' + sid, style: const TextStyle(color: Colors.white70, fontSize: 12)), const SizedBox(height: 12), const Icon(Icons.qr_code_2, color: Colors.white, size: 66), const Text('Profile QR preview', style: TextStyle(color: Colors.white70, fontSize: 10))])),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: profileText)); if (c.mounted) Navigator.pop(c); _notice('Profile details copied.'); }, icon: const Icon(Icons.copy), label: const Text('Copy Profile Link'))),
        SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: coral), onPressed: () async { await Clipboard.setData(ClipboardData(text: profileText)); if (c.mounted) Navigator.pop(c); _notice('Profile card copied. Paste it into WhatsApp or Friends.'); }, icon: const Icon(Icons.share), label: const Text('Share to WhatsApp / Friends'))),
      ]),
    )));
  }

  Widget _topIcon(IconData icon, VoidCallback action, {double size = 20}) => IconButton(onPressed: action, icon: Icon(icon, color: Colors.white, size: size), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 22, height: 28), visualDensity: VisualDensity.compact, splashRadius: 20);
  Widget _stat(String value, String label, {required IconData icon, bool rank = false, required VoidCallback onTap}) => Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: coral, size: 22),
            const SizedBox(height: 5),
            Stack(clipBehavior: Clip.none, children: [
              Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
              if (rank) Positioned(right: -18, top: -5, child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFFF4081), borderRadius: BorderRadius.circular(7)), child: const Text('+5', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)))),
            ]),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    ),
  );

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

  Widget _gridItem(String label, IconData icon, VoidCallback action, {bool compact = false}) => InkWell(
    onTap: action, borderRadius: BorderRadius.circular(12),
    child: SizedBox(height: 78, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: coral, size: compact ? 18 : 26),
      SizedBox(height: compact ? 4 : 7),
      Text(label, maxLines: 1, style: TextStyle(color: const Color(0xFF77747C), fontSize: compact ? 9 : 10, letterSpacing: .3, fontWeight: FontWeight.w700)),
    ])),
  );

  Widget _shortcutGrid() => Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Column(children: [
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4, mainAxisSpacing: 2, childAspectRatio: 1.12, children: [
      _gridItem('DRAFTS', Icons.mic_none_outlined, () => _sheet('Drafts', 'Local unfinished recordings saved on this device will appear here.')),
      _gridItem('MY SONGS', Icons.audio_file_outlined, () => _sheet('My Songs', songs.isEmpty ? 'No cloud recordings found.' : songs.map((s) => (s['title'] ?? 'Recording').toString()).join('\n'))),
      _gridItem('RINGTONES', Icons.notifications_active_outlined, () => _sheet('Ringtones', 'Ringtone trimming and setting as a phone ringtone require audio editing and device permissions; this feature is not enabled yet.')),
      _gridItem('DAILY TASK', Icons.event_available_outlined, _dailyTask, compact: true),
      _gridItem('GAME', Icons.sports_esports_outlined, () => _sheet('Mini-Games', 'Mini-games are not connected yet.')),
      _gridItem('BADGE', Icons.military_tech_outlined, () => _sheet('Achievement Badges', 'Badges will be awarded from verified SargamStar achievements. No unearned badges are shown.')),
      _gridItem('RECHARGE', Icons.monetization_on_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => RechargeCoinsScreen(
        initialCoins: coins,
        onBalanceChanged: (value) => setState(() => coins = value),
      )))),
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
    switch (tab) {
      case 0: return _homepageContent();
      case 1: return _momentContent();
      case 2: return _playlistContent();
      case 3: return _coverContent();
      case 4: return _duetContent();
      case 5: return _shortContent();
      default: return _empty('No content', 'Start by recording a song.');
    }
  }

  BoxDecoration _sampleArt(int index) {
    const palettes = [
      [Color(0xFF542E58), Color(0xFFE18A9C)],
      [Color(0xFF244B65), Color(0xFF75B9C8)],
      [Color(0xFF9A5B35), Color(0xFFE8BE77)],
      [Color(0xFF39365F), Color(0xFF8A82C8)],
    ];
    return BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palettes[index % palettes.length]),
    );
  }

  Widget _sampleArtTile(int index, {double size = 64}) => Container(
    width: size, height: size, decoration: _sampleArt(index),
    child: Icon(Icons.music_note_rounded, color: Colors.white.withOpacity(.9), size: size * .42),
  );

  Widget _subHeading(String title, {String? action, VoidCallback? onAction}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 17, 16, 10),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900))),
      if (action != null) InkWell(onTap: onAction, child: Text(action, style: const TextStyle(color: coral, fontSize: 11, fontWeight: FontWeight.w800))),
    ]),
  );

  Widget _homepageContent() => Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _subHeading('Pinned Best Cover', action: 'View all', onAction: () => setState(() => tab = 3)),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 15), child: InkWell(
      onTap: () => _playCover('Tum Hi Ho'),
      child: Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: const Color(0xFFFFF6F8), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFE1E7))),
        child: Row(children: [
          Stack(children: [_sampleArtTile(0, size: 84), const Positioned.fill(child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 30)))]),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tum Hi Ho', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
            SizedBox(height: 4), Text('Arijit Singh • Best Cover', style: TextStyle(color: muted, fontSize: 10)),
            SizedBox(height: 8), Row(children: [
              _gradeTag('SSS'), SizedBox(width: 8), Icon(Icons.play_arrow, size: 14, color: muted), Text('12.4K', style: TextStyle(color: muted, fontSize: 10)),
            ]),
          ])),
          IconButton(onPressed: () {
            if (playingTitle == 'Tum Hi Ho') { setState(() => playerPlaying = !playerPlaying); } else { _playCover('Tum Hi Ho'); }
          }, icon: Icon(playingTitle == 'Tum Hi Ho' && playerPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, color: coral, size: 32)),
        ]),
      ),
    )),
    _subHeading('Gift Wall', action: 'See all', onAction: () => _sheet('Gift Wall', 'Sports Car ×2 • Diamond Ring ×5 • Golden Mic ×14 • Rose ×240. Gift counts are sample display data until linked to gift transactions.')),
    SizedBox(height: 104, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
      _giftPreview('🏎️','Sports Car','×2','120K'), _giftPreview('💍','Diamond Ring','×5','50K'),
      _giftPreview('🎤','Golden Mic','×14','28K'), _giftPreview('🌹','Rose','×240','2.4K'),
    ])),
    _subHeading('Photo Gallery', action: 'View All', onAction: () => _sheet('Albums', 'Your uploaded profile albums will appear here when photo storage is connected.')),
    Padding(padding: const EdgeInsets.fromLTRB(15, 0, 15, 22), child: Row(children: [
      Expanded(child: _photoPreview(0,'Studio')), const SizedBox(width: 8),
      Expanded(child: _photoPreview(1,'Stage')), const SizedBox(width: 8),
      Expanded(child: _photoPreview(2,'Moments')),
    ])),
  ]));

  Widget _gradeTag(String grade) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFD76A), borderRadius: BorderRadius.circular(5)), child: Text(grade, style: const TextStyle(color: Color(0xFF704600), fontSize: 9, fontWeight: FontWeight.w900)));

  Widget _giftPreview(String emoji, String title, String count, String value) => Container(
    width: 88, margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(color: const Color(0xFFFFF7F8), borderRadius: BorderRadius.circular(11)),
    child: Column(children: [Text(emoji, style: const TextStyle(fontSize: 25)), Text(count, style: const TextStyle(color: coral, fontSize: 10, fontWeight: FontWeight.w900)), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w700)), Text(value, style: const TextStyle(color: muted, fontSize: 8))]),
  );

  Widget _photoPreview(int index, String label) => InkWell(
    onTap: () => _sheet('Photo album', label + ' album is a preview; uploaded photos will appear here.'),
    child: AspectRatio(aspectRatio: 1, child: Container(decoration: _sampleArt(index), child: Stack(children: [
      const Center(child: Icon(Icons.photo_camera_outlined, color: Colors.white, size: 28)),
      Positioned(left: 6, bottom: 6, child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
    ]))),
  );

  Widget _momentContent() => Container(color: const Color(0xFFF7F7F9), child: Column(children: [
    _subHeading('Moments', action: '+ Create', onAction: _createMoment),
    if (moments.isEmpty) _empty('No moments yet', 'Share a photo or a thought with your followers.')
    else ...List.generate(moments.length, (i) => _momentCard(i)),
    const SizedBox(height: 20),
  ]));

  Widget _momentCard(int index) {
    final post = moments[index];
    final liked = post['liked'] == true;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12), padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [_avatar(18), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          Text(post['time'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        ])), const Icon(Icons.more_horiz, color: muted)]),
        const SizedBox(height: 10), Text(post['caption'].toString(), style: const TextStyle(color: ink, fontSize: 12, height: 1.35)),
        const SizedBox(height: 10), Container(height: 168, width: double.infinity, decoration: _sampleArt(post['tone'] as int), child: const Center(child: Icon(Icons.photo_library_outlined, color: Colors.white, size: 42))),
        const SizedBox(height: 7), Row(children: [
          InkWell(onTap: () => setState(() {
            post['liked'] = !liked;
            post['likes'] = (post['likes'] as int) + (liked ? -1 : 1);
          }), child: Row(children: [
            Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? coral : muted, size: 19),
            const SizedBox(width: 4), Text(post['likes'].toString(), style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          const SizedBox(width: 20),
          InkWell(onTap: () => _showMomentComments(index), child: const Row(children: [
            Icon(Icons.mode_comment_outlined, color: muted, size: 18), SizedBox(width: 4), Text('Comment', style: TextStyle(color: muted, fontSize: 11)),
          ])),
          const Spacer(),
          IconButton(onPressed: () async {
            await Clipboard.setData(ClipboardData(text: post['caption'].toString()));
            _notice('Moment caption copied.');
          }, icon: const Icon(Icons.share_outlined, color: muted, size: 19)),
        ]),
      ]),
    );
  }

  Future<void> _createMoment() async {
    final controller = TextEditingController();
    final value = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(18, 20, 18, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Create Moment', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(controller: controller, minLines: 3, maxLines: 5, maxLength: 300, decoration: const InputDecoration(hintText: 'What is on your mind?', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: coral), onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Publish Moment'))),
        ]),
      ),
    );
    if (value != null && value.isNotEmpty && mounted) {
      setState(() => moments.insert(0, {'caption':value, 'time':'Just now', 'likes':0, 'liked':false, 'comments':<String>[], 'tone':moments.length % 4}));
      _notice('Moment added to timeline.');
    }
    controller.dispose();
  }

  Future<void> _showMomentComments(int index) async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Comments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if ((moments[index]['comments'] as List).isEmpty) const Text('Be the first to comment.', style: TextStyle(color: muted))
          else ...((moments[index]['comments'] as List).map((v) => ListTile(dense: true, leading: _avatar(14), title: Text(v.toString(), style: const TextStyle(fontSize: 12))))),
          Row(children: [
            Expanded(child: TextField(controller: controller, decoration: const InputDecoration(hintText: 'Write a comment'))),
            IconButton(onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              setState(() => (moments[index]['comments'] as List).add(value));
              controller.clear(); refresh(() {});
            }, icon: const Icon(Icons.send, color: coral)),
          ]),
        ]),
      )),
    );
    controller.dispose();
  }

  Widget _playlistContent() => Container(color: Colors.white, child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 17, 16, 12), child: Row(children: [
      const Expanded(child: Text('My Playlists', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900))),
      FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: coral, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
        onPressed: _createPlaylist, icon: const Icon(Icons.add, size: 16), label: const Text('Create Playlist', style: TextStyle(fontSize: 10))),
    ])),
    ...playlists.map((p) => ListTile(
      onTap: () => _sheet(p['title'].toString(), p['count'].toString() + ' songs • ' + p['plays'].toString() + ' plays. Playlist editing will manage real tracks when connected.'),
      leading: SizedBox(width: 58, height: 48, child: Stack(children: [
        Positioned(left: 0, top: 0, child: _sampleArtTile(p['tone'] as int, size: 42)),
        Positioned(left: 14, top: 5, child: _sampleArtTile((p['tone'] as int) + 1, size: 42)),
      ])),
      title: Text(p['title'].toString() + ' (' + p['count'].toString() + ' songs)', style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
      subtitle: Text(p['plays'].toString() + ' plays', style: const TextStyle(color: muted, fontSize: 10)),
      trailing: const Icon(Icons.chevron_right, color: muted),
    )),
    const SizedBox(height: 18),
  ]));

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      title: const Text('Create Playlist'), content: TextField(controller: controller, maxLength: 40, decoration: const InputDecoration(hintText: 'Playlist name')),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Create'))],
    ));
    if (title != null && title.isNotEmpty && mounted) {
      setState(() => playlists.add({'title':title, 'count':0, 'plays':'0', 'tone':playlists.length % 4}));
      _notice('Playlist created.');
    }
    controller.dispose();
  }

  Widget _coverContent() {
    final filtered = coverItems.where((s) {
      if (coverFilter == 1) return s['solo'] == true;
      if (coverFilter == 2) return s['grade'] == 'SSS';
      return true;
    }).toList();
    return Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Row(children: [
        _coverFilterPill('All (28)', 0), const SizedBox(width: 7), _coverFilterPill('Solo (19)', 1), const SizedBox(width: 7), _coverFilterPill('SSS Rank (12)', 2),
      ])),
      if (songs.isNotEmpty)
        ...songs.map((s) => ListTile(
          onTap: () => _playCover((s['title'] ?? 'My recording').toString()),
          leading: _sampleArtTile(1, size: 54),
          title: Text((s['title'] ?? 'My recording').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: const Text('Cloud recording', style: TextStyle(fontSize: 10, color: muted)),
          trailing: const Icon(Icons.play_circle_outline, color: coral),
        ))
      else
        ...filtered.map((s) => ListTile(
          onTap: () => _playCover(s['title'].toString()),
          leading: Stack(children: [_sampleArtTile(s['grade'] == 'SSS' ? 0 : 2, size: 54), const Positioned.fill(child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 22)))]),
          title: Text(s['title'].toString(), style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: Text(s['date'].toString() + ' • ' + s['listeners'].toString() + ' listeners', style: const TextStyle(color: muted, fontSize: 10)),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            _gradeTag(s['grade'].toString()), const SizedBox(height: 4), Text('♥ ' + s['hearts'].toString(), style: const TextStyle(color: coral, fontSize: 9)),
          ]),
        )),
      const SizedBox(height: 15),
    ]));
  }

  Widget _coverFilterPill(String label, int index) => InkWell(
    onTap: () => setState(() => coverFilter = index), borderRadius: BorderRadius.circular(18),
    child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(color: coverFilter == index ? coral : const Color(0xFFF4F2F4), borderRadius: BorderRadius.circular(18)),
      child: Text(label, style: TextStyle(color: coverFilter == index ? Colors.white : muted, fontSize: 10, fontWeight: FontWeight.w800))),
  );

  void _playCover(String title) => setState(() { playingTitle = title; playerPlaying = true; });

  Widget _duetContent() => Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _subHeading('Open Duet Invites'),
    ...duetInvites.map((invite) => Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 9), padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: const Color(0xFFFFF7F8), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        _sampleArtTile(2, size: 48), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(invite['song'].toString(), style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          Text('Invited by ' + invite['host'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        ])),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: coral, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7)),
          onPressed: () { setState(() => invite['joined'] = invite['joined'] != true); _notice(invite['joined'] == true ? 'Duet invite accepted locally.' : 'Duet invite changed.'); },
          child: Text(invite['joined'] == true ? 'Joined' : 'Join Duet', style: const TextStyle(fontSize: 10))),
      ]),
    )),
    _subHeading('Completed Duets'),
    ...completedDuets.map((d) => ListTile(
      leading: SizedBox(width: 54, child: Stack(children: [
        const Positioned(left: 0, child: CircleAvatar(radius: 18, backgroundColor: Color(0xFFFFC5D3), child: Icon(Icons.person, color: Colors.white, size: 19))),
        const Positioned(left: 22, child: CircleAvatar(radius: 18, backgroundColor: Color(0xFF91C9E8), child: Icon(Icons.person, color: Colors.white, size: 19))),
      ])),
      title: Text(d['song']!, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
      subtitle: Text(d['a']! + ' + ' + d['b']!, style: const TextStyle(color: muted, fontSize: 10)),
      trailing: Text(d['score']! + ' pts', style: const TextStyle(color: coral, fontSize: 10, fontWeight: FontWeight.w900)),
      onTap: () => _sheet('Duet details', d['song']! + ' • duet score ' + d['score']!),
    )),
    const SizedBox(height: 16),
  ]));

  Widget _shortContent() {
    const titles = ['Kesariya Hook','Tum Hi Ho','Heeriye','Apna Bana Le','Channa Mereya','Raabta','O Maahi','Pehla Nasha'];
    const views = ['4.8K','3.2K','2.7K','6.1K','1.9K','5.4K','2.2K','1.6K'];
    return Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(10, 14, 10, 24), child: GridView.builder(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: titles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 9 / 16, crossAxisSpacing: 9, mainAxisSpacing: 9),
      itemBuilder: (context, index) => InkWell(
        onTap: () => _sheet(titles[index], '15–30 sec hook cover • ' + views[index] + ' views. Actual video playback requires uploaded video media.'),
        borderRadius: BorderRadius.circular(12),
        child: Container(decoration: _sampleArt(index), child: Stack(fit: StackFit.expand, children: [
          Center(child: Icon(Icons.graphic_eq_rounded, color: Colors.white.withOpacity(.55), size: 58)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87], stops: [0.48, 1]))),
          Positioned(left: 9, right: 8, bottom: 9, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titles[index], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5), Row(children: [
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 17), Text(views[index], style: const TextStyle(color: Colors.white, fontSize: 10)),
              const Spacer(), const Text('0:22', style: TextStyle(color: Colors.white70, fontSize: 9)),
            ]),
          ])),
        ])),
      ),
    ));
  }

  Widget _miniPlayer() {
    if (playingTitle == null) return const SizedBox.shrink();
    return Positioned(left: 10, right: 10, bottom: 82, child: Material(
      elevation: 8, color: Colors.white, borderRadius: BorderRadius.circular(14),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Row(children: [
        _sampleArtTile(0, size: 38), const SizedBox(width: 9),
        Expanded(child: Text(playingTitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 12))),
        IconButton(onPressed: () => setState(() => playerPlaying = !playerPlaying), icon: Icon(playerPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, color: coral, size: 28)),
        IconButton(onPressed: () => setState(() => playingTitle = null), icon: const Icon(Icons.close, color: muted, size: 18)),
      ])),
    ));
  }

  Widget _empty(String title, String subtitle) => Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.fromLTRB(20, 28, 20, 40), child: Column(children: [
    const Icon(Icons.music_note, size: 42, color: Color(0xFFD4D1D8)),
    const SizedBox(height: 9), Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 11)),
  ]));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      body: Stack(children: [
        SingleChildScrollView(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(children: [
                const SizedBox(height: 345),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 0),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 45),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                        child: Row(children: [
                          _stat(_format(followers), 'Followers', icon: Icons.people_alt_outlined,
                            onTap: () => _sheet('Followers', followers.toString() + ' followers')),
                          _stat(_format(following), 'Following', icon: Icons.person_add_alt_1_outlined,
                            onTap: () => _sheet('Following', following.toString() + ' following')),
                          _stat('—', 'Rank', icon: Icons.emoji_events_outlined, rank: true,
                            onTap: () => _sheet('Rank Leaderboard', 'Ranking data is not available yet.')),
                          _stat(_format(gifts), 'Gifts', icon: Icons.card_giftcard,
                            onTap: () => _sheet('Gifts Received', gifts.toString() + ' gift value received')),
                        ]),
                      ),
                      InkWell(
                        onTap: _applicationsSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const CircleAvatar(radius: 8, backgroundColor: Color(0xFFFFD6E0),
                              child: Icon(Icons.person, size: 10, color: coral)),
                            const SizedBox(width: 6),
                            const Text('1 application', style: TextStyle(color: muted, fontSize: 10)),
                          ]),
                        ),
                      ),
                      _familyCard(),
                      _shortcutGrid(),
                      const SizedBox(height: 4),
                      _tabs(),
                      _tabContent(),
                    ]),
                  ),
                ),
              ]),
              Positioned(left: 0, right: 0, top: 0, child: _cover()),
            ],
          ),
        ),
        _miniPlayer(),
        Positioned(
          right: 17, bottom: 22,
          child: FloatingActionButton(
            heroTag: 'profileCreatePost',
            backgroundColor: coral,
            elevation: 5,
            onPressed: _createMoment,
            child: const Icon(Icons.add, color: Colors.white, size: 29),
          ),
        ),
      ]),
    );
  }

  String _format(int n) {
    if (n >= 1000000) return (n / 1000000).toStringAsFixed(1) + 'M';
    if (n >= 1000) return (n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1) + 'K';
    return n.toString();
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.userCoins,
    required this.userDiamonds,
    required this.onCoinsChanged,
    required this.onDiamondsChanged,
  });

  final int userCoins;
  final int userDiamonds;
  final ValueChanged<int> onCoinsChanged;
  final ValueChanged<int> onDiamondsChanged;

  static const Color _coral = Color(0xFFFF5A79);

  Future<void> _message(BuildContext context, String title, String body) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(color: Colors.black54, height: 1.4)),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))),
        ]),
      )),
    );
  }

  Widget _walletRow({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String balance,
    required VoidCallback onTap,
  }) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    leading: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(color: color.withOpacity(.13), borderRadius: BorderRadius.circular(13)),
      child: Icon(icon, color: color, size: 25),
    ),
    title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF25232B))),
    subtitle: Text(balance, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w800)),
    trailing: const Icon(Icons.chevron_right, color: Colors.black45),
  );

  void _openRecharge(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => RechargeCoinsScreen(
      initialCoins: userCoins,
      onBalanceChanged: onCoinsChanged,
    )));
  }

  void _openDiamonds(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => MyDiamondsScreen(
      initialDiamonds: userDiamonds,
      initialCoins: userCoins,
      onDiamondsChanged: onDiamondsChanged,
      onCoinsChanged: onCoinsChanged,
    )));
  }

  Widget _group(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: Colors.black45, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 5),
      ...children,
    ]),
  );

  Widget _item(BuildContext context, IconData icon, String title, String subtitle, VoidCallback action) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: _coral),
    title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.black45)),
    trailing: const Icon(Icons.chevron_right, color: Colors.black38),
    onTap: action,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF25232B),
        elevation: 0,
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Card(
          color: Colors.white,
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            _walletRow(
              context: context,
              icon: Icons.monetization_on_rounded,
              color: const Color(0xFFE3A500),
              title: 'Recharge / My Coins',
              balance: userCoins.toString() + ' Coins',
              onTap: () => _openRecharge(context),
            ),
            const Divider(height: 1, indent: 70, endIndent: 14),
            _walletRow(
              context: context,
              icon: Icons.diamond_rounded,
              color: const Color(0xFF20BFD0),
              title: 'My Diamonds (Gift Income)',
              balance: userDiamonds.toString() + ' Diamonds',
              onTap: () => _openDiamonds(context),
            ),
          ]),
        ),
        _group('ACCOUNT', [
          _item(context, Icons.person_outline, 'Account & Security', 'Login, linked accounts and account details',
            () => _message(context, 'Account & Security', 'Your sign-in and linked-account settings are controlled by your SargamStar account.')),
          _item(context, Icons.edit_outlined, 'Edit Profile', 'Name, bio, gender and profile details',
            () => _message(context, 'Edit Profile', 'Return to your profile and tap the edit icon beside your username.')),
        ]),
        _group('PRIVACY', [
          _item(context, Icons.lock_outline, 'Privacy Settings', 'Profile visibility and interaction controls',
            () => _message(context, 'Privacy Settings', 'Privacy controls will be available when the account privacy service is connected.')),
        ]),
        _group('GENERAL', [
          _item(context, Icons.cached, 'Audio Cache', 'Manage locally cached audio',
            () => _message(context, 'Audio Cache', 'Audio cache management is not connected to a local audio cache service in this build.')),
          _item(context, Icons.help_outline, 'Help & Support', 'FAQs and contact support',
            () => _message(context, 'Help & Support', 'Support centre is not connected yet.')),
        ]),
        const SizedBox(height: 12),
        Card(color: Colors.white, child: ListTile(
          leading: const Icon(Icons.logout, color: _coral),
          title: const Text('Log Out', style: TextStyle(color: _coral, fontWeight: FontWeight.w800)),
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Log Out?'),
                content: const Text('You will be signed out of this SargamStar account.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log Out')),
                ],
              ),
            );
            if (confirm == true) {
              try {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Log out failed: $e')));
              }
            }
          },
        )),
      ]),
    );
  }
}

class _CoinPack {
  const _CoinPack({
    required this.coins,
    required this.bonus,
    required this.price,
    this.badge = '',
  });

  final int coins;
  final int bonus;
  final int price;
  final String badge;
}

class RechargeCoinsScreen extends StatefulWidget {
  const RechargeCoinsScreen({
    super.key,
    required this.initialCoins,
    required this.onBalanceChanged,
  });

  final int initialCoins;
  final ValueChanged<int> onBalanceChanged;

  @override
  State<RechargeCoinsScreen> createState() => _RechargeCoinsScreenState();
}

class _RechargeCoinsScreenState extends State<RechargeCoinsScreen> {
  static const Color _gold = Color(0xFFFFC928);
  static const Color _coral = Color(0xFFFF5A65);

  final List<_CoinPack> _packs = const [
    _CoinPack(coins: 60, bonus: 0, price: 80),
    _CoinPack(coins: 200, bonus: 10, price: 250, badge: '+10 Bonus'),
    _CoinPack(coins: 500, bonus: 35, price: 600, badge: '+35 Bonus'),
    _CoinPack(coins: 1000, bonus: 100, price: 1150, badge: '+100 Bonus • HOT'),
    _CoinPack(coins: 2500, bonus: 300, price: 2800, badge: '+300 Bonus • BEST'),
    _CoinPack(coins: 5000, bonus: 750, price: 5500, badge: '+750 Bonus • VIP'),
  ];

  late int _balance;
  int _selected = 1;

  @override
  void initState() {
    super.initState();
    _balance = widget.initialCoins;
  }

  void _recharge() {
    final pack = _packs[_selected];
    final added = pack.coins + pack.bonus;
    setState(() => _balance += added);
    widget.onBalanceChanged(_balance);
    final message = pack.bonus > 0
        ? 'Recharge Successful! Added ' + pack.coins.toString() + ' + ' + pack.bonus.toString() + ' Free Bonus Coins.'
        : 'Recharge Successful! Added ' + pack.coins.toString() + ' Coins.';
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 42),
        title: const Text('Recharge Successful!'),
        content: Text(message + '\n\nDemo wallet credit only. Real payment is not connected.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
      ),
    );
  }

  Widget _packCard(_CoinPack pack, int index) {
    final selected = _selected == index;
    return InkWell(
      onTap: () => setState(() => _selected = index),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: selected ? _coral : const Color(0xFFEAE7E8), width: selected ? 2 : 1),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.035), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 35, 10, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.monetization_on_rounded, color: _gold, size: 25),
              const SizedBox(height: 5),
              Text(pack.coins.toString() + ' Coins', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF29252C))),
              if (pack.bonus > 0) Text('+ ' + pack.bonus.toString() + ' Coins Free', style: const TextStyle(fontSize: 10, color: Color(0xFF1B9C70), fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              Text('₹' + pack.price.toString(), style: const TextStyle(fontSize: 17, color: Color(0xFFCE8D00), fontWeight: FontWeight.w900)),
            ]),
          ),
          if (pack.badge.isNotEmpty)
            Positioned(
              top: 8,
              right: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_coral, Color(0xFFFF9B45)]),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(pack.badge, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
              ),
            ),
          if (selected)
            const Positioned(right: 7, bottom: 7, child: Icon(Icons.check_circle, color: _coral, size: 18)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pack = _packs[_selected];
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      appBar: AppBar(
        title: const Text('Recharge / My Coins', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF25232B),
        elevation: 0,
      ),
      body: SafeArea(child: Column(children: [
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE17A), Color(0xFFE8A900), Color(0xFFB87500)]),
              boxShadow: [BoxShadow(color: _gold.withOpacity(.24), blurRadius: 15, offset: const Offset(0, 6))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('My Coins Balance', style: TextStyle(color: Color(0xFF654400), fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.monetization_on_rounded, color: Colors.white, size: 32),
                const SizedBox(width: 9),
                Text(_balance.toString() + ' Coins', style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('Choose a Coin Pack', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF25232B))),
          const SizedBox(height: 11),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _packs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.13),
            itemBuilder: (context, index) => _packCard(_packs[index], index),
          ),
          const SizedBox(height: 10),
          const Text('Demo mode: payment gateway is not connected. Selecting Recharge Now adds test coins only on this screen/session.', style: TextStyle(color: Colors.black45, fontSize: 10, height: 1.35)),
        ]))),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(colors: [Color(0xFFFFD65C), Color(0xFFFF8A45), Color(0xFFFF5A65)]),
              ),
              child: ElevatedButton(
                onPressed: _recharge,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text('Recharge Now • ₹' + pack.price.toString(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ),
      ])),
    );
  }
}

class MyDiamondsScreen extends StatefulWidget {
  const MyDiamondsScreen({
    super.key,
    required this.initialDiamonds,
    required this.initialCoins,
    required this.onDiamondsChanged,
    required this.onCoinsChanged,
  });

  final int initialDiamonds;
  final int initialCoins;
  final ValueChanged<int> onDiamondsChanged;
  final ValueChanged<int> onCoinsChanged;

  @override
  State<MyDiamondsScreen> createState() => _MyDiamondsScreenState();
}

class _MyDiamondsScreenState extends State<MyDiamondsScreen> {
  int _diamonds = 0;
  int _coins = 0;

  @override
  void initState() {
    super.initState();
    _diamonds = widget.initialDiamonds;
    _coins = widget.initialCoins;
  }

  void _exchange() {
    if (_diamonds < 100) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You need at least 100 Diamonds to exchange.')));
      return;
    }
    setState(() {
      _diamonds -= 100;
      _coins += 50;
    });
    widget.onDiamondsChanged(_diamonds);
    widget.onCoinsChanged(_coins);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Exchanged 100 Diamonds into 50 Coins (demo wallet).')));
  }

  Widget _historyRow(IconData icon, String title, String detail, String amount) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(backgroundColor: const Color(0xFFE8FBFD), child: Icon(icon, color: const Color(0xFF20BFD0))),
    title: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
    subtitle: Text(detail, style: const TextStyle(fontSize: 10, color: Colors.black45)),
    trailing: Text(amount, style: const TextStyle(color: Color(0xFF159EAE), fontSize: 11, fontWeight: FontWeight.w900)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      appBar: AppBar(
        title: const Text('My Diamonds', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF25232B),
        elevation: 0,
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7DE8F0), Color(0xFF19B9CC), Color(0xFF087C9C)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total Gift Diamonds', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.diamond_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 9),
              Text(_diamonds.toString() + ' Diamonds', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Gift History Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF25232B))),
        const SizedBox(height: 5),
        const Text('Sample breakdown only — actual Party Room and Cover gift transactions are not connected yet.', style: TextStyle(color: Colors.black45, fontSize: 10)),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            _historyRow(Icons.card_giftcard, 'Received room gifts', 'Gift diamonds from Party Rooms', '+ 980'),
            const Divider(height: 1),
            _historyRow(Icons.music_note, 'Cover / song gifts', 'Gift diamonds from your Covers', '+ 500'),
          ]),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Exchange Diamonds to Coins', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 7),
            const Text('100 Diamonds  →  50 Coins', style: TextStyle(color: Color(0xFF159EAE), fontSize: 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('Available: ' + _diamonds.toString() + ' Diamonds  •  Wallet: ' + _coins.toString() + ' Coins', style: const TextStyle(color: Colors.black54, fontSize: 11)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _diamonds >= 100 ? _exchange : null,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF18B8C9), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Exchange 100 Diamonds → 50 Coins', style: TextStyle(fontWeight: FontWeight.w900)),
            )),
            const SizedBox(height: 7),
            const Text('Demo exchange updates the current app session only; secure server-side wallet conversion is not connected.', style: TextStyle(color: Colors.black45, fontSize: 10)),
          ]),
        ),
      ]),
    );
  }
}

class _tinyTag extends StatelessWidget {
  const _tinyTag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800)));
}

).hasMatch(query)) {
                  refresh(() { error = 'Please enter exactly 16 digits.'; foundProfile = null; });
                  return;
                }
                refresh(() { searching = true; error = null; foundProfile = null; });
                try {
                  final rows = await Supabase.instance.client.from('profiles').select('id, display_name, sid, avatar_url').eq('sid', query).limit(1);
                  refresh(() {
                    foundProfile = rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
                    if (foundProfile == null) error = 'No account found with this SID.';
                    searching = false;
                  });
                } catch (e) {
                  refresh(() { searching = false; error = 'SID search is unavailable: $e'; });
                }
              },
              child: Text(searching ? 'Searching…' : 'Search SID'),
            )),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: coral, fontSize: 12))),
            if (foundProfile != null) ...[
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundImage: (foundProfile!['avatar_url'] as String?)?.isNotEmpty == true ? NetworkImage(foundProfile!['avatar_url'] as String) : null,
                  child: (foundProfile!['avatar_url'] as String?)?.isNotEmpty == true ? null : const Icon(Icons.person),
                ),
                title: Text((foundProfile!['display_name'] ?? 'Sargam Singer').toString()),
                subtitle: Text('ID: ' + (foundProfile!['sid'] ?? controller.text).toString()),
                trailing: const Icon(Icons.person_add_alt_1, color: coral),
              ),
              const Text('Account found. Friend-request sending will activate when the friend-request service is connected.', style: TextStyle(color: muted, fontSize: 11)),
            ],
          ]),
        ),
      )),
    );
    controller.dispose();
  }

  Future<void> _showLinkedSocialDialog() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Linked Social Accounts'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(leading: Icon(Icons.facebook, color: Color(0xFF1877F2)), title: Text('Facebook'), subtitle: Text('Not linked')),
          const ListTile(leading: Icon(Icons.g_mobiledata, color: Color(0xFF4285F4), size: 30), title: Text('Google'), subtitle: Text('Not linked')),
          const Divider(),
          const Text('Invite friends to SargamStar by sharing your profile card.', style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () { Navigator.pop(c); _showShareProfileSheet(); }, child: const Text('Share Invite')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _showShareProfileSheet() async {
    final profileText = 'Join me on SargamStar!\\n$name\\n16-Digit SID: $sid';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Share Profile Card', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          Container(
            width: double.infinity, padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF30283D), Color(0xFF5A244B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(children: [
              _avatar(34),
              const SizedBox(height: 9),
              Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text('SargamStar ID: $sid', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              const Icon(Icons.qr_code_2, color: Colors.white, size: 66),
              const Text('Profile QR preview', style: TextStyle(color: Colors.white70, fontSize: 10)),
            ]),
          ),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () async { await Clipboard.setData(ClipboardData(text: profileText)); if (c.mounted) Navigator.pop(c); _notice('Profile details copied.'); },
            icon: const Icon(Icons.copy), label: const Text('Copy Profile Link / Details'),
          )),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: coral),
            onPressed: () async { await Clipboard.setData(ClipboardData(text: profileText)); if (c.mounted) Navigator.pop(c); _notice('Profile card copied. Paste it into WhatsApp or a friend chat.'); },
            icon: const Icon(Icons.share), label: const Text('Share to WhatsApp / Friends'),
          )),
        ]),
      )),
    );
  }

  Widget _topIcon(IconData icon, VoidCallback action, {double size = 20}) => IconButton(
    onPressed: action,
    icon: Icon(icon, color: Colors.white, size: size),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 22, height: 28),
    visualDensity: VisualDensity.compact,
    splashRadius: 20,
  );

  Widget _stat(String value, String label, {required IconData icon, bool rank = false, required VoidCallback onTap}) => Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: coral, size: 22),
            const SizedBox(height: 5),
            Stack(clipBehavior: Clip.none, children: [
              Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
              if (rank) Positioned(right: -18, top: -5, child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFFF4081), borderRadius: BorderRadius.circular(7)), child: const Text('+5', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)))),
            ]),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    ),
  );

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

  Widget _gridItem(String label, IconData icon, VoidCallback action, {bool compact = false}) => InkWell(
    onTap: action, borderRadius: BorderRadius.circular(12),
    child: SizedBox(height: 78, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: coral, size: compact ? 18 : 26),
      SizedBox(height: compact ? 4 : 7),
      Text(label, maxLines: 1, style: TextStyle(color: const Color(0xFF77747C), fontSize: compact ? 9 : 10, letterSpacing: .3, fontWeight: FontWeight.w700)),
    ])),
  );

  Widget _shortcutGrid() => Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Column(children: [
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4, mainAxisSpacing: 2, childAspectRatio: 1.12, children: [
      _gridItem('DRAFTS', Icons.mic_none_outlined, () => _sheet('Drafts', 'Local unfinished recordings saved on this device will appear here.')),
      _gridItem('MY SONGS', Icons.audio_file_outlined, () => _sheet('My Songs', songs.isEmpty ? 'No cloud recordings found.' : songs.map((s) => (s['title'] ?? 'Recording').toString()).join('\n'))),
      _gridItem('RINGTONES', Icons.notifications_active_outlined, () => _sheet('Ringtones', 'Ringtone trimming and setting as a phone ringtone require audio editing and device permissions; this feature is not enabled yet.')),
      _gridItem('DAILY TASK', Icons.event_available_outlined, _dailyTask, compact: true),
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
    switch (tab) {
      case 0: return _homepageContent();
      case 1: return _momentContent();
      case 2: return _playlistContent();
      case 3: return _coverContent();
      case 4: return _duetContent();
      case 5: return _shortContent();
      default: return _empty('No content', 'Start by recording a song.');
    }
  }

  BoxDecoration _sampleArt(int index) {
    const palettes = [
      [Color(0xFF542E58), Color(0xFFE18A9C)],
      [Color(0xFF244B65), Color(0xFF75B9C8)],
      [Color(0xFF9A5B35), Color(0xFFE8BE77)],
      [Color(0xFF39365F), Color(0xFF8A82C8)],
    ];
    return BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palettes[index % palettes.length]),
    );
  }

  Widget _sampleArtTile(int index, {double size = 64}) => Container(
    width: size, height: size, decoration: _sampleArt(index),
    child: Icon(Icons.music_note_rounded, color: Colors.white.withOpacity(.9), size: size * .42),
  );

  Widget _subHeading(String title, {String? action, VoidCallback? onAction}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 17, 16, 10),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900))),
      if (action != null) InkWell(onTap: onAction, child: Text(action, style: const TextStyle(color: coral, fontSize: 11, fontWeight: FontWeight.w800))),
    ]),
  );

  Widget _homepageContent() => Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _subHeading('Pinned Best Cover', action: 'View all', onAction: () => setState(() => tab = 3)),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 15), child: InkWell(
      onTap: () => _playCover('Tum Hi Ho'),
      child: Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: const Color(0xFFFFF6F8), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFE1E7))),
        child: Row(children: [
          Stack(children: [_sampleArtTile(0, size: 84), const Positioned.fill(child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 30)))]),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tum Hi Ho', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
            SizedBox(height: 4), Text('Arijit Singh • Best Cover', style: TextStyle(color: muted, fontSize: 10)),
            SizedBox(height: 8), Row(children: [
              _gradeTag('SSS'), SizedBox(width: 8), Icon(Icons.play_arrow, size: 14, color: muted), Text('12.4K', style: TextStyle(color: muted, fontSize: 10)),
            ]),
          ])),
          IconButton(onPressed: () {
            if (playingTitle == 'Tum Hi Ho') { setState(() => playerPlaying = !playerPlaying); } else { _playCover('Tum Hi Ho'); }
          }, icon: Icon(playingTitle == 'Tum Hi Ho' && playerPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, color: coral, size: 32)),
        ]),
      ),
    )),
    _subHeading('Gift Wall', action: 'See all', onAction: () => _sheet('Gift Wall', 'Sports Car ×2 • Diamond Ring ×5 • Golden Mic ×14 • Rose ×240. Gift counts are sample display data until linked to gift transactions.')),
    SizedBox(height: 104, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
      _giftPreview('🏎️','Sports Car','×2','120K'), _giftPreview('💍','Diamond Ring','×5','50K'),
      _giftPreview('🎤','Golden Mic','×14','28K'), _giftPreview('🌹','Rose','×240','2.4K'),
    ])),
    _subHeading('Photo Gallery', action: 'View All', onAction: () => _sheet('Albums', 'Your uploaded profile albums will appear here when photo storage is connected.')),
    Padding(padding: const EdgeInsets.fromLTRB(15, 0, 15, 22), child: Row(children: [
      Expanded(child: _photoPreview(0,'Studio')), const SizedBox(width: 8),
      Expanded(child: _photoPreview(1,'Stage')), const SizedBox(width: 8),
      Expanded(child: _photoPreview(2,'Moments')),
    ])),
  ]));

  Widget _gradeTag(String grade) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFD76A), borderRadius: BorderRadius.circular(5)), child: Text(grade, style: const TextStyle(color: Color(0xFF704600), fontSize: 9, fontWeight: FontWeight.w900)));

  Widget _giftPreview(String emoji, String title, String count, String value) => Container(
    width: 88, margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(color: const Color(0xFFFFF7F8), borderRadius: BorderRadius.circular(11)),
    child: Column(children: [Text(emoji, style: const TextStyle(fontSize: 25)), Text(count, style: const TextStyle(color: coral, fontSize: 10, fontWeight: FontWeight.w900)), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w700)), Text(value, style: const TextStyle(color: muted, fontSize: 8))]),
  );

  Widget _photoPreview(int index, String label) => InkWell(
    onTap: () => _sheet('Photo album', label + ' album is a preview; uploaded photos will appear here.'),
    child: AspectRatio(aspectRatio: 1, child: Container(decoration: _sampleArt(index), child: Stack(children: [
      const Center(child: Icon(Icons.photo_camera_outlined, color: Colors.white, size: 28)),
      Positioned(left: 6, bottom: 6, child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
    ]))),
  );

  Widget _momentContent() => Container(color: const Color(0xFFF7F7F9), child: Column(children: [
    _subHeading('Moments', action: '+ Create', onAction: _createMoment),
    if (moments.isEmpty) _empty('No moments yet', 'Share a photo or a thought with your followers.')
    else ...List.generate(moments.length, (i) => _momentCard(i)),
    const SizedBox(height: 20),
  ]));

  Widget _momentCard(int index) {
    final post = moments[index];
    final liked = post['liked'] == true;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12), padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [_avatar(18), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          Text(post['time'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        ])), const Icon(Icons.more_horiz, color: muted)]),
        const SizedBox(height: 10), Text(post['caption'].toString(), style: const TextStyle(color: ink, fontSize: 12, height: 1.35)),
        const SizedBox(height: 10), Container(height: 168, width: double.infinity, decoration: _sampleArt(post['tone'] as int), child: const Center(child: Icon(Icons.photo_library_outlined, color: Colors.white, size: 42))),
        const SizedBox(height: 7), Row(children: [
          InkWell(onTap: () => setState(() {
            post['liked'] = !liked;
            post['likes'] = (post['likes'] as int) + (liked ? -1 : 1);
          }), child: Row(children: [
            Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? coral : muted, size: 19),
            const SizedBox(width: 4), Text(post['likes'].toString(), style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          const SizedBox(width: 20),
          InkWell(onTap: () => _showMomentComments(index), child: const Row(children: [
            Icon(Icons.mode_comment_outlined, color: muted, size: 18), SizedBox(width: 4), Text('Comment', style: TextStyle(color: muted, fontSize: 11)),
          ])),
          const Spacer(),
          IconButton(onPressed: () async {
            await Clipboard.setData(ClipboardData(text: post['caption'].toString()));
            _notice('Moment caption copied.');
          }, icon: const Icon(Icons.share_outlined, color: muted, size: 19)),
        ]),
      ]),
    );
  }

  Future<void> _createMoment() async {
    final controller = TextEditingController();
    final value = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(18, 20, 18, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Create Moment', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(controller: controller, minLines: 3, maxLines: 5, maxLength: 300, decoration: const InputDecoration(hintText: 'What is on your mind?', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: coral), onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Publish Moment'))),
        ]),
      ),
    );
    if (value != null && value.isNotEmpty && mounted) {
      setState(() => moments.insert(0, {'caption':value, 'time':'Just now', 'likes':0, 'liked':false, 'comments':<String>[], 'tone':moments.length % 4}));
      _notice('Moment added to timeline.');
    }
    controller.dispose();
  }

  Future<void> _showMomentComments(int index) async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Comments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if ((moments[index]['comments'] as List).isEmpty) const Text('Be the first to comment.', style: TextStyle(color: muted))
          else ...((moments[index]['comments'] as List).map((v) => ListTile(dense: true, leading: _avatar(14), title: Text(v.toString(), style: const TextStyle(fontSize: 12))))),
          Row(children: [
            Expanded(child: TextField(controller: controller, decoration: const InputDecoration(hintText: 'Write a comment'))),
            IconButton(onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              setState(() => (moments[index]['comments'] as List).add(value));
              controller.clear(); refresh(() {});
            }, icon: const Icon(Icons.send, color: coral)),
          ]),
        ]),
      )),
    );
    controller.dispose();
  }

  Widget _playlistContent() => Container(color: Colors.white, child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 17, 16, 12), child: Row(children: [
      const Expanded(child: Text('My Playlists', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900))),
      FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: coral, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
        onPressed: _createPlaylist, icon: const Icon(Icons.add, size: 16), label: const Text('Create Playlist', style: TextStyle(fontSize: 10))),
    ])),
    ...playlists.map((p) => ListTile(
      onTap: () => _sheet(p['title'].toString(), p['count'].toString() + ' songs • ' + p['plays'].toString() + ' plays. Playlist editing will manage real tracks when connected.'),
      leading: SizedBox(width: 58, height: 48, child: Stack(children: [
        Positioned(left: 0, top: 0, child: _sampleArtTile(p['tone'] as int, size: 42)),
        Positioned(left: 14, top: 5, child: _sampleArtTile((p['tone'] as int) + 1, size: 42)),
      ])),
      title: Text(p['title'].toString() + ' (' + p['count'].toString() + ' songs)', style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
      subtitle: Text(p['plays'].toString() + ' plays', style: const TextStyle(color: muted, fontSize: 10)),
      trailing: const Icon(Icons.chevron_right, color: muted),
    )),
    const SizedBox(height: 18),
  ]));

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      title: const Text('Create Playlist'), content: TextField(controller: controller, maxLength: 40, decoration: const InputDecoration(hintText: 'Playlist name')),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Create'))],
    ));
    if (title != null && title.isNotEmpty && mounted) {
      setState(() => playlists.add({'title':title, 'count':0, 'plays':'0', 'tone':playlists.length % 4}));
      _notice('Playlist created.');
    }
    controller.dispose();
  }

  Widget _coverContent() {
    final filtered = coverItems.where((s) {
      if (coverFilter == 1) return s['solo'] == true;
      if (coverFilter == 2) return s['grade'] == 'SSS';
      return true;
    }).toList();
    return Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Row(children: [
        _coverFilterPill('All (28)', 0), const SizedBox(width: 7), _coverFilterPill('Solo (19)', 1), const SizedBox(width: 7), _coverFilterPill('SSS Rank (12)', 2),
      ])),
      if (songs.isNotEmpty)
        ...songs.map((s) => ListTile(
          onTap: () => _playCover((s['title'] ?? 'My recording').toString()),
          leading: _sampleArtTile(1, size: 54),
          title: Text((s['title'] ?? 'My recording').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: const Text('Cloud recording', style: TextStyle(fontSize: 10, color: muted)),
          trailing: const Icon(Icons.play_circle_outline, color: coral),
        ))
      else
        ...filtered.map((s) => ListTile(
          onTap: () => _playCover(s['title'].toString()),
          leading: Stack(children: [_sampleArtTile(s['grade'] == 'SSS' ? 0 : 2, size: 54), const Positioned.fill(child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 22)))]),
          title: Text(s['title'].toString(), style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: Text(s['date'].toString() + ' • ' + s['listeners'].toString() + ' listeners', style: const TextStyle(color: muted, fontSize: 10)),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            _gradeTag(s['grade'].toString()), const SizedBox(height: 4), Text('♥ ' + s['hearts'].toString(), style: const TextStyle(color: coral, fontSize: 9)),
          ]),
        )),
      const SizedBox(height: 15),
    ]));
  }

  Widget _coverFilterPill(String label, int index) => InkWell(
    onTap: () => setState(() => coverFilter = index), borderRadius: BorderRadius.circular(18),
    child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(color: coverFilter == index ? coral : const Color(0xFFF4F2F4), borderRadius: BorderRadius.circular(18)),
      child: Text(label, style: TextStyle(color: coverFilter == index ? Colors.white : muted, fontSize: 10, fontWeight: FontWeight.w800))),
  );

  void _playCover(String title) => setState(() { playingTitle = title; playerPlaying = true; });

  Widget _duetContent() => Container(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _subHeading('Open Duet Invites'),
    ...duetInvites.map((invite) => Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 9), padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: const Color(0xFFFFF7F8), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        _sampleArtTile(2, size: 48), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(invite['song'].toString(), style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
          Text('Invited by ' + invite['host'].toString(), style: const TextStyle(color: muted, fontSize: 10)),
        ])),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: coral, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7)),
          onPressed: () { setState(() => invite['joined'] = invite['joined'] != true); _notice(invite['joined'] == true ? 'Duet invite accepted locally.' : 'Duet invite changed.'); },
          child: Text(invite['joined'] == true ? 'Joined' : 'Join Duet', style: const TextStyle(fontSize: 10))),
      ]),
    )),
    _subHeading('Completed Duets'),
    ...completedDuets.map((d) => ListTile(
      leading: SizedBox(width: 54, child: Stack(children: [
        const Positioned(left: 0, child: CircleAvatar(radius: 18, backgroundColor: Color(0xFFFFC5D3), child: Icon(Icons.person, color: Colors.white, size: 19))),
        const Positioned(left: 22, child: CircleAvatar(radius: 18, backgroundColor: Color(0xFF91C9E8), child: Icon(Icons.person, color: Colors.white, size: 19))),
      ])),
      title: Text(d['song']!, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
      subtitle: Text(d['a']! + ' + ' + d['b']!, style: const TextStyle(color: muted, fontSize: 10)),
      trailing: Text(d['score']! + ' pts', style: const TextStyle(color: coral, fontSize: 10, fontWeight: FontWeight.w900)),
      onTap: () => _sheet('Duet details', d['song']! + ' • duet score ' + d['score']!),
    )),
    const SizedBox(height: 16),
  ]));

  Widget _shortContent() {
    const titles = ['Kesariya Hook','Tum Hi Ho','Heeriye','Apna Bana Le','Channa Mereya','Raabta','O Maahi','Pehla Nasha'];
    const views = ['4.8K','3.2K','2.7K','6.1K','1.9K','5.4K','2.2K','1.6K'];
    return Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(10, 14, 10, 24), child: GridView.builder(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: titles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 9 / 16, crossAxisSpacing: 9, mainAxisSpacing: 9),
      itemBuilder: (context, index) => InkWell(
        onTap: () => _sheet(titles[index], '15–30 sec hook cover • ' + views[index] + ' views. Actual video playback requires uploaded video media.'),
        borderRadius: BorderRadius.circular(12),
        child: Container(decoration: _sampleArt(index), child: Stack(fit: StackFit.expand, children: [
          Center(child: Icon(Icons.graphic_eq_rounded, color: Colors.white.withOpacity(.55), size: 58)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87], stops: [0.48, 1]))),
          Positioned(left: 9, right: 8, bottom: 9, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titles[index], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5), Row(children: [
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 17), Text(views[index], style: const TextStyle(color: Colors.white, fontSize: 10)),
              const Spacer(), const Text('0:22', style: TextStyle(color: Colors.white70, fontSize: 9)),
            ]),
          ])),
        ])),
      ),
    ));
  }

  Widget _miniPlayer() {
    if (playingTitle == null) return const SizedBox.shrink();
    return Positioned(left: 10, right: 10, bottom: 82, child: Material(
      elevation: 8, color: Colors.white, borderRadius: BorderRadius.circular(14),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Row(children: [
        _sampleArtTile(0, size: 38), const SizedBox(width: 9),
        Expanded(child: Text(playingTitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 12))),
        IconButton(onPressed: () => setState(() => playerPlaying = !playerPlaying), icon: Icon(playerPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, color: coral, size: 28)),
        IconButton(onPressed: () => setState(() => playingTitle = null), icon: const Icon(Icons.close, color: muted, size: 18)),
      ])),
    ));
  }

  Widget _empty(String title, String subtitle) => Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.fromLTRB(20, 28, 20, 40), child: Column(children: [
    const Icon(Icons.music_note, size: 42, color: Color(0xFFD4D1D8)),
    const SizedBox(height: 9), Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 11)),
  ]));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      body: Stack(children: [
        SingleChildScrollView(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(children: [
                const SizedBox(height: 345),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 0),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 45),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                        child: Row(children: [
                          _stat(_format(followers), 'Followers', icon: Icons.people_alt_outlined,
                            onTap: () => _sheet('Followers', followers.toString() + ' followers')),
                          _stat(_format(following), 'Following', icon: Icons.person_add_alt_1_outlined,
                            onTap: () => _sheet('Following', following.toString() + ' following')),
                          _stat('—', 'Rank', icon: Icons.emoji_events_outlined, rank: true,
                            onTap: () => _sheet('Rank Leaderboard', 'Ranking data is not available yet.')),
                          _stat(_format(gifts), 'Gifts', icon: Icons.card_giftcard,
                            onTap: () => _sheet('Gifts Received', gifts.toString() + ' gift value received')),
                        ]),
                      ),
                      InkWell(
                        onTap: _applicationsSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const CircleAvatar(radius: 8, backgroundColor: Color(0xFFFFD6E0),
                              child: Icon(Icons.person, size: 10, color: coral)),
                            const SizedBox(width: 6),
                            const Text('1 application', style: TextStyle(color: muted, fontSize: 10)),
                          ]),
                        ),
                      ),
                      _familyCard(),
                      _shortcutGrid(),
                      const SizedBox(height: 4),
                      _tabs(),
                      _tabContent(),
                    ]),
                  ),
                ),
              ]),
              Positioned(left: 0, right: 0, top: 0, child: _cover()),
            ],
          ),
        ),
        _miniPlayer(),
        Positioned(
          right: 17, bottom: 22,
          child: FloatingActionButton(
            heroTag: 'profileCreatePost',
            backgroundColor: coral,
            elevation: 5,
            onPressed: _createMoment,
            child: const Icon(Icons.add, color: Colors.white, size: 29),
          ),
        ),
      ]),
    );
  }

  String _format(int n) {
    if (n >= 1000000) return (n / 1000000).toStringAsFixed(1) + 'M';
    if (n >= 1000) return (n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1) + 'K';
    return n.toString();
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const Color _coral = Color(0xFFFF5A79);

  Future<void> _message(BuildContext context, String title, String body) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(color: Colors.black54, height: 1.4)),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF25232B),
        elevation: 0,
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        _group('ACCOUNT', [
          _item(context, Icons.person_outline, 'Account & Security', 'Login, linked accounts and account details',
            () => _message(context, 'Account & Security', 'Your sign-in and linked-account settings are controlled by your SargamStar account.')),
          _item(context, Icons.edit_outlined, 'Edit Profile', 'Name, bio, gender and profile details',
            () => _message(context, 'Edit Profile', 'Return to your profile and tap the edit icon beside your username.')),
        ]),
        _group('PRIVACY', [
          _item(context, Icons.lock_outline, 'Privacy Settings', 'Profile visibility and interaction controls',
            () => _message(context, 'Privacy Settings', 'Privacy controls will be available when the account privacy service is connected.')),
        ]),
        _group('GENERAL', [
          _item(context, Icons.cached, 'Audio Cache', 'Manage locally cached audio',
            () => _message(context, 'Audio Cache', 'Audio cache management is not connected to a local audio cache service in this build.')),
          _item(context, Icons.help_outline, 'Help & Support', 'FAQs and contact support',
            () => _message(context, 'Help & Support', 'Support centre is not connected yet.')),
        ]),
        const SizedBox(height: 12),
        Card(color: Colors.white, child: ListTile(
          leading: const Icon(Icons.logout, color: _coral),
          title: const Text('Log Out', style: TextStyle(color: _coral, fontWeight: FontWeight.w800)),
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Log Out?'),
                content: const Text('You will be signed out of this SargamStar account.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log Out')),
                ],
              ),
            );
            if (confirm == true) {
              try {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Log out failed: $e')));
              }
            }
          },
        )),
      ]),
    );
  }

  Widget _group(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: Colors.black45, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 5),
      ...children,
    ]),
  );

  Widget _item(BuildContext context, IconData icon, String title, String subtitle, VoidCallback action) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: _coral),
    title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.black45)),
    trailing: const Icon(Icons.chevron_right, color: Colors.black38),
    onTap: action,
  );
}

class _tinyTag extends StatelessWidget {
  const _tinyTag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800)));
}

