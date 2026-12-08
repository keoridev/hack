import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:equatable/equatable.dart';

sealed class FeedState extends Equatable {
  const FeedState();

  @override
  List<Object?> get props => [];
}

final class FeedInitial extends FeedState {
  const FeedInitial();
}

final class FeedLoading extends FeedState {
  const FeedLoading();
}

final class FeedLoaded extends FeedState {
  const FeedLoaded({
    required this.items,
    this.activeCategory,
  });

  final List<FeedItem> items;
  final String? activeCategory;

  List<FeedItem> get filteredItems {
    if (activeCategory == null) return items;
    return items.where((item) => item.category == activeCategory).toList();
  }

  List<String> get categories =>
      items.map((item) => item.category).toSet().toList()..sort();

  @override
  List<Object?> get props => [items, activeCategory];
}

final class FeedEmpty extends FeedState {
  const FeedEmpty();
}

final class FeedError extends FeedState {
  const FeedError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
