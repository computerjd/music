import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSession {
  static const _tokenKey = 'auth_token';
  static const _usernameKey = 'auth_username';
  static final ValueNotifier<String?> tokenNotifier = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> usernameNotifier = ValueNotifier<String?>(null);

  static Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      tokenNotifier.value = sp.getString(_tokenKey);
      usernameNotifier.value = sp.getString(_usernameKey);
    } catch (_) {
      tokenNotifier.value = null;
      usernameNotifier.value = null;
    }
  }

  static Future<void> setLogin(String token, String username) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_tokenKey, token);
    await sp.setString(_usernameKey, username);
    tokenNotifier.value = token;
    usernameNotifier.value = username;
  }

  static Future<void> logout() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_tokenKey);
    await sp.remove(_usernameKey);
    tokenNotifier.value = null;
    usernameNotifier.value = null;
  }
}
