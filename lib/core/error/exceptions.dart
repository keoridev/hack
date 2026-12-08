/// Base class for all data-layer exceptions.
sealed class AppException implements Exception {
  const AppException({
    required this.message,
    this.statusCode,
    this.cause,
  });

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => '$runtimeType(message: $message, statusCode: $statusCode)';
}

final class ServerException extends AppException {
  const ServerException({
    required super.message,
    super.statusCode,
    super.cause,
  });
}

final class NetworkException extends AppException {
  const NetworkException({
    super.message = 'No internet connection or request timed out.',
    super.cause,
  });
}

final class UnauthorizedException extends AppException {
  const UnauthorizedException({
    super.message = 'Session expired. Please sign in again.',
    super.statusCode = 401,
    super.cause,
  });
}

final class NotFoundException extends AppException {
  const NotFoundException({
    super.message = 'Requested resource was not found.',
    super.statusCode = 404,
    super.cause,
  });
}

final class CacheException extends AppException {
  const CacheException({
    super.message = 'Failed to read or write local storage.',
    super.cause,
  });
}
