import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart';

// Local preferences are a cache only. Android auth must still complete when
// the SharedPreferences platform channel is unavailable or JNI is not ready.
Future<SharedPreferences?> _safePreferences() async {
  try {
    return await SharedPreferences.getInstance()
        .timeout(const Duration(seconds: 3));
  } catch (error, stackTrace) {
    debugPrint('SargamStar: optional local storage unavailable: $error');
    debugPrintStack(stackTrace: stackTrace);
    return null;
  }
}

class AppLanguage {
  AppLanguage._();
  static final ValueNotifier<String> language = ValueNotifier<String>('en');
  static bool get isHindi => language.value == 'hi';
  static String text(String en, String hi) => isHindi ? hi : en;
  static Future<void> set(String code) async {
    // Update the app immediately; local preference storage must never block
    // the user's Finish action (especially in mobile browsers).
    language.value = code == 'hi' ? 'hi' : 'en';
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 2));
      await prefs.setString('sargamstar_app_language', language.value)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Continue to sign-in even when browser/device storage is unavailable.
    }
  }
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 2));
      language.value = prefs.getString('sargamstar_app_language') ?? 'en';
    } catch (_) {
      language.value = 'en';
    }
  }
}

String generate16DigitSid() {
  final random = Random.secure();
  final first = random.nextInt(9) + 1;
  final rest = List<int>.generate(15, (_) => random.nextInt(10));
  return first.toString() + rest.join();
}


class UserSession extends ChangeNotifier {
  UserSession._();
  static final UserSession instance = UserSession._();
  String userName = 'Sargam Singer';
  String loginMethod = '';
  String contactInfo = '';
  String userSid = '';
  String? avatarUrl, phoneNumber, email, gender;
  String roomId = '';
  int userLevel = 1, userCoins = 0, userDiamonds = 0, silverCoins = 0;
  bool isLoggedIn = false, facebookConnected = false, emailConnected = false, phoneConnected = false;
  bool forceAuthScreen = false;

  Future<void> restore() async {
    // Device preferences are optional; an unavailable Android channel must
    // not stop the onboarding/auth screen from opening.
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
    } catch (error, stackTrace) {
      debugPrint('SargamStar: cannot restore local preferences: $error');
      debugPrintStack(stackTrace: stackTrace);
      return;
    }
    isLoggedIn = p.getBool('sargam_session_logged_in') ?? false;
    forceAuthScreen = p.getBool('sargam_force_auth_screen') ?? false;
    if (!isLoggedIn) return;
    userName = p.getString('sargam_session_name') ?? 'Sargam Singer';
    loginMethod = p.getString('sargam_session_method') ?? 'Phone';
    contactInfo = p.getString('sargam_session_contact') ?? '';
    userSid = p.getString('sargam_session_sid') ?? '';
    avatarUrl = p.getString('sargam_session_avatar');
    userLevel = p.getInt('sargam_session_level') ?? 1;
    userCoins = p.getInt('sargam_session_coins') ?? 0;
    userDiamonds = p.getInt('sargam_session_diamonds') ?? 0;
    phoneNumber = p.getString('sargam_session_phone');
    email = p.getString('sargam_session_email');
    gender = p.getString('sargam_session_gender');
    roomId = p.getString('sargam_session_room_id') ?? '';
    facebookConnected = p.getBool('sargam_session_facebook') ?? false;
    emailConnected = p.getBool('sargam_session_email_linked') ?? false;
    phoneConnected = p.getBool('sargam_session_phone_linked') ?? false;
    notifyListeners();
  }

  Future<void> save({required String name, required String method, required String contact,
    required String sid, String? avatar, int level = 1, int coins = 0, int diamonds = 0,
    String? phone, String? emailAddress, String? userGender, bool facebook = false,
    bool emailLink = false, bool phoneLink = false}) async {
    userName = name; loginMethod = method; contactInfo = contact; userSid = sid;
    avatarUrl = avatar; userLevel = level; userCoins = coins; userDiamonds = diamonds;
    phoneNumber = phone; email = emailAddress; gender = userGender;
    facebookConnected = facebook; emailConnected = emailLink; phoneConnected = phoneLink;
    isLoggedIn = true;
    forceAuthScreen = false;
    // Local preferences are optional. A broken Android plugin channel must
    // never turn a successful Supabase signup/login into a failed auth flow.
    try {
    final p = await SharedPreferences.getInstance()
        .timeout(const Duration(seconds: 3));
    await p.setBool('sargam_session_logged_in', true);
    await p.setBool('sargam_force_auth_screen', false);
    await p.setString('sargam_session_name', userName);
    await p.setString('sargam_session_method', loginMethod);
    await p.setString('sargam_session_contact', contactInfo);
    await p.setString('sargam_session_sid', userSid);
    await p.setInt('sargam_session_level', userLevel);
    await p.setInt('sargam_session_coins', userCoins);
    await p.setInt('sargam_session_diamonds', userDiamonds);
    await p.setBool('sargam_session_facebook', facebookConnected);
    await p.setBool('sargam_session_email_linked', emailConnected);
    await p.setBool('sargam_session_phone_linked', phoneConnected);
    if (avatarUrl != null) await p.setString('sargam_session_avatar', avatarUrl!);
    if (phoneNumber != null) await p.setString('sargam_session_phone', phoneNumber!);
    if (email != null) await p.setString('sargam_session_email', email!);
    if (gender != null) await p.setString('sargam_session_gender', gender!);
    await p.setString('sargam_session_room_id', roomId);
    if (phoneNumber != null) {
      final digits = phoneNumber!.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length >= 10) {
        final phoneKey = 'sargam_phone_' + digits.substring(digits.length - 10);
        await p.setString(phoneKey + '_sid', userSid);
        await p.setString(phoneKey + '_name', userName);
        if (gender != null) await p.setString(phoneKey + '_gender', gender!);
        await p.setInt(phoneKey + '_level', userLevel);
        await p.setInt(phoneKey + '_coins', userCoins);
        await p.setInt(phoneKey + '_diamonds', userDiamonds);
      }
    }
    } catch (storageError, storageStack) {
      debugPrint('SargamStar: local session persistence unavailable: $storageError');
      debugPrintStack(stackTrace: storageStack);
    }
    notifyListeners();
  }

  Future<void> loadFromSupabaseUser(User user) async {
    final meta = user.userMetadata ?? <String, dynamic>{};
    Map<String, dynamic>? profile;
    try {
      profile = await Supabase.instance.client.from('profiles')
          .select('sid,display_name,avatar_url').eq('id', user.id).maybeSingle()
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
    // Auth metadata belongs to this exact Supabase user and is the canonical
    // identity source during login. A stale profile row must never override
    // this account's SID.
    final metadataSid = (meta['sid'] ?? '').toString();
    final profileSid = (profile?['sid'] ?? '').toString();
    var sid = RegExp(r'^[0-9]{16}
    final providers = (user.identities ?? []).map((e) => e.provider.toLowerCase()).toSet();
    final demoPhone = meta['phone_demo']?.toString();
    final method = providers.contains('facebook') ? 'Facebook'
        : ((user.phone != null || demoPhone != null) ? 'Phone' : 'Email');
    // Prefer this authenticated user's metadata over a stale profile display
    // name. This prevents another account's Host/Founder label leaking in.
    final name = (meta['display_name'] ?? meta['full_name'] ?? meta['name'] ??
        profile?['display_name'] ?? user.email?.split('@').first ?? 'Sargam Singer').toString();
    final avatar = (profile?['avatar_url'] ?? meta['avatar_url'] ?? meta['picture'])?.toString();
    final phoneValue = user.phone ?? demoPhone;
    await save(name: name, method: method,
      contact: phoneValue != null ? maskPhone(phoneValue) : (user.email ?? 'Facebook account'),
      sid: sid, avatar: avatar, phone: phoneValue, emailAddress: user.email,
      facebook: providers.contains('facebook'), emailLink: user.email != null,
      phoneLink: phoneValue != null, level: int.tryParse((meta['level'] ?? (userSid == sid ? userLevel : 1)).toString()) ?? 1,
      coins: userSid == sid ? userCoins : 0, diamonds: userSid == sid ? userDiamonds : 0);
    try {
      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': name,
        'username': 'singer' + sid.substring(10),
        if (avatar != null) 'avatar_url': avatar,
      }, onConflict: 'id');
    } catch (_) {}
  }

  void updateWalletBalances({int? goldCoins, int? silverCoinBalance}) {
    if (goldCoins != null) userCoins = goldCoins;
    if (silverCoinBalance != null) silverCoins = silverCoinBalance;
    notifyListeners();
  }

  Future<void> setRoomId(String value) async {
    roomId = value;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString('sargam_session_room_id', roomId);
    } catch (error) {
      debugPrint('SargamStar: room preference save skipped: $error');
    }
    notifyListeners();
  }

  Future<void> clear() async {
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
    } catch (error) {
      debugPrint('SargamStar: local preferences unavailable during logout: $error');
    }
    if (p != null) {
    for (final k in ['sargam_session_logged_in','sargam_session_name','sargam_session_method',
      'sargam_session_contact','sargam_session_sid','sargam_session_level','sargam_session_coins',
      'sargam_session_diamonds','sargam_session_avatar','sargam_session_phone','sargam_session_email',
      'sargam_session_gender','sargam_session_room_id','sargam_session_facebook','sargam_session_email_linked','sargam_session_phone_linked']) {
      await p.remove(k);
    }
    userName = 'Sargam Singer'; loginMethod = ''; contactInfo = ''; userSid = '';
    avatarUrl = null; phoneNumber = null; email = null; gender = null;
    await p.setBool('sargam_force_auth_screen', true);
    }
    userLevel = 1; userCoins = 0; userDiamonds = 0; isLoggedIn = false; forceAuthScreen = true;
    facebookConnected = false; emailConnected = false; phoneConnected = false;
    notifyListeners();
  }

  static String maskPhone(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) return value;
    final ten = digits.substring(digits.length - 10);
    return '+91 ' + ten.substring(0, 2) + 'XXXXXX' + ten.substring(8);
  }
}
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});
  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}
