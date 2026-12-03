import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../app/config/app_config.dart';
import '../errors/failure.dart';
import '../storage/secure_storage_service.dart';
import 'api_result.dart';
import 'auth_interceptor.dart';

/// The only place that talks HTTP. Returns the envelope's `data` field and
/// throws [Failure] for every error, including transport errors.
class ApiClient {
  ApiClient(this._dio);

  factory ApiClient.create({
    required AppConfig config,
    required TokenStore tokenStore,
    HttpClientAdapter? adapter,
  }) {
    // Dio joins as `baseUrl + path`. Keep no trailing slash on baseUrl and
    // leading `/` on paths so `/api/v1` + `/health` → `/api/v1/health`.
    final baseUrl = _normalizeBaseUrl(config.apiBaseUrl);
    // Render/free hosts often cold-start for 30–60s; short timeouts look like
    // "You are offline" even when the phone has internet.
    BaseOptions options() => BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
      headers: {
        'Accept': 'application/json',
        // Free ngrok shows an HTML interstitial unless this header is set.
        if (baseUrl.contains('ngrok'))
          'ngrok-skip-browser-warning': 'true',
      },
      contentType: Headers.jsonContentType,
    );
    final dio = Dio(options());
    final refreshDio = Dio(options());
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
      refreshDio.httpClientAdapter = adapter;
    }
    // Note: custom HttpClient connectionFactory broke Cloudflare (HTML 400).
    // Keep the platform default TLS/SNI path; surface DNS failures clearly.
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestBody: false,
          responseBody: false,
          error: true,
          logPrint: (object) => debugPrint('$object'),
        ),
      );
    }
    dio.interceptors.add(
      AuthInterceptor(dio: dio, refreshDio: refreshDio, tokenStore: tokenStore),
    );
    return ApiClient(dio);
  }

  static String _normalizeBaseUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static const idempotencyHeader = 'Idempotency-Key';

  final Dio _dio;

  Future<Object?> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.get<dynamic>(
      path,
      queryParameters: query,
      cancelToken: cancelToken,
    ),
  );

  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool skipAuth = false,
  }) => _send(
    () => _dio.post<dynamic>(
      path,
      data: body,
      options: _options(idempotencyKey: idempotencyKey, skipAuth: skipAuth),
    ),
  );

  Future<Object?> put(String path, {Object? body}) =>
      _send(() => _dio.put<dynamic>(path, data: body));

  Future<Object?> patch(String path, {Object? body}) =>
      _send(() => _dio.patch<dynamic>(path, data: body));

  Future<Object?> delete(String path) =>
      _send(() => _dio.delete<dynamic>(path));

  /// Multipart `POST /media/upload`. Auth header is attached by the interceptor.
  Future<Object?> upload(
    String path, {
    required List<int> bytes,
    required String filename,
    required String contentType,
    Map<String, String> fields = const {},
  }) => _send(
    () => _dio.post<dynamic>(
      path,
      data: FormData.fromMap({
        ...fields,
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType.parse(contentType),
        ),
      }),
    ),
  );

  Options _options({String? idempotencyKey, bool skipAuth = false}) => Options(
    headers: {idempotencyHeader: ?idempotencyKey},
    extra: {AuthInterceptor.skipAuthKey: skipAuth},
  );

  Future<Object?> _send(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      return ApiEnvelope.unwrapData(response.data);
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}

Failure mapDioException(DioException error) {
  final inner = error.error;
  if (inner is Failure) return inner;
  final target = error.requestOptions.uri.toString();
  return switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => const Failure(
      ErrorCode.networkError,
      message:
          'Server is waking up. Tap retry — this can take up to a minute.',
    ),
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate => Failure(
      ErrorCode.networkError,
      message: _connectionMessage(error),
      requestId: target,
    ),
    DioExceptionType.badResponse => ApiEnvelope.toFailure(
      error.response?.data,
      statusCode: error.response?.statusCode,
    ),
    DioExceptionType.cancel => const Failure(
      ErrorCode.unknown,
      message: 'The request was cancelled.',
    ),
    DioExceptionType.unknown => Failure(
      ErrorCode.networkError,
      message: _connectionMessage(error),
      requestId: target,
    ),
  };
}

String _connectionMessage(DioException error) {
  final raw = '${error.message ?? ''} ${error.error ?? ''}'.toLowerCase();
  if (raw.contains('failed host lookup') ||
      raw.contains('getaddrinfo') ||
      raw.contains('no address associated')) {
    return 'Phone DNS cannot find the server. Turn Private DNS / AdGuard off, '
        'switch Wi‑Fi or mobile data, then tap retry.';
  }
  if (raw.contains('network is unreachable') ||
      raw.contains('software caused connection abort')) {
    return 'No internet on this phone. Turn Wi‑Fi or mobile data on, then tap retry.';
  }
  return 'Cannot reach Dating Cloud right now. Check Wi‑Fi or mobile data, then tap retry.';
}
