import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_client.dart';
import '../services/api_config.dart';

class DeliveryAuthProvider extends ChangeNotifier {
  DeliveryAuthProvider() {
    _api.tokenProvider = () => _storage.read(key: _tokenKey);
    _api.onUnauthorized = _handleExpired;
  }

  static const _tokenKey = 'sb_delivery_token';
  static const _userKey = 'sb_delivery_user';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final DeliveryApiClient _api = DeliveryApiClient();

  bool _initializing = true;
  bool _busy = false;
  Map<String, dynamic>? _user;
  String? _error;
  bool _isConnectionError = false;

  bool get isInitializing => _initializing;
  bool get isBusy => _busy;
  bool get isAuthenticated => _user != null;
  Map<String, dynamic>? get user => _user;
  String? get error => _error;
  bool get isConnectionError => _isConnectionError;
  DeliveryApiClient get api => _api;

  Future<void> _clearSessionOnly() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    _user = null;
  }

  Future<void> restoreSession() async {
    _initializing = true;
    notifyListeners();
    await ApiConfig.loadSavedUrl();
    final token = await _storage.read(key: _tokenKey);
    final rawUser = await _storage.read(key: _userKey);
    if (token != null && token.isNotEmpty && rawUser != null) {
      try {
        final res = await _api.get('/delivery/profile');
        _user = (res['data'] as Map).cast<String, dynamic>();
        await _storage.write(key: _userKey, value: jsonEncode(_user));
      } catch (_) {
        await _clearSessionOnly();
      }
    }
    _initializing = false;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _busy = true;
    _error = null;
    _isConnectionError = false;
    notifyListeners();
    try {
      final res = await _api.post(
        '/delivery/auth/login',
        body: {'email': email.trim().toLowerCase(), 'password': password},
        auth: false,
      );
      final token = res['access_token'].toString();
      final userMap = (res['user'] as Map).cast<String, dynamic>();
      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _userKey, value: jsonEncode(userMap));
      _user = userMap;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      _isConnectionError = e.isConnectionError;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile(String fullName, String phoneNumber) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.put(
        '/delivery/profile',
        body: {'full_name': fullName.trim(), 'phone_number': phoneNumber.trim()},
      );
      _user = (res['data'] as Map).cast<String, dynamic>();
      await _storage.write(key: _userKey, value: jsonEncode(_user));
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword(String currentPassword, String newPassword) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _api.post(
        '/delivery/auth/change-password',
        body: {'current_password': currentPassword, 'new_password': newPassword},
      );
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> updateServerUrl(String url) async {
    final changed = await ApiConfig.saveCustomUrl(url);
    if (changed) {
      await _clearSessionOnly();
    }
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> resetServerUrl() async {
    final changed = await ApiConfig.resetToEmulatorDefault();
    if (changed) {
      await _clearSessionOnly();
    }
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _api.post('/delivery/auth/logout');
    } catch (_) {}
    await _clearSessionOnly();
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> _handleExpired() async {
    await _clearSessionOnly();
    _error = 'Session expired. Please sign in again.';
    _isConnectionError = false;
    notifyListeners();
  }
}