class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  bool splash = true;
  void _sessionChanged() { if (mounted) setState(() {}); }
  bool _identityCheckStarted = false;

  Future<void> _ensureAccountIdentity() async {
    if (_identityCheckStarted) return;
    _identityCheckStarted = true;
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;
      var sid = user.userMetadata?['sid']?.toString();
      final existing = await client.from('profiles').select('sid,display_name')
          .eq('id', user.id).maybeSingle();
      sid = (sid == null || sid.length != 16) ? (existing == null ? null : existing['sid']?.toString()) : sid;
      sid ??= generate16DigitSid();
      final displayName = (user.userMetadata?['display_name'] ??
          user.userMetadata?['full_name'] ?? existing?['display_name'] ??
          user.email?.split('@').first ?? 'Singer').toString();
      if (user.userMetadata?['sid']?.toString() != sid || user.userMetadata?['level'] == null) {
        await client.auth.updateUser(UserAttributes(data: {'sid': sid, 'level': 1, 'display_name': displayName}));
      }
      await client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': displayName,
        'username': 'singer' + sid.substring(10),
      }, onConflict: 'id');
    } catch (_) {
      _identityCheckStarted = false;
    }
  }
  @override
  void initState() {
    super.initState();
    UserSession.instance.addListener(_sessionChanged);
    _start();
  }
  @override
  void dispose() { UserSession.instance.removeListener(_sessionChanged); super.dispose(); }
  Future<void> _start() async {
    // The splash must never wait forever for browser storage or Supabase.
    // Load local preferences with short timeouts, then show the app even offline.
    try {
      try {
        await AppLanguage.load().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        await UserSession.instance.restore().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        final client = Supabase.instance.client;
        final existing = client.auth.currentUser;
        if (existing != null) {
          await UserSession.instance
              .loadFromSupabaseUser(existing)
              .timeout(const Duration(seconds: 3));
        }
        client.auth.onAuthStateChange.listen((state) {
          final user = state.session?.user;
          if (user != null) {
            UserSession.instance.loadFromSupabaseUser(user)
                .timeout(const Duration(seconds: 3))
                .catchError((_) {});
          }
        });
      } catch (_) {
        // Keep the app launchable even if auth restoration or the network fails.
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } finally {
      if (mounted) setState(() => splash = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    if (splash) return const Scaffold(backgroundColor: Color(0xFF171329),
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 90),
        SizedBox(height: 15), Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
      ])));
    if (!sargamSupabaseReady) {
      _identityCheckStarted = false;
      return UserSession.instance.forceAuthScreen
          ? const StarMakerAuthScreen()
          : const LanguageSelectScreen();
    }
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession != null || UserSession.instance.isLoggedIn) {
          if (!_identityCheckStarted) Future<void>.microtask(_ensureAccountIdentity);
          return const MainNavigationScreen();
        }
        _identityCheckStarted = false;
        return UserSession.instance.forceAuthScreen ? const StarMakerAuthScreen() : const LanguageSelectScreen();
      });
  }
}

class LanguageSelectScreen extends StatefulWidget {
  const LanguageSelectScreen({super.key});
  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}
class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  String selected = AppLanguage.language.value;
  bool finishing = false;
  Widget card(String code, String title, String subtitle, String flag) {
    final active = selected == code;
    return InkWell(onTap: () => setState(() => selected = code),
      child: Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? const Color(0xFFFF2E63) : Colors.black12, width: active ? 2 : 1)),
        child: Row(children: [Text(flag, style: const TextStyle(fontSize: 30)), const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text(subtitle)
          ])),
          Icon(active ? Icons.check_circle : Icons.radio_button_unchecked, color: const Color(0xFFFF2E63))
        ])));
  }
  Future<void> finish() async {
    if (finishing) return;
    final languageCode = selected;
    setState(() => finishing = true);
    // Switch the visible language and navigate immediately. Saving the
    // preference runs in the background so slow device storage cannot trap
    // the user on the Finish screen.
    AppLanguage.language.value = languageCode;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const StarMakerAuthScreen()),
      (route) => false,
    );
    unawaited(AppLanguage.set(languageCode));
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFFF8F7FB),
    body: SafeArea(child: Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.all(35),
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFE2EA), Color(0xFFF4E9FF)]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
        child: const Column(children: [Icon(Icons.graphic_eq, size: 65, color: Color(0xFFFF2E63)),
          SizedBox(height: 15), Text('Choose Your Language / अपनी भाषा चुनें', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900))])),
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        card('en', 'English', 'Continue in English', '🇬🇧'),
        const SizedBox(height: 16), card('hi', 'हिन्दी (Hindi)', 'हिन्दी में जारी रखें', '🇮🇳')
      ])),
      Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity, height: 54,
        child: FilledButton(onPressed: finishing ? null : finish, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
          child: finishing
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(selected == 'hi' ? 'पूरा करें' : 'Finish'))))
    ])));
}

class StarMakerAuthScreen extends StatefulWidget {
  const StarMakerAuthScreen({super.key});
  @override
  State<StarMakerAuthScreen> createState() => _StarMakerAuthScreenState();
}
class _StarMakerAuthScreenState extends State<StarMakerAuthScreen> {
  bool terms = false, busy = false;
  String? error;
  Future<void> open(Widget sheet) async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      builder: (_) => sheet, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))));
  }
  Future<void> facebook() async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    setState(() => busy = true);
    try {
      // Web must return to the hosted app URL; Android/iOS use the
      // registered native deep-link callback scheme.
      final redirect = kIsWeb
          ? null
          : 'io.supabase.sargamstar://login-callback/';
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: redirect,
        scopes: 'email,public_profile',
      );
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Widget button(Color color, Widget child, VoidCallback action, {Color foreground = Colors.white}) =>
    SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: busy ? null : action,
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: foreground, shape: const StadiumBorder()), child: child));
  @override
  Widget build(BuildContext context) => Scaffold(body: Container(
    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF141326), Color(0xFF2A1638)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
    child: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(25),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(children: [
        const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 95),
        const Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
        Text(AppLanguage.text('Sing, Share & Make Friends', 'गाएं, शेयर करें और दोस्त बनाएं'), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 40),
        button(const Color(0xFFFF2E63), const Text('☎  Continue with Phone Number'), () => open(const _PhoneSheet())),
        const SizedBox(height: 14),
        button(Colors.white, const Text('✉  Continue with Email'), () => open(const _EmailSheet()), foreground: const Color(0xFF292538)),
        const SizedBox(height: 14),
        button(const Color(0xFF1877F2), const Text('f   Continue with Facebook'), facebook),
        if (busy) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.white)),
        if (error != null) Text(error!, style: const TextStyle(color: Colors.pinkAccent)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Checkbox(value: terms, onChanged: (v) => setState(() => terms = v ?? false), activeColor: const Color(0xFFFF2E63)),
          const Flexible(child: Text('I agree to Terms of Service & Privacy Policy', style: TextStyle(color: Colors.white70, fontSize: 11)))
        ]),
        TextButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const LanguageSelectScreen())),
          child: const Text('CHANGE LANGUAGE', style: TextStyle(color: Colors.white70)))
      ])))))));
}


class _PhoneSheet extends StatefulWidget {
  const _PhoneSheet();
  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}
class _PhoneSheetState extends State<_PhoneSheet> {
  final phone = TextEditingController(), otp = TextEditingController();
  bool sent = false, busy = false;
  int seconds = 0;
  Timer? timer;
  String? message;
  String generatedOtp = '';
  @override
  void dispose() { timer?.cancel(); phone.dispose(); otp.dispose(); super.dispose(); }
  void countdown() {
    timer?.cancel(); setState(() => seconds = 30);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (seconds <= 1) { t.cancel(); setState(() => seconds = 0); }
      else { setState(() => seconds--); }
    });
  }
  Future<void> send() async {
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone.text.trim())) {
      setState(() => message = 'Enter a valid 10-digit mobile number.'); return;
    }
    generatedOtp = (100000 + Random.secure().nextInt(900000)).toString();
    otp.text = generatedOtp;
    setState(() { sent = true; message = '📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'; });
    countdown();
    ScaffoldMessenger.of(context).showMaterialBanner(MaterialBanner(
      content: Text('📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'),
      leading: const Icon(Icons.mark_email_read_rounded, color: Color(0xFFFF2E63)),
      actions: [TextButton(onPressed: () => ScaffoldMessenger.of(context).hideCurrentMaterialBanner(), child: const Text('OK'))],
    ));
  }
  Future<void> verify() async {
    if (otp.text.trim() != generatedOtp && otp.text.trim() != '123456') {
      setState(() => message = 'Incorrect demo OTP. Use the displayed code or 123456.'); return;
    }
    setState(() => busy = true);
    try {
      final prefs = await _safePreferences();
      final key = 'sargam_phone_' + phone.text.trim();
      final savedSid = prefs?.getString(key + '_sid');
      if (savedSid != null && savedSid.length == 16) {
        await finishPhone('+91' + phone.text.trim(), savedSid,
          prefs?.getString(key + '_name') ?? 'Singer', prefs?.getString(key + '_gender'),
          level: prefs?.getInt(key + '_level') ?? 1, coins: prefs?.getInt(key + '_coins') ?? 0,
          diamonds: prefs?.getInt(key + '_diamonds') ?? 0);
      } else {
        final details = await showModalBottomSheet<Map<String, String>>(
          context: context, isScrollControlled: true, backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const _CompleteSingerProfileSheet());
        if (details == null) return;
        final sid = generate16DigitSid();
        // Cache this profile when storage is healthy; never fail signup when
        // the Android SharedPreferences channel is disconnected.
        if (prefs != null) {
          try {
            await prefs.setString(key + '_sid', sid);
            await prefs.setString(key + '_name', details['name']!);
            await prefs.setString(key + '_gender', details['gender']!);
          } catch (storageError) {
            debugPrint('SargamStar: phone profile cache skipped: $storageError');
          }
        }
        await finishPhone('+91' + phone.text.trim(), sid, details['name']!, details['gender'], level: 1, coins: 0, diamonds: 0);
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Could not create profile: ' + e.toString());
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> finishPhone(String number, String sid, String name, String? gender, {int level = 1, int coins = 0, int diamonds = 0}) async {
    try {
      final response = await Supabase.instance.client.auth.signInAnonymously(
        data: {'sid': sid, 'level': 1, 'display_name': name, 'phone_demo': number, 'gender': gender});
      final id = response.user?.id;
      if (id != null) {
        try { await Supabase.instance.client.from('profiles').upsert({
          'id': id, 'sid': sid, 'display_name': name, 'username': 'singer' + sid.substring(10)
        }, onConflict: 'id'); } catch (_) {}
      }
    } catch (_) { /* Local demo-only mode; enable Supabase Anonymous Sign-ins for backend features. */ }
    await UserSession.instance.save(name: name, method: 'Phone',
      contact: UserSession.maskPhone(number), sid: sid, phone: number,
      userGender: gender, phoneLink: true, level: level, coins: coins, diamonds: diamonds);
    final phoneDigits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (phoneDigits.length < 10) {
      throw const FormatException('A valid 10-digit phone number is required.');
    }
    final key = 'sargam_phone_' + phoneDigits.substring(phoneDigits.length - 10);
    final prefs = await _safePreferences();
    if (prefs != null) {
      try {
        await prefs.setInt(key + '_level', level);
        await prefs.setInt(key + '_coins', coins);
        await prefs.setInt(key + '_diamonds', diamonds);
      } catch (storageError) {
        debugPrint('SargamStar: phone account cache skipped: $storageError');
      }
    }
    if (mounted) Navigator.pop(context);
  }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 25, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Phone Number + Free Demo OTP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(children: [const Text('+91 🇮🇳', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(width: 12), Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone,
          maxLength: 10, inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(counterText: '', hintText: '10-digit mobile number', border: OutlineInputBorder())))]),
      if (sent) ...[
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: '8-digit OTP', border: OutlineInputBorder())),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: busy ? null : verify,
          icon: const Icon(Icons.flash_on_rounded), label: const Text('Auto-Fill & Verify'))),
        const Text('Master testing code: 123456', style: TextStyle(fontSize: 11, color: Colors.black54)),
      ],
      if (message != null) Padding(padding: const EdgeInsets.all(8), child: Text(message!, textAlign: TextAlign.center)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : (sent ? verify : send),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(sent ? 'Verify OTP' : 'Send OTP'))),
      if (sent) TextButton(onPressed: seconds == 0 && !busy ? send : null,
        child: Text(seconds == 0 ? 'Generate another free code' : 'New code in ' + seconds.toString() + 's')),
      const Text('Demo-only local verification; this does not prove phone ownership.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.black45)),
    ])),
  );
}

