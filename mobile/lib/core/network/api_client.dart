import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import '../config/app_config.dart';
import 'api_exception.dart';
import '../storage/secure_storage_service.dart';

class ApiClient {
  static const _diagnosticsEnabled = true;
  static void Function()? onSessionExpired;

  ApiClient()
    : dio = Dio(
        BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 15),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) async {
          final options = error.requestOptions;
          if (error.response?.statusCode != 401 ||
              options.headers['Authorization'] == null ||
              options.extra['authRetried'] == true ||
              options.path.contains('/auth/')) {
            handler.next(error);
            return;
          }
          try {
            final stored = await SecureStorageService().getAccessToken();
            final failed = options.headers['Authorization'];
            final token = stored != null && failed != 'Bearer $stored'
                ? stored
                : await _refreshAccessToken();
            options.headers['Authorization'] = 'Bearer $token';
            options.extra['authRetried'] = true;
            handler.resolve(await dio.fetch<dynamic>(options));
          } catch (_) {
            handler.next(error);
          }
        },
      ),
    );
  }

  static Future<String>? _refreshing;
  static Future<String> _refreshAccessToken() {
    return _refreshing ??= _performRefresh().whenComplete(
      () => _refreshing = null,
    );
  }

  static Future<String> _performRefresh() async {
    final storage = SecureStorageService();
    final refresh = await storage.getRefreshToken();
    if (refresh == null) throw StateError('Session expired');
    final client = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    try {
      final response = await client.post<dynamic>(
        '/api/v1/auth/refresh',
        data: {
          'refreshToken': refresh,
          'deviceIdentifier': await storage.deviceIdentifier(),
        },
      );
      final data = response.data['data'] as Map;
      final access = data['accessToken'] as String;
      await storage.saveAccessToken(access);
      await storage.saveRefreshToken(data['refreshToken'] as String);
      return access;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await storage.clearTokens();
        onSessionExpired?.call();
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  final Dio dio;

  Future<Map<String, dynamic>> get(
    String path, {
    String? accessToken,
    Map<String, dynamic>? queryParameters,
  }) => _request(
    method: 'GET',
    path: path,
    request: () async => dio.get(
      path,
      queryParameters: queryParameters,
      options: await _options(accessToken),
    ),
  );

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    String? accessToken,
  }) => _request(
    method: 'POST',
    path: path,
    request: () async =>
        dio.post(path, data: data, options: await _options(accessToken)),
  );

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
    String? accessToken,
  }) => _request(
    method: 'PATCH',
    path: path,
    request: () async =>
        dio.patch(path, data: data, options: await _options(accessToken)),
  );
  //
  // Future<Map<String, dynamic>> patch(
  //   String path, {
  //   Object? data,
  //   String? accessToken,
  // }) => _request(
  //   () => dio.patch(path, data: data, options: await _options(accessToken)),
  // );

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? data,
    String? accessToken,
  }) => _request(
    method: 'DELETE',
    path: path,
    request: () async =>
        dio.delete(path, data: data, options: await _options(accessToken)),
  );

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required FormData formData,
    String? accessToken,
    ProgressCallback? onSendProgress,
  }) => _request(
    method: 'POST',
    path: path,
    request: () async => dio.post(
      path,
      data: formData,
      onSendProgress: onSendProgress,
      options: await _multipartOptions(accessToken),
    ),
  );

  Future<Map<String, dynamic>> patchMultipart(
    String path, {
    required FormData formData,
    String? accessToken,
    ProgressCallback? onSendProgress,
  }) => _request(
    method: 'PATCH',
    path: path,
    request: () async => dio.patch(
      path,
      data: formData,
      onSendProgress: onSendProgress,
      options: await _multipartOptions(accessToken),
    ),
  );

  Future<Options> _multipartOptions(String? token) async {
    return Options(
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(minutes: 2),
      contentType: 'multipart/form-data',
      headers: {
        if (token != null) 'Authorization': 'Bearer $token',
        if (token != null)
          'X-Student-Device': await SecureStorageService().deviceIdentifier(),
      },
    );
  }

  Future<Options> _options(String? token) async {
    if (token == null) return Options();
    return Options(
      headers: {
        'Authorization': 'Bearer $token',
        'X-Student-Device': await SecureStorageService().deviceIdentifier(),
      },
    );
  }

  Future<Map<String, dynamic>> _request({
    required String method,
    required String path,
    required Future<Response<dynamic>> Function() request,
  }) async {
    final uri = Uri.parse(dio.options.baseUrl).resolve(path);
    final startedAt = DateTime.now();
    _diagnostic(
      '$method request started baseUrl=${dio.options.baseUrl} url=$uri',
    );

    try {
      final response = await request();
      _diagnostic(
        '$method request completed status=${response.statusCode} '
        'elapsedMs=${DateTime.now().difference(startedAt).inMilliseconds}',
      );
      final body = response.data;
      if (body is Map<String, dynamic> && body['success'] == true) {
        final data = body['data'];
        if (data is Map) {
          return Map<String, dynamic>.from(data);
        }
        return Map<String, dynamic>.from(body);
      }
      throw const ApiException('The server returned an unexpected response.');
    } on DioException catch (error) {
      final data = error.response?.data;
      final responseMessage = _responseMessage(data);
      _diagnostic(
        '$method request failed type=${error.type.name} '
        'status=${error.response?.statusCode} '
        'elapsedMs=${DateTime.now().difference(startedAt).inMilliseconds} '
        'responseMessage=${responseMessage ?? '<none>'}',
      );
      final message = data is Map && data['message'] is String
          ? data['message'] as String
          : switch (error.type) {
              DioExceptionType.connectionTimeout ||
              DioExceptionType.receiveTimeout ||
              DioExceptionType.sendTimeout =>
                'The request timed out. Please try again.',
              DioExceptionType.connectionError =>
                'Unable to reach the server. Check your connection and try again.',
              _ => 'Something went wrong. Please try again.',
            };
      final details = data is Map ? data['details'] : null;
      final deviceSetup = details is Map ? details['deviceSetup'] : null;
      throw ApiException(
        message,
        statusCode: error.response?.statusCode,
        deviceSetup: deviceSetup is String ? deviceSetup : null,
      );
    }
  }

  static String? _responseMessage(dynamic data) {
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }
    return null;
  }

  static void _diagnostic(String message) {
    if (_diagnosticsEnabled) {
      developer.log(message, name: 'BluMark.ApiClient');
    }
  }
}
