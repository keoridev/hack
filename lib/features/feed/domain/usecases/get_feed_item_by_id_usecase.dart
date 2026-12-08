import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/core/usecase/usecase.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:app_base/features/feed/domain/repositories/feed_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class GetFeedItemByIdUseCase
    implements UseCase<FeedItem, GetFeedItemByIdParams> {
  const GetFeedItemByIdUseCase(this._repository);

  final FeedRepository _repository;

  @override
  Future<Result<FeedItem>> call(GetFeedItemByIdParams params) {
    return _repository.getFeedItemById(params.id);
  }
}

final class GetFeedItemByIdParams extends Equatable {
  const GetFeedItemByIdParams({required this.id});

  final String id;

  @override
  List<Object?> get props => [id];
}
