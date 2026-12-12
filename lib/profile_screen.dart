import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/audio_file_access.dart';
import 'services/coin_payment_service.dart';
import 'services/profile_service.dart';
import 'services/recording_cloud_service.dart';

/// StarMaker-inspired SargamStar profile (Tab 5 - Me).
///
/// Account identity, progress, wallet and recordings are read from the existing
/// SargamStar services. Family, public moments, albums and gift sending are
/// previews until their respective backend features are connected.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

/// Generates a numeric SID with exactly 16 digits (first digit is never zero).
/// The generated SID should be persisted once for an account, not regenerated
/// every time the profile screen is opened.
String generate16DigitSid() {
  final random = Random.secure();
  final first = random.nextInt(9) + 1;
  final rest = List<int>.generate(15, (_) => random.nextInt(10));
  return '$first${rest.join()}';
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color ink = Color(0xFF252536);
  static const Color muted = Color(0xFF89899A);
  static const Color pink = Color(0xFFFF4D7D);
  static const Color purple = Color(0xFF8065D8);
  static const int expTarget = 2000;

  int level = 1;
  int exp = 0;
  int coins = 0;
  int diamonds = 0;
  int wealthLevel = 1;
  int followerCount = 0;
  int followingCount = 0;
  int friendCount = 0;
  int giftValueReceived = 0;
  int coinsSpentOnGifts = 0;
  int selectedTab = 0;
  bool loading = true;
  bool checkedIn = false;
  bool recorded = false;
  String name = 'Sargam Singer';
  String bio = 'Music is my passion 🎵 Keep singing, keep smiling!';
  String sid = '';
  String gender = 'Prefer not to say';
  int? age;
  String? avatarUrl;
  String? coverUrl;
  List<String> drafts = <String>[];
  List<Map<String, dynamic>> cloudRecordings = <Map<String, dynamic>>[];
  final AudioPlayer draftPlayer = AudioPlayer();
  final CoinPaymentService coinPayment = CoinPaymentService();
  String? playingPath;

  String get userId =>
      Supabase.instance.client.auth.currentUser?.id ?? 'Not signed in';

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  @override
  void dispose() {
    draftPlayer.dispose();
    coinPayment.dispose();
    super.dispose();
  }

  Future<void> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    String? remoteName;
    Map<String, dynamic>? profileDetails;
    Map<String, int>? stats;
    Map<String, int>? progress;
    List<Map<String, dynamic>>? recordings;

    try {
      final service = ProfileService();
      profileDetails = await service.loadProfileDetails();
      remoteName = profileDetails?['display_name'] as String?;
      stats = await service.loadAccountStats();
      progress = await service.loadProgress();
      recordings = await RecordingCloudService().loadMyRecordings();
    } catch (_) {
      // Keep cached display values if the network is temporarily unavailable.
    }

    if (!mounted) return;
    setState(() {
      sid = profileDetails?['sid'] as String? ?? '';
      gender = profileDetails?['gender'] as String? ?? 'Prefer not to say';
      age = (profileDetails?['age'] as num?)?.toInt();
      avatarUrl = profileDetails?['avatar_url'] as String?;
      coverUrl = profileDetails?['cover_url'] as String?;
      name = remoteName ??
          prefs.getString('profile_name') ??
          (Supabase.instance.client.auth.currentUser?.userMetadata?['display_name']
                  as String? ??
              'Sargam Singer');
      bio = profileDetails?['bio'] as String? ??
          prefs.getString('profile_bio') ??
          bio;
      level = progress?['level'] ?? prefs.getInt('profile_user_level') ?? 1;
      exp = progress?['exp'] ?? prefs.getInt('profile_user_exp') ?? 0;
      coins = stats?['coins'] ?? 0;
      diamonds = stats?['diamonds'] ?? 0;
      followerCount = stats?['followers'] ?? 0;
      followingCount = stats?['following'] ?? 0;
      friendCount = stats?['friends'] ?? 0;
      giftValueReceived = stats?['gift_value'] ?? 0;
      coinsSpentOnGifts = stats?['coins_spent'] ?? 0;
      wealthLevel = prefs.getInt('profile_wealth_level') ?? 1;
      checkedIn = progress?['checkin'] == 1;
      recorded = progress?['record'] == 1;
      drafts = prefs.getStringList('sargam_star_recording_drafts') ?? <String>[];
      cloudRecordings = recordings ?? <Map<String, dynamic>>[];
      loading = false;
    });
  }

  Future<void> saveLocalProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_name', name);
    await prefs.setString('profile_bio', bio);
    await prefs.setInt('profile_user_level', level);
    await prefs.setInt('profile_user_exp', exp);
  }

  void showNotice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> copySid() async {
    await Clipboard.setData(ClipboardData(text: sid));
    showNotice('16-Digit SID Copied!');
  }

  Future<void> editProfile() async {
    final nameController = TextEditingController(text: name);
    final bioController = TextEditingController(text: bio);
    final ageController = TextEditingController(text: age?.toString() ?? '');
    var selectedGender = gender;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              maxLength: 28,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            DropdownButtonFormField<String>(
              value: selectedGender,
              decoration: const InputDecoration(labelText: 'Gender'),
              items: const ['Prefer not to say', 'Male', 'Female', 'Other']
                  .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
              onChanged: (value) { if (value != null) selectedGender = value; },
            ),
            TextField(
              controller: ageController,
              keyboardType: TextInputType.number,
              maxLength: 3,
              decoration: const InputDecoration(labelText: 'Age (optional)'),
            ),
            TextField(
              controller: bioController,
              maxLength: 100,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Bio'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true) {
      final newName = nameController.text.trim();
      setState(() {
        if (newName.isNotEmpty) name = newName;
        bio = bioController.text.trim();
        gender = selectedGender;
        age = ageController.text.trim().isEmpty ? null : int.tryParse(ageController.text.trim());
      });
      try {
        await ProfileService().saveProfileDetails(
          displayName: name,
          bio: bio,
          gender: gender,
          age: age,
        );
        await saveLocalProfile();
        showNotice('Profile updated to your account.');
      } catch (error) {
        showNotice('Profile save failed: $error');
        await loadProfile();
      }
    }
    nameController.dispose();
    bioController.dispose();
    ageController.dispose();
  }

  Future<void> shareProfile() async {
    await Clipboard.setData(
      ClipboardData(text: 'SargamStar profile: $name • SID: $sid'),
    );
    showNotice('Profile details copied to share.');
  }

  Future<void> showSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Settings',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Edit profile'),
              onTap: () {
                Navigator.pop(sheetContext);
                editProfile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              onTap: () {
                Navigator.pop(sheetContext);
                showNotice('Notification preferences are not connected yet.');
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Privacy & security'),
              onTap: () {
                Navigator.pop(sheetContext);
                showNotice('Account security is managed by your sign-in provider.');
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: pink),
              title: const Text('Sign out'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await Supabase.instance.client.auth.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> completeTask(String task) async {
    if (task == 'gift') {
      showNotice('Gift EXP unlocks when real gift sending is connected.');
      return;
    }
    if ((task == 'checkin' && checkedIn) || (task == 'record' && recorded)) {
      showNotice('This daily task is already completed.');
      return;
    }
    try {
      final result = await ProfileService().completeDailyTask(task);
      if (!mounted) return;
      setState(() {
        level = result['level'] ?? level;
        exp = result['exp'] ?? exp;
        checkedIn = result['checkin'] == 1;
        recorded = result['record'] == 1;
      });
      showNotice(task == 'record'
          ? 'Recording task completed! +150 EXP'
          : 'Daily check-in completed! +100 EXP');
    } catch (error) {
      showNotice('Task could not be completed: $error');
    }
  }

  Widget progressBar() {
    final progress = (exp / expTarget).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$exp / $expTarget EXP',
              style: const TextStyle(
                color: purple,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
            const Spacer(),
            Text(
              'Next: Lv.${level + 1}',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 9,
            backgroundColor: const Color(0xFFECE8F8),
            color: purple,
          ),
        ),
      ],
    );
  }

  Future<void> showLevelDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refreshSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'My Level & Daily EXP Tasks',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Level $level',
                  style: const TextStyle(color: purple, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                progressBar(),
                const SizedBox(height: 18),
                taskTile(
                  'Daily Check-in',
                  '+100 EXP',
                  Icons.calendar_today_rounded,
                  checkedIn,
                  () async {
                    await completeTask('checkin');
                    refreshSheet(() {});
                  },
                ),
                taskTile(
                  'Record 1 Song',
                  '+150 EXP',
                  Icons.mic_rounded,
                  recorded,
                  () async {
                    await completeTask('record');
                    refreshSheet(() {});
                  },
                ),
                taskTile(
                  'Send a Gift',
                  '+200 EXP',
                  Icons.card_giftcard_rounded,
                  false,
                  () => completeTask('gift'),
                  enabled: false,
                ),
                const Text(
                  'Rewards shown here are the rewards configured by the SargamStar account service. Gift sending is not active yet.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget taskTile(
    String title,
    String reward,
    IconData icon,
    bool done,
    VoidCallback action, {
    bool enabled = true,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFFFEDF2),
        child: Icon(icon, color: pink),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(reward),
      trailing: done
          ? const Icon(Icons.check_circle, color: Colors.green)
          : TextButton(
              onPressed: enabled ? action : null,
              child: Text(enabled ? 'Do' : 'Soon'),
            ),
    );
  }

  Future<void> showFamilyPreview() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 32,
                backgroundColor: Color(0xFFFFF0D5),
                child: Icon(Icons.shield_rounded, color: Color(0xFFCA8B25), size: 36),
              ),
              const SizedBox(height: 12),
              const Text(
                'Family Hub',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'Family membership and live member details are not connected to this profile yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> showWallet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Coins & Diamonds Wallet',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: walletBalance(Icons.monetization_on, 'Coins', '$coins', const Color(0xFFFFA726))),
                  const SizedBox(width: 10),
                  Expanded(child: walletBalance(Icons.diamond, 'Diamonds', '$diamonds', const Color(0xFF28BFD0))),
                ],
              ),
              const SizedBox(height: 14),
              if (!coinPayment.isSupported)
                const Text(
                  'Coin recharge is available in the Android app, not in the web preview.',
                  style: TextStyle(color: muted, fontSize: 11),
                )
              else ...[
                const Text(
                  'Choose an amount. Coins are added only after payment verification.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [10, 50, 100, 200, 500]
                      .map(
                        (amount) => OutlinedButton(
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            try {
                              await coinPayment.startRecharge(amount);
                              final stats = await ProfileService().loadAccountStats();
                              if (!mounted) return;
                              setState(() => coins = stats['coins'] ?? coins);
                              showNotice('Payment verified. Wallet updated.');
                            } catch (error) {
                              showNotice('Recharge not completed: $error');
                            }
                          },
                          child: Text('₹$amount'),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Razorpay keys must be configured in Supabase before checkout can succeed.',
                  style: TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget walletBalance(IconData icon, String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: muted, fontSize: 11)),
                Text(
                  value,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> refreshDrafts() async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> remote = cloudRecordings;
    try {
      remote = await RecordingCloudService().loadMyRecordings();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      drafts = prefs.getStringList('sargam_star_recording_drafts') ?? <String>[];
      cloudRecordings = remote;
    });
  }

  List<_Draft> get parsedDrafts => drafts
      .map((entry) {
        final parts = entry.split('|');
        if (parts.length < 5) return null;
        return _Draft(
          parts[0],
          parts[1],
          parts[2],
          parts[3],
          parts.sublist(4).join('|'),
        );
      })
      .whereType<_Draft>()
      .toList();

  Future<void> playCloudRecording(Map<String, dynamic> row) async {
    final key = 'cloud:${row['id']}';
    try {
      if (playingPath == key) {
        await draftPlayer.pause();
        if (mounted) setState(() => playingPath = null);
      } else {
        final url = await RecordingCloudService().createPlaybackUrl(
          row['audio_path'] as String,
        );
        await draftPlayer.setUrl(url);
        if (mounted) setState(() => playingPath = key);
        await draftPlayer.play();
      }
    } catch (error) {
      showNotice('Playback failed: $error');
    }
  }

  Future<void> playDraft(_Draft draft) async {
    if (!await recordingExists(draft.path)) {
      showNotice('Recording file is missing on this device.');
      await refreshDrafts();
      return;
    }
    try {
      if (playingPath == draft.path) {
        await draftPlayer.pause();
        if (mounted) setState(() => playingPath = null);
      } else {
        await playRecordingFile(draftPlayer, draft.path);
        if (mounted) setState(() => playingPath = draft.path);
        await draftPlayer.play();
      }
    } catch (error) {
      showNotice('Could not play recording: $error');
    }
  }

  Future<void> deleteDraft(_Draft draft) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = List<String>.from(drafts)
      ..removeWhere((entry) => entry.contains('|${draft.path}|'));
    await prefs.setStringList('sargam_star_recording_drafts', updated);
    try {
      await deleteRecordingFile(draft.path);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      drafts = updated;
      if (playingPath == draft.path) playingPath = null;
    });
    showNotice('Draft deleted from this device.');
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: pink));
    }
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: loadProfile,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: profileHeader()),
            SliverToBoxAdapter(child: familyBanner()),
            SliverToBoxAdapter(child: shortcutGrid()),
            SliverPersistentHeader(
              pinned: true,
              delegate: _ProfileTabHeaderDelegate(
                child: profileTabs(),
              ),
            ),
            SliverToBoxAdapter(child: selectedContent()),
            const SliverToBoxAdapter(child: SizedBox(height: 30)),
          ],
        ),
      ),
    );
  }

  Widget profileHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 205,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 200,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF33285F),
                      Color(0xFF86528D),
                      Color(0xFFE58B88),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 20,
                      top: 38,
                      child: Icon(
                        Icons.graphic_eq_rounded,
                        size: 145,
                        color: Colors.white.withValues(alpha: .14),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      top: 18,
                      child: Text(
                        'SARGAMSTAR',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .8),
                          letterSpacing: 3,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: .38),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      top: 5,
                      child: Row(
                        children: [
                          _coverAction(Icons.qr_code_rounded, 'Share / QR', shareProfile),
                          _coverAction(Icons.edit_rounded, 'Edit profile', editProfile),
                          _coverAction(Icons.settings_rounded, 'Settings', showSettings),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 17,
                top: 125,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFFFE9A8), Color(0xFFBD8125)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 9,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const CircleAvatar(
                        radius: 42,
                        backgroundColor: Color(0xFFFFE8EF),
                        child: Icon(Icons.person, size: 48, color: pink),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: InkWell(
                        onTap: () => showNotice('Profile photo upload is not connected yet.'),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: pink,
                            shape: BoxShape.circle,
                            border: Border.fromBorderSide(
                              BorderSide(color: Colors.white, width: 2),
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 116,
                right: 12,
                top: 147,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .22),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${gender == 'Male' ? '♂' : gender == 'Female' ? '♀' : '•'} ${age ?? '—'}',
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SID: $sid',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: copySid,
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Row(
                              children: [
                                Icon(Icons.copy, color: Colors.white, size: 12),
                                SizedBox(width: 3),
                                Text(
                                  'Copy',
                                  style: TextStyle(color: Colors.white, fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _profileBadge(Icons.verified, 'Verified Singer', const Color(0xFF2778D8), () => showBadgeSheet('verified')),
                    _profileBadge(Icons.workspace_premium, 'VIP 0', const Color(0xFFB98225), () => showBadgeSheet('vip')),
                    _profileBadge(Icons.music_note, 'Lv.$level Singer', const Color(0xFF19AFC3), showLevelDetails),
                    _profileBadge(Icons.diamond, 'Wealth EXP ${coinsSpentOnGifts * 10}', const Color(0xFFE27B32), () => showBadgeSheet('wealth')),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Text(
                bio.isEmpty ? 'Add a short bio about yourself.' : bio,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 12, height: 1.35),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _stat('Following', followingCount.toString(), () => showStatSheet('following')),
                  _statDivider(),
                  _stat('Followers', followerCount.toString(), () => showStatSheet('followers')),
                  _statDivider(),
                  _stat('Friends', friendCount.toString(), () => showStatSheet('friends')),
                  _statDivider(),
                  _stat('Gifts', giftValueReceived.toString(), () => showStatSheet('gifts')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _coverAction(IconData icon, String tooltip, VoidCallback action) {
    return IconButton(
      tooltip: tooltip,
      onPressed: action,
      icon: Icon(icon, color: Colors.white, size: 21),
    );
  }

  Widget _profileBadge(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .38)),
      ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
          ),
          ],
        ),
      ),
    );
  }

  Future<void> showBadgeSheet(String badge) async {
    String title;
    String body;
    if (badge == 'verified') {
      title = 'Verified Singer';
      body = 'Unlock rule: Singer Level 15 or above and at least 3 published SSS-grade covers. Current level: $level. Published SSS-grade cover count cannot be verified because the current recordings table does not store a grade or public-cover status.';
    } else if (badge == 'vip') {
      title = 'VIP Privileges';
      body = 'VIP subscription tiers, expiry, coin purchase and voice-effect entitlements are not yet backed by subscription records or a secure purchase RPC. No VIP tier is being shown as active.';
    } else {
      title = 'Wealth Progress';
      body = 'Wealth EXP from gift spending: ${coinsSpentOnGifts * 10}. Rule: 1 Coin spent on a gift = 10 Wealth EXP. Only completed gift transactions are counted. A next-level target is not configured in the current app rules.';
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ink)),
            const SizedBox(height: 12),
            Text(body, style: const TextStyle(fontSize: 13, color: muted, height: 1.5)),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
          ]),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(label, style: const TextStyle(color: muted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> showStatSheet(String type) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => FutureBuilder<List<Map<String, dynamic>>>(
        future: () async {
          if (type == 'gifts') {
            final rows = await client.from('gift_transactions')
                .select('sender_id,coin_cost,gift_code,created_at')
                .eq('recipient_id', uid).order('created_at', ascending: false).limit(100);
            return List<Map<String, dynamic>>.from(rows);
          }
          final followers = await client.from('singer_follows')
              .select('follower_id').eq('following_id', uid);
          final following = await client.from('singer_follows')
              .select('following_id').eq('follower_id', uid);
          final followerIds = followers.map((r) => r['follower_id'] as String).toSet();
          final followingIds = following.map((r) => r['following_id'] as String).toSet();
          final ids = type == 'followers'
              ? followerIds.toList()
              : type == 'following'
                  ? followingIds.toList()
                  : followerIds.intersection(followingIds).toList();
          if (ids.isEmpty) return <Map<String, dynamic>>[];
          final profiles = await client.from('profiles')
              .select('id,display_name,avatar_url').inFilter('id', ids);
          return List<Map<String, dynamic>>.from(profiles);
        }(),
        builder: (context, snapshot) {
          final title = type == 'gifts' ? 'Gifts received' : type[0].toUpperCase() + type.substring(1);
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height * .62,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Expanded(child: Center(child: CircularProgressIndicator()))
                  else if (snapshot.hasError)
                    Expanded(child: Center(child: Text('Could not load $title: ${snapshot.error}')))
                  else if ((snapshot.data ?? []).isEmpty)
                    const Expanded(child: Center(child: Text('Nothing to show yet.')))
                  else
                    Expanded(
                      child: ListView.builder(
                        itemCount: snapshot.data!.length,
                        itemBuilder: (context, index) {
                          final row = snapshot.data![index];
                          if (type == 'gifts') {
                            return ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.card_giftcard)),
                              title: Text(row['gift_code'] as String? ?? 'Gift'),
                              subtitle: Text('From ${row['sender_id']}'),
                              trailing: Text('${row['coin_cost']} Coins'),
                            );
                          }
                          return ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                            title: Text(row['display_name'] as String? ?? 'Singer'),
                            subtitle: Text('SargamStar member'),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statDivider() =>
      Container(height: 28, width: 1, color: const Color(0xFFECECF2));

  Widget familyBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 12),
      child: InkWell(
        onTap: showFamilyPreview,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF4DD), Color(0xFFFFE9C6)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1D9A9)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 23,
                backgroundColor: Color(0xFFFFDFA2),
                child: Icon(Icons.shield_rounded, color: Color(0xFFB47A1F), size: 27),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '★ ROYAL SINGERS ★',
                      style: TextStyle(
                        color: Color(0xFF8B5B18),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Align(
                            widthFactor: .78,
                            child: CircleAvatar(
                              radius: 10,
                              backgroundColor: [pink, purple, Colors.teal][i],
                              child: const Icon(Icons.person, size: 11, color: Colors.white),
                            ),
                          ),
                        const SizedBox(width: 7),
                        const Text(
                          'Family preview',
                          style: TextStyle(color: Color(0xFF9B7A4A), fontSize: 9),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFB98225),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Lv.15',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right, color: Color(0xFF9B7A4A)),
            ],
          ),
        ),
      ),
    );
  }

  Widget levelCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
      child: InkWell(
        onTap: showLevelDetails,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFECECF2)),
            boxShadow: const [
              BoxShadow(color: Color(0x08000000), blurRadius: 10, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _levelPill('Lv.$level'),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'My Level & EXP',
                      style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(
                    'Lv.${level + 1}',
                    style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                  const Icon(Icons.chevron_right, color: muted),
                ],
              ),
              const SizedBox(height: 12),
              progressBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _levelPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: purple.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(color: purple, fontSize: 11, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget shortcutGrid() {
    final items = <_Shortcut>[
      _Shortcut('Drafts', Icons.mic_none_rounded, const Color(0xFFFF668A), () { setState(() => selectedTab = 3); refreshDrafts(); }, count: drafts.length),
      _Shortcut('My Songs', Icons.library_music_rounded, const Color(0xFF8D6BDB), () { setState(() => selectedTab = 0); refreshDrafts(); }, count: cloudRecordings.length),
      _Shortcut('Ringtones', Icons.notifications_active_outlined, const Color(0xFFE5A12D), () => showNotice('Ringtones are not connected yet.')),
      _Shortcut('Daily Task', Icons.event_available_rounded, const Color(0xFF35A9C2), showLevelDetails),
      _Shortcut('Game', Icons.sports_esports_rounded, const Color(0xFF5D9DE5), () => showNotice('Games are not available yet.')),
      _Shortcut('Badge', Icons.workspace_premium_rounded, const Color(0xFFE5A12D), () => showNotice('Badge collection is not connected yet.')),
      _Shortcut('Recharge', Icons.currency_exchange_rounded, const Color(0xFFFF9B43), showWallet),
      _Shortcut('Friendship', Icons.people_alt_rounded, const Color(0xFF4BB99A), () => showNotice('Friendship features are not connected yet.')),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFECECF2)),
        ),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 4,
            childAspectRatio: .92,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            return InkWell(
              onTap: item.action,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: .13),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(item.icon, color: item.color, size: 24),
                      ),
                      if (item.count != null && item.count! > 0)
                        Positioned(
                          right: -5,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: const BoxDecoration(color: pink, shape: BoxShape.circle),
                            child: Text(
                              item.count.toString(),
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget profileTabs() {
    const labels = ['Homepage', 'Moment', 'Playlist', 'Cover', 'Duet', 'Short'];
    return Container(
      color: const Color(0xFFF7F7FA),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = selectedTab == index;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => selectedTab = index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? pink : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? pink : muted,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget selectedContent() {
    if (selectedTab == 0 || selectedTab == 3 || selectedTab == 4) return coversContent();
    if (selectedTab == 1 || selectedTab == 5) return momentsContent();
    if (selectedTab == 2) return albumsContent();
    return draftsContent();
  }

  Widget coversContent() {
    if (cloudRecordings.isEmpty) {
      return _emptyContent(
        Icons.mic_none_rounded,
        'No covers published yet',
        'Your published solo and duet performances will appear here.',
      );
    }
    return Container(
      color: Colors.white,
      child: Column(
        children: cloudRecordings.map((row) {
          final id = row['id'] as String? ?? '';
          final key = 'cloud:$id';
          final title = row['title'] as String? ?? 'My recording';
          final seconds = (row['duration_seconds'] as num?)?.toInt() ?? 0;
          return ListTile(
            leading: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFF789D), Color(0xFF8D70D9)]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 28),
            ),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            subtitle: Text(
              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} • Private recording',
              style: const TextStyle(fontSize: 10, color: muted),
            ),
            trailing: IconButton(
              onPressed: () => playCloudRecording(row),
              icon: Icon(
                playingPath == key ? Icons.pause_circle_filled : Icons.play_circle_fill,
                color: pink,
                size: 29,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget momentsContent() => _emptyContent(
        Icons.auto_awesome_outlined,
        'No moments yet',
        'Your photo and status posts will appear here when Moments is connected.',
      );

  Widget albumsContent() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(12),
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 5,
        mainAxisSpacing: 5,
        children: [
          InkWell(
            onTap: () => showNotice('Photo gallery upload is not connected yet.'),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF7F5FA),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFE8E5ED)),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 32, color: muted),
                  SizedBox(height: 4),
                  Text('Add photo', style: TextStyle(color: muted, fontSize: 10)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget draftsContent() {
    final localDrafts = parsedDrafts;
    if (localDrafts.isEmpty && cloudRecordings.isEmpty) {
      return _emptyContent(
        Icons.drafts_outlined,
        'No songs saved yet',
        'Your saved recordings and private cloud songs will appear here.',
        action: OutlinedButton.icon(
          onPressed: refreshDrafts,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      );
    }

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          if (cloudRecordings.isNotEmpty)
            ...cloudRecordings.map((row) {
              final id = row['id'] as String? ?? '';
              final key = 'cloud:$id';
              return ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFECE6FA),
                  child: Icon(Icons.cloud_done, color: purple),
                ),
                title: Text(
                  row['title'] as String? ?? 'My recording',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: const Text('Private cloud recording'),
                trailing: IconButton(
                  onPressed: () => playCloudRecording(row),
                  icon: Icon(
                    playingPath == key ? Icons.pause_circle : Icons.play_circle,
                    color: pink,
                  ),
                ),
              );
            }),
          ...localDrafts.map(
            (draft) => ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFEDF2),
                child: Icon(Icons.music_note, color: pink),
              ),
              title: Text(draft.song, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${draft.artist} • ${draft.duration}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => playDraft(draft),
                    icon: Icon(
                      playingPath == draft.path ? Icons.pause_circle : Icons.play_circle,
                      color: pink,
                    ),
                  ),
                  IconButton(
                    onPressed: () => deleteDraft(draft),
                    icon: const Icon(Icons.delete_outline, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyContent(
    IconData icon,
    String title,
    String subtitle, {
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(22, 34, 22, 40),
      child: Column(
        children: [
          Icon(icon, size: 46, color: const Color(0xFFD0CFD9)),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            action,
          ],
        ],
      ),
    );
  }
}

class _ProfileTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  _ProfileTabHeaderDelegate({required this.child});

  final Widget child;

  @override
  double get minExtent => 45;

  @override
  double get maxExtent => 45;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _ProfileTabHeaderDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}

class _Shortcut {
  const _Shortcut(
    this.label,
    this.icon,
    this.color,
    this.action, {
    this.count,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback action;
  final int? count;
}

class _Draft {
  const _Draft(this.date, this.path, this.song, this.artist, this.duration);

  final String date;
  final String path;
  final String song;
  final String artist;
  final String duration;
}