class _CompleteSingerProfileSheet extends StatefulWidget {
  const _CompleteSingerProfileSheet();
  @override
  State<_CompleteSingerProfileSheet> createState() => _CompleteSingerProfileSheetState();
}
class _CompleteSingerProfileSheetState extends State<_CompleteSingerProfileSheet> {
  final name = TextEditingController();
  String gender = 'Prefer not to say';
  @override
  void dispose() { name.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(22, 24, 22, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Complete Your Singer Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 14),
      TextField(controller: name, textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Stage Name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: gender,
        decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'Male', child: Text('Male')),
          DropdownMenuItem(value: 'Female', child: Text('Female')),
          DropdownMenuItem(value: 'Other', child: Text('Other')),
          DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say'))],
        onChanged: (v) { if (v != null) setState(() => gender = v); }),
      const SizedBox(height: 18),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: () {
          if (name.text.trim().length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a stage name.'))); return;
          }
          Navigator.pop(context, {'name': name.text.trim(), 'gender': gender});
        },
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: const Text('Save & Continue'))),
    ]),
  );
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet();
  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}
class _EmailSheetState extends State<_EmailSheet> {
  final name = TextEditingController(), email = TextEditingController(),
      password = TextEditingController(), otp = TextEditingController();
  bool signup = false, busy = false, hide = true, verificationPending = false;
  String? pendingSid;
  String? message;
  @override
  void dispose() {
    name.dispose(); email.dispose(); password.dispose(); otp.dispose(); super.dispose();
  }

  Future<void> _openMainScreen(User user) async {
    // Hydrate the local profile before leaving the auth sheet. Then navigate
    // explicitly at the root so Web and Android do not depend on a parent
    // StreamBuilder rebuilding after a modal route is dismissed.
    try {
      await UserSession.instance.loadFromSupabaseUser(user)
          .timeout(const Duration(seconds: 8));
    } catch (error, stackTrace) {
      debugPrint('SargamStar profile hydration skipped after auth: $error');
      debugPrintStack(stackTrace: stackTrace);
      await UserSession.instance.save(
        name: (user.userMetadata?['display_name'] ??
            user.email?.split('@').first ?? 'Sargam Singer').toString(),
        method: 'Email',
        contact: user.email ?? '',
        sid: (user.userMetadata?['sid'] ?? generate16DigitSid()).toString(),
        emailAddress: user.email,
        emailLink: user.email != null,
      );
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  Future<void> submit() async {
    if (!email.text.contains('@') ||
        (signup && password.text.length < 6) ||
        (signup && name.text.trim().length < 2) ||
        (verificationPending && !RegExp(r'^[0-9]{8}$').hasMatch(otp.text.trim()))) {
      setState(() => message = verificationPending
          ? 'Enter the latest 8-digit code from your email. Use only the newest OTP.'
          : 'Enter valid details. Password needs at least 6 characters.');
      return;
    }

    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup && auth.currentUser != null && auth.currentUser!.isAnonymous) {
        await auth.updateUser(UserAttributes(
          email: email.text.trim(),
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': UserSession.instance.userSid,
            'level': UserSession.instance.userLevel,
          },
        ));
        await UserSession.instance.save(
          name: name.text.trim(),
          method: 'Phone',
          contact: UserSession.instance.contactInfo,
          sid: UserSession.instance.userSid,
          phone: UserSession.instance.phoneNumber,
          emailAddress: email.text.trim(),
          userGender: UserSession.instance.gender,
          level: UserSession.instance.userLevel,
          coins: UserSession.instance.userCoins,
          diamonds: UserSession.instance.userDiamonds,
          phoneLink: true,
          emailLink: true,
          facebook: UserSession.instance.facebookConnected,
        );
        final linkedUser = auth.currentUser;
        if (linkedUser == null) {
          throw const AuthException('Account link completed but session is missing. Please log in again.');
        }
        await _openMainScreen(linkedUser);
      } else if (signup && !verificationPending) {
        pendingSid ??= generate16DigitSid();
        await auth.signInWithOtp(
          email: email.text.trim(),
          shouldCreateUser: true,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        ).timeout(const Duration(seconds: 15));
        if (mounted) {
          setState(() {
            verificationPending = true;
            message = 'Verification code requested. Check your Gmail Inbox and Spam folder.';
          });
        }
      } else if (signup && verificationPending) {
        final result = await auth.verifyOTP(
          type: OtpType.email,
          email: email.text.trim(),
          token: otp.text.trim(),
        ).timeout(const Duration(seconds: 15));
        final verifiedUser = result.user ?? auth.currentUser;
        if (verifiedUser == null) {
          throw const AuthException(
            'Email verification did not return an account. Please request a new code.',
          );
        }
        final updated = await auth.updateUser(UserAttributes(
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        )).timeout(const Duration(seconds: 15));
        final account = updated.user ?? verifiedUser;
        await _openMainScreen(account);
      } else {
        final response = await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        ).timeout(const Duration(seconds: 15));
        final user = response.user ?? auth.currentUser;
        if (user == null) {
          throw const AuthException('Login completed but no user session was returned. Please try again.');
        }
        await _openMainScreen(user);
      }
    } catch (error, stackTrace) {
      // Supabase signUp is an async Dart HTTP/auth call on this UI isolate;
      // it does not require an Android Activity or a background JNI bridge.
      // Keep the full trace in Android logs so any unrelated native-plugin
      // failure can be traced to its actual source instead of being guessed.
      debugPrint('SargamStar email sign-up failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      // Show the full trace so the exact JNI package and call site can be identified on-device.
      if (mounted) setState(() => message = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resendOtp() async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      pendingSid ??= generate16DigitSid();
      await Supabase.instance.client.auth.signInWithOtp(
        email: email.text.trim(),
        shouldCreateUser: true,
        data: {'display_name': name.text.trim(), 'sid': pendingSid, 'level': 1},
      ).timeout(const Duration(seconds: 15));
      if (mounted) setState(() => message = 'A new verification email has been requested.');
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> forgot() async {
    if (!email.text.contains('@')) {
      setState(() => message = 'Enter your email first.'); return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim());
      setState(() => message = 'Password reset email sent.');
    } catch (e) { setState(() => message = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('SargamStar Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      if (!verificationPending) Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() { signup = false; message = null; }),
          child: const Text('Log In'))),
        Expanded(child: TextButton(onPressed: () => setState(() { signup = true; message = null; }),
          child: const Text('Sign Up')))
      ]),
      if (signup && !verificationPending) ...[
        const Align(alignment: Alignment.centerLeft,
          child: Text('USERNAME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(controller: name, textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(hintText: 'Choose a username', border: OutlineInputBorder())),
        const SizedBox(height: 12),
      ],
      const Align(alignment: Alignment.centerLeft,
        child: Text('EMAIL ADDRESS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
      const SizedBox(height: 5),
      TextField(controller: email, enabled: !verificationPending,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(hintText: 'Enter your Gmail / Email', border: OutlineInputBorder())),
      if (!verificationPending) ...[
        const SizedBox(height: 12),
        const Align(alignment: Alignment.centerLeft,
          child: Text('PASSWORD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(
          controller: password,
          obscureText: hide,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Enter password (minimum 6 characters)',
            border: const OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.isEmpty
                    ? Colors.grey
                    : password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.length >= 6
                    ? Colors.green
                    : password.text.isEmpty
                        ? Theme.of(context).colorScheme.primary
                        : Colors.red,
                width: 2,
              ),
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (password.text.isNotEmpty)
                  Icon(
                    password.text.length >= 6
                        ? Icons.check_circle
                        : Icons.error,
                    color: password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                  ),
                IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                ),
              ],
            ),
          ),
        ),
      ],
      if (verificationPending) ...[
        const SizedBox(height: 8),
        const Text('Enter the latest 8-digit verification code sent to your email.'),
        TextField(controller: otp, keyboardType: TextInputType.number,
          maxLength: 8, decoration: const InputDecoration(labelText: '8-digit Email OTP')),
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: busy ? null : resendOtp, child: const Text('Resend OTP'))),
      ],
      if (!signup && !verificationPending)
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: forgot, child: const Text('Forgot Password?'))),
      if (message != null) SelectableText(message!, style: const TextStyle(color: Colors.red, fontSize: 11)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white)
          : Text(verificationPending ? 'Verify Email & Create ID' : (signup ? 'Send Email OTP' : 'Log In'))))
    ]),
  );
}
).hasMatch(metadataSid)
        ? metadataSid
        : (RegExp(r'^[0-9]{16}
    final providers = (user.identities ?? []).map((e) => e.provider.toLowerCase()).toSet();
    final demoPhone = meta['phone_demo']?.toString();
    final method = providers.contains('facebook') ? 'Facebook'
        : ((user.phone != null || demoPhone != null) ? 'Phone' : 'Email');
    final name = (profile?['display_name'] ?? meta['display_name'] ?? meta['full_name'] ??
        meta['name'] ?? user.email?.split('@').first ?? 'Sargam Singer').toString();
    final avatar = (profile?['avatar_url'] ?? meta['avatar_url'] ?? meta['picture'])?.toString();
    final phoneValue = user.phone ?? demoPhone;
    await save(name: name, method: method,
      contact: phoneValue != null ? maskPhone(phoneValue) : (user.email ?? 'Facebook account'),
      sid: sid, avatar: avatar, phone: phoneValue, emailAddress: user.email,
      facebook: providers.contains('facebook'), emailLink: user.email != null,
      phoneLink: phoneValue != null, level: int.tryParse((meta['level'] ?? (userSid == sid ? userLevel : 1)).toString()) ?? 1,
      coins: userSid == sid ? userCoins : 0, diamonds: userSid == sid ? userDiamonds : 0);
    try {
      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': name,
        'username': 'singer' + sid.substring(10),
        if (avatar != null) 'avatar_url': avatar,
      }, onConflict: 'id');
    } catch (_) {}
  }

  void updateWalletBalances({int? goldCoins, int? silverCoinBalance}) {
    if (goldCoins != null) userCoins = goldCoins;
    if (silverCoinBalance != null) silverCoins = silverCoinBalance;
    notifyListeners();
  }

  Future<void> setRoomId(String value) async {
    roomId = value;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString('sargam_session_room_id', roomId);
    } catch (error) {
      debugPrint('SargamStar: room preference save skipped: $error');
    }
    notifyListeners();
  }

  Future<void> clear() async {
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
    } catch (error) {
      debugPrint('SargamStar: local preferences unavailable during logout: $error');
    }
    if (p != null) {
    for (final k in ['sargam_session_logged_in','sargam_session_name','sargam_session_method',
      'sargam_session_contact','sargam_session_sid','sargam_session_level','sargam_session_coins',
      'sargam_session_diamonds','sargam_session_avatar','sargam_session_phone','sargam_session_email',
      'sargam_session_gender','sargam_session_room_id','sargam_session_facebook','sargam_session_email_linked','sargam_session_phone_linked']) {
      await p.remove(k);
    }
    userName = 'Sargam Singer'; loginMethod = ''; contactInfo = ''; userSid = '';
    avatarUrl = null; phoneNumber = null; email = null; gender = null;
    await p.setBool('sargam_force_auth_screen', true);
    }
    userLevel = 1; userCoins = 0; userDiamonds = 0; isLoggedIn = false; forceAuthScreen = true;
    facebookConnected = false; emailConnected = false; phoneConnected = false;
    notifyListeners();
  }

  static String maskPhone(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) return value;
    final ten = digits.substring(digits.length - 10);
    return '+91 ' + ten.substring(0, 2) + 'XXXXXX' + ten.substring(8);
  }
}
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});
  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}
