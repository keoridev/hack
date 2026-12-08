import 'package:app_base/core/error/exceptions.dart';
import 'package:app_base/core/error/failure.dart';
import 'package:dio/dio.dart';

/// Maps data-layer exceptions and [DioException]s into domain [Failure]s.
abstract final class ErrorMapper {
  static Failure mapException(Object error) {
    if (error is AppException) {
      return switch (error) {
        ServerException() => ServerFailure(
            message: error.message,
            code: error.statusCode,
          ),
        NetworkException() => NetworkFailure(message: error.message),
        UnauthorizedException() => UnauthorizedFailure(
            message: error.message,
            code: error.statusCode,
          ),
        NotFoundException() => NotFoundFailure(
            message: error.message,
            code: error.statusCode,
          ),
        CacheException() => CacheFailure(message: error.message),
      };
    }

    if (error is DioException) {
      return mapDioException(error);
    }

    return const UnexpectedFailure();
  }

  static Failure mapDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkFailure();
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        final serverMessage = _extractServerMessage(error.response?.data);
        if (statusCode == 401 || statusCode == 403) {
          return UnauthorizedFailure(
            message: serverMessage ?? 'Authentication required.',
            code: statusCode,
          );
        }
        if (statusCode == 404) {
          return NotFoundFailure(
            message: serverMessage ?? 'Resource not found.',
            code: statusCode,
          );
        }
        return ServerFailure(
          message: serverMessage ?? 'Server error ($statusCode).',
          code: statusCode,
        );
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const UnexpectedFailure();
    }
  }

  static String? _extractServerMessage(Object? data) {
    if (data is Map<String, dynamic>) {
      final message = data['message'] ?? data['error'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }
    return null;
  }
}
