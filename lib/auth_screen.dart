import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (client.auth.currentSession != null) {
          return const MainNavigationScreen();
        }
        return const SargamAuthScreen();
      },
    );
  }
}

class SargamAuthScreen extends StatefulWidget {
  const SargamAuthScreen({super.key});

  @override
  State<SargamAuthScreen> createState() => _SargamAuthScreenState();
}

class _SargamAuthScreenState extends State<SargamAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _signup = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (_signup) {
        final result = await auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {'display_name': _name.text.trim()},
        );
        if (mounted && result.session == null) {
          setState(() {
            _message = 'Account ban gaya. Email verification ke baad sign in karein.';
            _error = false;
          });
        }
      } else {
        await auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() { _message = e.message; _error = true; });
    } catch (_) {
      if (mounted) setState(() {
        _message = 'Internet connection check karke dobara try karein.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() { _message = 'Pehle sahi email address likhein.'; _error = true; });
      return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);
      if (mounted) setState(() {
        _message = 'Password reset link email par bhej diya gaya hai.';
        _error = false;
      });
    } on AuthException catch (e) {
      if (mounted) setState(() { _message = e.message; _error = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    const pink = Color(0xFFFF4D7D);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFE5EE), Color(0xFFF8F7FF), Colors.white],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.mic, color: pink, size: 64),
                          const Text('SargamStar',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 8),
                          Text(_signup ? 'Create your singing account' : 'Sign in to start singing',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.black54)),
                          const SizedBox(height: 24),
                          if (_signup) ...[
                            TextFormField(
                              controller: _name,
                              decoration: const InputDecoration(
                                labelText: 'Display name',
                                prefixIcon: Icon(Icons.person_outline),
                                border: OutlineInputBorder()),
                              validator: (v) => v == null || v.trim().length < 2
                                  ? 'Name kam se kam 2 characters ka ho' : null,
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                              border: OutlineInputBorder()),
                            validator: (v) => v == null || !v.contains('@')
                                ? 'Sahi email address likhein' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            obscureText: _hidePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                                icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off)),
                            ),
                            validator: (v) => v == null || v.length < 6
                                ? 'Password kam se kam 6 characters ka ho' : null,
                          ),
                          if (!_signup)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _busy ? null : _forgotPassword,
                                child: const Text('Forgot password?')),
                            )
                          else
                            const SizedBox(height: 16),
                          if (_message != null) ...[
                            Text(_message!, style: TextStyle(
                              color: _error ? Colors.red : Colors.green)),
                            const SizedBox(height: 12),
                          ],
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: pink,
                              minimumSize: const Size.fromHeight(50)),
                            child: _busy
                                ? const SizedBox(width: 20, height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : Text(_signup ? 'Create account' : 'Sign in'),
                          ),
                          TextButton(
                            onPressed: _busy ? null : () => setState(() {
                              _signup = !_signup; _message = null;
                            }),
                            child: Text(_signup
                                ? 'Already registered? Sign in'
                                : 'New user? Create account')),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