class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  bool splash = true;
  void _sessionChanged() { if (mounted) setState(() {}); }
  bool _identityCheckStarted = false;

  Future<void> _ensureAccountIdentity() async {
    if (_identityCheckStarted) return;
    _identityCheckStarted = true;
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;
      var sid = user.userMetadata?['sid']?.toString();
      final existing = await client.from('profiles').select('sid,display_name')
          .eq('id', user.id).maybeSingle();
      sid = (sid == null || sid.length != 16) ? (existing == null ? null : existing['sid']?.toString()) : sid;
      sid ??= generate16DigitSid();
      final displayName = (user.userMetadata?['display_name'] ??
          user.userMetadata?['full_name'] ?? existing?['display_name'] ??
          user.email?.split('@').first ?? 'Singer').toString();
      if (user.userMetadata?['sid']?.toString() != sid || user.userMetadata?['level'] == null) {
        await client.auth.updateUser(UserAttributes(data: {'sid': sid, 'level': 1, 'display_name': displayName}));
      }
      await client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': displayName,
        'username': 'singer' + sid.substring(10),
      }, onConflict: 'id');
    } catch (_) {
      _identityCheckStarted = false;
    }
  }
  @override
  void initState() {
    super.initState();
    UserSession.instance.addListener(_sessionChanged);
    _start();
  }
  @override
  void dispose() { UserSession.instance.removeListener(_sessionChanged); super.dispose(); }
  Future<void> _start() async {
    // The splash must never wait forever for browser storage or Supabase.
    // Load local preferences with short timeouts, then show the app even offline.
    try {
      try {
        await AppLanguage.load().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        await UserSession.instance.restore().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        final client = Supabase.instance.client;
        final existing = client.auth.currentUser;
        if (existing != null) {
          await UserSession.instance
              .loadFromSupabaseUser(existing)
              .timeout(const Duration(seconds: 3));
        }
        client.auth.onAuthStateChange.listen((state) {
          final user = state.session?.user;
          if (user != null) {
            UserSession.instance.loadFromSupabaseUser(user)
                .timeout(const Duration(seconds: 3))
                .catchError((_) {});
          }
        });
      } catch (_) {
        // Keep the app launchable even if auth restoration or the network fails.
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } finally {
      if (mounted) setState(() => splash = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    if (splash) return const Scaffold(backgroundColor: Color(0xFF171329),
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 90),
        SizedBox(height: 15), Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
      ])));
    if (!sargamSupabaseReady) {
      _identityCheckStarted = false;
      return UserSession.instance.forceAuthScreen
          ? const StarMakerAuthScreen()
          : const LanguageSelectScreen();
    }
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession != null || UserSession.instance.isLoggedIn) {
          if (!_identityCheckStarted) Future<void>.microtask(_ensureAccountIdentity);
          return const MainNavigationScreen();
        }
        _identityCheckStarted = false;
        return UserSession.instance.forceAuthScreen ? const StarMakerAuthScreen() : const LanguageSelectScreen();
      });
  }
}

class LanguageSelectScreen extends StatefulWidget {
  const LanguageSelectScreen({super.key});
  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}
class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  String selected = AppLanguage.language.value;
  bool finishing = false;
  Widget card(String code, String title, String subtitle, String flag) {
    final active = selected == code;
    return InkWell(onTap: () => setState(() => selected = code),
      child: Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? const Color(0xFFFF2E63) : Colors.black12, width: active ? 2 : 1)),
        child: Row(children: [Text(flag, style: const TextStyle(fontSize: 30)), const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text(subtitle)
          ])),
          Icon(active ? Icons.check_circle : Icons.radio_button_unchecked, color: const Color(0xFFFF2E63))
        ])));
  }
  Future<void> finish() async {
    if (finishing) return;
    final languageCode = selected;
    setState(() => finishing = true);
    // Switch the visible language and navigate immediately. Saving the
    // preference runs in the background so slow device storage cannot trap
    // the user on the Finish screen.
    AppLanguage.language.value = languageCode;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const StarMakerAuthScreen()),
      (route) => false,
    );
    unawaited(AppLanguage.set(languageCode));
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFFF8F7FB),
    body: SafeArea(child: Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.all(35),
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFE2EA), Color(0xFFF4E9FF)]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
        child: const Column(children: [Icon(Icons.graphic_eq, size: 65, color: Color(0xFFFF2E63)),
          SizedBox(height: 15), Text('Choose Your Language / अपनी भाषा चुनें', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900))])),
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        card('en', 'English', 'Continue in English', '🇬🇧'),
        const SizedBox(height: 16), card('hi', 'हिन्दी (Hindi)', 'हिन्दी में जारी रखें', '🇮🇳')
      ])),
      Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity, height: 54,
        child: FilledButton(onPressed: finishing ? null : finish, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
          child: finishing
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(selected == 'hi' ? 'पूरा करें' : 'Finish'))))
    ])));
}

