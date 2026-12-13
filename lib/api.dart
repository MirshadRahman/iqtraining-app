import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

/// A problem the learner can read.
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.code = ''});
  final String message;
  final int status;
  final String code;
  bool get signedOut => status == 401;
  @override
  String toString() => message;
}

typedef Json = Map<String, dynamic>;

/// Talks to the IQ Training App plugin (/wp-json/iq-app/v1).
class Api {
  Api._();
  static final Api instance = Api._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _tokenKey = 'iq_token';

  String? _token;
  final _client = http.Client();

  /// Called when the site says the token is no longer valid.
  VoidCallback? onSignedOut;

  bool get hasToken => _token != null;

  Future<void> loadToken() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      _token = null;
    }
  }

  Future<void> _saveToken(String? token) async {
    _token = token;
    try {
      if (token == null) {
        await _storage.delete(key: _tokenKey);
      } else {
        await _storage.write(key: _tokenKey, value: token);
      }
    } catch (_) {}
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'User-Agent': AppConfig.userAgentTag,
        if (_token != null) 'X-IQ-Token': _token!,
      };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('${AppConfig.apiBase}$path').replace(queryParameters: query);

  Future<Json> get(String path, {Map<String, String>? query}) =>
      _send(() => _client.get(_uri(path, query), headers: _headers));

  Future<Json> post(String path, [Json body = const {}]) => _send(
        () => _client.post(_uri(path),
            headers: _headers, body: jsonEncode(body)),
      );

  Future<Json> _send(Future<http.Response> Function() call) async {
    http.Response res;
    try {
      res = await call().timeout(const Duration(seconds: 30));
    } on SocketException {
      throw ApiException(
          'You\'re offline. Check your connection and try again.');
    } on TimeoutException {
      throw ApiException('This is taking too long. Please try again.');
    } on http.ClientException {
      throw ApiException(
          'You\'re offline. Check your connection and try again.');
    }

    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300 && data is Map) {
      return Map<String, dynamic>.from(data);
    }

    final message = (data is Map && data['message'] is String)
        ? data['message'] as String
        : res.statusCode == 404
            ? 'The app needs the IQ Training App plugin on the website.'
            : 'Something went wrong. Please try again.';
    final code = (data is Map && data['code'] is String) ? data['code'] : '';
    if (res.statusCode == 401 && _token != null) {
      await _saveToken(null);
      onSignedOut?.call();
    }
    throw ApiException(message, status: res.statusCode, code: code);
  }

  // ---------------------------------------------------------------- calls

  Future<Json> login(String username, String password) async {
    final data = await post('/login', {
      'username': username,
      'password': password,
      'device': Platform.isIOS ? 'iPhone app' : 'Android app',
    });
    await _saveToken(data['token'] as String?);
    return Map<String, dynamic>.from(data['user'] as Map);
  }

  Future<void> logout() async {
    try {
      await post('/logout');
    } catch (_) {}
    await _saveToken(null);
  }

  Future<Json> me() async =>
      Map<String, dynamic>.from((await get('/me'))['user'] as Map);

  Future<Json> setReadAloud(bool on) async => Map<String, dynamic>.from(
      (await post('/prefs', {'read_aloud': on}))['user'] as Map);

  Future<Json> courses() => get('/courses');

  Future<Json> course(int id) => get('/courses/$id');

  Future<Json> step(int id, int courseId) =>
      get('/steps/$id', query: {'course': '$courseId'});

  Future<Json> complete(int id, int courseId) =>
      post('/steps/$id/complete', {'course': courseId});

  Future<Json> certificates() => get('/certificates');

  Future<Json> changeEmail(String email, String password) async =>
      Map<String, dynamic>.from(
          (await post('/account/email', {'email': email, 'password': password}))['user']
              as Map);

  /// Other devices are signed out; this one gets a fresh token.
  Future<void> changePassword(String current, String next) async {
    final res = await post('/account/password',
        {'current_password': current, 'new_password': next});
    final token = res['token'] as String?;
    if (token != null) await _saveToken(token);
  }

  // Help & support (same tickets as the dashboard's Help page).
  Future<Json> helpRequests() => get('/help/requests');
  Future<Json> helpRequest(int id) => get('/help/requests/$id');
  Future<Json> helpCreate(String topic, String message) =>
      post('/help/requests', {'topic': topic, 'message': message});
  Future<Json> helpReply(int id, String message) =>
      post('/help/requests/$id/messages', {'message': message});
  Future<Json> helpStatus(int id, bool resolved) =>
      post('/help/requests/$id/status', {'status': resolved ? 'resolved' : 'open'});
  Future<int> helpUnread() async =>
      ((await get('/help/unread'))['count'] as num?)?.toInt() ?? 0;

  /// A one-time link that signs the web view in and opens [path].
  Future<String> webSession(String path) async =>
      (await post('/web-session', {'path': path}))['url'] as String;
}
