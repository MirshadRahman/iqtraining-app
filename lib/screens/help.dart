import 'package:flutter/material.dart';

import '../config.dart';
import 'web_page.dart';

/// Help & support: the learner's help requests from the dashboard, signed in.
/// (A native version with push alerts for replies comes in the next round.)
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Text('Help & support',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: ColoredBox(
            color: Colors.white,
            child: WebPageView(path: AppConfig.helpPath, handleBack: false),
          ),
        ),
      ]),
    );
  }
}
