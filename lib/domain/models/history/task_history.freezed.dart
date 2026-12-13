// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'task_history.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TaskHistory {

/// `{seriesId}_{yyyyMMdd}`. 결정적이라 같은 회차를 두 번 기록할 수 없다.
 String get id; String get seriesId; String get boardId; String get title; DateTime get occurrenceDate; bool get done;
/// Create a copy of TaskHistory
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TaskHistoryCopyWith<TaskHistory> get copyWith => _$TaskHistoryCopyWithImpl<TaskHistory>(this as TaskHistory, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TaskHistory&&(identical(other.id, id) || other.id == id)&&(identical(other.seriesId, seriesId) || other.seriesId == seriesId)&&(identical(other.boardId, boardId) || other.boardId == boardId)&&(identical(other.title, title) || other.title == title)&&(identical(other.occurrenceDate, occurrenceDate) || other.occurrenceDate == occurrenceDate)&&(identical(other.done, done) || other.done == done));
}


@override
int get hashCode => Object.hash(runtimeType,id,seriesId,boardId,title,occurrenceDate,done);

@override
String toString() {
  return 'TaskHistory(id: $id, seriesId: $seriesId, boardId: $boardId, title: $title, occurrenceDate: $occurrenceDate, done: $done)';
}


}

/// @nodoc
abstract mixin class $TaskHistoryCopyWith<$Res>  {
  factory $TaskHistoryCopyWith(TaskHistory value, $Res Function(TaskHistory) _then) = _$TaskHistoryCopyWithImpl;
@useResult
$Res call({
 String id, String seriesId, String boardId, String title, DateTime occurrenceDate, bool done
});




}
/// @nodoc
class _$TaskHistoryCopyWithImpl<$Res>
    implements $TaskHistoryCopyWith<$Res> {
  _$TaskHistoryCopyWithImpl(this._self, this._then);

  final TaskHistory _self;
  final $Res Function(TaskHistory) _then;

/// Create a copy of TaskHistory
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? seriesId = null,Object? boardId = null,Object? title = null,Object? occurrenceDate = null,Object? done = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,seriesId: null == seriesId ? _self.seriesId : seriesId // ignore: cast_nullable_to_non_nullable
as String,boardId: null == boardId ? _self.boardId : boardId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,occurrenceDate: null == occurrenceDate ? _self.occurrenceDate : occurrenceDate // ignore: cast_nullable_to_non_nullable
as DateTime,done: null == done ? _self.done : done // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [TaskHistory].
extension TaskHistoryPatterns on TaskHistory {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TaskHistory value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TaskHistory() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TaskHistory value)  $default,){
final _that = this;
switch (_that) {
case _TaskHistory():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TaskHistory value)?  $default,){
final _that = this;
switch (_that) {
case _TaskHistory() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String seriesId,  String boardId,  String title,  DateTime occurrenceDate,  bool done)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TaskHistory() when $default != null:
return $default(_that.id,_that.seriesId,_that.boardId,_that.title,_that.occurrenceDate,_that.done);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String seriesId,  String boardId,  String title,  DateTime occurrenceDate,  bool done)  $default,) {final _that = this;
switch (_that) {
case _TaskHistory():
return $default(_that.id,_that.seriesId,_that.boardId,_that.title,_that.occurrenceDate,_that.done);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String seriesId,  String boardId,  String title,  DateTime occurrenceDate,  bool done)?  $default,) {final _that = this;
switch (_that) {
case _TaskHistory() when $default != null:
return $default(_that.id,_that.seriesId,_that.boardId,_that.title,_that.occurrenceDate,_that.done);case _:
  return null;

}
}

}

/// @nodoc


class _TaskHistory implements TaskHistory {
  const _TaskHistory({required this.id, required this.seriesId, required this.boardId, required this.title, required this.occurrenceDate, required this.done});
  

/// `{seriesId}_{yyyyMMdd}`. 결정적이라 같은 회차를 두 번 기록할 수 없다.
@override final  String id;
@override final  String seriesId;
@override final  String boardId;
@override final  String title;
@override final  DateTime occurrenceDate;
@override final  bool done;

/// Create a copy of TaskHistory
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TaskHistoryCopyWith<_TaskHistory> get copyWith => __$TaskHistoryCopyWithImpl<_TaskHistory>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TaskHistory&&(identical(other.id, id) || other.id == id)&&(identical(other.seriesId, seriesId) || other.seriesId == seriesId)&&(identical(other.boardId, boardId) || other.boardId == boardId)&&(identical(other.title, title) || other.title == title)&&(identical(other.occurrenceDate, occurrenceDate) || other.occurrenceDate == occurrenceDate)&&(identical(other.done, done) || other.done == done));
}


@override
int get hashCode => Object.hash(runtimeType,id,seriesId,boardId,title,occurrenceDate,done);

@override
String toString() {
  return 'TaskHistory(id: $id, seriesId: $seriesId, boardId: $boardId, title: $title, occurrenceDate: $occurrenceDate, done: $done)';
}


}

/// @nodoc
abstract mixin class _$TaskHistoryCopyWith<$Res> implements $TaskHistoryCopyWith<$Res> {
  factory _$TaskHistoryCopyWith(_TaskHistory value, $Res Function(_TaskHistory) _then) = __$TaskHistoryCopyWithImpl;
@override @useResult
$Res call({
 String id, String seriesId, String boardId, String title, DateTime occurrenceDate, bool done
});




}
/// @nodoc
class __$TaskHistoryCopyWithImpl<$Res>
    implements _$TaskHistoryCopyWith<$Res> {
  __$TaskHistoryCopyWithImpl(this._self, this._then);

  final _TaskHistory _self;
  final $Res Function(_TaskHistory) _then;

/// Create a copy of TaskHistory
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? seriesId = null,Object? boardId = null,Object? title = null,Object? occurrenceDate = null,Object? done = null,}) {
  return _then(_TaskHistory(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,seriesId: null == seriesId ? _self.seriesId : seriesId // ignore: cast_nullable_to_non_nullable
as String,boardId: null == boardId ? _self.boardId : boardId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,occurrenceDate: null == occurrenceDate ? _self.occurrenceDate : occurrenceDate // ignore: cast_nullable_to_non_nullable
as DateTime,done: null == done ? _self.done : done // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
