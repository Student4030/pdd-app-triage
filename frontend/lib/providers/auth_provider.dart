import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiService? api, AuthService? storage})
    : _api = api ?? ApiService(),
      _storage = storage ?? AuthService();

  final ApiService _api;
  final AuthService _storage;
  bool _isLoading = true;
  String? _token;
  UserModel? _user;

  bool get isLoading => _isLoading;
  bool get isLoggedIn => _token != null && _user != null;
  String? get token => _token;
  UserModel? get user => _user;

  Future<void> restoreSession() async {
    final session = await _storage.readSession();
    _token = session.$1;
    _user = session.$2;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final response = await _api.login(email: email, password: password);
    await _setSession(response);
  }

  Future<void> register(String name, String email, String password) async {
    final response = await _api.register(
      fullName: name,
      email: email,
      password: password,
    );
    await _setSession(response);
  }

  Future<void> _setSession(AuthResponse response) async {
    _token = response.token;
    _user = response.user;
    await _storage.saveSession(response.token, response.user);
    notifyListeners();
  }

  Future<void> logout() async {
    await _storage.clearSession();
    _token = null;
    _user = null;
    notifyListeners();
  }
}
