import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../courses_model.dart';
import '../session.dart';
import '../widgets/common.dart';
import 'web_page.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _saving = false;

  Future<void> _setReadAloud(bool on) async {
    setState(() => _saving = true);
    try {
      Session.instance.update(await Api.instance.setReadAloud(on));
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You can sign back in at any time. Your progress is saved.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign out',
                style: TextStyle(color: Brand.red, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (yes == true) {
      CoursesModel.instance.clear();
      await Session.instance.signOut();
    }
  }

  Widget _row(IconData icon, String label, {Widget? trailing, VoidCallback? onTap}) =>
      ListTile(
        minTileHeight: 56,
        leading: Icon(icon, color: Brand.teal),
        title: Text(label, style: const TextStyle(fontSize: 15)),
        trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: Brand.muted),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final user = Session.instance.user ?? const {};
        return SafeArea(
          bottom: false,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
            const Text('Account',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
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
            const SizedBox(height: 8),
            const SectionLabel('Account'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _row(Icons.key_outlined, 'Email and password',
                    onTap: () => WebPageScreen.open(
                        context, 'Account details', AppConfig.accountPath)),
                const Divider(height: 1, color: Brand.line),
                _row(Icons.receipt_long_outlined, 'Orders and invoices',
                    onTap: () =>
                        WebPageScreen.open(context, 'Orders', AppConfig.ordersPath)),
              ]),
            ),
            const SizedBox(height: 8),
            const SectionLabel('Preferences'),
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                secondary: const Icon(Icons.record_voice_over_outlined, color: Brand.teal),
                title: const Text('Read lessons aloud', style: TextStyle(fontSize: 15)),
                subtitle: const Text('Shows a Listen bar on lessons that have audio'),
                value: user['read_aloud'] == true,
                activeTrackColor: Brand.teal,
                onChanged: _saving ? null : _setReadAloud,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Brand.red,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Brand.border, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                onPressed: _signOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
          ]),
        );
      },
    );
  }
}
