import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class ApiException implements Exception {
  ApiException(
    this.statusCode,
    this.code,
    this.message, {
    this.details,
    this.isConnectionError = false,
  });

  final int statusCode;
  final String code;
  final String message;
  final dynamic details;
  final bool isConnectionError;

  @override
  String toString() => message;
}

class CustomerApiClient {
  CustomerApiClient({
    required Future<String?> Function() tokenProvider,
    required Future<void> Function() onUnauthorized,
  })  : _tokenProvider = tokenProvider,
        _onUnauthorized = onUnauthorized;

  final Future<String?> Function() _tokenProvider;
  final Future<void> Function() _onUnauthorized;
  final http.Client _http = http.Client();

  String resolveImageUrl(String? imageRef) => ApiConfig.resolveImageUrl(imageRef);

  Future<bool> _hasNetwork() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      return conn.any((c) => c != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? queryParams}) {
    return _send('GET', path, queryParams: queryParams);
  }

  Future<Map<String, dynamic>> post(String path, {Object? body, bool auth = true}) {
    return _send('POST', path, body: body, auth: auth);
  }

  Future<Map<String, dynamic>> put(String path, {Object? body}) {
    return _send('PUT', path, body: body);
  }

  Future<Map<String, dynamic>> delete(String path) {
    return _send('DELETE', path);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? queryParams,
    bool auth = true,
  }) async {
    if (!await _hasNetwork()) {
      throw ApiException(
        0,
        'NETWORK',
        'Network disconnected. Check your Wi-Fi or mobile connection.',
        isConnectionError: true,
      );
    }

    final Uri uri;
    try {
      final parsed = Uri.parse('${ApiConfig.baseUrl}$path');
      if (!parsed.hasScheme || parsed.host.isEmpty) {
        throw const FormatException('Invalid URL');
      }
      uri = parsed.replace(
        queryParameters: (queryParams == null || queryParams.isEmpty) ? null : queryParams,
      );
    } on FormatException {
      throw ApiException(
        0,
        'INVALID_CONFIG',
        'Invalid backend configuration. Check Server Connection Settings.',
        isConnectionError: true,
      );
    }

    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (auth) {
      final token = await _tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      final http.Response res;
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          res = await _http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
          break;
        case 'POST':
          res = await _http
              .post(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 15));
          break;
        case 'PUT':
          res = await _http
              .put(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 15));
          break;
        case 'DELETE':
          res = await _http.delete(uri, headers: headers).timeout(const Duration(seconds: 15));
          break;
        default:
          throw ApiException(500, 'METHOD_ERR', 'Unsupported HTTP method');
      }

      final Map<String, dynamic> jsonMap = res.body.isEmpty
          ? <String, dynamic>{}
          : (jsonDecode(res.body) as Map<String, dynamic>);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return jsonMap;
      }

      if (res.statusCode == 401 && auth) {
        await _onUnauthorized();
      }
      if (res.statusCode >= 500) {
        throw ApiException(
          res.statusCode,
          'BACKEND_UNAVAILABLE',
          'SmartBite backend is temporarily unavailable (${res.statusCode}). Please retry.',
          isConnectionError: true,
        );
      }

      final err = jsonMap['error'];
      final code = err is Map
          ? (err['code'] ?? 'API_ERROR').toString()
          : (err ?? 'API_ERROR').toString();
      final msg = jsonMap['message'] != null
          ? jsonMap['message'].toString()
          : (err is Map && err['message'] != null
              ? err['message'].toString()
              : 'Request failed (${res.statusCode})');

      throw ApiException(
        res.statusCode,
        code,
        msg,
        details: jsonMap['details'] ?? (err is Map ? err['details'] : null),
        isConnectionError: false,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        0,
        'TIMEOUT',
        'Connection timed out. SmartBite server took too long to respond.',
        isConnectionError: true,
      );
    } on SocketException {
      throw ApiException(
        0,
        'NETWORK',
        'SmartBite server is unreachable. Check your Wi-Fi and Server Connection Settings.',
        isConnectionError: true,
      );
    } on HandshakeException {
      throw ApiException(
        0,
        'NETWORK',
        'Secure connection failed. Verify the server URL and certificate.',
        isConnectionError: true,
      );
    } on http.ClientException {
      throw ApiException(
        0,
        'NETWORK',
        'SmartBite server is unreachable. Check Server Connection Settings.',
        isConnectionError: true,
      );
    } on FormatException {
      throw ApiException(
        0,
        'INVALID_CONFIG',
        'Invalid backend configuration. Check Server Connection Settings.',
        isConnectionError: true,
      );
    }
  }
}
