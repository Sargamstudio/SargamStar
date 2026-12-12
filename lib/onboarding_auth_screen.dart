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
