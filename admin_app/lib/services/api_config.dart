import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ConnectionTestResult {
  const ConnectionTestResult({
    required this.ok,
    required this.title,
    required this.detail,
  });

  final bool ok;
  final String title;
  final String detail;
}

class ApiConfig {
  ApiConfig._();

  static const String _storageKey = 'sb_admin_server_url';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  /// Standard Android Emulator host loopback URL.
  static const String emulatorDefaultUrl = 'http://10.0.2.2:18081/api/v1';

  /// Build-time default URL (supports `--dart-define=SMARTBITE_API_URL=http://<LAN_IP>:18081/api/v1`).
  static const String buildDefaultUrl = String.fromEnvironment(
    'SMARTBITE_API_URL',
    defaultValue: emulatorDefaultUrl,
  );

  static String _activeBaseUrl = buildDefaultUrl;

  static String get baseUrl => _activeBaseUrl;

  /// Returns scheme + host + optional port (e.g. http://10.168.225.148:18081).
  static String get serverOrigin {
    final uri = Uri.tryParse(_activeBaseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return _activeBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
    }
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  /// Short host label shown in login screen connection link.
  static String get displayHost {
    final uri = Uri.tryParse(_activeBaseUrl);
    if (uri == null || uri.host.isEmpty) return _activeBaseUrl;
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  /// Loads any previously saved server URL from device storage on app startup.
  static Future<void> loadSavedUrl() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved != null && saved.trim().isNotEmpty) {
        final normalized = validateAndNormalize(saved);
        if (normalized != null) {
          _activeBaseUrl = normalized;
          return;
        }
      }
    } catch (_) {}
    _activeBaseUrl = validateAndNormalize(buildDefaultUrl) ?? emulatorDefaultUrl;
  }

  /// Validates and normalizes an http:// or https:// SmartBite API URL.
  /// Returns null when the URL is malformed or unsupported.
  static String? validateAndNormalize(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty || trimmed.contains(' ')) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) return null;

    var cleaned = trimmed.replaceFirst(RegExp(r'/+$'), '');
    final lowerPath = uri.path.replaceFirst(RegExp(r'/+$'), '').toLowerCase();
    if (lowerPath.isEmpty) {
      cleaned = '$cleaned/api/v1';
    }
    return cleaned;
  }

  /// Saves a validated server URL locally. Returns true if the active URL changed.
  static Future<bool> saveCustomUrl(String rawInput) async {
    final normalized = validateAndNormalize(rawInput);
    if (normalized == null) {
      throw const FormatException('Invalid Server URL.');
    }
    final changed = normalized != _activeBaseUrl;
    await _storage.write(key: _storageKey, value: normalized);
    _activeBaseUrl = normalized;
    return changed;
  }

  /// Resets the active server URL to the Android Emulator default.
  /// Returns true if the active URL changed.
  static Future<bool> resetToEmulatorDefault() async {
    final changed = _activeBaseUrl != emulatorDefaultUrl;
    await _storage.write(key: _storageKey, value: emulatorDefaultUrl);
    _activeBaseUrl = emulatorDefaultUrl;
    return changed;
  }

  /// Resolves a backend image_ref against the currently active server origin.
  /// Rewrites accidental localhost/10.0.2.2 origins to the active server origin.
  static String? resolveImageUrl(String? imageRef) {
    if (imageRef == null || imageRef.trim().isEmpty) return null;
    final ref = imageRef.trim();
    if (ref.startsWith('http://') || ref.startsWith('https://')) {
      final parsed = Uri.tryParse(ref);
      if (parsed != null &&
          (parsed.host == 'localhost' || parsed.host == '127.0.0.1' || parsed.host == '10.0.2.2')) {
        return '$serverOrigin${parsed.path}${parsed.hasQuery ? '?${parsed.query}' : ''}';
      }
      return ref;
    }
    return ref.startsWith('/') ? '$serverOrigin$ref' : '$serverOrigin/$ref';
  }

  /// Calls `GET <url>/health` to verify connectivity to a SmartBite backend.
  static Future<ConnectionTestResult> testConnection(String rawUrl) async {
    final normalized = validateAndNormalize(rawUrl);
    if (normalized == null) {
      return const ConnectionTestResult(
        ok: false,
        title: 'Invalid Server URL',
        detail: 'Enter a valid http:// or https:// address (e.g. http://192.168.1.5:18081/api/v1).',
      );
    }

    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn.every((c) => c == ConnectivityResult.none)) {
        return const ConnectionTestResult(
          ok: false,
          title: 'Network Disconnected',
          detail: 'Turn on Wi-Fi or mobile data before testing the server.',
        );
      }
    } catch (_) {}

    try {
      final uri = Uri.parse('$normalized/health');
      final res = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['status'] == 'UP') {
          final db = (decoded['database'] ?? 'connected').toString();
          return ConnectionTestResult(
            ok: true,
            title: 'Server Connected',
            detail: 'SmartBite backend is UP ($db).',
          );
        }
        return const ConnectionTestResult(
          ok: false,
          title: 'Invalid Backend Configuration',
          detail: 'Host responded, but it is not a SmartBite health endpoint.',
        );
      }
      if (res.statusCode >= 500) {
        return ConnectionTestResult(
          ok: false,
          title: 'Backend Unavailable',
          detail: 'SmartBite server returned HTTP ${res.statusCode}.',
        );
      }
      return ConnectionTestResult(
        ok: false,
        title: 'Invalid Backend Configuration',
        detail: 'Unexpected HTTP ${res.statusCode} at $normalized/health.',
      );
    } on TimeoutException {
      return const ConnectionTestResult(
        ok: false,
        title: 'Connection Timeout',
        detail: 'Server did not respond in time. Check PC IP address and Windows Firewall.',
      );
    } on SocketException {
      return const ConnectionTestResult(
        ok: false,
        title: 'Server Unreachable',
        detail: 'Cannot reach SmartBite server. Ensure phone and PC are on the same network.',
      );
    } on HandshakeException {
      return const ConnectionTestResult(
        ok: false,
        title: 'Server Unreachable',
        detail: 'TLS/SSL handshake failed for this server address.',
      );
    } on http.ClientException {
      return const ConnectionTestResult(
        ok: false,
        title: 'Server Unreachable',
        detail: 'Network request failed while connecting to the SmartBite server.',
      );
    } on FormatException {
      return const ConnectionTestResult(
        ok: false,
        title: 'Invalid Backend Configuration',
        detail: 'Server response was not valid SmartBite JSON.',
      );
    } catch (_) {
      return const ConnectionTestResult(
        ok: false,
        title: 'Server Unreachable',
        detail: 'Unable to reach SmartBite backend at this URL.',
      );
    }
  }
}