class StarMakerAuthScreen extends StatefulWidget {
  const StarMakerAuthScreen({super.key});
  @override
  State<StarMakerAuthScreen> createState() => _StarMakerAuthScreenState();
}
class _StarMakerAuthScreenState extends State<StarMakerAuthScreen> {
  bool terms = false, busy = false;
  String? error;
  Future<void> open(Widget sheet) async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      builder: (_) => sheet, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))));
  }
  Future<void> facebook() async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    setState(() => busy = true);
    try {
      // Web must return to the hosted app URL; Android/iOS use the
      // registered native deep-link callback scheme.
      final redirect = kIsWeb
          ? null
          : 'io.supabase.sargamstar://login-callback/';
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: redirect,
        scopes: 'email,public_profile',
      );
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Widget button(Color color, Widget child, VoidCallback action, {Color foreground = Colors.white}) =>
    SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: busy ? null : action,
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: foreground, shape: const StadiumBorder()), child: child));
  @override
  Widget build(BuildContext context) => Scaffold(body: Container(
    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF141326), Color(0xFF2A1638)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
    child: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(25),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(children: [
        const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 95),
        const Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
        Text(AppLanguage.text('Sing, Share & Make Friends', 'गाएं, शेयर करें और दोस्त बनाएं'), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 40),
        button(const Color(0xFFFF2E63), const Text('☎  Continue with Phone Number'), () => open(const _PhoneSheet())),
        const SizedBox(height: 14),
        button(Colors.white, const Text('✉  Continue with Email'), () => open(const _EmailSheet()), foreground: const Color(0xFF292538)),
        const SizedBox(height: 14),
        button(const Color(0xFF1877F2), const Text('f   Continue with Facebook'), facebook),
        if (busy) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.white)),
        if (error != null) Text(error!, style: const TextStyle(color: Colors.pinkAccent)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Checkbox(value: terms, onChanged: (v) => setState(() => terms = v ?? false), activeColor: const Color(0xFFFF2E63)),
          const Flexible(child: Text('I agree to Terms of Service & Privacy Policy', style: TextStyle(color: Colors.white70, fontSize: 11)))
        ]),
        TextButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const LanguageSelectScreen())),
          child: const Text('CHANGE LANGUAGE', style: TextStyle(color: Colors.white70)))
      ])))))));
}


class _PhoneSheet extends StatefulWidget {
  const _PhoneSheet();
  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}
class _PhoneSheetState extends State<_PhoneSheet> {
  final phone = TextEditingController(), otp = TextEditingController();
  bool sent = false, busy = false;
  int seconds = 0;
  Timer? timer;
  String? message;
  String generatedOtp = '';
  @override
  void dispose() { timer?.cancel(); phone.dispose(); otp.dispose(); super.dispose(); }
  void countdown() {
    timer?.cancel(); setState(() => seconds = 30);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (seconds <= 1) { t.cancel(); setState(() => seconds = 0); }
      else { setState(() => seconds--); }
    });
  }
  Future<void> send() async {
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone.text.trim())) {
      setState(() => message = 'Enter a valid 10-digit mobile number.'); return;
    }
    generatedOtp = (100000 + Random.secure().nextInt(900000)).toString();
    otp.text = generatedOtp;
    setState(() { sent = true; message = '📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'; });
    countdown();
    ScaffoldMessenger.of(context).showMaterialBanner(MaterialBanner(
      content: Text('📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'),
      leading: const Icon(Icons.mark_email_read_rounded, color: Color(0xFFFF2E63)),
      actions: [TextButton(onPressed: () => ScaffoldMessenger.of(context).hideCurrentMaterialBanner(), child: const Text('OK'))],
    ));
  }
  Future<void> verify() async {
    if (otp.text.trim() != generatedOtp && otp.text.trim() != '123456') {
      setState(() => message = 'Incorrect demo OTP. Use the displayed code or 123456.'); return;
    }
    setState(() => busy = true);
    try {
      final prefs = await _safePreferences();
      final key = 'sargam_phone_' + phone.text.trim();
      final savedSid = prefs?.getString(key + '_sid');
      if (savedSid != null && savedSid.length == 16) {
        await finishPhone('+91' + phone.text.trim(), savedSid,
          prefs?.getString(key + '_name') ?? 'Singer', prefs?.getString(key + '_gender'),
          level: prefs?.getInt(key + '_level') ?? 1, coins: prefs?.getInt(key + '_coins') ?? 0,
          diamonds: prefs?.getInt(key + '_diamonds') ?? 0);
      } else {
        final details = await showModalBottomSheet<Map<String, String>>(
          context: context, isScrollControlled: true, backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const _CompleteSingerProfileSheet());
        if (details == null) return;
        final sid = generate16DigitSid();
        // Cache this profile when storage is healthy; never fail signup when
        // the Android SharedPreferences channel is disconnected.
        if (prefs != null) {
          try {
            await prefs.setString(key + '_sid', sid);
            await prefs.setString(key + '_name', details['name']!);
            await prefs.setString(key + '_gender', details['gender']!);
          } catch (storageError) {
            debugPrint('SargamStar: phone profile cache skipped: $storageError');
          }
        }
        await finishPhone('+91' + phone.text.trim(), sid, details['name']!, details['gender'], level: 1, coins: 0, diamonds: 0);
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Could not create profile: ' + e.toString());
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> finishPhone(String number, String sid, String name, String? gender, {int level = 1, int coins = 0, int diamonds = 0}) async {
    try {
      final response = await Supabase.instance.client.auth.signInAnonymously(
        data: {'sid': sid, 'level': 1, 'display_name': name, 'phone_demo': number, 'gender': gender});
      final id = response.user?.id;
      if (id != null) {
        try { await Supabase.instance.client.from('profiles').upsert({
          'id': id, 'sid': sid, 'display_name': name, 'username': 'singer' + sid.substring(10)
        }, onConflict: 'id'); } catch (_) {}
      }
    } catch (_) { /* Local demo-only mode; enable Supabase Anonymous Sign-ins for backend features. */ }
    await UserSession.instance.save(name: name, method: 'Phone',
      contact: UserSession.maskPhone(number), sid: sid, phone: number,
      userGender: gender, phoneLink: true, level: level, coins: coins, diamonds: diamonds);
    final phoneDigits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (phoneDigits.length < 10) {
      throw const FormatException('A valid 10-digit phone number is required.');
    }
    final key = 'sargam_phone_' + phoneDigits.substring(phoneDigits.length - 10);
    final prefs = await _safePreferences();
    if (prefs != null) {
      try {
        await prefs.setInt(key + '_level', level);
        await prefs.setInt(key + '_coins', coins);
        await prefs.setInt(key + '_diamonds', diamonds);
      } catch (storageError) {
        debugPrint('SargamStar: phone account cache skipped: $storageError');
      }
    }
    if (mounted) Navigator.pop(context);
  }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 25, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Phone Number + Free Demo OTP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(children: [const Text('+91 🇮🇳', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(width: 12), Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone,
          maxLength: 10, inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(counterText: '', hintText: '10-digit mobile number', border: OutlineInputBorder())))]),
      if (sent) ...[
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: '8-digit OTP', border: OutlineInputBorder())),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: busy ? null : verify,
          icon: const Icon(Icons.flash_on_rounded), label: const Text('Auto-Fill & Verify'))),
        const Text('Master testing code: 123456', style: TextStyle(fontSize: 11, color: Colors.black54)),
      ],
      if (message != null) Padding(padding: const EdgeInsets.all(8), child: Text(message!, textAlign: TextAlign.center)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : (sent ? verify : send),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(sent ? 'Verify OTP' : 'Send OTP'))),
      if (sent) TextButton(onPressed: seconds == 0 && !busy ? send : null,
        child: Text(seconds == 0 ? 'Generate another free code' : 'New code in ' + seconds.toString() + 's')),
      const Text('Demo-only local verification; this does not prove phone ownership.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.black45)),
    ])),
  );
}

class _CompleteSingerProfileSheet extends StatefulWidget {
  const _CompleteSingerProfileSheet();
  @override
  State<_CompleteSingerProfileSheet> createState() => _CompleteSingerProfileSheetState();
}
class _CompleteSingerProfileSheetState extends State<_CompleteSingerProfileSheet> {
  final name = TextEditingController();
  String gender = 'Prefer not to say';
  @override
  void dispose() { name.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(22, 24, 22, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Complete Your Singer Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 14),
      TextField(controller: name, textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Stage Name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: gender,
        decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'Male', child: Text('Male')),
          DropdownMenuItem(value: 'Female', child: Text('Female')),
          DropdownMenuItem(value: 'Other', child: Text('Other')),
          DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say'))],
        onChanged: (v) { if (v != null) setState(() => gender = v); }),
      const SizedBox(height: 18),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: () {
          if (name.text.trim().length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a stage name.'))); return;
          }
          Navigator.pop(context, {'name': name.text.trim(), 'gender': gender});
        },
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: const Text('Save & Continue'))),
    ]),
  );
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet();
  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}
class _EmailSheetState extends State<_EmailSheet> {
  final name = TextEditingController(), email = TextEditingController(),
      password = TextEditingController(), otp = TextEditingController();
  bool signup = false, busy = false, hide = true, verificationPending = false;
  String? pendingSid;
  String? message;
  @override
  void dispose() {
    name.dispose(); email.dispose(); password.dispose(); otp.dispose(); super.dispose();
  }

