// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_item_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_FeedItemModel _$FeedItemModelFromJson(Map<String, dynamic> json) =>
    _FeedItemModel(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String,
      details: json['details'] as String,
      category: json['category'] as String,
      status: json['status'] as String,
      latencyMs: (json['latency_ms'] as num).toInt(),
      uptimePercent: (json['uptime_percent'] as num).toDouble(),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );

Map<String, dynamic> _$FeedItemModelToJson(_FeedItemModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'summary': instance.summary,
      'details': instance.details,
      'category': instance.category,
      'status': instance.status,
      'latency_ms': instance.latencyMs,
      'uptime_percent': instance.uptimePercent,
      'updated_at': instance.updatedAt.toIso8601String(),
    };
