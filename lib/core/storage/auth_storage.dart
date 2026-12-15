import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthStorage {
  AuthStorage._();
  static final AuthStorage instance = AuthStorage._();

  static const _tokenKey = 'dd_auth_token';
  static const _cookiesKey = 'dd_session_cookies';
  static const _existingUserKey = 'dd_is_existing_user';
  static const _rememberMeKey = 'dd_remember_me';
  static const _rememberedEmailKey = 'dd_remembered_email';
  static const _cachedUserKey = 'dd_cached_user';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<String?> getToken() => _secure.read(key: _tokenKey);

  Future<void> saveToken(String token) async {
    await _secure.write(key: _tokenKey, value: token);
    await markExistingUser();
  }

  Future<void> clearToken() => _secure.delete(key: _tokenKey);

  Future<Map<String, String>> getCookies() async {
    final raw = await _secure.read(key: _cookiesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> saveCookies(Map<String, String> cookies) async {
    if (cookies.isEmpty) {
      await _secure.delete(key: _cookiesKey);
      return;
    }
    await _secure.write(key: _cookiesKey, value: jsonEncode(cookies));
  }

  Future<void> clearSession() async {
    await _secure.delete(key: _tokenKey);
    await _secure.delete(key: _cookiesKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedUserKey);
  }

  Future<void> saveUserJson(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedUserKey, jsonEncode(user));
  }

  Future<Map<String, dynamic>?> getCachedUserJson() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> isExistingUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_existingUserKey) ?? false;
  }

  Future<void> markExistingUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_existingUserKey, true);
  }

  Future<void> setRememberMe({
    required bool remember,
    String? email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, remember);
    if (remember && email != null && email.isNotEmpty) {
      await prefs.setString(_rememberedEmailKey, email);
    } else if (!remember) {
      await prefs.remove(_rememberedEmailKey);
    }
  }

  Future<({bool remember, String? email})> getRememberedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_rememberMeKey) ?? false;
    final email = prefs.getString(_rememberedEmailKey);
    return (remember: remember, email: email);
  }
}
