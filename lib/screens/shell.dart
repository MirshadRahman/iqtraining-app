import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../courses_model.dart';
import 'account.dart';
import 'certificates.dart';
import 'courses.dart';
import 'help.dart';
import 'home.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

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

  Timer? _helpPoll;

  @override
  void initState() {
    super.initState();
    CoursesModel.instance.load();
    HelpUnread.instance.refresh();
    _helpPoll = Timer.periodic(
        const Duration(seconds: 60), (_) => HelpUnread.instance.refresh());
  }

  @override
  void dispose() {
    _helpPoll?.cancel();
    super.dispose();
  }

  void _goTo(int tab) => setState(() {
        _tab = tab;
        _visited.add(tab);
      });

  /// Sleek rounded line icons; the selected tab is teal and a touch bolder.
  NavigationDestination _dest(String icon, String label, {int badge = 0}) {
    Widget wrap(Widget w) => badge > 0
        ? Badge(
            label: Text('$badge'),
            backgroundColor: const Color(0xFFE5484D),
            child: w,
          )
        : w;
    return NavigationDestination(
      icon: wrap(LineIcon(icon, size: 25, color: Brand.muted, stroke: 1.5)),
      selectedIcon: wrap(LineIcon(icon, size: 25, color: Brand.teal, stroke: 2)),
      label: label,
    );
  }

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
            tab(1, () => const StatusBarScrim(color: Brand.bg, child: CoursesScreen())),
            tab(2, () => const StatusBarScrim(color: Brand.bg, child: CertificatesScreen())),
            tab(3, () => const StatusBarScrim(color: Brand.bg, child: HelpScreen())),
            tab(4, () => const StatusBarScrim(color: Brand.bg, child: AccountScreen())),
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
            child: ListenableBuilder(
              listenable: HelpUnread.instance,
              builder: (context, _) => NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _goTo,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              indicatorColor: Colors.transparent,
              height: 64,
              destinations: [
                _dest(LineIcons.home, 'Home'),
                _dest(LineIcons.book, 'Courses'),
                _dest(LineIcons.award, 'Certificates'),
                _dest(LineIcons.chat, 'Help', badge: HelpUnread.instance.count),
                _dest(LineIcons.user, 'Account'),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}