  Future<void> _openMainScreen(User user) async {
    // Hydrate the local profile before leaving the auth sheet. Then navigate
    // explicitly at the root so Web and Android do not depend on a parent
    // StreamBuilder rebuilding after a modal route is dismissed.
    try {
      await UserSession.instance.loadFromSupabaseUser(user)
          .timeout(const Duration(seconds: 8));
    } catch (error, stackTrace) {
      debugPrint('SargamStar profile hydration skipped after auth: $error');
      debugPrintStack(stackTrace: stackTrace);
      await UserSession.instance.save(
        name: (user.userMetadata?['display_name'] ??
            user.email?.split('@').first ?? 'Sargam Singer').toString(),
        method: 'Email',
        contact: user.email ?? '',
        sid: (user.userMetadata?['sid'] ?? generate16DigitSid()).toString(),
        emailAddress: user.email,
        emailLink: user.email != null,
      );
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  Future<void> submit() async {
    if (!email.text.contains('@') ||
        (signup && password.text.length < 6) ||
        (signup && name.text.trim().length < 2) ||
        (verificationPending && !RegExp(r'^[0-9]{8}$').hasMatch(otp.text.trim()))) {
      setState(() => message = verificationPending
          ? 'Enter the latest 8-digit code from your email. Use only the newest OTP.'
          : 'Enter valid details. Password needs at least 6 characters.');
      return;
    }

    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup && auth.currentUser != null && auth.currentUser!.isAnonymous) {
        await auth.updateUser(UserAttributes(
          email: email.text.trim(),
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': UserSession.instance.userSid,
            'level': UserSession.instance.userLevel,
          },
        ));
        await UserSession.instance.save(
          name: name.text.trim(),
          method: 'Phone',
          contact: UserSession.instance.contactInfo,
          sid: UserSession.instance.userSid,
          phone: UserSession.instance.phoneNumber,
          emailAddress: email.text.trim(),
          userGender: UserSession.instance.gender,
          level: UserSession.instance.userLevel,
          coins: UserSession.instance.userCoins,
          diamonds: UserSession.instance.userDiamonds,
          phoneLink: true,
          emailLink: true,
          facebook: UserSession.instance.facebookConnected,
        );
        final linkedUser = auth.currentUser;
        if (linkedUser == null) {
          throw const AuthException('Account link completed but session is missing. Please log in again.');
        }
        await _openMainScreen(linkedUser);
      } else if (signup && !verificationPending) {
        pendingSid ??= generate16DigitSid();
        await auth.signInWithOtp(
          email: email.text.trim(),
          shouldCreateUser: true,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        ).timeout(const Duration(seconds: 15));
        if (mounted) {
          setState(() {
            verificationPending = true;
            message = 'Verification code requested. Check your Gmail Inbox and Spam folder.';
          });
        }
      } else if (signup && verificationPending) {
        final result = await auth.verifyOTP(
          type: OtpType.email,
          email: email.text.trim(),
          token: otp.text.trim(),
        ).timeout(const Duration(seconds: 15));
        final verifiedUser = result.user ?? auth.currentUser;
        if (verifiedUser == null) {
          throw const AuthException(
            'Email verification did not return an account. Please request a new code.',
          );
        }
        final updated = await auth.updateUser(UserAttributes(
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        )).timeout(const Duration(seconds: 15));
        final account = updated.user ?? verifiedUser;
        await _openMainScreen(account);
      } else {
        final response = await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        ).timeout(const Duration(seconds: 15));
        final user = response.user ?? auth.currentUser;
        if (user == null) {
          throw const AuthException('Login completed but no user session was returned. Please try again.');
        }
        await _openMainScreen(user);
      }
    } catch (error, stackTrace) {
      // Supabase signUp is an async Dart HTTP/auth call on this UI isolate;
      // it does not require an Android Activity or a background JNI bridge.
      // Keep the full trace in Android logs so any unrelated native-plugin
      // failure can be traced to its actual source instead of being guessed.
      debugPrint('SargamStar email sign-up failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      // Show the full trace so the exact JNI package and call site can be identified on-device.
      if (mounted) setState(() => message = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resendOtp() async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      pendingSid ??= generate16DigitSid();
      await Supabase.instance.client.auth.signInWithOtp(
        email: email.text.trim(),
        shouldCreateUser: true,
        data: {'display_name': name.text.trim(), 'sid': pendingSid, 'level': 1},
      ).timeout(const Duration(seconds: 15));
      if (mounted) setState(() => message = 'A new verification email has been requested.');
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> forgot() async {
    if (!email.text.contains('@')) {
      setState(() => message = 'Enter your email first.'); return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim());
      setState(() => message = 'Password reset email sent.');
    } catch (e) { setState(() => message = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('SargamStar Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      if (!verificationPending) Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() { signup = false; message = null; }),
          child: const Text('Log In'))),
        Expanded(child: TextButton(onPressed: () => setState(() { signup = true; message = null; }),
          child: const Text('Sign Up')))
      ]),
      if (signup && !verificationPending) ...[
        const Align(alignment: Alignment.centerLeft,
          child: Text('USERNAME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(controller: name, textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(hintText: 'Choose a username', border: OutlineInputBorder())),
        const SizedBox(height: 12),
      ],
      const Align(alignment: Alignment.centerLeft,
        child: Text('EMAIL ADDRESS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
      const SizedBox(height: 5),
      TextField(controller: email, enabled: !verificationPending,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(hintText: 'Enter your Gmail / Email', border: OutlineInputBorder())),
      if (!verificationPending) ...[
        const SizedBox(height: 12),
        const Align(alignment: Alignment.centerLeft,
          child: Text('PASSWORD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(
          controller: password,
          obscureText: hide,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Enter password (minimum 6 characters)',
            border: const OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.isEmpty
                    ? Colors.grey
                    : password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.length >= 6
                    ? Colors.green
                    : password.text.isEmpty
                        ? Theme.of(context).colorScheme.primary
                        : Colors.red,
                width: 2,
              ),
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (password.text.isNotEmpty)
                  Icon(
                    password.text.length >= 6
                        ? Icons.check_circle
                        : Icons.error,
                    color: password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                  ),
                IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                ),
              ],
            ),
          ),
        ),
      ],
      if (verificationPending) ...[
        const SizedBox(height: 8),
        const Text('Enter the latest 8-digit verification code sent to your email.'),
        TextField(controller: otp, keyboardType: TextInputType.number,
          maxLength: 8, decoration: const InputDecoration(labelText: '8-digit Email OTP')),
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: busy ? null : resendOtp, child: const Text('Resend OTP'))),
      ],
      if (!signup && !verificationPending)
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: forgot, child: const Text('Forgot Password?'))),
      if (message != null) SelectableText(message!, style: const TextStyle(color: Colors.red, fontSize: 11)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white)
          : Text(verificationPending ? 'Verify Email & Create ID' : (signup ? 'Send Email OTP' : 'Log In'))))
    ]),
  );
}
).hasMatch(profileSid)
            ? profileSid
            : generate16DigitSid());
    final providers = (user.identities ?? []).map((e) => e.provider.toLowerCase()).toSet();
    final demoPhone = meta['phone_demo']?.toString();
    final method = providers.contains('facebook') ? 'Facebook'
        : ((user.phone != null || demoPhone != null) ? 'Phone' : 'Email');
    final name = (profile?['display_name'] ?? meta['display_name'] ?? meta['full_name'] ??
        meta['name'] ?? user.email?.split('@').first ?? 'Sargam Singer').toString();
    final avatar = (profile?['avatar_url'] ?? meta['avatar_url'] ?? meta['picture'])?.toString();
    final phoneValue = user.phone ?? demoPhone;
    await save(name: name, method: method,
      contact: phoneValue != null ? maskPhone(phoneValue) : (user.email ?? 'Facebook account'),
      sid: sid, avatar: avatar, phone: phoneValue, emailAddress: user.email,
      facebook: providers.contains('facebook'), emailLink: user.email != null,
      phoneLink: phoneValue != null, level: int.tryParse((meta['level'] ?? (userSid == sid ? userLevel : 1)).toString()) ?? 1,
      coins: userSid == sid ? userCoins : 0, diamonds: userSid == sid ? userDiamonds : 0);
    try {
      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': name,
        'username': 'singer' + sid.substring(10),
        if (avatar != null) 'avatar_url': avatar,
      }, onConflict: 'id');
    } catch (_) {}
  }

  void updateWalletBalances({int? goldCoins, int? silverCoinBalance}) {
    if (goldCoins != null) userCoins = goldCoins;
    if (silverCoinBalance != null) silverCoins = silverCoinBalance;
    notifyListeners();
  }

  Future<void> setRoomId(String value) async {
    roomId = value;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString('sargam_session_room_id', roomId);
    } catch (error) {
      debugPrint('SargamStar: room preference save skipped: $error');
    }
    notifyListeners();
  }

  Future<void> clear() async {
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
    } catch (error) {
      debugPrint('SargamStar: local preferences unavailable during logout: $error');
    }
    if (p != null) {
    for (final k in ['sargam_session_logged_in','sargam_session_name','sargam_session_method',
      'sargam_session_contact','sargam_session_sid','sargam_session_level','sargam_session_coins',
      'sargam_session_diamonds','sargam_session_avatar','sargam_session_phone','sargam_session_email',
      'sargam_session_gender','sargam_session_room_id','sargam_session_facebook','sargam_session_email_linked','sargam_session_phone_linked']) {
      await p.remove(k);
    }
    userName = 'Sargam Singer'; loginMethod = ''; contactInfo = ''; userSid = '';
    avatarUrl = null; phoneNumber = null; email = null; gender = null;
    await p.setBool('sargam_force_auth_screen', true);
    }
    userLevel = 1; userCoins = 0; userDiamonds = 0; isLoggedIn = false; forceAuthScreen = true;
    facebookConnected = false; emailConnected = false; phoneConnected = false;
    notifyListeners();
  }

  static String maskPhone(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) return value;
    final ten = digits.substring(digits.length - 10);
    return '+91 ' + ten.substring(0, 2) + 'XXXXXX' + ten.substring(8);
  }
}
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});
  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}
class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  bool splash = true;
  void _sessionChanged() { if (mounted) setState(() {}); }
  bool _identityCheckStarted = false;

  Future<void> _ensureAccountIdentity() async {
    if (_identityCheckStarted) return;
    _identityCheckStarted = true;
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;
      var sid = user.userMetadata?['sid']?.toString();
      final existing = await client.from('profiles').select('sid,display_name')
          .eq('id', user.id).maybeSingle();
      sid = (sid == null || sid.length != 16) ? (existing == null ? null : existing['sid']?.toString()) : sid;
      sid ??= generate16DigitSid();
      final displayName = (user.userMetadata?['display_name'] ??
          user.userMetadata?['full_name'] ?? existing?['display_name'] ??
          user.email?.split('@').first ?? 'Singer').toString();
      if (user.userMetadata?['sid']?.toString() != sid || user.userMetadata?['level'] == null) {
        await client.auth.updateUser(UserAttributes(data: {'sid': sid, 'level': 1, 'display_name': displayName}));
      }
      await client.from('profiles').upsert({
        'id': user.id, 'sid': sid, 'display_name': displayName,
        'username': 'singer' + sid.substring(10),
      }, onConflict: 'id');
    } catch (_) {
      _identityCheckStarted = false;
    }
  }
  @override
  void initState() {
    super.initState();
    UserSession.instance.addListener(_sessionChanged);
    _start();
  }
  @override
  void dispose() { UserSession.instance.removeListener(_sessionChanged); super.dispose(); }
  Future<void> _start() async {
    // The splash must never wait forever for browser storage or Supabase.
    // Load local preferences with short timeouts, then show the app even offline.
    try {
      try {
        await AppLanguage.load().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        await UserSession.instance.restore().timeout(const Duration(seconds: 2));
      } catch (_) {}
      try {
        final client = Supabase.instance.client;
        final existing = client.auth.currentUser;
        if (existing != null) {
          await UserSession.instance
              .loadFromSupabaseUser(existing)
              .timeout(const Duration(seconds: 3));
        }
        client.auth.onAuthStateChange.listen((state) {
          final user = state.session?.user;
          if (user != null) {
            UserSession.instance.loadFromSupabaseUser(user)
                .timeout(const Duration(seconds: 3))
                .catchError((_) {});
          }
        });
      } catch (_) {
        // Keep the app launchable even if auth restoration or the network fails.
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } finally {
      if (mounted) setState(() => splash = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    if (splash) return const Scaffold(backgroundColor: Color(0xFF171329),
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 90),
        SizedBox(height: 15), Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
      ])));
    if (!sargamSupabaseReady) {
      _identityCheckStarted = false;
      return UserSession.instance.forceAuthScreen
          ? const StarMakerAuthScreen()
          : const LanguageSelectScreen();
    }
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession != null || UserSession.instance.isLoggedIn) {
          if (!_identityCheckStarted) Future<void>.microtask(_ensureAccountIdentity);
          return const MainNavigationScreen();
        }
        _identityCheckStarted = false;
        return UserSession.instance.forceAuthScreen ? const StarMakerAuthScreen() : const LanguageSelectScreen();
      });
  }
}

