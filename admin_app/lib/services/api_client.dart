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

class AdminApiClient {
  AdminApiClient({this.tokenProvider, this.onUnauthorized});

  Future<String?> Function()? tokenProvider;
  Future<void> Function()? onUnauthorized;
  static const Duration _timeout = Duration(seconds: 15);

  /// Converts a backend image_ref into a full HTTP/HTTPS URL using active ApiConfig.
  String? resolveImageUrl(String? imageRef) => ApiConfig.resolveImageUrl(imageRef);

  Future<bool> _hasNetwork() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      return conn.any((c) => c != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  /// Uploads an image file (product or category) using multipart/form-data.
  Future<String> uploadImage(File file, {String type = 'product'}) async {
    if (!await _hasNetwork()) {
      throw ApiException(
        'Network disconnected. Check your Wi-Fi or mobile connection.',
        errorType: 'NETWORK_DISCONNECTED',
        isConnectionError: true,
      );
    }

    final Uri uri;
    try {
      uri = Uri.parse('${ApiConfig.baseUrl}/admin/uploads/image')
          .replace(queryParameters: {'type': type});
    } on FormatException {
      throw ApiException(
        'Invalid backend configuration. Check Server Connection Settings.',
        errorType: 'INVALID_CONFIG',
        isConnectionError: true,
      );
    }

    final req = http.MultipartRequest('POST', uri);
    req.headers['Accept'] = 'application/json';
    if (tokenProvider != null) {
      final token = await tokenProvider!();
      if (token != null && token.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $token';
      }
    }
    req.files.add(await http.MultipartFile.fromPath('file', file.path));

    http.Response res;
    try {
      final streamed = await req.send().timeout(const Duration(seconds: 25));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(
        'Connection timed out while uploading image.',
        errorType: 'TIMEOUT',
        isConnectionError: true,
      );
    } on SocketException {
      throw ApiException(
        'SmartBite server is unreachable. Check your Wi-Fi and Server Connection Settings.',
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'SmartBite server is unreachable. Check Server Connection Settings.',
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
          'Invalid backend configuration. Expected JSON from SmartBite server.',
          statusCode: res.statusCode,
          errorType: 'INVALID_CONFIG',
          isConnectionError: true,
        );
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final imageRef = (decoded['image_ref'] ?? '').toString();
      if (imageRef.isEmpty) {
        throw ApiException('Upload succeeded without an image path.');
      }
      return imageRef;
    }
    if (res.statusCode == 401 && onUnauthorized != null) {
      await onUnauthorized!();
    }
    throw ApiException(
      (decoded['message'] ?? 'Image upload failed (${res.statusCode})').toString(),
      statusCode: res.statusCode,
      isConnectionError: res.statusCode >= 500,
    );
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? queryParams}) =>
      _send('GET', path, queryParams: queryParams);

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) =>
      _send('PUT', path, body: body);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    Map<String, String>? queryParams,
  }) async {
    if (!await _hasNetwork()) {
      throw ApiException(
        'Network disconnected. Check your Wi-Fi or mobile connection.',
        errorType: 'NETWORK_DISCONNECTED',
        isConnectionError: true,
      );
    }

    Uri uri;
    try {
      uri = Uri.parse('${ApiConfig.baseUrl}$path');
      if (!uri.hasScheme || uri.host.isEmpty) {
        throw const FormatException('Missing host');
      }
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }
    } on FormatException {
      throw ApiException(
        'Invalid backend configuration. Check Server Connection Settings.',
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
      } else if (method == 'PUT') {
        res = await http.put(uri, headers: headers, body: encoded).timeout(_timeout);
      } else {
        res = await http.delete(uri, headers: headers).timeout(_timeout);
      }
    } on TimeoutException {
      throw ApiException(
        'Connection timed out. SmartBite server did not respond in time.',
        errorType: 'TIMEOUT',
        isConnectionError: true,
      );
    } on SocketException {
      throw ApiException(
        'SmartBite server is unreachable. Check your Wi-Fi and Server Connection Settings.',
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    } on HandshakeException {
      throw ApiException(
        'Secure connection failed. Verify the server URL and certificate.',
        errorType: 'SERVER_UNREACHABLE',
        isConnectionError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'SmartBite server is unreachable. Check Server Connection Settings.',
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

    final message = (decoded['message'] ?? 'Request failed (${res.statusCode})').toString();
    throw ApiException(
      message,
      statusCode: res.statusCode,
      errorType: res.statusCode == 401 ? 'INVALID_CREDENTIALS' : 'API_ERROR',
      isConnectionError: false,
    );
  }
}
