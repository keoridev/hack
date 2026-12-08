import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'feed_item_model.freezed.dart';
part 'feed_item_model.g.dart';

@freezed
abstract class FeedItemModel with _$FeedItemModel {
  const FeedItemModel._();

  const factory FeedItemModel({
    required String id,
    required String title,
    required String summary,
    required String details,
    required String category,
    required String status,
    @JsonKey(name: 'latency_ms') required int latencyMs,
    @JsonKey(name: 'uptime_percent') required double uptimePercent,
    @JsonKey(name: 'updated_at') required DateTime updatedAt,
  }) = _FeedItemModel;

  factory FeedItemModel.fromJson(Map<String, dynamic> json) =>
      _$FeedItemModelFromJson(json);

  FeedItem toEntity() {
    return FeedItem(
      id: id,
      title: title,
      summary: summary,
      details: details,
      category: category,
      status: switch (status) {
        'operational' => FeedItemStatus.operational,
        'degraded' => FeedItemStatus.degraded,
        'maintenance' => FeedItemStatus.maintenance,
        _ => FeedItemStatus.operational,
      },
      latencyMs: latencyMs,
      uptimePercent: uptimePercent,
      updatedAt: updatedAt,
    );
  }
}
