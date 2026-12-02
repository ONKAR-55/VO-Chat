import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../errors/exceptions.dart';
import '../utils/app_logger.dart';

class ApiClient {
  final http.Client _client;
  final AppConfig config;
  String? _authToken;

  ApiClient({
    required this.config,
    http.Client? client,
  }) : _client = client ?? http.Client();

  void setAuthToken(String? token) {
    _authToken = token;
  }

  Map<String, String> _buildHeaders([Map<String, String>? extra]) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final normalizedBase = config.apiBaseUrl.endsWith('/')
        ? config.apiBaseUrl.substring(0, config.apiBaseUrl.length - 1)
        : config.apiBaseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final fullUrl = '$normalizedBase$normalizedPath';
    return Uri.parse(fullUrl).replace(queryParameters: queryParams);
  }

  Future<dynamic> get(String path, {Map<String, String>? queryParams}) async {
    final uri = _buildUri(path, queryParams);
    AppLogger.debug('GET $uri');
    try {
      final response = await _client
          .get(uri, headers: _buildHeaders())
          .timeout(config.networkTimeout);
      return _processResponse(response);
    } on SocketException catch (e) {
      throw NetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw const NetworkException('Network request timed out');
    }
  }

  Future<dynamic> post(String path, {dynamic body}) async {
    final uri = _buildUri(path);
    AppLogger.debug('POST $uri');
    try {
      final response = await _client
          .post(
            uri,
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(config.networkTimeout);
      return _processResponse(response);
    } on SocketException catch (e) {
      throw NetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw const NetworkException('Network request timed out');
    }
  }

  Future<dynamic> put(String path, {dynamic body}) async {
    final uri = _buildUri(path);
    AppLogger.debug('PUT $uri');
    try {
      final response = await _client
          .put(
            uri,
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(config.networkTimeout);
      return _processResponse(response);
    } on SocketException catch (e) {
      throw NetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw const NetworkException('Network request timed out');
    }
  }

  Future<dynamic> patch(String path, {dynamic body}) async {
    final uri = _buildUri(path);
    AppLogger.debug('PATCH $uri');
    try {
      final response = await _client
          .patch(
            uri,
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(config.networkTimeout);
      return _processResponse(response);
    } on SocketException catch (e) {
      throw NetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw const NetworkException('Network request timed out');
    }
  }

  Future<dynamic> delete(String path) async {
    final uri = _buildUri(path);
    AppLogger.debug('DELETE $uri');
    try {
      final response = await _client
          .delete(uri, headers: _buildHeaders())
          .timeout(config.networkTimeout);
      return _processResponse(response);
    } on SocketException catch (e) {
      throw NetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw const NetworkException('Network request timed out');
    }
  }

  dynamic _processResponse(http.Response response) {
    dynamic jsonBody;
    try {
      if (response.body.isNotEmpty) {
        jsonBody = jsonDecode(response.body);
      }
    } catch (_) {
      jsonBody = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonBody;
    }

    final message = jsonBody is Map && jsonBody['error'] is Map
        ? jsonBody['error']['message'] ?? 'Server error'
        : 'Request failed with status ${response.statusCode}';

    if (response.statusCode == 401) {
      throw UnauthorizedException(message.toString(), statusCode: 401);
    }

    throw ServerException(
      message.toString(),
      statusCode: response.statusCode,
      details: jsonBody,
    );
  }

  void close() {
    _client.close();
  }
}
