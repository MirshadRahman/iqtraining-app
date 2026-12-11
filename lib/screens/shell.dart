import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../config.dart';
import '../courses_model.dart';
import 'account.dart';
import 'certificates.dart';
import 'courses.dart';
import 'help.dart';
import 'home.dart';

/// Lets a tab switch to another tab ("See all" on Home).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.goTo, required super.child});
  final void Function(int tab) goTo;

  static ShellScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()!;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  static const home = 0, courses = 1, certificates = 2, help = 3, account = 4;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    CoursesModel.instance.load();
  }

  void _goTo(int tab) => setState(() {
        _tab = tab;
        _visited.add(tab);
      });

  /// Sleek light-weight line icons; the selected tab is teal.
  NavigationDestination _dest(
          IconData Function([PhosphorIconsStyle]) icon, String label) =>
      NavigationDestination(
        icon: Icon(icon(PhosphorIconsStyle.light), size: 25, color: Brand.muted),
        selectedIcon: Icon(icon(PhosphorIconsStyle.regular), size: 25, color: Brand.teal),
        label: label,
      );

  @override
  Widget build(BuildContext context) {
    // Tabs are built on first visit, then kept alive.
    Widget tab(int i, Widget Function() build) =>
        _visited.contains(i) ? build() : const SizedBox.shrink();

    return ShellScope(
      goTo: _goTo,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_tab != Shell.home) {
            _goTo(Shell.home);
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: Brand.bg,
          body: IndexedStack(index: _tab, children: [
            tab(0, () => const HomeScreen()),
            tab(1, () => const CoursesScreen()),
            tab(2, () => const CertificatesScreen()),
            tab(3, () => const HelpScreen()),
            tab(4, () => const AccountScreen()),
          ]),
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                    fontSize: 11.5,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: states.contains(WidgetState.selected) ? Brand.navy : Brand.muted,
                  )),
            ),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _goTo,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              indicatorColor: Colors.transparent,
              height: 64,
              destinations: [
                _dest(PhosphorIcons.house, 'Home'),
                _dest(PhosphorIcons.bookOpen, 'Courses'),
                _dest(PhosphorIcons.medal, 'Certificates'),
                _dest(PhosphorIcons.chatCircle, 'Help'),
                _dest(PhosphorIcons.user, 'Account'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
