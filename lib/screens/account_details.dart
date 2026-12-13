import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../session.dart';
import '../widgets/common.dart';

/// Email and password, like the dashboard's Account details page.
class AccountDetailsScreen extends StatefulWidget {
  const AccountDetailsScreen({super.key});

  @override
  State<AccountDetailsScreen> createState() => _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends State<AccountDetailsScreen> {
  late final _email =
      TextEditingController(text: Session.instance.user?['email'] as String? ?? '');
  final _emailPw = TextEditingController();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _savingEmail = false;
  bool _savingPw = false;
  bool _show = false;

  @override
  void dispose() {
    for (final c in [_email, _emailPw, _current, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  bool get _emailChanged =>
      _email.text.trim().toLowerCase() !=
      ((Session.instance.user?['email'] as String?) ?? '').toLowerCase();

  Future<void> _saveEmail() async {
    FocusScope.of(context).unfocus();
    if (!_emailChanged) return _toast('That\'s already your email.');
    if (_emailPw.text.isEmpty) return _toast('Enter your current password to confirm.');
    setState(() => _savingEmail = true);
    try {
      Session.instance.update(await Api.instance.changeEmail(_email.text.trim(), _emailPw.text));
      _emailPw.clear();
      _toast('Email updated.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _savingEmail = false);
    }
  }

  Future<void> _savePassword() async {
    FocusScope.of(context).unfocus();
    if (_current.text.isEmpty) return _toast('Enter your current password.');
    if (_new.text.length < 8) return _toast('Use at least 8 characters for your new password.');
    if (_new.text != _confirm.text) return _toast('The new passwords don\'t match.');
    setState(() => _savingPw = true);
    try {
      await Api.instance.changePassword(_current.text, _new.text);
      for (final c in [_current, _new, _confirm]) {
        c.clear();
      }
      _toast('Password changed. Other devices have been signed out.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _savingPw = false);
    }
  }

  InputDecoration _field(String hint, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 14),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  Widget _pw(TextEditingController c, String label, {List<String>? hints}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(label),
          TextField(
            controller: c,
            obscureText: !_show,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: hints,
            decoration: _field(''),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.user ?? const {};
    return Scaffold(
      backgroundColor: Brand.bg,
      appBar: AppBar(title: const Text('Account details'), backgroundColor: Brand.bg),
      body: ListView(padding: EdgeInsets.fromLTRB(20, 4, 20, 32 + MediaQuery.of(context).padding.bottom), children: [
        AppCard(
          child: Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Brand.navy,
              child: Text(user['initials'] as String? ?? '',
                  style: const TextStyle(
                      color: Brand.mint, fontWeight: FontWeight.w700, fontSize: 18)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user['name'] as String? ?? '',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(user['email'] as String? ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: Brand.muted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Email address',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Used to sign in and for course emails.',
                style: TextStyle(color: Brand.muted, fontSize: 14)),
            const SizedBox(height: 10),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              decoration: _field('you@company.co.uk'),
            ),
            if (_emailChanged) ...[
              _label('Current password'),
              TextField(
                controller: _emailPw,
                obscureText: true,
                decoration: _field('To confirm it\'s you'),
              ),
              const SizedBox(height: 14),
              PrimaryButton('Save email', busy: _savingEmail, onPressed: _saveEmail),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(
                child: Text('Change password',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Brand.teal),
                onPressed: () => setState(() => _show = !_show),
                icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    size: 18),
                label: Text(_show ? 'Hide' : 'Show'),
              ),
            ]),
            _pw(_current, 'Current password', hints: const [AutofillHints.password]),
            _pw(_new, 'New password', hints: const [AutofillHints.newPassword]),
            _pw(_confirm, 'Confirm new password'),
            const SizedBox(height: 6),
            const Text('At least 8 characters. Other phones and computers will be signed out.',
                style: TextStyle(color: Brand.muted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 14),
            PrimaryButton('Change password', busy: _savingPw, onPressed: _savePassword),
          ]),
        ),
      ]),
    );
  }
}
