import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';

class AuthService {
  static const _tokenKey = 'access_token';
  static const _userKey = 'current_user';

  Future<void> saveSession(String token, UserModel user) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    await preferences.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<(String?, UserModel?)> readSession() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_tokenKey);
    final userRaw = preferences.getString(_userKey);
    if (token == null || userRaw == null) return (null, null);
    try {
      return (
        token,
        UserModel.fromJson(jsonDecode(userRaw) as Map<String, dynamic>),
      );
    } catch (_) {
      await clearSession();
      return (null, null);
    }
  }

  Future<void> clearSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_userKey);
  }
}
