import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';

/// Domain contract for fetching feed items.
abstract interface class FeedRepository {
  Future<Result<List<FeedItem>>> getFeedItems({bool simulateError = false});

  Future<Result<FeedItem>> getFeedItemById(String id);
}
