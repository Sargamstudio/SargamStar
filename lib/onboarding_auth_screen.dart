import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart';

class AppLanguage {
  AppLanguage._();
  static final ValueNotifier<String> language = ValueNotifier<String>('en');
  static bool get isHindi => language.value == 'hi';
  static String text(String en, String hi) => isHindi ? hi : en;
  static Future<void> set(String code) async {
    language.value = code == 'hi' ? 'hi' : 'en';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sargamstar_app_language', language.value);
  }
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    language.value = prefs.getString('sargamstar_app_language') ?? 'en';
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
  String userName = 'Sargam Singer', loginMethod = '', contactInfo = '', userSid = '';
  String? avatarUrl, phoneNumber, email, gender;
  int userLevel = 1, userCoins = 0, userDiamonds = 0;
  bool isLoggedIn = false, facebookConnected = false, emailConnected = false, phoneConnected = false;

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    isLoggedIn = p.getBool('sargam_session_logged_in') ?? false;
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
    final p = await SharedPreferences.getInstance();
    await p.setBool('sargam_session_logged_in', true);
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
    notifyListeners();
  }

  Future<void> loadFromSupabaseUser(User user) async {
    final meta = user.userMetadata ?? <String, dynamic>{};
    Map<String, dynamic>? profile;
    try { profile = await Supabase.instance.client.from('profiles').select('sid,display_name,avatar_url').eq('id', user.id).maybeSingle(); } catch (_) {}
    var sid = (profile?['sid'] ?? meta['sid'] ?? '').toString();
    if (!RegExp(r'^[0-9]{16}
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});
  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}
