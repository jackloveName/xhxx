import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';

class ApiException implements Exception {
  const ApiException({required this.message, this.code, this.statusCode});

  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => message;
}


class ApiClient {
  ApiClient({http.Client? client}) : _providedClient = client;

  final http.Client? _providedClient;
  static String? token;

  Map<String, String> _headers({bool authenticated = true}) => {
    'Accept': 'application/json',
    'locale': AppConfig.locale,
    'Device-Info': AppConfig.deviceInfo,
    if (authenticated && token?.isNotEmpty == true) 'Authorization': token!,
  };

  Future<dynamic> get(
    String path, {
    Map<String, String> query = const {},
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path')
        .replace(queryParameters: query.isEmpty ? null : query);
    return _request(
      (client) =>
          client.get(uri, headers: _headers(authenticated: authenticated)),
    );
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      postValue(path, body);

  Future<dynamic> postValue(String path, dynamic body) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    return _request(
      (client) => client.post(
        uri,
        headers: {
          ..._headers(),
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> put(
    String path, {
    Map<String, String> query = const {},
    dynamic body,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path')
        .replace(queryParameters: query.isEmpty ? null : query);
    return _request(
      (client) => client.put(
        uri,
        headers: {
          ..._headers(),
          if (body != null) 'Content-Type': 'application/json; charset=utf-8',
        },
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path')
        .replace(queryParameters: query.isEmpty ? null : query);
    return _request((client) => client.delete(uri, headers: _headers()));
  }

  Future<String> postRawString(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    final response = await _send(
      (client) => client.post(
        uri,
        headers: {
          ..._headers(),
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode(body),
      ),
    );
    _throwForStatus(response);
    final text = utf8.decode(response.bodyBytes);
    try {
      final value = jsonDecode(text);
      if (value is String) return value;
      if (value is Map) {
        final map = value.cast<String, dynamic>();
        _throwForBusiness(map);
        final direct = map['order_info'] ?? map['orderInfo'];
        if (direct is String) return direct;
        if (map['data'] is String) return map['data'] as String;
        if (map['data'] is Map) {
          final data = map['data'] as Map;
          final info = data['order_info'] ?? data['orderInfo'];
          if (info is String) return info;
        }
      }
    } catch (error) {
      if (error is ApiException) rethrow;
    }
    return text;
  }

  Future<void> uploadBinary(
    Uri uri,
    List<int> bytes, {
    String contentType = 'image/jpeg',
  }) async {
    final response = await _send(
      (client) =>
          client.put(uri, headers: {'Content-Type': contentType}, body: bytes),
      timeout: const Duration(seconds: 60),
    );
    _throwForStatus(response);
  }

  Future<void> sendVoid(
    String path, {
    String method = 'POST',
    Map<String, String> query = const {},
    dynamic body,
  }) async {
    switch (method.toUpperCase()) {
      case 'PUT':
        await put(path, query: query, body: body);
        return;
      case 'DELETE':
        await delete(path, query: query);
        return;
      case 'GET':
        await get(path, query: query);
        return;
      default:
        await postValue(path, body ?? <String, dynamic>{});
    }
  }

  Future<dynamic> _request(
    Future<http.Response> Function(http.Client) request,
  ) async {
    try {
      final response = await _send(request);
      _throwForStatus(response);
      final text = utf8.decode(response.bodyBytes);
      if (text.trim().isEmpty) return null;
      final value = jsonDecode(text);
      if (value is Map) {
        final map = value.cast<String, dynamic>();
        _throwForBusiness(map);
        return map.containsKey('data') ? map['data'] : map;
      }
      return value;
    } on TimeoutException {
      throw const ApiException(message: '网络连接超时，请稍后重试');
    } on FormatException {
      throw const ApiException(message: '服务器返回的数据格式异常');
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(message: '网络异常：$error');
    }
  }

  Future<http.Response> _send(
    Future<http.Response> Function(http.Client) request, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    Object? lastError;
    final attempts = _providedClient == null ? 3 : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      final client = _providedClient ?? http.Client();
      try {
        return await request(client).timeout(timeout);
      } on http.ClientException catch (error) {
        lastError = error;
        if (attempt + 1 >= attempts) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 250 * (attempt + 1)));
      } finally {
        if (_providedClient == null) client.close();
      }
    }
    throw http.ClientException('网络连接失败：$lastError');
  }

  void _throwForStatus(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        message: '服务器返回 ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
  }

  void _throwForBusiness(Map<String, dynamic> map) {
    final code = map['code']?.toString();
    if (code != null && code != '00000') {
      throw ApiException(
        code: code,
        message:
            (map['msg'] ?? map['message'])?.toString().trim().isNotEmpty == true
            ? (map['msg'] ?? map['message']).toString()
            : '请求失败（$code）',
      );
    }
  }
}
