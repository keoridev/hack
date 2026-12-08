// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'feed_item_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$FeedItemModel {

 String get id; String get title; String get summary; String get details; String get category; String get status;@JsonKey(name: 'latency_ms') int get latencyMs;@JsonKey(name: 'uptime_percent') double get uptimePercent;@JsonKey(name: 'updated_at') DateTime get updatedAt;
/// Create a copy of FeedItemModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FeedItemModelCopyWith<FeedItemModel> get copyWith => _$FeedItemModelCopyWithImpl<FeedItemModel>(this as FeedItemModel, _$identity);

  /// Serializes this FeedItemModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FeedItemModel&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.details, details) || other.details == details)&&(identical(other.category, category) || other.category == category)&&(identical(other.status, status) || other.status == status)&&(identical(other.latencyMs, latencyMs) || other.latencyMs == latencyMs)&&(identical(other.uptimePercent, uptimePercent) || other.uptimePercent == uptimePercent)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,title,summary,details,category,status,latencyMs,uptimePercent,updatedAt);

@override
String toString() {
  return 'FeedItemModel(id: $id, title: $title, summary: $summary, details: $details, category: $category, status: $status, latencyMs: $latencyMs, uptimePercent: $uptimePercent, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $FeedItemModelCopyWith<$Res>  {
  factory $FeedItemModelCopyWith(FeedItemModel value, $Res Function(FeedItemModel) _then) = _$FeedItemModelCopyWithImpl;
@useResult
$Res call({
 String id, String title, String summary, String details, String category, String status,@JsonKey(name: 'latency_ms') int latencyMs,@JsonKey(name: 'uptime_percent') double uptimePercent,@JsonKey(name: 'updated_at') DateTime updatedAt
});




}
/// @nodoc
class _$FeedItemModelCopyWithImpl<$Res>
    implements $FeedItemModelCopyWith<$Res> {
  _$FeedItemModelCopyWithImpl(this._self, this._then);

  final FeedItemModel _self;
  final $Res Function(FeedItemModel) _then;

/// Create a copy of FeedItemModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? summary = null,Object? details = null,Object? category = null,Object? status = null,Object? latencyMs = null,Object? uptimePercent = null,Object? updatedAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,details: null == details ? _self.details : details // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,latencyMs: null == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int,uptimePercent: null == uptimePercent ? _self.uptimePercent : uptimePercent // ignore: cast_nullable_to_non_nullable
as double,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [FeedItemModel].
extension FeedItemModelPatterns on FeedItemModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FeedItemModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FeedItemModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FeedItemModel value)  $default,){
final _that = this;
switch (_that) {
case _FeedItemModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FeedItemModel value)?  $default,){
final _that = this;
switch (_that) {
case _FeedItemModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String summary,  String details,  String category,  String status, @JsonKey(name: 'latency_ms')  int latencyMs, @JsonKey(name: 'uptime_percent')  double uptimePercent, @JsonKey(name: 'updated_at')  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FeedItemModel() when $default != null:
return $default(_that.id,_that.title,_that.summary,_that.details,_that.category,_that.status,_that.latencyMs,_that.uptimePercent,_that.updatedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String summary,  String details,  String category,  String status, @JsonKey(name: 'latency_ms')  int latencyMs, @JsonKey(name: 'uptime_percent')  double uptimePercent, @JsonKey(name: 'updated_at')  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _FeedItemModel():
return $default(_that.id,_that.title,_that.summary,_that.details,_that.category,_that.status,_that.latencyMs,_that.uptimePercent,_that.updatedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String summary,  String details,  String category,  String status, @JsonKey(name: 'latency_ms')  int latencyMs, @JsonKey(name: 'uptime_percent')  double uptimePercent, @JsonKey(name: 'updated_at')  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _FeedItemModel() when $default != null:
return $default(_that.id,_that.title,_that.summary,_that.details,_that.category,_that.status,_that.latencyMs,_that.uptimePercent,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FeedItemModel extends FeedItemModel {
  const _FeedItemModel({required this.id, required this.title, required this.summary, required this.details, required this.category, required this.status, @JsonKey(name: 'latency_ms') required this.latencyMs, @JsonKey(name: 'uptime_percent') required this.uptimePercent, @JsonKey(name: 'updated_at') required this.updatedAt}): super._();
  factory _FeedItemModel.fromJson(Map<String, dynamic> json) => _$FeedItemModelFromJson(json);

@override final  String id;
@override final  String title;
@override final  String summary;
@override final  String details;
@override final  String category;
@override final  String status;
@override@JsonKey(name: 'latency_ms') final  int latencyMs;
@override@JsonKey(name: 'uptime_percent') final  double uptimePercent;
@override@JsonKey(name: 'updated_at') final  DateTime updatedAt;

/// Create a copy of FeedItemModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FeedItemModelCopyWith<_FeedItemModel> get copyWith => __$FeedItemModelCopyWithImpl<_FeedItemModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FeedItemModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FeedItemModel&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.details, details) || other.details == details)&&(identical(other.category, category) || other.category == category)&&(identical(other.status, status) || other.status == status)&&(identical(other.latencyMs, latencyMs) || other.latencyMs == latencyMs)&&(identical(other.uptimePercent, uptimePercent) || other.uptimePercent == uptimePercent)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,title,summary,details,category,status,latencyMs,uptimePercent,updatedAt);

@override
String toString() {
  return 'FeedItemModel(id: $id, title: $title, summary: $summary, details: $details, category: $category, status: $status, latencyMs: $latencyMs, uptimePercent: $uptimePercent, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$FeedItemModelCopyWith<$Res> implements $FeedItemModelCopyWith<$Res> {
  factory _$FeedItemModelCopyWith(_FeedItemModel value, $Res Function(_FeedItemModel) _then) = __$FeedItemModelCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String summary, String details, String category, String status,@JsonKey(name: 'latency_ms') int latencyMs,@JsonKey(name: 'uptime_percent') double uptimePercent,@JsonKey(name: 'updated_at') DateTime updatedAt
});




}
/// @nodoc
class __$FeedItemModelCopyWithImpl<$Res>
    implements _$FeedItemModelCopyWith<$Res> {
  __$FeedItemModelCopyWithImpl(this._self, this._then);

  final _FeedItemModel _self;
  final $Res Function(_FeedItemModel) _then;

/// Create a copy of FeedItemModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? summary = null,Object? details = null,Object? category = null,Object? status = null,Object? latencyMs = null,Object? uptimePercent = null,Object? updatedAt = null,}) {
  return _then(_FeedItemModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,details: null == details ? _self.details : details // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,latencyMs: null == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int,uptimePercent: null == uptimePercent ? _self.uptimePercent : uptimePercent // ignore: cast_nullable_to_non_nullable
as double,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
