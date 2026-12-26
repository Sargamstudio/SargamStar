import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'gift_animation_admin_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'onboarding_auth_screen.dart';
import 'upload_song_screen.dart';
import 'drafts_screen.dart';
import 'message_screen.dart';
import 'gift_backpack_screen.dart';
import 'global_gift_box.dart';

import 'services/profile_service.dart';
import 'services/recording_cloud_service.dart';
import 'family_system_screen.dart';
import 'me_games_section.dart';
import 'starmaker_badge_row.dart';
import 'my_level_screen.dart';
import 'profile_frame_center_screen.dart';
import 'widgets/profile_frame_avatar.dart';
import 'app_navigation.dart';
import 'daily_task_screen.dart';
import 'services/upi_payment_service.dart';
import 'diamond_withdraw_screen.dart';
import 'admin_withdraw_screen.dart';
import 'noble_store_screen.dart';
import 'noble_center_screen.dart';
import 'widgets/noble_animated_avatar_frame.dart';
import 'widgets/noble_enhanced_name_widget.dart';
import 'widgets/noble_identity_badge.dart';
import 'widgets/noble_fire_effects.dart';
import 'widgets/galaxy_cover_background.dart';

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
  String gender = 'Prefer not to say';
  int? age;
  String? avatarUrl;
  String? coverUrl;
  String? activeFamilyTag;
  String? activeNobleEffect;
  String equippedNobleTier = 'none';
  String equippedNobleFrame = 'none';
  String equippedProfileFrameId = '01';
  int coverPresetIndex = 0;
  int level = 1, exp = 0, coins = 0, diamonds = 0, vipLevel = 0;
  int followers = 0, following = 0, userStars = 0;
  bool checkedIn = false;
  bool hasActiveAvatarFrame = false;
  bool isDeveloper = false, isOfficial = false, hasTrendingSong = false, isTopSpender = false;
  DateTime? vipExpiresAt;
  bool get hasActiveVip => vipLevel >= 1 &&
      (vipExpiresAt == null || vipExpiresAt!.isAfter(DateTime.now()));
  int tab = 0;
  int _activeShortcutPage = 0;
  bool busy = true;
  StreamSubscription<List<Map<String, dynamic>>>? _profileSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _progressSubscription;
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
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid != null) {
      _progressSubscription = Supabase.instance.client
          .from('singer_progress').stream(primaryKey: ['user_id']).eq('user_id', uid)
          .listen((rows) {
        if (!mounted || rows.isEmpty) return;
        final progress = rows.first;
        setState(() {
          level = (progress['level'] as num?)?.toInt() ?? level;
          exp = (progress['exp'] as num?)?.toInt() ?? exp;
        });
      }, onError: (Object error) {
        debugPrint('SargamStar level realtime stream: $error');
      });
      _profileSubscription = Supabase.instance.client
          .from('profiles').stream(primaryKey: ['id']).eq('id', uid)
          .listen((rows) {
        if (!mounted || rows.isEmpty) return;
        final row = rows.first;
        setState(() {
          final savedName = row['display_name']?.toString().trim() ?? '';
          if (savedName.isNotEmpty) name = savedName;
          bio = row['bio']?.toString() ?? '';
          gender = row['gender']?.toString() ?? gender;
          age = (row['age'] as num?)?.toInt();
          avatarUrl = row['avatar_url']?.toString();
          equippedProfileFrameId = row['equipped_profile_frame_id']?.toString() ?? equippedProfileFrameId;
          coverUrl = row['cover_url']?.toString();
          coverPresetIndex = (row['cover_preset_index'] as num?)?.toInt() ?? 0;
          final savedTags = row['interest_tags'];
          if (savedTags is List) {
            tags = savedTags.map((v) => v.toString())
                .where((v) => v.trim().isNotEmpty).toList();
          }
          vipLevel = (row['vip_level'] as num?)?.toInt() ?? 0;
          final expiryRaw = row['vip_expires_at']?.toString();
          vipExpiresAt = expiryRaw == null || expiryRaw.isEmpty
              ? null : DateTime.tryParse(expiryRaw);
          isDeveloper = row['is_developer'] == true ||
              Supabase.instance.client.auth.currentUser?.appMetadata['isAppDeveloper'] == true;
          isOfficial = row['is_official'] == true;
          hasTrendingSong = row['has_trending_song'] == true;
          isTopSpender = row['is_top_spender'] == true;
          hasActiveAvatarFrame = row['has_active_avatar_frame'] == true ||
              row['has_active_room_level_frame'] == true;
          equippedNobleTier = isNobleTier(row['equipped_noble_tier']?.toString()) ? row['equipped_noble_tier'].toString() : 'none';
          equippedNobleFrame = royalNobleColors.containsKey(row['equipped_noble_profile_frame']?.toString()) ? row['equipped_noble_profile_frame'].toString() : 'none';
        });
      }, onError: (Object error) {
        debugPrint('SargamStar profile realtime stream: $error');
      });
    }
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    _progressSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      // The profile can still load from Supabase if the platform preference
      // channel is temporarily unavailable.
    }
    Map<String, dynamic>? profile;
    Map<String, int>? stats;
    Map<String, int>? progress;
    List<Map<String, dynamic>>? recordings;
    String? familyTag;
    final service = ProfileService();
    final client = Supabase.instance.client;
    final authUserAtLoad = client.auth.currentUser;

    // Fetch independent profile sections together instead of waiting for each
    // network request one by one. A failed optional section must not block the
    // rest of the profile from appearing.
    final results = await Future.wait<Object?>([
      service.loadProfileDetails().catchError((_) => null),
      service.loadAccountStats().catchError((_) => <String, int>{}),
      service.loadProgress().catchError((_) => <String, int>{}),
      RecordingCloudService().loadMyRecordings().catchError((_) => <Map<String, dynamic>>[]),
      if (authUserAtLoad != null)
        client.from('family_members').select('families(tag)')
            .eq('user_id', authUserAtLoad.id).maybeSingle()
            .then((row) => row?['families'] is Map
                ? (row?['families'] as Map)['tag'] as String?
                : null)
            .catchError((_) => null)
      else
        Future<String?>.value(null),
    ]);
    profile = results[0] as Map<String, dynamic>?;
    stats = results[1] as Map<String, int>?;
    progress = results[2] as Map<String, int>?;
    recordings = results[3] as List<Map<String, dynamic>>?;
    familyTag = results[4] as String?;

    // Load the currently equipped Noble entry effect only while its purchase is valid.
    String? validNobleCode;
    if (authUserAtLoad != null) {
      try {
        final nobleRows = await client
            .from('noble_entry_effects')
            .select('effect_code,is_equipped,expires_at')
            .eq('user_id', authUserAtLoad.id);
        final now = DateTime.now().toUtc();
        for (final row in nobleRows) {
          final expiry = DateTime.tryParse(row['expires_at']?.toString() ?? '');
          final code = row['effect_code']?.toString();
          if (row['is_equipped'] == true &&
              expiry != null &&
              expiry.isAfter(now) &&
              code != null &&
              nobleEffectLabels.containsKey(code)) {
            validNobleCode = code;
            break;
          }
        }
      } catch (_) {
        // Keep the profile usable if Noble effect data is unavailable.
      }
    }

    final authUser = Supabase.instance.client.auth.currentUser;
    final metadata = authUser?.userMetadata ?? const <String, dynamic>{};
    final metadataSid = metadata['sid']?.toString();
    final profileSid = profile?['sid']?.toString();
    final sessionMatchesUser = authUser != null &&
        UserSession.instance.email?.toLowerCase() == authUser.email?.toLowerCase();
    final accountSidKey = authUser == null
        ? 'sargam_profile_sid_guest'
        : 'sargam_profile_sid_${authUser.id}';
    String? savedSid;
    if (metadataSid != null && RegExp(r'^[0-9]{16}$').hasMatch(metadataSid)) {
      savedSid = metadataSid;
    } else if (profileSid != null && RegExp(r'^[0-9]{16}$').hasMatch(profileSid)) {
      savedSid = profileSid;
    } else if (sessionMatchesUser &&
        RegExp(r'^[0-9]{16}$').hasMatch(UserSession.instance.userSid)) {
      savedSid = UserSession.instance.userSid;
    } else {
      final cachedSid = prefs?.getString(accountSidKey);
      if (cachedSid != null && RegExp(r'^[0-9]{16}$').hasMatch(cachedSid)) {
        savedSid = cachedSid;
      }
    }
    savedSid ??= generate16DigitSid();
    try {
      await prefs?.setString(accountSidKey, savedSid);
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      sid = savedSid!;
      // Prefer the canonical database value; auth metadata may be stale.
      name = (profile?['display_name'] as String?) ??
          (metadata['display_name'] ?? metadata['full_name'] ?? metadata['name']) as String? ??
          (sessionMatchesUser && UserSession.instance.userName.isNotEmpty
              ? UserSession.instance.userName
              : 'Sargam Singer');
      bio = profile?['bio'] as String? ?? bio;
      gender = profile?['gender'] as String? ?? gender;
      age = (profile?['age'] as num?)?.toInt();
      avatarUrl = profile?['avatar_url'] as String? ?? UserSession.instance.avatarUrl;
      coverUrl = profile?['cover_url'] as String?;
      coverPresetIndex = (profile?['cover_preset_index'] as num?)?.toInt() ?? 0;
      final savedTags = profile?['interest_tags'];
      if (savedTags is List) tags = savedTags.map((v) => v.toString()).where((v) => v.trim().isNotEmpty).toList();
      activeFamilyTag = familyTag;
      activeNobleEffect = nobleEffectLabels.containsKey(validNobleCode) ? validNobleCode : null;
      equippedNobleTier = isNobleTier(profile?['equipped_noble_tier']?.toString()) ? profile!['equipped_noble_tier'].toString() : 'none';
      equippedNobleFrame = royalNobleColors.containsKey(profile?['equipped_noble_profile_frame']?.toString()) ? profile!['equipped_noble_profile_frame'].toString() : 'none';
      equippedProfileFrameId = profile?['equipped_profile_frame_id']?.toString() ?? '01';
      followers = stats?['followers'] ?? 0;
      following = stats?['following'] ?? 0;
      userStars = stats?['user_stars'] ?? stats?['gift_value'] ?? 0;
      coins = stats?['coins'] ?? UserSession.instance.userCoins;
      diamonds = stats?['diamonds'] ?? UserSession.instance.userDiamonds;
      level = progress?['level'] ?? UserSession.instance.userLevel;
      vipLevel = (profile?['vip_level'] as num?)?.toInt() ?? 0;
      final expiryRaw = profile?['vip_expires_at']?.toString();
      vipExpiresAt = expiryRaw == null || expiryRaw.isEmpty ? null : DateTime.tryParse(expiryRaw);
      isDeveloper = profile?['is_developer'] == true ||
          authUser?.appMetadata['isAppDeveloper'] == true;
      isOfficial = profile?['is_official'] == true;
      hasTrendingSong = profile?['has_trending_song'] == true;
      isTopSpender = profile?['is_top_spender'] == true;
      hasActiveAvatarFrame = profile?['has_active_avatar_frame'] == true ||
          profile?['has_active_room_level_frame'] == true;
      exp = progress?['exp'] ?? 0;
      checkedIn = progress?['checkin'] == 1;
      songs = recordings ?? [];
      busy = false;
    });
    if (UserSession.instance.isLoggedIn && sid.isNotEmpty) {
      await UserSession.instance.save(name: name, method: UserSession.instance.loginMethod,
        contact: UserSession.instance.contactInfo, sid: sid, avatar: avatarUrl,
        level: level, coins: coins, diamonds: diamonds, phone: UserSession.instance.phoneNumber,
        emailAddress: UserSession.instance.email, userGender: UserSession.instance.gender,
        facebook: UserSession.instance.facebookConnected, emailLink: UserSession.instance.emailConnected,
        phoneLink: UserSession.instance.phoneConnected);
    }
  }

  void _notice(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _changeProfileImage({required bool cover}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _notice('Photo change karne ke liye pehle sign in karein.');
      return;
    }

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: cover ? 1800 : 900,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) throw StateError('Selected image is empty.');
      final rawExt = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : 'jpg';
      final ext = const {'jpeg': 'jpg', 'png': 'png', 'webp': 'webp', 'gif': 'gif'}.containsKey(rawExt)
          ? rawExt
          : 'jpg';
      final mime = ext == 'jpg' ? 'image/jpeg' : 'image/' + ext;
      final path = user.id + '/' + (cover ? 'cover_' : 'avatar_') +
          DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
      final client = Supabase.instance.client;
      final storage = client.storage.from('profile-media');

      await storage.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          upsert: false,
          contentType: mime,
          cacheControl: '3600',
        ),
      );
      final url = storage.getPublicUrl(path);

      final existing = await client.from('profiles').select('id')
          .eq('id', user.id).maybeSingle();
      if (existing == null) {
        final metadata = user.userMetadata ?? const <String, dynamic>{};
        final displayName = (metadata['display_name'] ?? metadata['full_name'] ??
            metadata['name'] ?? user.email?.split('@').first ?? 'Sargam Singer').toString();
        await client.from('profiles').insert({
          'id': user.id,
          'display_name': displayName,
          'bio': '',
          'user_stars': 0,
          'has_active_room_level_frame': false,
          'vip_level': 0,
          if (cover) 'cover_url': url else 'avatar_url': url,
        });
      } else {
        await client.from('profiles').update({
          if (cover) 'cover_url': url else 'avatar_url': url,
        }).eq('id', user.id);
      }

      if (!mounted) return;
      setState(() {
        if (cover) {
          coverUrl = url;
        } else {
          avatarUrl = url;
          UserSession.instance.avatarUrl = url;
        }
      });
      _notice(cover ? 'Background photo updated.' : 'Profile photo updated.');
    } catch (e) {
      if (!mounted) return;
      _notice('Photo update nahi ho paya: ' + e.toString());
    }
  }

  Future<void> _pickImageAfterSheetCloses(BuildContext sheetContext, {required bool cover}) async {
    Navigator.of(sheetContext).pop();
    // Wait for the bottom-sheet route to finish closing before launching the
    // Android system photo picker activity.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    await _changeProfileImage(cover: cover);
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
            backgroundImage: avatarUrl == null || avatarUrl!.isEmpty ? null : CachedNetworkImageProvider(avatarUrl!, maxWidth: 150, maxHeight: 150),
            child: avatarUrl == null || avatarUrl!.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 48) : null),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: coral, foregroundColor: Colors.white),
            onPressed: () => _pickImageAfterSheetCloses(c, cover: false),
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
              () async {
                try {
                  await ProfileService().saveProfilePreferences(coverPresetIndex: i);
                  if (!mounted) return;
                  setState(() { coverPresetIndex = i; coverUrl = null; });
                  refresh(() {});
                  Navigator.pop(c);
                  _notice('Background cover saved.');
                } catch (e) { if (mounted) _notice('Cover save failed: $e'); }
              }();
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
            onPressed: () => _pickImageAfterSheetCloses(c, cover: true),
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
          displayName: n.text.trim(), bio: b.text.trim(), gender: gender, age: age,
          coverPresetIndex: coverPresetIndex, interestTags: tags,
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

  Future<void> _openProfileFrameCenter() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ProfileFrameCenterScreen(avatarUrl: avatarUrl, nickname: name),
    ));
    if (mounted) await _load();
  }

  Future<void> _levelSheet() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MyLevelScreen(
        name: name,
        level: level,
        exp: exp,
        avatarUrl: avatarUrl,
        frameId: equippedProfileFrameId,
        onPartyRooms: () => appSelectedTab.value = 1,
        onLiveRooms: () => appSelectedTab.value = 1,
      ),
    ));
    if (mounted) await _load();
  }
  Future<void> _vipSheet() async { await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RechargeCoinsScreen(initialCoins: coins, onBalanceChanged: (value) => setState(() => coins = value)))); await _load(); }
  Future<void> _wealthSheet() => _sheet('Wealth Level', 'Your wealth level is calculated from verified gift transactions. Current wallet: ' + diamonds.toString() + ' diamonds.');
  Future<void> _familySheet() async { await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilySystemScreen())); }
  Future<void> _applicationsSheet() => _sheet('Applications', 'Pending friend and family applications will appear here when request services are connected.');
  Future<void> _addTag() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      title: const Text('Add interest tag'),
      content: TextField(controller: controller, maxLength: 24, decoration: const InputDecoration(hintText: 'e.g. Classical music')),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Add'))],
    ));
    if (value != null && value.isNotEmpty && mounted) {
      final updated = [...tags, value];
      try {
        await ProfileService().saveProfilePreferences(interestTags: updated);
        if (mounted) setState(() => tags = updated);
      } catch (e) { if (mounted) _notice('Tag save failed: $e'); }
    }
    controller.dispose();
  }

  List<String> tags = ['Singing', 'Music', 'Sensitive, Romantic'];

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

  Widget _avatar(double radius) {
    final url = avatarUrl?.trim() ?? '';
    if (url.isEmpty) return CircleAvatar(radius: radius, backgroundColor: const Color(0xFF51435F),
      child: Icon(Icons.person, size: radius, color: Colors.white70));
    return SizedBox(width: radius * 2, height: radius * 2, child: ClipOval(
      child: CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, alignment: Alignment.topCenter,
        memCacheWidth: 180, memCacheHeight: 180,
        errorWidget: (_, __, ___) => Container(color: const Color(0xFF51435F),
          child: Icon(Icons.person, size: radius, color: Colors.white70))),
    ));
  }

  Widget _cover() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => _showPhotoViewer(cover: true),
    child: Container(
    height: 380, width: double.infinity,
    decoration: BoxDecoration(
      image: coverUrl != null && coverUrl!.isNotEmpty
        ? DecorationImage(image: CachedNetworkImageProvider(coverUrl!, maxWidth: 800, maxHeight: 1200), fit: BoxFit.cover)
        : null,
      gradient: coverUrl == null || coverUrl!.isEmpty
        ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: <List<Color>>[[const Color(0xFF30283D), const Color(0xFF11111C)], [const Color(0xFF143B5A), const Color(0xFF5B9DB2)], [const Color(0xFF5A244B), const Color(0xFFD77B91)], [const Color(0xFF75512C), const Color(0xFFE2B96B)]][coverPresetIndex.clamp(0, 3).toInt()])
        : null,
    ),
    child: Stack(fit: StackFit.expand, children: [
      if (isDeveloper || isOfficial || hasTrendingSong || isTopSpender)
        Positioned.fill(child: RepaintBoundary(child: GalaxyCoverBackground(
          height: 380, isDeveloper: isDeveloper, isOfficial: isOfficial,
          hasTrendingSong: hasTrendingSong, isTopSpender: isTopSpender,
        ))),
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
            AnimatedBuilder(
              animation: UserSession.instance,
              builder: (context, _) => InkWell(
                onTap: _showLinkedSocialDialog,
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(width: 25, height: 28, child: Stack(clipBehavior: Clip.none, children: [
                  const Center(child: Icon(Icons.facebook, color: Colors.white, size: 21)),
                  if (UserSession.instance.facebookConnected)
                    const Positioned(right: -2, bottom: 0, child: Icon(Icons.check_circle, color: Color(0xFF57D68D), size: 11)),
                ])),
              ),
            ),
            const SizedBox(width: 12),
            _topIcon(Icons.ios_share, _showShareProfileSheet, size: 20),
            const SizedBox(width: 12),
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(
                userCoins: coins,
                userDiamonds: diamonds,
                isDeveloper: isDeveloper,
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
        SizedBox(width: 132, height: 132, child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          InkWell(
            onTap: () => _changeProfileImage(cover: false),
            borderRadius: BorderRadius.circular(60),
            child: ProfileFrameAvatar(
              frameId: equippedProfileFrameId,
              size: 96,
              avatar: _avatar(33),
            ),
          ),
          Positioned(right: 1, bottom: 3, child: Material(
            color: const Color(0xFF211A31),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _openProfileFrameCenter,
              child: const Padding(
                padding: EdgeInsets.all(9),
                child: Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD36A), size: 19),
              ),
            ),
          )),
        ])),
        const SizedBox(height: 13),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: NobleEnhancedNameWidget(name: name, tier: equippedNobleTier, style: TextStyle(color: hasActiveVip ? const Color(0xFFFF3B5C) : Colors.white, fontSize: 19, fontWeight: FontWeight.w900))),
          const SizedBox(width: 7),
          InkWell(onTap: _editProfile, borderRadius: BorderRadius.circular(6), child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.edit_rounded, color: Colors.white, size: 15))),
        ]),
        const SizedBox(height: 4),
        InkWell(onTap: _copySid, child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('ID: ' + sid, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 5), const Icon(Icons.copy, color: Colors.white70, size: 13),
        ])),
        const SizedBox(height: 9),
        StarMakerClassicBadgeRow(
          level: level,
          vipLevel: vipLevel,
          vipActive: hasActiveVip,
          hasFamily: activeFamilyTag != null && activeFamilyTag!.trim().isNotEmpty,
          familyName: activeFamilyTag,
          onLevelTap: _levelSheet,
          onVipTap: _vipSheet,
        ),
        const SizedBox(height: 8),
      ])),
    ]),
  ));

  Future<void> _showFindFriendsSheet() async {
    final controller = TextEditingController();
    Map<String, dynamic>? foundProfile;
    bool searching = false;
    bool sendingRequest = false;
    bool requestSent = false;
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
              ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.person)), title: Text((foundProfile!['display_name'] ?? 'Sargam Singer').toString()), subtitle: Text('ID: ' + (foundProfile!['sid'] ?? controller.text).toString()), trailing: const Icon(Icons.verified_user_outlined, color: coral)),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: coral),
                onPressed: sendingRequest || requestSent ? null : () async {
                  refresh(() { sendingRequest = true; error = null; });
                  try {
                    await ProfileService().sendFriendRequestBySid((foundProfile!['sid'] ?? controller.text).toString());
                    refresh(() { sendingRequest = false; requestSent = true; });
                  } catch (e) {
                    refresh(() { sendingRequest = false; error = e.toString().replaceFirst('Exception: ', ''); });
                  }
                },
                icon: Icon(requestSent ? Icons.check_circle : Icons.person_add_alt_1),
                label: Text(requestSent ? 'Friend Request Sent' : sendingRequest ? 'Sending…' : 'Send Friend Request'),
              )),
            ],
          ]),
        ),
      )),
    );
    controller.dispose();
  }

  Future<void> _linkSocialAccount(OAuthProvider provider, String label) async {
    try {
      await Supabase.instance.client.auth.linkIdentity(provider);
      _notice('Continue with ' + label + ' in the browser to finish linking. Return to SargamStar when complete.');
    } catch (e) {
      _notice(label + ' linking could not start: ' + e.toString());
    }
  }

  Future<void> _showLinkedSocialDialog() async {
    await showDialog<void>(context: context, builder: (c) => AlertDialog(
      title: const Text('Linked Social Accounts'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.facebook, color: Color(0xFF1877F2)),
          title: const Text('Facebook'),
          subtitle: const Text('Link your Facebook identity'),
          trailing: TextButton(onPressed: () { Navigator.pop(c); _linkSocialAccount(OAuthProvider.facebook, 'Facebook'); }, child: const Text('Link')),
        ),
        ListTile(
          leading: const Icon(Icons.g_mobiledata, color: Color(0xFF4285F4), size: 30),
          title: const Text('Google'),
          subtitle: const Text('Link your Google identity'),
          trailing: TextButton(onPressed: () { Navigator.pop(c); _linkSocialAccount(OAuthProvider.google, 'Google'); }, child: const Text('Link')),
        ),
        const Divider(),
        const Text('Social provider credentials and Supabase manual identity linking must be enabled by the project owner.', style: TextStyle(fontSize: 11, color: muted)),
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

  Widget _familyCard() {
    final hasFamily = activeFamilyTag != null && activeFamilyTag!.trim().isNotEmpty;
    return InkWell(
      onTap: _familySheet,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0F3),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFFFC9D7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hasFamily ? Icons.groups_rounded : Icons.add_home_work_rounded,
              color: const Color(0xFFDF5278), size: 29,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasFamily ? activeFamilyTag! : 'Create or Join Family',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                hasFamily ? 'Family Badge' : 'Create a Family for 1,000 Gold Coins · Any Level',
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFD94B73), fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          )),
          const Icon(Icons.chevron_right, color: Color(0xFFAAA6AD), size: 25),
        ]),
      ),
    );
  }

  Widget _featureItem(String label, IconData icon, Color color, VoidCallback action) => InkWell(
    onTap: action,
    borderRadius: BorderRadius.circular(13),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 43, height: 43,
          decoration: BoxDecoration(
            color: color.withOpacity(.11),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(height: 5),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFF77747C), fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
    ),
  );

  Widget _shortcutGridPage(List<Widget> items) => GridView.count(
    crossAxisCount: 4,
    crossAxisSpacing: 5,
    mainAxisSpacing: 2,
    childAspectRatio: 1.05,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    children: items,
  );

  Widget _shortcutGrid() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
    child: Column(children: [
      SizedBox(height: 188, child: PageView(
        onPageChanged: (page) => setState(() => _activeShortcutPage = page),
        children: [
          _shortcutGridPage([
            _featureItem('Songs', Icons.library_music_rounded, const Color(0xFFFF5A79), () => setState(() => tab = 0)),
            _featureItem('Drafts', Icons.description_rounded, const Color(0xFFFF9B36), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DraftsScreen()))),
            _featureItem('Daily Tasks', Icons.event_available_rounded, const Color(0xFFE5A51B), _dailyTask),
            _featureItem('Recharge', Icons.monetization_on_rounded, const Color(0xFFD9A323), () => Navigator.push(context, MaterialPageRoute(builder: (_) => RechargeCoinsScreen(initialCoins: coins, onBalanceChanged: (value) => setState(() => coins = value))))),
            _featureItem('Noble', Icons.workspace_premium_rounded, const Color(0xFFB78A32), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NobleCenterScreen()))),
            _featureItem('VIP', Icons.workspace_premium, const Color(0xFFD84A55), () => Navigator.push(context, MaterialPageRoute(builder: (_) => RechargeCoinsScreen(initialCoins: coins, onBalanceChanged: (value) => setState(() => coins = value), initialVipMode: true)))),
            _featureItem('Backpack', Icons.card_giftcard_rounded, const Color(0xFF8059C7), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GiftBackpackScreen()))),
            _featureItem('Frame Center', Icons.account_circle_rounded, const Color(0xFF30AFC1), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProfileFrameCenterScreen(avatarUrl: avatarUrl, nickname: name)))),
          ]),
          _shortcutGridPage([
            _featureItem('My Level', Icons.diamond_rounded, const Color(0xFF4B8DCE), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MyLevelScreen(name: name, level: level, exp: exp, avatarUrl: avatarUrl, frameId: equippedProfileFrameId)))),
            _featureItem('Album', Icons.photo_library_rounded, const Color(0xFF45A8D8), () => setState(() => tab = 2)),
            _featureItem('Family', Icons.shield_rounded, const Color(0xFFD85B9B), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilySystemScreen()))),
            _featureItem('Messages', Icons.chat_bubble_rounded, const Color(0xFF2AAE8A), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MessageScreen()))),
            _featureItem('Store', Icons.shopping_bag_rounded, const Color(0xFFFF6C65), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NobleStoreScreen()))),
            _featureItem('Income', Icons.diamond_outlined, const Color(0xFF21B8C8), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MyDiamondsScreen(initialDiamonds: diamonds, initialCoins: coins, onDiamondsChanged: (value) => setState(() => diamonds = value), onCoinsChanged: (value) => setState(() => coins = value))))),
            _featureItem('Game Center', Icons.sports_esports_rounded, const Color(0xFF8059C7), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GamesCenterScreen()))),
            _featureItem('Settings', Icons.settings_rounded, const Color(0xFF788394), () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(userCoins: coins, userDiamonds: diamonds, isDeveloper: isDeveloper, onCoinsChanged: (value) => setState(() => coins = value), onDiamondsChanged: (value) => setState(() => diamonds = value))))),
          ]),
        ],
      )),
      const SizedBox(height: 7),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(2, (i) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        width: _activeShortcutPage == i ? 15 : 6,
        height: 6,
        decoration: BoxDecoration(
          color: _activeShortcutPage == i ? coral : const Color(0xFFD7D4DA),
          borderRadius: BorderRadius.circular(8),
        ),
      ))),
    ]),
  );

  Future<void> _dailyTask() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DailyTaskScreen()),
    );
    if (mounted) {
      await _load();
    }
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
          onTap: () => _openCoverPlayer((s['title'] ?? 'My recording').toString(), recordingId: s['id']?.toString()),
          leading: _sampleArtTile(1, size: 54),
          title: Text((s['title'] ?? 'My recording').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: const Text('Cloud recording · Tap to open player', style: TextStyle(fontSize: 10, color: muted)),
          trailing: IconButton(icon: const Icon(Icons.card_giftcard, color: coral), onPressed: () {
            final id = Supabase.instance.client.auth.currentUser?.id ?? '';
            final recordingId = s['id']?.toString() ?? '';
            if (id.isEmpty || recordingId.isEmpty) { _notice('Recording details are unavailable.'); return; }
            showStarMakerGiftBox(context, recipientId: id, recipientName: name, contextType: 'recording', contextId: recordingId);
          }),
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

  Future<void> _openCoverPlayer(String title, {String? recordingId}) async {
    _playCover(title);
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFF18162B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => StatefulBuilder(builder: (sheet, refresh) => SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(5))),
          const SizedBox(height: 20),
          TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: playerPlaying ? 6.28 : 0), duration: const Duration(seconds: 8),
            builder: (context, angle, child) => Transform.rotate(angle: angle, child: child),
            child: Container(width: 176, height: 176, decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFF51445F), Color(0xFF171323), Color(0xFF050509)], stops: [0.12, 0.13, 1]),
              border: Border.all(color: const Color(0xFFFF5A79), width: 3)),
              child: const Center(child: CircleAvatar(radius: 22, backgroundColor: Color(0xFFFF5A79), child: Icon(Icons.music_note, color: Colors.white)))),
          ),
          const SizedBox(height: 18), Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          Text('Cover by $name', style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 16), const LinearProgressIndicator(value: .32, backgroundColor: Colors.white12, color: Color(0xFFFF5A79)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(onPressed: () => _notice('Added to Likes.'), icon: const Icon(Icons.favorite_border, color: Colors.white)),
            IconButton(onPressed: () => refresh(() { playerPlaying = !playerPlaying; }), icon: Icon(playerPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled, color: const Color(0xFFFF5A79), size: 48)),
            IconButton(onPressed: () => _notice('Comment panel will open from the recording comments.'), icon: const Icon(Icons.comment_outlined, color: Colors.white)),
            IconButton(onPressed: () => _notice('Duet invitation is ready when duet recording is enabled.'), icon: const Icon(Icons.people_alt_outlined, color: Colors.white)),
            IconButton(onPressed: () {
              Navigator.pop(sheet);
              final uid = Supabase.instance.client.auth.currentUser?.id ?? '';
              if (uid.isNotEmpty && recordingId != null && recordingId.isNotEmpty) {
                showStarMakerGiftBox(context, recipientId: uid, recipientName: name, contextType: 'recording', contextId: recordingId);
              }
            }, icon: const Icon(Icons.card_giftcard, color: Color(0xFFFF5A79))),
          ]),
        ])),
      )),
    );
  }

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
        RefreshIndicator(
          color: coral,
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                          _stat(_format(userStars), 'Gifts', icon: Icons.card_giftcard,
                            onTap: () => _sheet('Gifts Received', userStars.toString() + ' Stars received')),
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

class _tinyTag extends StatelessWidget {
  const _tinyTag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800)));
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.userCoins,
    required this.userDiamonds,
    required this.isDeveloper,
    required this.onCoinsChanged,
    required this.onDiamondsChanged,
  });

  final int userCoins;
  final int userDiamonds;
  final bool isDeveloper;
  final ValueChanged<int> onCoinsChanged;
  final ValueChanged<int> onDiamondsChanged;

  static const Color _coral = Color(0xFFFF5A79);

  Future<void> _openKaraokeUploadPortal(BuildContext context) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to Sargam Star first.')),
      );
      return;
    }
    final displayName = UserSession.instance.userName.trim();
    final uri = Uri.https('sargamstudio.github.io', '/SargamStar/upload/', {
      'uid': user.id,
      'name': displayName.isEmpty ? 'Sargam Singer' : displayName,
    });
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the upload portal. Please try again.')),
      );
    }
  }

  Future<void> _linkFacebook(BuildContext context) async {
    try {
      await Supabase.instance.client.auth.linkIdentity(OAuthProvider.facebook);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Facebook linking started. Complete the browser sign-in and return to SargamStar.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Facebook linking failed: ' + e.toString())));
    }
  }

  Future<void> _linkEmail(BuildContext context) async {
    final emailController = TextEditingController(text: UserSession.instance.email ?? '');
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Link Email to Account'),
        content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(controller: emailController, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email address'),
            validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null),
          TextFormField(controller: passwordController, obscureText: true,
            decoration: const InputDecoration(labelText: 'Create password'),
            validator: (v) => (v == null || v.length < 6) ? 'Use at least 6 characters' : null),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (formKey.currentState?.validate() == true) {
              Navigator.pop(dialogContext, {'email': emailController.text.trim(), 'password': passwordController.text});
            }
          }, child: const Text('Link Email')),
        ],
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (values == null) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw AuthException('A Supabase account session is required to link email.');
      await Supabase.instance.client.auth.updateUser(UserAttributes(
        email: values['email'], password: values['password']));
      final s = UserSession.instance;
      await s.save(name: s.userName, method: s.loginMethod, contact: s.contactInfo,
        sid: s.userSid, avatar: s.avatarUrl, level: s.userLevel, coins: s.userCoins,
        diamonds: s.userDiamonds, phone: s.phoneNumber, emailAddress: values['email'],
        userGender: s.gender, facebook: s.facebookConnected, emailLink: true, phoneLink: s.phoneConnected);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email link requested. Confirm the verification email to finish linking.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Email linking failed: ' + e.toString())));
    }
  }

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
            const Divider(height: 1, indent: 70, endIndent: 14),
            _walletRow(
              context: context,
              icon: Icons.account_balance_wallet_rounded,
              color: const Color(0xFF209B72),
              title: 'Diamond Cash Withdrawal',
              balance: '10,000 Diamonds = ₹1,000 • Request & history',
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                builder: (_) => const DiamondWithdrawScreen())),
            ),
          ]),
        ),
        FutureBuilder<int>(
          future: Supabase.instance.client.rpc('founder_pending_diamond_withdrawal_count')
              .then((value) => (value as num).toInt()),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();
            return Card(color: Colors.white, child: ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined, color: _coral),
              title: const Text('Founder Withdrawal Dashboard', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
              subtitle: Text(snapshot.data.toString() + ' pending requests'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                builder: (_) => const AdminWithdrawScreen())),
            ));
          },
        ),
        if (isDeveloper)
          _group('DEVELOPER PANEL', [
            _item(context, Icons.video_settings_rounded, 'Gift Video & Price Manager',
              'Har gift ka alag MP4 upload karein aur coin price set karein',
              () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GiftAnimationAdminScreen()))),
          ]),
        _group('CREATOR TOOLS', [
          _item(context, Icons.library_music_rounded,
            'Upload Song',
            'Upload an MP3 / M4A karaoke track from your phone',
            () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const UploadSongScreen()))),
        ]),
        _group('ACCOUNT', [
          AnimatedBuilder(
            animation: UserSession.instance,
            builder: (context, _) {
              final session = UserSession.instance;
              return Column(children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined, color: _coral),
                  title: const Text('Account & Linked Logins', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
                  subtitle: Text('Signed in with: ' + (session.loginMethod.isEmpty ? 'Not connected' : session.loginMethod) +
                    '\n' + (session.contactInfo.isEmpty ? 'No contact connected' : session.contactInfo),
                    style: const TextStyle(fontSize: 11, color: Colors.black54)),
                ),
                _item(context, Icons.email_outlined,
                  session.emailConnected ? 'Email Connected' : 'Link Email',
                  session.email ?? 'Add email and password to this account',
                  () => _linkEmail(context)),
                _item(context, Icons.facebook,
                  session.facebookConnected ? 'Facebook Connected' : 'Link Facebook',
                  'Connect your Facebook identity to this account',
                  () => _linkFacebook(context)),
                if (session.phoneConnected)
                  ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_android, color: _coral),
                    title: const Text('Phone Connected', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    subtitle: Text(session.phoneNumber ?? session.contactInfo, style: const TextStyle(fontSize: 11))),
              ]);
            },
          ),
          _item(context, Icons.person_outline, 'Account & Security', 'Login, linked accounts and account details',
            () => _message(context, 'Account & Security', 'Your account methods are shown above. Linking a provider requires its Supabase credentials and provider setup.')),
          _item(context, Icons.edit_outlined, 'Edit Profile', 'Name, bio, gender and profile details',
            () => _message(context, 'Edit Profile', 'Return to your profile and tap the edit icon beside your username.')),
        ]),
        _group('PRIVACY', [
          _item(context, Icons.lock_outline, 'Privacy Settings', 'Profile visibility and interaction controls',
            () => _message(context, 'Privacy Settings', 'Privacy controls will be available when the account privacy service is connected.')),
        ]),
        _group('GENERAL', [
          _item(context, Icons.language_rounded, 'Language (English / हिन्दी)', 'Change the app language anytime', () {
            showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
              title: const Text('Choose Language / भाषा चुनें'),
              content: ValueListenableBuilder<String>(valueListenable: AppLanguage.language, builder: (context, code, _) => Column(mainAxisSize: MainAxisSize.min, children: [
                RadioListTile<String>(value: 'en', groupValue: code, title: const Text('English'), onChanged: (value) async { if (value != null) { await AppLanguage.set(value); if (dialogContext.mounted) Navigator.pop(dialogContext); } }),
                RadioListTile<String>(value: 'hi', groupValue: code, title: const Text('हिन्दी (Hindi)'), onChanged: (value) async { if (value != null) { await AppLanguage.set(value); if (dialogContext.mounted) Navigator.pop(dialogContext); } }),
              ])),
            ));
          }),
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
                await UserSession.instance.clear();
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
  const RechargeCoinsScreen({super.key, required this.initialCoins, required this.onBalanceChanged, this.initialVipMode = false});
  final bool initialVipMode;
  final int initialCoins;
  final ValueChanged<int> onBalanceChanged;
  @override
  State<RechargeCoinsScreen> createState() => _RechargeCoinsScreenState();
}

