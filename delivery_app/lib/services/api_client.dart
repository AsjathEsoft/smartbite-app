import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.errorType = 'API_ERROR',
    this.isConnectionError = false,
  });

  final String message;
  final int? statusCode;
  final String errorType;
  final bool isConnectionError;

  @override
  String toString() => message;
}

class DeliveryApiClient {
  DeliveryApiClient({this.tokenProvider, this.onUnauthorized});

  Future<String?> Function()? tokenProvider;
  Future<void> Function()? onUnauthorized;
  static const Duration _timeout = Duration(seconds: 15);

  String? resolveImageUrl(String? imageRef) => ApiConfig.resolveImageUrl(imageRef);

  Future<bool> _hasNetwork() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      return conn.any((c) => c != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);
  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);
  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) =>
      _send('PUT', path, body: body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    if (!await _hasNetwork()) {
      throw ApiException(
        'Network disconnected. Check your Wi-Fi or mobile connection.',
        statusCode: 0,
        errorType: 'NETWORK_DISCONNECTED',
        isConnectionError: true,
      );
    }

    final Uri uri;
    try {
      uri = Uri.parse('${ApiConfig.baseUrl}$path');
      if (!uri.hasScheme || uri.host.isEmpty) {
        throw const FormatException('Missing host');
      }
    } on FormatException {
      throw ApiException(
        'Invalid backend configuration. Check Server Connection Settings.',
        statusCode: 0,
        errorType: 'INVALID_CONFIG',
        isConnectionError: true,
      );
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth && tokenProvider != null) {
      final token = await tokenProvider!();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    http.Response res;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      if (method == 'GET') {
        res = await http.get(uri, headers: headers).timeout(_timeout);
      } else if (method == 'POST') {
        res = await http.post(uri, headers: headers, body: encoded).timeout(_timeout);
      } else {
        res = await http.put(uri, headers: headers, body: encoded).timeout(_timeout);
      }
    } on TimeoutException {
      throw ApiException(
        'Connection timed out. SmartBite server did not respond in time.',
        statusCode: 0,
        errorType: 'TIMEOUT',
        isConnectionError: true,
      );
    } on SocketException {
      throw ApiException(
        'SmartBite server is unreachable. Check your Wi-Fi and Server Connection Settings.',
        statusCode: 0,
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    } on HandshakeException {
      throw ApiException(
        'Secure connection failed. Verify the server URL and certificate.',
        statusCode: 0,
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'SmartBite server is unreachable. Check Server Connection Settings.',
        statusCode: 0,
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    }

    Map<String, dynamic> decoded = {};
    if (res.body.isNotEmpty) {
      try {
        final raw = jsonDecode(res.body);
        if (raw is Map<String, dynamic>) decoded = raw;
      } on FormatException {
        throw ApiException(
          'Invalid backend configuration. Check Server Connection Settings.',
          statusCode: res.statusCode,
          errorType: 'INVALID_CONFIG',
          isConnectionError: true,
        );
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }
    if (res.statusCode == 401 && auth && onUnauthorized != null) {
      await onUnauthorized!();
    }
    if (res.statusCode >= 500) {
      throw ApiException(
        'SmartBite backend is temporarily unavailable (${res.statusCode}). Please retry.',
        statusCode: res.statusCode,
        errorType: 'BACKEND_UNAVAILABLE',
        isConnectionError: true,
      );
    }
    throw ApiException(
      (decoded['message'] ?? 'Request failed (${res.statusCode})').toString(),
      statusCode: res.statusCode,
      errorType: res.statusCode == 401 ? 'INVALID_CREDENTIALS' : 'API_ERROR',
      isConnectionError: false,
    );
  }
}
