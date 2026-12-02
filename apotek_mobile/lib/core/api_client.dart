import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'token_store.dart';

class ApiException implements Exception {
  final int? status;
  final String message;
  final Map<String, List<String>> errors;

  ApiException(this.message, {this.status, this.errors = const {}});

  /// Pesan paling informatif: error validasi pertama kalau ada.
  String get detail {
    for (final list in errors.values) {
      if (list.isNotEmpty) return list.first;
    }
    return message;
  }

  @override
  String toString() => detail;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  /// Dipanggil saat server membalas 401 padahal kita membawa token
  /// (token kedaluwarsa, dicabut, atau akun dinonaktifkan).
  void Function()? onUnauthorized;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send('GET', path, query: query);

  Future<dynamic> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) async {
    var uri = Uri.parse('${AppConfig.baseUrl}$path');
    if (query != null) {
      final clean = <String, String>{
        for (final e in query.entries)
          if (e.value != null) e.key: '${e.value}',
      };
      if (clean.isNotEmpty) uri = uri.replace(queryParameters: clean);
    }

    final hadToken = TokenStore.token != null;
    final headers = <String, String>{
      // Wajib: tanpa ini Laravel membalas error dalam bentuk HTML/redirect.
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (hadToken) 'Authorization': 'Bearer ${TokenStore.token}',
    };
    final encoded = body == null ? null : jsonEncode(body);

    late http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (encoded != null) req.body = encoded;
      final streamed = await req.send().timeout(AppConfig.timeout);
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('Server tidak merespons. Coba lagi.');
    } on http.ClientException {
      throw ApiException(
        'Tidak dapat terhubung ke server. Pastikan "php artisan serve" '
        'berjalan dan CORS sudah diatur.',
      );
    }

    dynamic data;
    if (res.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } on FormatException {
        throw ApiException(
          'Respons server bukan JSON (status ${res.statusCode}).',
          status: res.statusCode,
        );
      }
    }

    if (res.statusCode == 401 && hadToken) {
      onUnauthorized?.call();
    }

    if (res.statusCode >= 400) {
      var message = 'Terjadi kesalahan (${res.statusCode}).';
      final errors = <String, List<String>>{};
      if (data is Map) {
        if (data['message'] is String) message = data['message'] as String;
        final raw = data['errors'];
        if (raw is Map) {
          raw.forEach((k, v) {
            errors['$k'] = v is List
                ? v.map((e) => '$e').toList()
                : ['$v'];
          });
        }
      }
      throw ApiException(message, status: res.statusCode, errors: errors);
    }

    return data;
  }
}