import 'dart:async';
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
    _retryProfile?.cancel();
    _profilePending = false;
    _user = null;
  }

  Future<void> restoreSession() async {
    _initializing = true;
    notifyListeners();
    String? token;
    try {
      token = await _storage
          .read(key: _tokenKey)
          .timeout(const Duration(seconds: 5));
      final rawUser = await _storage
          .read(key: _userKey)
          .timeout(const Duration(seconds: 5));
      if (token != null && token.isNotEmpty && rawUser != null) {
        final savedUser = (jsonDecode(rawUser) as Map).cast<String, dynamic>();
        if ((savedUser['role'] ?? '').toString().toUpperCase() == 'CUSTOMER' &&
            (savedUser['id'] ?? '').toString().isNotEmpty) {
          _user = savedUser;
        } else {
          await _clearSessionOnly();
          token = null;
        }
      }
    } catch (_) {
      // Keep startup responsive if secure storage is temporarily unavailable.
    } finally {
      _initializing = false;
      notifyListeners();
    }
    if (token != null && token.isNotEmpty && _user != null) {
      unawaited(_resumeProfile());
    }
  }

  Future<void> _refreshProfileAfterRestore() async {
    try {
      final res = await _api.get('/customer/profile');
      final freshUser = (res['data'] as Map).cast<String, dynamic>();
      if (freshUser['id']?.toString() != _user?['id']?.toString() ||
          (freshUser['role'] ?? '').toString().toUpperCase() != 'CUSTOMER') {
        await _clearSessionOnly();
      } else {
        if (_profilePending) return;
        _user = freshUser;
        await _storage.write(key: _userKey, value: jsonEncode(_user));
      }
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _clearSessionOnly();
        notifyListeners();
      }
      // Network failure leaves the previously authenticated cached profile available.
    } catch (_) {
      // A profile refresh must not prevent offline access to the saved session.
    }
  }

  Timer? _retryProfile;
  bool _sendingProfile = false;
  bool _profilePending = false;
  bool get profilePending => _profilePending;
  String get _draftKey => 'profile_customer_' + _user!['id'].toString();

  Future<void> _resumeProfile() async {
    if (_user == null) return;
    final key = _draftKey;
    final saved = await _storage.read(key: key);
    if (_user == null || key != _draftKey) return;
    if (saved == null) {
      await _refreshProfileAfterRestore();
      return;
    }
    _user!.addAll(Map<String, dynamic>.from(jsonDecode(saved)));
    _profilePending = true;
    notifyListeners();
    await _sendProfile();
  }

  Future<bool> updateProfile(String fullName, String phoneNumber) async {
    if (_user == null || _sendingProfile) return false;
    if (fullName.trim().length < 2 ||
        fullName.trim().length > 120 ||
        !RegExp(r'^[0-9+\-\s]{7,20}$').hasMatch(phoneNumber.trim())) {
      _error = 'Check your name and phone number.';
      notifyListeners();
      return false;
    }
    final key = _draftKey;
    final changes = {
      'full_name': fullName.trim(),
      'phone_number': phoneNumber.trim(),
    };
    await _storage.write(key: key, value: jsonEncode(changes));
    if (_user == null || key != _draftKey) return false;
    _user!.addAll(changes);
    _profilePending = true;
    _error = null;
    notifyListeners();
    return _sendProfile();
  }

  Future<bool> _sendProfile() async {
    if (_user == null || !_profilePending || _sendingProfile) return false;
    _retryProfile?.cancel();
    _sendingProfile = true;
    final key = _draftKey;
    try {
      final result = await _api.put(
        '/customer/profile',
        body: {
          'full_name': _user!['full_name'],
          'phone_number': _user!['phone_number'],
        },
      );
      if (_user == null || key != _draftKey) return false;
      _user = (result['data'] as Map).cast<String, dynamic>();
      await _storage.write(key: _userKey, value: jsonEncode(_user));
      await _storage.delete(key: key);
      _profilePending = false;
      _error = null;
      return true;
    } on ApiException catch (e) {
      if (_user == null || key != _draftKey) return false;
      if (e.isConnectionError) {
        _retryProfile = Timer(
          const Duration(seconds: 20),
          () => _sendProfile(),
        );
        return true;
      }
      _error = e.message;
      return false;
    } finally {
      _sendingProfile = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _retryProfile?.cancel();
    super.dispose();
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

  Future<bool> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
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

  /// Updates connection mode (Standalone vs Remote) & URL. Clears session + local cache when switched.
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
    unawaited(_resumeProfile());
  }

  Future<void> _handleExpired() async {
    await _clearSessionOnly();
    _error = 'Session expired. Please sign in again.';
    _isConnectionError = false;
    notifyListeners();
  }
}
