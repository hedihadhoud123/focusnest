import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'http_client_web.dart' if (dart.library.io) 'http_client_io.dart';

class ApiException implements Exception {
  final int status; // 0 = server not reachable
  final String message;
  ApiException(this.status, this.message);
  @override
  String toString() => message;
}

/// Thin HTTP client for the FocusNest API (JWT in the Authorization header).
class ApiClient {
  static final ApiClient I = ApiClient._();
  ApiClient._();

  /// Android emulator -> your PC is 10.0.2.2. Browser, Windows and iOS simulator use localhost.
  /// For a real phone set the address from the login screen: https://<IP of the PC/server>
  static String get defaultUrl =>
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          ? 'https://10.0.2.2'
          : 'https://localhost';

  String baseUrl = defaultUrl;
  String? token;

  http.Client? _client;
  String? _clientHost;

  http.Client get _http {
    final host = Uri.parse(baseUrl).host;
    if (_client == null || _clientHost != host) {
      _client = createHttpClient(host);
      _clientHost = host;
    }
    return _client!;
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    http.Response res;
    try {
      final streamed = await _http.send(req).timeout(const Duration(seconds: 10));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(0, 'Server not reachable (timeout)');
    } catch (_) {
      // socket error, bad certificate, CORS block in the browser, ...
      throw ApiException(0, 'Server not reachable at $baseUrl');
    }

    final text = utf8.decode(res.bodyBytes);
    dynamic data;
    if (text.isNotEmpty) {
      try {
        data = jsonDecode(text);
      } catch (_) {}
    }
    if (res.statusCode >= 400) {
      var msg = 'Error ${res.statusCode}';
      if (data is Map && data['error'] != null) {
        msg = data['error'].toString();
      } else if (data is Map && data['errors'] is Map) {
        msg = (data['errors'] as Map)
            .values
            .expand((e) => e is List ? e : [e])
            .join(', ');
      } else if (res.statusCode == 401) {
        msg = 'Session expired, please log in again';
      }
      throw ApiException(res.statusCode, msg);
    }
    return data;
  }

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body);
  Future<dynamic> delete(String path, [Object? body]) => _send('DELETE', path, body);
}
