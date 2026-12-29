import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';

/// A readable error to show in the UI. Never contains stack traces or secrets.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => statusCode == 401;
  bool get isValidation => statusCode == 422;
  bool get isConflict => statusCode == 409;

  @override
  String toString() => message;
}

ApiException _toApiException(DioException e) {
  var data = e.response?.data;
  // Binary requests also receive their error body as bytes.
  if (data is List<int>) {
    try {
      data = jsonDecode(utf8.decode(data));
    } on FormatException {
      data = null;
    }
  }
  if (data is Map && data['error'] is Map) {
    final err = data['error'] as Map;
    final fields = <String, String>{};
    final details = err['details'];
    if (details is List) {
      for (final d in details) {
        if (d is Map && d['field'] != null) {
          fields[d['field'].toString()] = (d['message'] ?? '').toString();
        }
      }
    }
    return ApiException(
      (err['message'] ?? 'Request failed.').toString(),
      statusCode: e.response?.statusCode,
      code: err['code']?.toString(),
      fieldErrors: fields,
    );
  }
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return ApiException('The server took too long to respond. Please try again.');
    case DioExceptionType.connectionError:
      return ApiException(
        'Cannot reach the server. Check that the backend is running and your connection is working.',
      );
    default:
      return ApiException('Something went wrong. Please try again.',
          statusCode: e.response?.statusCode);
  }
}

/// A token provider the client calls on every outbound request. The auth layer
/// updates this when the user signs in or out; the API client stays stateless.
typedef AccessTokenProvider = String? Function();

/// Renews the session and returns the new access token, or null if it ended.
typedef TokenRefresher = Future<String?> Function();

class ApiClient {
  ApiClient(String baseUrl)
      : dio = Dio(BaseOptions(
          baseUrl: '$baseUrl/api',
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
          headers: {'Accept': 'application/json'},
        )) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _tokenProvider?.call();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final options = error.requestOptions;
          final refresher = _tokenRefresher;
          if (error.response?.statusCode != 401 ||
              refresher == null ||
              options.extra['retried'] == true ||
              options.path.startsWith('/auth/')) {
            return handler.next(error);
          }
          // Refresh tokens are single use, so parallel 401s share one refresh.
          final token = await (_refreshing ??= refresher().whenComplete(() => _refreshing = null));
          if (token == null) return handler.next(error);
          options.extra['retried'] = true;
          try {
            handler.resolve(await dio.fetch<dynamic>(options));
          } on DioException catch (e) {
            handler.next(e);
          }
        },
      ),
    );
  }

  final Dio dio;
  AccessTokenProvider? _tokenProvider;
  TokenRefresher? _tokenRefresher;
  Future<String?>? _refreshing;

  void setAccessTokenProvider(AccessTokenProvider? provider) {
    _tokenProvider = provider;
  }

  void setTokenRefresher(TokenRefresher? refresher) {
    _tokenRefresher = refresher;
  }

  Future<Map<String, dynamic>> getJson(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await dio.get<Map<String, dynamic>>(path, queryParameters: query);
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Map<String, dynamic>> postJson(String path, {Object? body}) async {
    try {
      final res = await dio.post<Map<String, dynamic>>(path, data: body);
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Map<String, dynamic>> putJson(String path, {Object? body}) async {
    try {
      final res = await dio.put<Map<String, dynamic>>(path, data: body);
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Map<String, dynamic>> patchJson(String path, {Object? body}) async {
    try {
      final res = await dio.patch<Map<String, dynamic>>(path, data: body);
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<void> delete(String path) async {
    try {
      await dio.delete<dynamic>(path);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Downloads a binary file such as a PDF.
  Future<Uint8List> fetchBytes(String path, {String method = 'GET', Object? body}) async {
    try {
      final res = await dio.request<List<int>>(
        path,
        data: body,
        options: Options(method: method, responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(Env.apiBaseUrl));
