import 'package:app_base/core/error/exceptions.dart';
import 'package:app_base/core/network/api_endpoints.dart';
import 'package:app_base/core/network/auth_interceptor.dart';
import 'package:app_base/core/storage/secure_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

/// Configured Dio HTTP client with timeouts, auth, and error normalization.
@lazySingleton
class DioClient {
  DioClient(SecureStorage secureStorage)
      : _dio = Dio(
          BaseOptions(
            baseUrl: ApiEndpoints.baseUrl,
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 12),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {
    _dio.interceptors.add(AuthInterceptor(secureStorage));
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          requestBody: true,
          responseBody: true,
          logPrint: (obj) => debugPrint(obj.toString()),
        ),
      );
    }
  }

  final Dio _dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _mapToAppException(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _mapToAppException(e);
    }
  }

  AppException _mapToAppException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return NetworkException(cause: e);
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final data = e.response?.data;
        final message = data is Map<String, dynamic>
            ? (data['message'] ?? data['error'])?.toString()
            : null;
        if (statusCode == 401 || statusCode == 403) {
          return UnauthorizedException(
            message: message ?? 'Session expired. Please sign in again.',
            statusCode: statusCode,
            cause: e,
          );
        }
        if (statusCode == 404) {
          return NotFoundException(
            message: message ?? 'Requested resource was not found.',
            statusCode: statusCode,
            cause: e,
          );
        }
        return ServerException(
          message: message ?? 'Server returned status $statusCode.',
          statusCode: statusCode,
          cause: e,
        );
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return ServerException(
          message: e.message ?? 'Unexpected network error.',
          cause: e,
        );
    }
  }
}
