import 'package:app_base/core/usecase/result.dart';
import 'package:equatable/equatable.dart';

/// Base contract for all domain use cases.
abstract interface class UseCase<T, Params> {
  Future<Result<T>> call(Params params);
}

/// Marker parameter for use cases that require no input.
final class NoParams extends Equatable {
  const NoParams();

  @override
  List<Object?> get props => [];
}
