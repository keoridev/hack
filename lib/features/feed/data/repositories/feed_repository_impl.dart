import 'package:app_base/core/error/error_mapper.dart';
import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/features/feed/data/datasources/feed_remote_datasource.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:app_base/features/feed/domain/repositories/feed_repository.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: FeedRepository)
class FeedRepositoryImpl implements FeedRepository {
  const FeedRepositoryImpl(this._remoteDataSource);

  final FeedRemoteDataSource _remoteDataSource;

  @override
  Future<Result<List<FeedItem>>> getFeedItems({
    bool simulateError = false,
  }) async {
    try {
      final models = await _remoteDataSource.fetchItems(
        simulateError: simulateError,
      );
      return Success(models.map((m) => m.toEntity()).toList());
    } catch (error) {
      return ResultFailure(ErrorMapper.mapException(error));
    }
  }

  @override
  Future<Result<FeedItem>> getFeedItemById(String id) async {
    try {
      final model = await _remoteDataSource.fetchItemById(id);
      return Success(model.toEntity());
    } catch (error) {
      return ResultFailure(ErrorMapper.mapException(error));
    }
  }
}
