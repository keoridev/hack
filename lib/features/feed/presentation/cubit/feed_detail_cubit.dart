import 'package:app_base/features/feed/domain/usecases/get_feed_item_by_id_usecase.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_detail_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@injectable
class FeedDetailCubit extends Cubit<FeedDetailState> {
  FeedDetailCubit(this._getFeedItemById) : super(const FeedDetailInitial());

  final GetFeedItemByIdUseCase _getFeedItemById;

  Future<void> load(String id) async {
    emit(const FeedDetailLoading());
    final result = await _getFeedItemById(GetFeedItemByIdParams(id: id));
    result.fold(
      onSuccess: (item) => emit(FeedDetailLoaded(item)),
      onFailure: (failure) => emit(FeedDetailError(failure.message)),
    );
  }
}
