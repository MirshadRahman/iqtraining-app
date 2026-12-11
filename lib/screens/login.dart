import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../config.dart';
import '../session.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.signIn(_email.text.trim(), _password.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String hint, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: Brand.muted),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Brand.border, width: 1.5)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Brand.border, width: 1.5)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Brand.teal, width: 2)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.bg,
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: EdgeInsets.fromLTRB(
                28, MediaQuery.of(context).padding.top + 40, 28, 48),
            decoration: const BoxDecoration(
              color: Brand.navy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Logo(size: 28),
              SizedBox(height: 24),
              Text('Welcome back',
                  style: TextStyle(
                      color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
              SizedBox(height: 8),
              Text('Sign in to carry on with your courses and get your certificates.',
                  style: TextStyle(color: Color(0xFFC9D2E6), fontSize: 16, height: 1.45)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Email', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: _field('you@company.co.uk', Icons.mail_outline_rounded),
                ),
                const SizedBox(height: 16),
                const Text('Password', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _password,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: _field('Your password', Icons.lock_outline_rounded,
                      suffix: IconButton(
                        tooltip: _hide ? 'Show password' : 'Hide password',
                        icon: Icon(_hide
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _hide = !_hide),
                      )),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => launchUrl(Uri.parse(AppConfig.forgotPasswordUrl),
                        mode: LaunchMode.externalApplication),
                    child: const Text('Forgot password?',
                        style: TextStyle(color: Brand.teal, fontWeight: FontWeight.w700)),
                  ),
                ),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: const Color(0xFFFBEAEA),
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(_error!,
                        style: const TextStyle(color: Brand.red, height: 1.4)),
                  ),
                  const SizedBox(height: 12),
                ],
                PrimaryButton('Sign in', busy: _busy, onPressed: _submit),
                const SizedBox(height: 20),
                const Text(
                  'Your account is created when you buy a course on iqtraining.co.uk.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Brand.muted, fontSize: 14, height: 1.5),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Text wordmark: "iQ Training®" with the Q in mint.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 24, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
            color: color, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: -.3),
        children: [
          const TextSpan(text: 'i'),
          const TextSpan(text: 'Q', style: TextStyle(color: Brand.mint)),
          const TextSpan(text: ' Training'),
          TextSpan(text: '®', style: TextStyle(fontSize: size * .38)),
        ],
      ),
      semanticsLabel: 'iQ Training',
    );
  }
}