class _RechargeCoinsScreenState extends State<RechargeCoinsScreen> {
  static const _coral = Color(0xFFFF5A79);
  static const _gold = Color(0xFFFFC928);
  final _coinPacks = const <({int coins, int price, String label})>[
    (coins: 100, price: 100, label: 'Starter'),
    (coins: 550, price: 500, label: 'Popular'),
    (coins: 1200, price: 1000, label: 'Best Value'),
  ];
  final _vipPacks = const <({int level, int price, String label})>[
    (level: 1, price: 199, label: 'VIP 1'),
    (level: 2, price: 499, label: 'VIP 2'),
    (level: 3, price: 999, label: 'VIP 3'),
    (level: 4, price: 1999, label: 'VIP 4'),
  ];
  late int _balance;
  bool _vipMode = false;
  int _selected = 1;
  bool _processing = false;
  @override
  void initState() { super.initState(); _balance = widget.initialCoins; _vipMode = widget.initialVipMode; }

  Future<void> _purchase({required String type, required int price}) async {
    if (_processing) return;
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Razorpay checkout is available in the Android app.')));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in first.'))); return; }
    setState(() => _processing = true);
    try {
      final service = UpiPaymentService.instance;
      final payment = type == 'vip'
        ? await service.buyVip(rupees: price, userName: UserSession.instance.userName,
            email: user.email ?? '', phone: UserSession.instance.phoneNumber ?? '')
        : await service.buyCoins(rupees: price, userName: UserSession.instance.userName,
            email: user.email ?? '', phone: UserSession.instance.phoneNumber ?? '');
      if (!mounted) return;
      if (type == 'coins') {
        final wallet = await Supabase.instance.client.from('wallets')
          .select('coin_balance').eq('user_id', user.id).maybeSingle();
        final updated = (wallet?['coin_balance'] as num?)?.toInt() ?? _balance;
        setState(() => _balance = updated);
        widget.onBalanceChanged(updated);
      }
      await showDialog<void>(context: context, builder: (c) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 44),
        title: Text(type == 'vip' ? 'VIP ' + payment.vipLevelActivated.toString() + ' Activated!' : 'Recharge Successful!'),
        content: Text(type == 'vip'
          ? 'VIP ' + payment.vipLevelActivated.toString() + ' is active for 30 days. Receipt: ' + payment.receipt
          : payment.coinsAdded.toString() + ' coins were credited. Receipt: ' + payment.receipt),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceFirst('Bad state: ', '')),
        duration: const Duration(seconds: 6),
      ));
    } finally { if (mounted) setState(() => _processing = false); }
  }

  Widget _packCard({required String title, required String subtitle, required int price,
    required bool selected, required VoidCallback onTap, required IconData icon}) {
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(15), child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15),
        border: Border.all(color: selected ? _coral : const Color(0xFFEAE7E8), width: selected ? 2 : 1)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: _gold, size: 27), const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        const SizedBox(height: 8),
        Text('₹' + price.toString(), style: const TextStyle(fontSize: 18, color: Color(0xFFCE8D00), fontWeight: FontWeight.w900)),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      appBar: AppBar(title: const Text('Recharge & VIP', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white, foregroundColor: const Color(0xFF25232B)),
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14,14,14,8), child: Container(
          width: double.infinity, padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFFFFE17A), Color(0xFFE8A900), Color(0xFFB87500)])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('My Coins Balance', style: TextStyle(color: Color(0xFF654400), fontWeight: FontWeight.w800)),
            Text(_balance.toString() + ' Coins', style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
          ]),
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal:14, vertical:8), child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value:false,label:Text('Coin Recharge'),icon:Icon(Icons.monetization_on_outlined)),
            ButtonSegment(value:true,label:Text('VIP Membership'),icon:Icon(Icons.workspace_premium_outlined)),
          ],
          selected: {_vipMode}, onSelectionChanged: (v) => setState(() { _vipMode = v.first; _selected = _vipMode ? 0 : 1; }),
        )),
        Expanded(child: GridView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: _vipMode ? _vipPacks.length : _coinPacks.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,crossAxisSpacing:10,mainAxisSpacing:10,childAspectRatio:1.22),
          itemBuilder: (context,index) {
            if (_vipMode) {
              final p=_vipPacks[index];
              return _packCard(title:p.label,subtitle:'30 days • VIP badge & privileges',price:p.price,
                selected:_selected==index,icon:Icons.workspace_premium,
                onTap:()=>setState(()=>_selected=index));
            }
            final p=_coinPacks[index];
            return _packCard(title:p.coins.toString() + ' Coins',subtitle:p.label,price:p.price,
              selected:_selected==index,icon:Icons.monetization_on_rounded,
              onTap:()=>setState(()=>_selected=index));
          },
        )),
        Padding(padding: const EdgeInsets.fromLTRB(14,4,14,14), child: Column(children: [
          const Text('UPI apps are shown by Razorpay checkout when available. Balance/VIP is updated only after server-side payment verification.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.black45,fontSize:10)),
          const SizedBox(height:8),
          SizedBox(width:double.infinity,height:52,child:FilledButton(
            style:FilledButton.styleFrom(backgroundColor:_coral),
            onPressed:_processing?null:()=>_purchase(
              type:_vipMode?'vip':'coins',
              price:_vipMode?_vipPacks[_selected].price:_coinPacks[_selected].price),
            child:_processing?const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):
              Text(_vipMode?'Buy VIP • ₹' + _vipPacks[_selected].price.toString():'Recharge • ₹' + _coinPacks[_selected].price.toString(),
                style:const TextStyle(fontWeight:FontWeight.w900,fontSize:15)),
          )),
        ])),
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
  bool _historyLoading = true;
  bool _exchangeBusy = false;
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _diamonds = widget.initialDiamonds;
    _coins = widget.initialCoins;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final rows = await ProfileService().loadGiftIncomeHistory();
      if (!mounted) return;
      setState(() { _history = rows; _historyLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _exchange() async {
    if (_diamonds < 100 || _exchangeBusy) return;
    setState(() => _exchangeBusy = true);
    try {
      final result = await ProfileService().exchangeDiamondsForCoins();
      final newDiamonds = (result['diamonds'] as num).toInt();
      final newCoins = (result['coins'] as num).toInt();
      if (!mounted) return;
      setState(() { _diamonds = newDiamonds; _coins = newCoins; _exchangeBusy = false; });
      widget.onDiamondsChanged(newDiamonds);
      widget.onCoinsChanged(newCoins);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('100 Diamonds successfully exchanged for 50 Coins.')));
    } catch (e) {
      if (mounted) setState(() => _exchangeBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '').replaceFirst('PostgrestException(message: ', ''))));
    }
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
        const Text('Verified gift income from Party Room transactions.', style: TextStyle(color: Colors.black45, fontSize: 10)),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: _historyLoading
              ? const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()))
              : _history.isEmpty
                  ? const Padding(padding: EdgeInsets.all(18), child: Text('No gift income received yet.', style: TextStyle(color: Colors.black45, fontSize: 12)))
                  : Column(children: _history.map((gift) {
                      final amount = (gift['diamonds_earned'] as num?)?.toInt() ?? 0;
                      final giftName = (gift['gift_code'] ?? 'Gift').toString().replaceAll('_', ' ');
                      final date = DateTime.tryParse((gift['created_at'] ?? '').toString());
                      final detail = date == null ? 'Party Room gift' : 'Party Room • ' + date.toLocal().toString().substring(0, 16);
                      return _historyRow(Icons.card_giftcard, giftName, detail, '+ ' + amount.toString());
                    }).toList()),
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
              onPressed: _diamonds >= 100 && !_exchangeBusy ? _exchange : null,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF18B8C9), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
              icon: _exchangeBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.swap_horiz_rounded),
              label: const Text('Exchange 100 Diamonds → 50 Coins', style: TextStyle(fontWeight: FontWeight.w900)),
            )),
            const SizedBox(height: 7),
            const Text('Exchange is processed securely on the server and saved to your wallet.', style: TextStyle(color: Colors.black45, fontSize: 10)),
          ]),
        ),
      ]),
    );
  }
}