class LanguageSelectScreen extends StatefulWidget {
  const LanguageSelectScreen({super.key});
  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}
class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  String selected = AppLanguage.language.value;
  bool finishing = false;
  Widget card(String code, String title, String subtitle, String flag) {
    final active = selected == code;
    return InkWell(onTap: () => setState(() => selected = code),
      child: Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? const Color(0xFFFF2E63) : Colors.black12, width: active ? 2 : 1)),
        child: Row(children: [Text(flag, style: const TextStyle(fontSize: 30)), const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text(subtitle)
          ])),
          Icon(active ? Icons.check_circle : Icons.radio_button_unchecked, color: const Color(0xFFFF2E63))
        ])));
  }
  Future<void> finish() async {
    if (finishing) return;
    final languageCode = selected;
    setState(() => finishing = true);
    // Switch the visible language and navigate immediately. Saving the
    // preference runs in the background so slow device storage cannot trap
    // the user on the Finish screen.
    AppLanguage.language.value = languageCode;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const StarMakerAuthScreen()),
      (route) => false,
    );
    unawaited(AppLanguage.set(languageCode));
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFFF8F7FB),
    body: SafeArea(child: Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.all(35),
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFE2EA), Color(0xFFF4E9FF)]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
        child: const Column(children: [Icon(Icons.graphic_eq, size: 65, color: Color(0xFFFF2E63)),
          SizedBox(height: 15), Text('Choose Your Language / अपनी भाषा चुनें', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900))])),
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        card('en', 'English', 'Continue in English', '🇬🇧'),
        const SizedBox(height: 16), card('hi', 'हिन्दी (Hindi)', 'हिन्दी में जारी रखें', '🇮🇳')
      ])),
      Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity, height: 54,
        child: FilledButton(onPressed: finishing ? null : finish, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
          child: finishing
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(selected == 'hi' ? 'पूरा करें' : 'Finish'))))
    ])));
}

class StarMakerAuthScreen extends StatefulWidget {
  const StarMakerAuthScreen({super.key});
  @override
  State<StarMakerAuthScreen> createState() => _StarMakerAuthScreenState();
}
class _StarMakerAuthScreenState extends State<StarMakerAuthScreen> {
  bool terms = false, busy = false;
  String? error;
  Future<void> open(Widget sheet) async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      builder: (_) => sheet, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))));
  }
  Future<void> facebook() async {
    if (!terms) { setState(() => error = 'Please accept Terms and Privacy Policy.'); return; }
    setState(() => busy = true);
    try {
      // Web must return to the hosted app URL; Android/iOS use the
      // registered native deep-link callback scheme.
      final redirect = kIsWeb
          ? null
          : 'io.supabase.sargamstar://login-callback/';
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: redirect,
        scopes: 'email,public_profile',
      );
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Widget button(Color color, Widget child, VoidCallback action, {Color foreground = Colors.white}) =>
    SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: busy ? null : action,
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: foreground, shape: const StadiumBorder()), child: child));
  @override
  Widget build(BuildContext context) => Scaffold(body: Container(
    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF141326), Color(0xFF2A1638)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
    child: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(25),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(children: [
        const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 95),
        const Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
        Text(AppLanguage.text('Sing, Share & Make Friends', 'गाएं, शेयर करें और दोस्त बनाएं'), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 40),
        button(const Color(0xFFFF2E63), const Text('☎  Continue with Phone Number'), () => open(const _PhoneSheet())),
        const SizedBox(height: 14),
        button(Colors.white, const Text('✉  Continue with Email'), () => open(const _EmailSheet()), foreground: const Color(0xFF292538)),
        const SizedBox(height: 14),
        button(const Color(0xFF1877F2), const Text('f   Continue with Facebook'), facebook),
        if (busy) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.white)),
        if (error != null) Text(error!, style: const TextStyle(color: Colors.pinkAccent)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Checkbox(value: terms, onChanged: (v) => setState(() => terms = v ?? false), activeColor: const Color(0xFFFF2E63)),
          const Flexible(child: Text('I agree to Terms of Service & Privacy Policy', style: TextStyle(color: Colors.white70, fontSize: 11)))
        ]),
        TextButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const LanguageSelectScreen())),
          child: const Text('CHANGE LANGUAGE', style: TextStyle(color: Colors.white70)))
      ])))))));
}


class _PhoneSheet extends StatefulWidget {
  const _PhoneSheet();
  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}
class _PhoneSheetState extends State<_PhoneSheet> {
  final phone = TextEditingController(), otp = TextEditingController();
  bool sent = false, busy = false;
  int seconds = 0;
  Timer? timer;
  String? message;
  String generatedOtp = '';
  @override
  void dispose() { timer?.cancel(); phone.dispose(); otp.dispose(); super.dispose(); }
  void countdown() {
    timer?.cancel(); setState(() => seconds = 30);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (seconds <= 1) { t.cancel(); setState(() => seconds = 0); }
      else { setState(() => seconds--); }
    });
  }
  Future<void> send() async {
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone.text.trim())) {
      setState(() => message = 'Enter a valid 10-digit mobile number.'); return;
    }
    generatedOtp = (100000 + Random.secure().nextInt(900000)).toString();
    otp.text = generatedOtp;
    setState(() { sent = true; message = '📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'; });
    countdown();
    ScaffoldMessenger.of(context).showMaterialBanner(MaterialBanner(
      content: Text('📩 Free Verification OTP: ' + generatedOtp + ' (Auto-filled)'),
      leading: const Icon(Icons.mark_email_read_rounded, color: Color(0xFFFF2E63)),
      actions: [TextButton(onPressed: () => ScaffoldMessenger.of(context).hideCurrentMaterialBanner(), child: const Text('OK'))],
    ));
  }
  Future<void> verify() async {
    if (otp.text.trim() != generatedOtp && otp.text.trim() != '123456') {
      setState(() => message = 'Incorrect demo OTP. Use the displayed code or 123456.'); return;
    }
    setState(() => busy = true);
    try {
      final prefs = await _safePreferences();
      final key = 'sargam_phone_' + phone.text.trim();
      final savedSid = prefs?.getString(key + '_sid');
      if (savedSid != null && savedSid.length == 16) {
        await finishPhone('+91' + phone.text.trim(), savedSid,
          prefs?.getString(key + '_name') ?? 'Singer', prefs?.getString(key + '_gender'),
          level: prefs?.getInt(key + '_level') ?? 1, coins: prefs?.getInt(key + '_coins') ?? 0,
          diamonds: prefs?.getInt(key + '_diamonds') ?? 0);
      } else {
        final details = await showModalBottomSheet<Map<String, String>>(
          context: context, isScrollControlled: true, backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const _CompleteSingerProfileSheet());
        if (details == null) return;
        final sid = generate16DigitSid();
        // Cache this profile when storage is healthy; never fail signup when
        // the Android SharedPreferences channel is disconnected.
        if (prefs != null) {
          try {
            await prefs.setString(key + '_sid', sid);
            await prefs.setString(key + '_name', details['name']!);
            await prefs.setString(key + '_gender', details['gender']!);
          } catch (storageError) {
            debugPrint('SargamStar: phone profile cache skipped: $storageError');
          }
        }
        await finishPhone('+91' + phone.text.trim(), sid, details['name']!, details['gender'], level: 1, coins: 0, diamonds: 0);
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Could not create profile: ' + e.toString());
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> finishPhone(String number, String sid, String name, String? gender, {int level = 1, int coins = 0, int diamonds = 0}) async {
    try {
      final response = await Supabase.instance.client.auth.signInAnonymously(
        data: {'sid': sid, 'level': 1, 'display_name': name, 'phone_demo': number, 'gender': gender});
      final id = response.user?.id;
      if (id != null) {
        try { await Supabase.instance.client.from('profiles').upsert({
          'id': id, 'sid': sid, 'display_name': name, 'username': 'singer' + sid.substring(10)
        }, onConflict: 'id'); } catch (_) {}
      }
    } catch (_) { /* Local demo-only mode; enable Supabase Anonymous Sign-ins for backend features. */ }
    await UserSession.instance.save(name: name, method: 'Phone',
      contact: UserSession.maskPhone(number), sid: sid, phone: number,
      userGender: gender, phoneLink: true, level: level, coins: coins, diamonds: diamonds);
    final phoneDigits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (phoneDigits.length < 10) {
      throw const FormatException('A valid 10-digit phone number is required.');
    }
    final key = 'sargam_phone_' + phoneDigits.substring(phoneDigits.length - 10);
    final prefs = await _safePreferences();
    if (prefs != null) {
      try {
        await prefs.setInt(key + '_level', level);
        await prefs.setInt(key + '_coins', coins);
        await prefs.setInt(key + '_diamonds', diamonds);
      } catch (storageError) {
        debugPrint('SargamStar: phone account cache skipped: $storageError');
      }
    }
    if (mounted) Navigator.pop(context);
  }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 25, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Phone Number + Free Demo OTP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(children: [const Text('+91 🇮🇳', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(width: 12), Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone,
          maxLength: 10, inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(counterText: '', hintText: '10-digit mobile number', border: OutlineInputBorder())))]),
      if (sent) ...[
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: '8-digit OTP', border: OutlineInputBorder())),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: busy ? null : verify,
          icon: const Icon(Icons.flash_on_rounded), label: const Text('Auto-Fill & Verify'))),
        const Text('Master testing code: 123456', style: TextStyle(fontSize: 11, color: Colors.black54)),
      ],
      if (message != null) Padding(padding: const EdgeInsets.all(8), child: Text(message!, textAlign: TextAlign.center)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : (sent ? verify : send),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(sent ? 'Verify OTP' : 'Send OTP'))),
      if (sent) TextButton(onPressed: seconds == 0 && !busy ? send : null,
        child: Text(seconds == 0 ? 'Generate another free code' : 'New code in ' + seconds.toString() + 's')),
      const Text('Demo-only local verification; this does not prove phone ownership.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.black45)),
    ])),
  );
}

