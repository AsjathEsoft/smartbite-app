import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

  static const String emulatorDefaultUrl = 'http://10.0.2.2:18081/api/v1';
  static const String _configuredUrl = String.fromEnvironment(
    'SMARTBITE_API_URL',
    defaultValue: String.fromEnvironment('API_BASE_URL', defaultValue: ''),
  );

  static String get baseUrl {
    final raw = _configuredUrl.trim();
    if (raw.isEmpty) return kReleaseMode ? '' : emulatorDefaultUrl;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return kReleaseMode ? '' : emulatorDefaultUrl;
    }
    if (kReleaseMode && !_isPublicHttps(uri)) return '';
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    final apiPath = path.isEmpty
        ? '/api/v1'
        : (path.toLowerCase().endsWith('/api/v1') ? path : '$path/api/v1');
    return uri.replace(path: apiPath).toString().replaceFirst(RegExp(r'/+$'), '');
  }

  static bool _isPublicHttps(Uri uri) {
    if (uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    if (host == 'localhost' || host.endsWith('.local')) return false;
    final address = InternetAddress.tryParse(host);
    if (address == null) return true;
    if (address.type == InternetAddressType.IPv4) {
      final bytes = address.rawAddress;
      return !(bytes[0] == 10 ||
          bytes[0] == 127 ||
          (bytes[0] == 169 && bytes[1] == 254) ||
          (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) ||
          (bytes[0] == 192 && bytes[1] == 168));
    }
    return !address.isLoopback && !address.isLinkLocal;
  }

  static Future<bool>? _networkCheck;
  static DateTime? _networkCheckedAt;
  static bool _lastNetworkAvailable = true;

  static Future<bool> hasNetwork() async {
    final now = DateTime.now();
    if (_networkCheck != null) return _networkCheck!;
    if (_networkCheckedAt != null &&
        now.difference(_networkCheckedAt!) < const Duration(seconds: 3)) {
      return _lastNetworkAvailable;
    }
    final check = Connectivity()
        .checkConnectivity()
        .timeout(const Duration(seconds: 2))
        .then((connections) => connections.any((c) => c != ConnectivityResult.none))
        .catchError((Object _) => true);
    _networkCheck = check;
    try {
      _lastNetworkAvailable = await check;
      _networkCheckedAt = DateTime.now();
      return _lastNetworkAvailable;
    } finally {
      _networkCheck = null;
    }
  }

  static String get serverOrigin {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return '';
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  static String resolveImageUrl(String? imageRef) {
    if (imageRef == null || imageRef.trim().isEmpty) return '';
    final ref = imageRef.trim();
    final uri = Uri.tryParse(ref);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty) {
      return ref;
    }
    final origin = serverOrigin;
    if (origin.isEmpty) return '';
    return ref.startsWith('/') ? '$origin$ref' : '$origin/$ref';
  }
}
