import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'config.dart';
import 'screens/login.dart';
import 'screens/shell.dart';
import 'session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Session.instance.start();
  runApp(const IqTrainingApp());
}

class IqTrainingApp extends StatelessWidget {
  const IqTrainingApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Brand.teal,
        primary: Brand.teal,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Brand.bg,
    );
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        textTheme: GoogleFonts.getTextTheme('Atkinson Hyperlegible', base.textTheme)
            .apply(bodyColor: Brand.navy, displayColor: Brand.navy),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Brand.navy,
          surfaceTintColor: Colors.white,
          elevation: 0,
        ),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      home: ListenableBuilder(
        listenable: Session.instance,
        builder: (context, _) {
          final s = Session.instance;
          if (!s.ready) return const _Splash();
          return s.signedIn ? const Shell() : const LoginScreen();
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
        // Same navy as the launch screen, so there's no flash.
        backgroundColor: Color(0xFF25335F),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Logo(size: 30),
            SizedBox(height: 24),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
            ),
          ]),
        ),
      );
}