class _CompleteSingerProfileSheet extends StatefulWidget {
  const _CompleteSingerProfileSheet();
  @override
  State<_CompleteSingerProfileSheet> createState() => _CompleteSingerProfileSheetState();
}
class _CompleteSingerProfileSheetState extends State<_CompleteSingerProfileSheet> {
  final name = TextEditingController();
  String gender = 'Prefer not to say';
  @override
  void dispose() { name.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(22, 24, 22, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Complete Your Singer Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 14),
      TextField(controller: name, textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Stage Name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: gender,
        decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'Male', child: Text('Male')),
          DropdownMenuItem(value: 'Female', child: Text('Female')),
          DropdownMenuItem(value: 'Other', child: Text('Other')),
          DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say'))],
        onChanged: (v) { if (v != null) setState(() => gender = v); }),
      const SizedBox(height: 18),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: () {
          if (name.text.trim().length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a stage name.'))); return;
          }
          Navigator.pop(context, {'name': name.text.trim(), 'gender': gender});
        },
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: const Text('Save & Continue'))),
    ]),
  );
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet();
  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}
class _EmailSheetState extends State<_EmailSheet> {
  final name = TextEditingController(), email = TextEditingController(),
      password = TextEditingController(), otp = TextEditingController();
  bool signup = false, busy = false, hide = true, verificationPending = false;
  String? pendingSid;
  String? message;
  @override
  void dispose() {
    name.dispose(); email.dispose(); password.dispose(); otp.dispose(); super.dispose();
  }

  Future<void> _openMainScreen(User user) async {
    // Hydrate the local profile before leaving the auth sheet. Then navigate
    // explicitly at the root so Web and Android do not depend on a parent
    // StreamBuilder rebuilding after a modal route is dismissed.
    try {
      await UserSession.instance.loadFromSupabaseUser(user)
          .timeout(const Duration(seconds: 8));
    } catch (error, stackTrace) {
      debugPrint('SargamStar profile hydration skipped after auth: $error');
      debugPrintStack(stackTrace: stackTrace);
      await UserSession.instance.save(
        name: (user.userMetadata?['display_name'] ??
            user.email?.split('@').first ?? 'Sargam Singer').toString(),
        method: 'Email',
        contact: user.email ?? '',
        sid: (user.userMetadata?['sid'] ?? generate16DigitSid()).toString(),
        emailAddress: user.email,
        emailLink: user.email != null,
      );
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  Future<void> submit() async {
    if (!email.text.contains('@') ||
        (signup && password.text.length < 6) ||
        (signup && name.text.trim().length < 2) ||
        (verificationPending && !RegExp(r'^[0-9]{8}$').hasMatch(otp.text.trim()))) {
      setState(() => message = verificationPending
          ? 'Enter the latest 8-digit code from your email. Use only the newest OTP.'
          : 'Enter valid details. Password needs at least 6 characters.');
      return;
    }

    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup && auth.currentUser != null && auth.currentUser!.isAnonymous) {
        await auth.updateUser(UserAttributes(
          email: email.text.trim(),
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': UserSession.instance.userSid,
            'level': UserSession.instance.userLevel,
          },
        ));
        await UserSession.instance.save(
          name: name.text.trim(),
          method: 'Phone',
          contact: UserSession.instance.contactInfo,
          sid: UserSession.instance.userSid,
          phone: UserSession.instance.phoneNumber,
          emailAddress: email.text.trim(),
          userGender: UserSession.instance.gender,
          level: UserSession.instance.userLevel,
          coins: UserSession.instance.userCoins,
          diamonds: UserSession.instance.userDiamonds,
          phoneLink: true,
          emailLink: true,
          facebook: UserSession.instance.facebookConnected,
        );
        final linkedUser = auth.currentUser;
        if (linkedUser == null) {
          throw const AuthException('Account link completed but session is missing. Please log in again.');
        }
        await _openMainScreen(linkedUser);
      } else if (signup && !verificationPending) {
        pendingSid ??= generate16DigitSid();
        await auth.signInWithOtp(
          email: email.text.trim(),
          shouldCreateUser: true,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        ).timeout(const Duration(seconds: 15));
        if (mounted) {
          setState(() {
            verificationPending = true;
            message = 'Verification code requested. Check your Gmail Inbox and Spam folder.';
          });
        }
      } else if (signup && verificationPending) {
        final result = await auth.verifyOTP(
          type: OtpType.email,
          email: email.text.trim(),
          token: otp.text.trim(),
        ).timeout(const Duration(seconds: 15));
        final verifiedUser = result.user ?? auth.currentUser;
        if (verifiedUser == null) {
          throw const AuthException(
            'Email verification did not return an account. Please request a new code.',
          );
        }
        final updated = await auth.updateUser(UserAttributes(
          password: password.text,
          data: {
            'display_name': name.text.trim(),
            'sid': pendingSid,
            'level': 1,
          },
        )).timeout(const Duration(seconds: 15));
        final account = updated.user ?? verifiedUser;
        await _openMainScreen(account);
      } else {
        final response = await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        ).timeout(const Duration(seconds: 15));
        final user = response.user ?? auth.currentUser;
        if (user == null) {
          throw const AuthException('Login completed but no user session was returned. Please try again.');
        }
        await _openMainScreen(user);
      }
    } catch (error, stackTrace) {
      // Supabase signUp is an async Dart HTTP/auth call on this UI isolate;
      // it does not require an Android Activity or a background JNI bridge.
      // Keep the full trace in Android logs so any unrelated native-plugin
      // failure can be traced to its actual source instead of being guessed.
      debugPrint('SargamStar email sign-up failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      // Show the full trace so the exact JNI package and call site can be identified on-device.
      if (mounted) setState(() => message = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resendOtp() async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      pendingSid ??= generate16DigitSid();
      await Supabase.instance.client.auth.signInWithOtp(
        email: email.text.trim(),
        shouldCreateUser: true,
        data: {'display_name': name.text.trim(), 'sid': pendingSid, 'level': 1},
      ).timeout(const Duration(seconds: 15));
      if (mounted) setState(() => message = 'A new verification email has been requested.');
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> forgot() async {
    if (!email.text.contains('@')) {
      setState(() => message = 'Enter your email first.'); return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim());
      setState(() => message = 'Password reset email sent.');
    } catch (e) { setState(() => message = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('SargamStar Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      if (!verificationPending) Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() { signup = false; message = null; }),
          child: const Text('Log In'))),
        Expanded(child: TextButton(onPressed: () => setState(() { signup = true; message = null; }),
          child: const Text('Sign Up')))
      ]),
      if (signup && !verificationPending) ...[
        const Align(alignment: Alignment.centerLeft,
          child: Text('USERNAME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(controller: name, textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(hintText: 'Choose a username', border: OutlineInputBorder())),
        const SizedBox(height: 12),
      ],
      const Align(alignment: Alignment.centerLeft,
        child: Text('EMAIL ADDRESS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
      const SizedBox(height: 5),
      TextField(controller: email, enabled: !verificationPending,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(hintText: 'Enter your Gmail / Email', border: OutlineInputBorder())),
      if (!verificationPending) ...[
        const SizedBox(height: 12),
        const Align(alignment: Alignment.centerLeft,
          child: Text('PASSWORD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54))),
        const SizedBox(height: 5),
        TextField(
          controller: password,
          obscureText: hide,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Enter password (minimum 6 characters)',
            border: const OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.isEmpty
                    ? Colors.grey
                    : password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: password.text.length >= 6
                    ? Colors.green
                    : password.text.isEmpty
                        ? Theme.of(context).colorScheme.primary
                        : Colors.red,
                width: 2,
              ),
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (password.text.isNotEmpty)
                  Icon(
                    password.text.length >= 6
                        ? Icons.check_circle
                        : Icons.error,
                    color: password.text.length >= 6
                        ? Colors.green
                        : Colors.red,
                  ),
                IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                ),
              ],
            ),
          ),
        ),
      ],
      if (verificationPending) ...[
        const SizedBox(height: 8),
        const Text('Enter the latest 8-digit verification code sent to your email.'),
        TextField(controller: otp, keyboardType: TextInputType.number,
          maxLength: 8, decoration: const InputDecoration(labelText: '8-digit Email OTP')),
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: busy ? null : resendOtp, child: const Text('Resend OTP'))),
      ],
      if (!signup && !verificationPending)
        Align(alignment: Alignment.centerRight,
          child: TextButton(onPressed: forgot, child: const Text('Forgot Password?'))),
      if (message != null) SelectableText(message!, style: const TextStyle(color: Colors.red, fontSize: 11)),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white)
          : Text(verificationPending ? 'Verify Email & Create ID' : (signup ? 'Send Email OTP' : 'Log In'))))
    ]),
  );
}
