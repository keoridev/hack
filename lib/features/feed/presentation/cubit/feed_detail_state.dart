import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:equatable/equatable.dart';

sealed class FeedDetailState extends Equatable {
  const FeedDetailState();

  @override
  List<Object?> get props => [];
}

final class FeedDetailInitial extends FeedDetailState {
  const FeedDetailInitial();
}

final class FeedDetailLoading extends FeedDetailState {
  const FeedDetailLoading();
}

final class FeedDetailLoaded extends FeedDetailState {
  const FeedDetailLoaded(this.item);

  final FeedItem item;

  @override
  List<Object?> get props => [item];
}

final class FeedDetailError extends FeedDetailState {
  const FeedDetailError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