class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  bool splash = true;
  bool _identityCheckStarted = false;
  void _sessionChanged() { if (mounted) setState(() {}); }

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
      sid = (sid == null || sid.length != 16) ? existing?['sid']?.toString() : sid;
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
  void dispose() {
    UserSession.instance.removeListener(_sessionChanged);
    super.dispose();
  }
  Future<void> _start() async {
    await AppLanguage.load();
    await UserSession.instance.restore();
    final existingUser = Supabase.instance.client.auth.currentUser;
    if (existingUser != null) await UserSession.instance.loadFromSupabaseUser(existingUser);
    Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      final authUser = state.session?.user;
      if (authUser != null) UserSession.instance.loadFromSupabaseUser(authUser);
    });
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) setState(() => splash = false);
  }
  @override
  Widget build(BuildContext context) {
    if (splash) return const Scaffold(backgroundColor: Color(0xFF171329),
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 90),
        SizedBox(height: 15), Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
      ])));
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession != null || UserSession.instance.isLoggedIn) {
          if (!_identityCheckStarted) Future<void>.microtask(_ensureAccountIdentity);
          return const MainNavigationScreen();
        }
        _identityCheckStarted = false;
        return const LanguageSelectScreen();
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
    await AppLanguage.set(selected);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const StarMakerAuthScreen()));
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
        child: FilledButton(onPressed: finish, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
          child: Text(selected == 'hi' ? 'पूरा करें' : 'Finish'))))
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
      await Supabase.instance.client.auth.signInWithOAuth(OAuthProvider.facebook,
        redirectTo: 'io.supabase.sargamstar://login-callback/', scopes: 'email,public_profile');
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
      ]))))));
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
    final random = Random.secure();
    generatedOtp = (100000 + random.nextInt(900000)).toString();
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
    final code = otp.text.trim();
    if (code != generatedOtp && code != '123456') {
      setState(() => message = 'Incorrect demo OTP. Use the displayed code or 123456.'); return;
    }
    setState(() => busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final number = '+91' + phone.text.trim();
      final key = 'sargam_phone_' + phone.text.trim();
      final oldSid = prefs.getString(key + '_sid');
      final oldName = prefs.getString(key + '_name');
      final oldGender = prefs.getString(key + '_gender');
      if (oldSid != null && RegExp(r'^[0-9]{16}$').hasMatch(oldSid)) {
        await finishPhone(number, oldSid, oldName ?? 'Singer', oldGender);
      } else {
        final details = await showModalBottomSheet<Map<String, String>>(
          context: context, isScrollControlled: true, backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const _CompleteSingerProfileSheet());
        if (details == null) return;
        final sid = generate16DigitSid();
        await prefs.setString(key + '_sid', sid);
        await prefs.setString(key + '_name', details['name']!);
        await prefs.setString(key + '_gender', details['gender']!);
        await finishPhone(number, sid, details['name']!, details['gender']);
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Could not create profile: ' + e.toString());
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> finishPhone(String number, String sid, String name, String? gender) async {
    try {
      final result = await Supabase.instance.client.auth.signInAnonymously(
        data: {'sid': sid, 'level': 1, 'display_name': name, 'phone_demo': number, 'gender': gender});
      final id = result.user?.id;
      if (id != null) {
        try { await Supabase.instance.client.from('profiles').upsert({
          'id': id, 'sid': sid, 'display_name': name, 'username': 'singer' + sid.substring(10)
        }, onConflict: 'id'); } catch (_) {}
      }
    } catch (_) {
      // Local demo session fallback. Enable Supabase Anonymous Sign-ins to persist server data.
    }
    await UserSession.instance.save(name: name, method: 'Phone',
      contact: UserSession.maskPhone(number), sid: sid, phone: number,
      userGender: gender, phoneLink: true);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 25, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Phone Number + Free Demo OTP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(children: [
        const Text('+91 🇮🇳', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(width: 12),
        Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(counterText: '', hintText: '10-digit mobile number', border: OutlineInputBorder())))
      ]),
      if (sent) ...[
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: '6-digit OTP', border: OutlineInputBorder())),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: busy ? null : verify, icon: const Icon(Icons.flash_on_rounded),
          label: const Text('Auto-Fill & Verify'))),
        const Text('Master testing code: 123456', style: TextStyle(fontSize: 11, color: Colors.black54)),
      ],
      if (message != null) Padding(padding: const EdgeInsets.all(8), child: Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9B4961)))),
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
        items: const [
          DropdownMenuItem(value: 'Male', child: Text('Male')),
          DropdownMenuItem(value: 'Female', child: Text('Female')),
          DropdownMenuItem(value: 'Other', child: Text('Other')),
          DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say')),
        ], onChanged: (v) { if (v != null) setState(() => gender = v); }),
      const SizedBox(height: 18),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: () {
          if (name.text.trim().length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a stage name.')));
            return;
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
  final name = TextEditingController(), email = TextEditingController(), password = TextEditingController();
  bool signup = false, busy = false, hide = true;
  String? message;
  @override
  void dispose() { name.dispose(); email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (!email.text.contains('@') || password.text.length < 6 || (signup && name.text.trim().length < 2)) {
      setState(() => message = 'Enter valid details. Password needs at least 6 characters.'); return;
    }
    setState(() => busy = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        final sid = generate16DigitSid();
        final result = await auth.signUp(email: email.text.trim(), password: password.text,
          data: {'display_name': name.text.trim(), 'sid': sid, 'level': 1});
        if (result.session != null) {
          final user = auth.currentUser;
          if (user != null) {
            await UserSession.instance.loadFromSupabaseUser(user);
            await Supabase.instance.client.from('profiles').upsert({
              'id': user.id, 'sid': sid, 'display_name': name.text.trim(), 'username': 'singer' + sid.substring(10)
            }, onConflict: 'id');
          }
          if (mounted) Navigator.pop(context);
        } else { setState(() => message = 'Verify your email, then log in.'); }
      } else {
        await auth.signInWithPassword(email: email.text.trim(), password: password.text);
        final user = auth.currentUser;
        if (user != null) await UserSession.instance.loadFromSupabaseUser(user);
        if (mounted) Navigator.pop(context);
      }
    } catch (e) { if (mounted) setState(() => message = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> forgot() async {
    if (!email.text.contains('@')) { setState(() => message = 'Enter your email first.'); return; }
    try { await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim()); setState(() => message = 'Password reset link sent.'); }
    catch (e) { setState(() => message = e.toString()); }
  }
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('SargamStar Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() => signup = false), child: const Text('Log In'))),
        Expanded(child: TextButton(onPressed: () => setState(() => signup = true), child: const Text('Sign Up'))
      ]),
      if (signup) TextField(controller: name, decoration: const InputDecoration(labelText: 'Username')),
      TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: password, obscureText: hide, decoration: InputDecoration(labelText: 'Password',
        suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility : Icons.visibility_off)))),
      if (!signup) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: forgot, child: const Text('Forgot Password?'))),
      if (message != null) Text(message!, style: const TextStyle(color: Colors.red)),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(signup ? 'Create Account' : 'Log In')))
    ]));
}
).hasMatch(sid)) sid = generate16DigitSid();
    final providers = (user.identities ?? <UserIdentity>[]).map((e) => e.provider.toLowerCase()).toSet();
    final demoPhone = meta['phone_demo']?.toString();
    final method = providers.contains('facebook') ? 'Facebook' : ((user.phone != null || demoPhone != null) ? 'Phone' : 'Email');
    final name = (profile?['display_name'] ?? meta['display_name'] ?? meta['full_name'] ??
      meta['name'] ?? user.email?.split('@').first ?? 'Sargam Singer').toString();
    final avatar = (profile?['avatar_url'] ?? meta['avatar_url'] ?? meta['picture'])?.toString();
    await save(name: name, method: method,
      contact: user.phone != null ? maskPhone(user.phone!) : (demoPhone != null ? maskPhone(demoPhone) : (user.email ?? 'Facebook account')),
      sid: sid, avatar: avatar, phone: user.phone ?? demoPhone, emailAddress: user.email,
      facebook: providers.contains('facebook'), emailLink: user.email != null, phoneLink: user.phone != null,
      level: int.tryParse((meta['level'] ?? 1).toString()) ?? 1);
    try { await Supabase.instance.client.from('profiles').upsert({
      'id': user.id, 'sid': sid, 'display_name': name, 'username': 'singer' + sid.substring(10),
      if (avatar != null) 'avatar_url': avatar,
    }, onConflict: 'id'); } catch (_) {}
  }

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['sargam_session_logged_in','sargam_session_name','sargam_session_method',
      'sargam_session_contact','sargam_session_sid','sargam_session_level','sargam_session_coins',
      'sargam_session_diamonds','sargam_session_avatar','sargam_session_phone','sargam_session_email',
      'sargam_session_gender','sargam_session_facebook','sargam_session_email_linked','sargam_session_phone_linked']) {
      await p.remove(k);
    }
    userName = 'Sargam Singer'; loginMethod = ''; contactInfo = ''; userSid = '';
    avatarUrl = null; phoneNumber = null; email = null; gender = null;
    userLevel = 1; userCoins = 0; userDiamonds = 0; isLoggedIn = false;
    facebookConnected = false; emailConnected = false; phoneConnected = false;
    notifyListeners();
  }

  static String maskPhone(String value) {
    final d = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length < 4) return value;
    final ten = d.substring(d.length - 10);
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
      sid = (sid == null || sid.length != 16) ? existing?['sid']?.toString() : sid;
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
    _start();
  }
  Future<void> _start() async {
    await AppLanguage.load();
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) setState(() => splash = false);
  }
  @override
  Widget build(BuildContext context) {
    if (splash) return const Scaffold(backgroundColor: Color(0xFF171329),
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFFFF2E63), size: 90),
        SizedBox(height: 15), Text('SargamStar', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
      ])));
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession != null) {
          if (!_identityCheckStarted) Future<void>.microtask(_ensureAccountIdentity);
          return const MainNavigationScreen();
        }
        _identityCheckStarted = false;
        return const LanguageSelectScreen();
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
    await AppLanguage.set(selected);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const StarMakerAuthScreen()));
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
        child: FilledButton(onPressed: finish, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
          child: Text(selected == 'hi' ? 'पूरा करें' : 'Finish'))))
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
      await Supabase.instance.client.auth.signInWithOAuth(OAuthProvider.facebook,
        redirectTo: 'io.supabase.sargamstar://login-callback/', scopes: 'email,public_profile');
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
      ]))))));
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
  @override
  void dispose() { timer?.cancel(); phone.dispose(); otp.dispose(); super.dispose(); }
  void countdown() {
    timer?.cancel(); setState(() => seconds = 30);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (seconds <= 1) { t.cancel(); setState(() => seconds = 0); } else { setState(() => seconds--); }
    });
  }
  Future<void> send() async {
    if (phone.text.trim().length != 10) { setState(() => message = 'Enter a valid 10-digit phone number.'); return; }
    setState(() => busy = true);
    try {
      await Supabase.instance.client.auth.signInWithOtp(phone: '+91' + phone.text.trim(), channel: OtpChannel.sms,
        shouldCreateUser: true);
      if (!mounted) return; setState(() { sent = true; message = 'OTP sent.'; }); countdown();
    } catch (e) { if (mounted) setState(() => message = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> verify() async {
    if (otp.text.trim().length != 6) { setState(() => message = 'Enter the 6-digit OTP.'); return; }
    setState(() => busy = true);
    try {
      await Supabase.instance.client.auth.verifyOTP(phone: '+91' + phone.text.trim(), token: otp.text.trim(), type: OtpType.sms);
      if (mounted) Navigator.pop(context);
    } catch (e) { if (mounted) setState(() => message = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(20, 25, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Phone Number + OTP', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(children: [const Text('+91 🇮🇳'), const SizedBox(width: 12), Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone,
        maxLength: 10, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(counterText: '', hintText: '10-digit phone', border: OutlineInputBorder())))]),
      if (sent) TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 6,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: '6-digit OTP')),
      if (message != null) Text(message!, style: const TextStyle(color: Colors.red)),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : (sent ? verify : send),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(sent ? 'Verify OTP' : 'Send OTP'))),
      if (sent) TextButton(onPressed: seconds == 0 && !busy ? send : null, child: Text(seconds == 0 ? 'Resend OTP' : 'Resend in ' + seconds.toString() + 's'))
    ]));
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet();
  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}
