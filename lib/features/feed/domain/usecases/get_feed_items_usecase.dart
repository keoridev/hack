import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/core/usecase/usecase.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:app_base/features/feed/domain/repositories/feed_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class GetFeedItemsUseCase
    implements UseCase<List<FeedItem>, GetFeedItemsParams> {
  const GetFeedItemsUseCase(this._repository);

  final FeedRepository _repository;

  @override
  Future<Result<List<FeedItem>>> call(GetFeedItemsParams params) {
    return _repository.getFeedItems(simulateError: params.simulateError);
  }
}

final class GetFeedItemsParams extends Equatable {
  const GetFeedItemsParams({this.simulateError = false});

  final bool simulateError;

  @override
  List<Object?> get props => [simulateError];
}
