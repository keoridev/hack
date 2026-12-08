import 'package:equatable/equatable.dart';

/// Domain-level failure representation.
/// Keep pure Dart (no Flutter or Dio imports).
sealed class Failure extends Equatable {
  const Failure({required this.message, this.code});

  final String message;
  final int? code;

  @override
  List<Object?> get props => [message, code];
}

final class ServerFailure extends Failure {
  const ServerFailure({required super.message, super.code});
}

final class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'Unable to reach the server. Check your connection.',
  });
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({
    super.message = 'Authentication required.',
    super.code = 401,
  });
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure({
    super.message = 'Resource not found.',
    super.code = 404,
  });
}

final class CacheFailure extends Failure {
  const CacheFailure({
    super.message = 'Local storage error occurred.',
  });
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({
    super.message = 'Something went wrong. Please try again.',
  });
}