class _EmailSheetState extends State<_EmailSheet> {
  final name = TextEditingController(), email = TextEditingController(), password = TextEditingController();
  bool signup = false, busy = false, hide = true;
  String? message;
  @override
  void dispose() { name.dispose(); email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (!email.text.contains('@') || password.text.length < 6 || (signup && name.text.trim().length < 2)) {
      setState(() => message = 'Enter valid details. Password needs at least 6 characters.'); return;
    }
    setState(() => busy = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        final sid = generate16DigitSid();
        final result = await auth.signUp(email: email.text.trim(), password: password.text,
          data: {'display_name': name.text.trim(), 'sid': sid, 'level': 1});
        if (result.session != null) {
          final user = auth.currentUser;
          if (user != null) await Supabase.instance.client.from('profiles').upsert({
            'id': user.id, 'sid': sid, 'display_name': name.text.trim(), 'username': 'singer' + sid.substring(10)
          }, onConflict: 'id');
          if (mounted) Navigator.pop(context);
        } else { setState(() => message = 'Verify your email, then log in.'); }
      } else {
        await auth.signInWithPassword(email: email.text.trim(), password: password.text);
        if (mounted) Navigator.pop(context);
      }
    } catch (e) { if (mounted) setState(() => message = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> forgot() async {
    if (!email.text.contains('@')) { setState(() => message = 'Enter your email first.'); return; }
    try { await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim()); setState(() => message = 'Password reset link sent.'); }
    catch (e) { setState(() => message = e.toString()); }
  }
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 25),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('SargamStar Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Row(children: [
        Expanded(child: TextButton(onPressed: () => setState(() => signup = false), child: const Text('Log In'))),
        Expanded(child: TextButton(onPressed: () => setState(() => signup = true), child: const Text('Sign Up'))
      ]),
      if (signup) TextField(controller: name, decoration: const InputDecoration(labelText: 'Username')),
      TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: password, obscureText: hide, decoration: InputDecoration(labelText: 'Password',
        suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility : Icons.visibility_off)))),
      if (!signup) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: forgot, child: const Text('Forgot Password?'))),
      if (message != null) Text(message!, style: const TextStyle(color: Colors.red)),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E63)),
        child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(signup ? 'Create Account' : 'Log In')))
    ]));
}
