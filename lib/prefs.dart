import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' show CookieManager, WebUri;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

/// Languages lessons can be translated into (Google Translate codes).
const lessonLanguages = <(String, String)>[
  ('en', 'English'),
  ('ar', 'العربية · Arabic'),
  ('bn', 'বাংলা · Bengali'),
  ('bg', 'Български · Bulgarian'),
  ('zh-CN', '中文 · Chinese'),
  ('fr', 'Français · French'),
  ('gu', 'ગુજરાતી · Gujarati'),
  ('hi', 'हिन्दी · Hindi'),
  ('hu', 'Magyar · Hungarian'),
  ('it', 'Italiano · Italian'),
  ('lt', 'Lietuvių · Lithuanian'),
  ('ml', 'മലയാളം · Malayalam'),
  ('ne', 'नेपाली · Nepali'),
  ('pl', 'Polski · Polish'),
  ('pt', 'Português · Portuguese'),
  ('pa', 'ਪੰਜਾਬੀ · Punjabi'),
  ('ro', 'Română · Romanian'),
  ('so', 'Soomaali · Somali'),
  ('es', 'Español · Spanish'),
  ('ta', 'தமிழ் · Tamil'),
  ('tr', 'Türkçe · Turkish'),
  ('uk', 'Українська · Ukrainian'),
  ('ur', 'اردو · Urdu'),
];

/// Settings kept on this phone.
class Prefs extends ChangeNotifier {
  Prefs._();
  static final Prefs instance = Prefs._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String language = 'en';

  String get languageName =>
      lessonLanguages.firstWhere((l) => l.$1 == language, orElse: () => lessonLanguages.first).$2;

  Future<void> load() async {
    try {
      language = await _storage.read(key: 'iq_lang') ?? 'en';
    } catch (_) {}
    await _applyCookie();
  }

  Future<void> setLanguage(String code) async {
    language = code;
    notifyListeners();
    try {
      await _storage.write(key: 'iq_lang', value: code);
    } catch (_) {}
    await _applyCookie();
  }

  /// GTranslate on the website and Google Translate in lessons both read the
  /// "googtrans" cookie, so pages the app opens come up in the same language.
  Future<void> _applyCookie() async {
    try {
      final cm = CookieManager.instance();
      final url = WebUri(AppConfig.baseUrl);
      for (final domain in [AppConfig.host, '.${AppConfig.host}']) {
        if (language == 'en') {
          await cm.deleteCookie(url: url, name: 'googtrans', domain: domain, path: '/');
        } else {
          await cm.setCookie(
              url: url, name: 'googtrans', value: '/en/$language', domain: domain, path: '/');
        }
      }
    } catch (_) {}
  }
}
