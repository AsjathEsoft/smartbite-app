import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_client.dart';
import '../services/api_config.dart';

class CustomerAuthProvider extends ChangeNotifier {
  CustomerAuthProvider() {
    _api = CustomerApiClient(
      tokenProvider: () => _storage.read(key: _tokenKey),
      onUnauthorized: _handleExpired,
    );
  }

  static const _tokenKey = 'sb_customer_token';
  static const _userKey = 'sb_customer_user';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final CustomerApiClient _api;

  bool _initializing = true;
  bool _busy = false;
  Map<String, dynamic>? _user;
  String? _error;
  bool _isConnectionError = false;

  bool get isInitializing => _initializing;
  bool get isBusy => _busy;
  bool get isAuthenticated => _user != null;
  Map<String, dynamic>? get user => _user;
  String get customerId => (_user?['id'] ?? '').toString();
  String? get error => _error;
  bool get isConnectionError => _isConnectionError;
  CustomerApiClient get api => _api;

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
        // Restore local user immediately for offline mode, then refresh from server if online.
        _user = (jsonDecode(rawUser) as Map).cast<String, dynamic>();
        final res = await _api.get('/customer/profile');
        _user = (res['data'] as Map).cast<String, dynamic>();
        await _storage.write(key: _userKey, value: jsonEncode(_user));
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) {
          await _clearSessionOnly();
        }
      } catch (_) {}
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
        '/customer/auth/login',
        body: {'email': email.trim().toLowerCase(), 'password': password},
        auth: false,
      );
      await _saveSession(res);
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

  Future<bool> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String passwordConfirmation,
  }) async {
    _busy = true;
    _error = null;
    _isConnectionError = false;
    notifyListeners();
    try {
      final res = await _api.post(
        '/customer/auth/register',
        body: {
          'full_name': fullName.trim(),
          'email': email.trim().toLowerCase(),
          'phone_number': phoneNumber.trim(),
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
        auth: false,
      );
      await _saveSession(res);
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
        '/customer/profile',
        body: {
          'full_name': fullName.trim(),
          'phone_number': phoneNumber.trim(),
        },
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
        '/customer/auth/change-password',
        body: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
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

  /// Updates the backend server URL. Clears session & private cache if switched to another host.
  Future<void> updateServerUrl(
    String url, {
    Future<void> Function()? onServerChanged,
  }) async {
    final changed = await ApiConfig.saveCustomUrl(url);
    if (changed) {
      await _clearSessionOnly();
      if (onServerChanged != null) await onServerChanged();
    }
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> resetServerUrl({
    Future<void> Function()? onServerChanged,
  }) async {
    final changed = await ApiConfig.resetToEmulatorDefault();
    if (changed) {
      await _clearSessionOnly();
      if (onServerChanged != null) await onServerChanged();
    }
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _api.post('/customer/auth/logout');
    } catch (_) {}
    await _clearSessionOnly();
    _error = null;
    _isConnectionError = false;
    notifyListeners();
  }

  Future<void> _saveSession(Map<String, dynamic> res) async {
    final token = res['access_token'].toString();
    final userMap = (res['user'] as Map).cast<String, dynamic>();
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(userMap));
    _user = userMap;
  }

  Future<void> _handleExpired() async {
    await _clearSessionOnly();
    _error = 'Session expired. Please sign in again.';
    _isConnectionError = false;
    notifyListeners();
  }
}
