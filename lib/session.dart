import 'package:flutter/foundation.dart';

import 'api.dart';
import 'prefs.dart';

/// Who is signed in. The app rebuilds from here when it changes.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  bool ready = false;
  Json? user;

  bool get signedIn => user != null;
  String get firstName => (user?['first_name'] as String?) ?? '';

  Future<void> start() async {
    final api = Api.instance;
    api.onSignedOut = () {
      user = null;
      notifyListeners();
    };
    await Prefs.instance.load();
    await api.loadToken();
    if (api.hasToken) {
      try {
        user = await api.me();
      } on ApiException catch (e) {
        // Offline: keep them signed in with what we have; the screens retry.
        if (!e.signedOut) user = {'first_name': '', 'name': '', 'email': ''};
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> signIn(String username, String password) async {
    user = await Api.instance.login(username, password);
    notifyListeners();
  }

  void update(Json fresh) {
    user = fresh;
    notifyListeners();
  }

  Future<void> signOut() async {
    await Api.instance.logout();
    user = null;
    notifyListeners();
  }
}
