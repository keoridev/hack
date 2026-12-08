import 'package:app_base/features/feed/domain/usecases/get_feed_items_usecase.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@injectable
class FeedCubit extends Cubit<FeedState> {
  FeedCubit(this._getFeedItems) : super(const FeedInitial());

  final GetFeedItemsUseCase _getFeedItems;

  Future<void> load({bool simulateError = false}) async {
    emit(const FeedLoading());
    final result = await _getFeedItems(
      GetFeedItemsParams(simulateError: simulateError),
    );

    result.fold(
      onSuccess: (items) {
        if (items.isEmpty) {
          emit(const FeedEmpty());
        } else {
          emit(FeedLoaded(items: items));
        }
      },
      onFailure: (failure) => emit(FeedError(message: failure.message)),
    );
  }

  void selectCategory(String? category) {
    final current = state;
    if (current is FeedLoaded) {
      emit(
        FeedLoaded(
          items: current.items,
          activeCategory: current.activeCategory == category ? null : category,
        ),
      );
    }
  }
}
