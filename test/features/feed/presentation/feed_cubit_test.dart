import 'package:app_base/core/error/failure.dart';
import 'package:app_base/core/usecase/result.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:app_base/features/feed/domain/usecases/get_feed_items_usecase.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetFeedItemsUseCase extends Mock implements GetFeedItemsUseCase {}

void main() {
  late _MockGetFeedItemsUseCase mockGetFeedItems;

  setUpAll(() {
    registerFallbackValue(const GetFeedItemsParams());
  });

  setUp(() {
    mockGetFeedItems = _MockGetFeedItemsUseCase();
  });

  final sampleItem = FeedItem(
    id: 'svc-1',
    title: 'Gateway',
    summary: 'Edge proxy',
    details: 'Healthy',
    category: 'Security',
    status: FeedItemStatus.operational,
    latencyMs: 12,
    uptimePercent: 99.99,
    updatedAt: DateTime(2026, 1, 1),
  );

  group('FeedCubit', () {
    blocTest<FeedCubit, FeedState>(
      'emits [FeedLoading, FeedLoaded] when use case succeeds with items',
      build: () {
        when(() => mockGetFeedItems(any())).thenAnswer(
          (_) async => Success([sampleItem]),
        );
        return FeedCubit(mockGetFeedItems);
      },
      act: (cubit) => cubit.load(),
      expect: () => [
        const FeedLoading(),
        FeedLoaded(items: [sampleItem]),
      ],
    );

    blocTest<FeedCubit, FeedState>(
      'emits [FeedLoading, FeedEmpty] when use case returns empty list',
      build: () {
        when(() => mockGetFeedItems(any())).thenAnswer(
          (_) async => const Success([]),
        );
        return FeedCubit(mockGetFeedItems);
      },
      act: (cubit) => cubit.load(),
      expect: () => const [
        FeedLoading(),
        FeedEmpty(),
      ],
    );

    blocTest<FeedCubit, FeedState>(
      'emits [FeedLoading, FeedError] when use case returns failure',
      build: () {
        when(() => mockGetFeedItems(any())).thenAnswer(
          (_) async => const ResultFailure(
            ServerFailure(message: 'Gateway timeout', code: 504),
          ),
        );
        return FeedCubit(mockGetFeedItems);
      },
      act: (cubit) => cubit.load(),
      expect: () => const [
        FeedLoading(),
        FeedError(message: 'Gateway timeout'),
      ],
    );
  });
}
