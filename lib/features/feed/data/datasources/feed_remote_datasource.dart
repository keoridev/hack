import 'package:app_base/core/error/exceptions.dart';
import 'package:app_base/core/network/dio_client.dart';
import 'package:app_base/features/feed/data/models/feed_item_model.dart';
import 'package:injectable/injectable.dart';

abstract interface class FeedRemoteDataSource {
  Future<List<FeedItemModel>> fetchItems({bool simulateError = false});
  Future<FeedItemModel> fetchItemById(String id);
}

/// Uses local structured mock data by default so the starter app runs
/// offline out of the box. Swap [_useMock] or replace with [_dioClient.get]
/// when connecting a live backend.
@LazySingleton(as: FeedRemoteDataSource)
class FeedRemoteDataSourceImpl implements FeedRemoteDataSource {
  FeedRemoteDataSourceImpl(this._dioClient);

  // Kept injected to demonstrate the production DioClient wiring.
  // ignore: unused_field
  final DioClient _dioClient;

  @override
  Future<List<FeedItemModel>> fetchItems({bool simulateError = false}) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (simulateError) {
      throw const ServerException(
        message: 'Upstream telemetry gateway timed out (504).',
        statusCode: 504,
      );
    }
    return _mockItems;
  }

  @override
  Future<FeedItemModel> fetchItemById(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return _mockItems.firstWhere(
      (item) => item.id == id,
      orElse: () => throw NotFoundException(
        message: 'Item "$id" could not be found.',
      ),
    );
  }

  static final List<FeedItemModel> _mockItems = [
    FeedItemModel(
      id: 'svc-auth-edge',
      title: 'Auth Edge Gateway',
      summary: 'JWT verification & session rotation across EU/US PoPs.',
      details:
          'Handles token validation, PKCE exchanges, and rate-limited refresh '
          'flows at the edge. Zero-downtime key rotation completed 2h ago.',
      category: 'Security',
      status: 'operational',
      latencyMs: 18,
      uptimePercent: 99.98,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 6)),
    ),
    FeedItemModel(
      id: 'svc-ingest-stream',
      title: 'Event Ingest Pipeline',
      summary: 'High-throughput Kafka consumers & schema validation.',
      details:
          'Processes structured telemetry events from mobile and web SDKs. '
          'Current consumer lag is under 120ms across all partitions.',
      category: 'Data',
      status: 'operational',
      latencyMs: 42,
      uptimePercent: 99.95,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 24)),
    ),
    FeedItemModel(
      id: 'svc-media-cdn',
      title: 'Media Transcoding Worker',
      summary: 'Elevated queue depth on WebP/AVIF thumbnail generation.',
      details:
          'Spot instance capacity in eu-central-1 is currently constrained. '
          'Fallback workers are active; p95 processing time increased by 35%.',
      category: 'Compute',
      status: 'degraded',
      latencyMs: 186,
      uptimePercent: 99.41,
      updatedAt: DateTime.now().subtract(const Duration(hours: 1, minutes: 12)),
    ),
    FeedItemModel(
      id: 'svc-pg-replica',
      title: 'Read Replica Cluster',
      summary: 'Scheduled index vacuum and minor version patch.',
      details:
          'Read traffic has been drained to secondary nodes in us-east-1. '
          'Expected maintenance window completion in ~25 minutes.',
      category: 'Database',
      status: 'maintenance',
      latencyMs: 64,
      uptimePercent: 99.89,
      updatedAt: DateTime.now().subtract(const Duration(hours: 3)),
    ),
  ];
}
