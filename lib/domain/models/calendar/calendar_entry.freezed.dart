// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'calendar_entry.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CalendarEntry {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CalendarEntry);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'CalendarEntry()';
}


}

/// @nodoc
class $CalendarEntryCopyWith<$Res>  {
$CalendarEntryCopyWith(CalendarEntry _, $Res Function(CalendarEntry) __);
}


/// Adds pattern-matching-related methods to [CalendarEntry].
extension CalendarEntryPatterns on CalendarEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CardEntry value)?  card,TResult Function( HistoryEntry value)?  history,TResult Function( GhostEntry value)?  ghost,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CardEntry() when card != null:
return card(_that);case HistoryEntry() when history != null:
return history(_that);case GhostEntry() when ghost != null:
return ghost(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CardEntry value)  card,required TResult Function( HistoryEntry value)  history,required TResult Function( GhostEntry value)  ghost,}){
final _that = this;
switch (_that) {
case CardEntry():
return card(_that);case HistoryEntry():
return history(_that);case GhostEntry():
return ghost(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CardEntry value)?  card,TResult? Function( HistoryEntry value)?  history,TResult? Function( GhostEntry value)?  ghost,}){
final _that = this;
switch (_that) {
case CardEntry() when card != null:
return card(_that);case HistoryEntry() when history != null:
return history(_that);case GhostEntry() when ghost != null:
return ghost(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Task task)?  card,TResult Function( TaskHistory history)?  history,TResult Function( String seriesId,  String boardId,  String title,  DateTime date)?  ghost,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CardEntry() when card != null:
return card(_that.task);case HistoryEntry() when history != null:
return history(_that.history);case GhostEntry() when ghost != null:
return ghost(_that.seriesId,_that.boardId,_that.title,_that.date);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Task task)  card,required TResult Function( TaskHistory history)  history,required TResult Function( String seriesId,  String boardId,  String title,  DateTime date)  ghost,}) {final _that = this;
switch (_that) {
case CardEntry():
return card(_that.task);case HistoryEntry():
return history(_that.history);case GhostEntry():
return ghost(_that.seriesId,_that.boardId,_that.title,_that.date);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Task task)?  card,TResult? Function( TaskHistory history)?  history,TResult? Function( String seriesId,  String boardId,  String title,  DateTime date)?  ghost,}) {final _that = this;
switch (_that) {
case CardEntry() when card != null:
return card(_that.task);case HistoryEntry() when history != null:
return history(_that.history);case GhostEntry() when ghost != null:
return ghost(_that.seriesId,_that.boardId,_that.title,_that.date);case _:
  return null;

}
}

}

/// @nodoc


class CardEntry extends CalendarEntry {
  const CardEntry(this.task): super._();
  

 final  Task task;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CardEntryCopyWith<CardEntry> get copyWith => _$CardEntryCopyWithImpl<CardEntry>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CardEntry&&(identical(other.task, task) || other.task == task));
}


@override
int get hashCode => Object.hash(runtimeType,task);

@override
String toString() {
  return 'CalendarEntry.card(task: $task)';
}


}

/// @nodoc
abstract mixin class $CardEntryCopyWith<$Res> implements $CalendarEntryCopyWith<$Res> {
  factory $CardEntryCopyWith(CardEntry value, $Res Function(CardEntry) _then) = _$CardEntryCopyWithImpl;
@useResult
$Res call({
 Task task
});


$TaskCopyWith<$Res> get task;

}
/// @nodoc
class _$CardEntryCopyWithImpl<$Res>
    implements $CardEntryCopyWith<$Res> {
  _$CardEntryCopyWithImpl(this._self, this._then);

  final CardEntry _self;
  final $Res Function(CardEntry) _then;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? task = null,}) {
  return _then(CardEntry(
null == task ? _self.task : task // ignore: cast_nullable_to_non_nullable
as Task,
  ));
}

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TaskCopyWith<$Res> get task {
  
  return $TaskCopyWith<$Res>(_self.task, (value) {
    return _then(_self.copyWith(task: value));
  });
}
}

/// @nodoc


class HistoryEntry extends CalendarEntry {
  const HistoryEntry(this.history): super._();
  

 final  TaskHistory history;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HistoryEntryCopyWith<HistoryEntry> get copyWith => _$HistoryEntryCopyWithImpl<HistoryEntry>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HistoryEntry&&(identical(other.history, history) || other.history == history));
}


@override
int get hashCode => Object.hash(runtimeType,history);

@override
String toString() {
  return 'CalendarEntry.history(history: $history)';
}


}

/// @nodoc
abstract mixin class $HistoryEntryCopyWith<$Res> implements $CalendarEntryCopyWith<$Res> {
  factory $HistoryEntryCopyWith(HistoryEntry value, $Res Function(HistoryEntry) _then) = _$HistoryEntryCopyWithImpl;
@useResult
$Res call({
 TaskHistory history
});


$TaskHistoryCopyWith<$Res> get history;

}
/// @nodoc
class _$HistoryEntryCopyWithImpl<$Res>
    implements $HistoryEntryCopyWith<$Res> {
  _$HistoryEntryCopyWithImpl(this._self, this._then);

  final HistoryEntry _self;
  final $Res Function(HistoryEntry) _then;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? history = null,}) {
  return _then(HistoryEntry(
null == history ? _self.history : history // ignore: cast_nullable_to_non_nullable
as TaskHistory,
  ));
}

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TaskHistoryCopyWith<$Res> get history {
  
  return $TaskHistoryCopyWith<$Res>(_self.history, (value) {
    return _then(_self.copyWith(history: value));
  });
}
}

/// @nodoc


class GhostEntry extends CalendarEntry {
  const GhostEntry({required this.seriesId, required this.boardId, required this.title, required this.date}): super._();
  

 final  String seriesId;
 final  String boardId;
 final  String title;
 final  DateTime date;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GhostEntryCopyWith<GhostEntry> get copyWith => _$GhostEntryCopyWithImpl<GhostEntry>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GhostEntry&&(identical(other.seriesId, seriesId) || other.seriesId == seriesId)&&(identical(other.boardId, boardId) || other.boardId == boardId)&&(identical(other.title, title) || other.title == title)&&(identical(other.date, date) || other.date == date));
}


@override
int get hashCode => Object.hash(runtimeType,seriesId,boardId,title,date);

@override
String toString() {
  return 'CalendarEntry.ghost(seriesId: $seriesId, boardId: $boardId, title: $title, date: $date)';
}


}

/// @nodoc
abstract mixin class $GhostEntryCopyWith<$Res> implements $CalendarEntryCopyWith<$Res> {
  factory $GhostEntryCopyWith(GhostEntry value, $Res Function(GhostEntry) _then) = _$GhostEntryCopyWithImpl;
@useResult
$Res call({
 String seriesId, String boardId, String title, DateTime date
});




}
/// @nodoc
class _$GhostEntryCopyWithImpl<$Res>
    implements $GhostEntryCopyWith<$Res> {
  _$GhostEntryCopyWithImpl(this._self, this._then);

  final GhostEntry _self;
  final $Res Function(GhostEntry) _then;

/// Create a copy of CalendarEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? seriesId = null,Object? boardId = null,Object? title = null,Object? date = null,}) {
  return _then(GhostEntry(
seriesId: null == seriesId ? _self.seriesId : seriesId // ignore: cast_nullable_to_non_nullable
as String,boardId: null == boardId ? _self.boardId : boardId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
