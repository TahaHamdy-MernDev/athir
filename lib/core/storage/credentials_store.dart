import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../router/router_models.dart';

class CredentialsStore {
  static const _keyHost = 'router_host';
  static const _keyUseHttps = 'router_use_https';
  static const _keyLocale = 'app_locale';
  static const _keyThemeMode = 'app_theme_mode';
  static const _keyRemember = 'remember_credentials';
  static const _keyUser = 'router_username';
  static const _keyPass = 'router_password';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<String> loadLocaleCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLocale) ?? 'ar';
  }

  Future<void> saveLocaleCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLocale, code);
  }

  Future<String> loadThemeModeCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyThemeMode) ?? 'dark';
  }

  Future<void> saveThemeModeCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, code);
  }

  Future<({RouterCredentials? creds, bool remember})> loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_keyRemember) ?? true;
    final host = prefs.getString(_keyHost) ?? '192.168.100.1';
    final useHttps = prefs.getBool(_keyUseHttps) ?? true;

    if (!remember) {
      return (
        creds: RouterCredentials(
          host: host,
          username: 'admin',
          password: '',
          useHttps: useHttps,
        ),
        remember: false,
      );
    }

    final username = await _secure.read(key: _keyUser) ?? 'admin';
    final password = await _secure.read(key: _keyPass) ?? '';

    return (
      creds: RouterCredentials(
        host: host,
        username: username,
        password: password,
        useHttps: useHttps,
      ),
      remember: true,
    );
  }

  Future<void> saveCredentials(
    RouterCredentials creds, {
    required bool remember,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyHost, creds.normalizedHost);
    await prefs.setBool(_keyUseHttps, creds.useHttps);
    await prefs.setBool(_keyRemember, remember);

    if (remember) {
      await _secure.write(key: _keyUser, value: creds.username);
      await _secure.write(key: _keyPass, value: creds.password);
    } else {
      await _secure.delete(key: _keyUser);
      await _secure.delete(key: _keyPass);
    }
  }

  Future<void> clearSecrets() async {
    await _secure.delete(key: _keyUser);
    await _secure.delete(key: _keyPass);
  }
}
