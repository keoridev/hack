import 'package:equatable/equatable.dart';

enum FeedItemStatus { operational, degraded, maintenance }

/// Pure domain entity representing a monitored service or feed entry.
class FeedItem extends Equatable {
  const FeedItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.details,
    required this.category,
    required this.status,
    required this.latencyMs,
    required this.uptimePercent,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String summary;
  final String details;
  final String category;
  final FeedItemStatus status;
  final int latencyMs;
  final double uptimePercent;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
        id,
        title,
        summary,
        details,
        category,
        status,
        latencyMs,
        uptimePercent,
        updatedAt,
      ];
}
