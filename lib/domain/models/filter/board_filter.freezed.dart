// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'board_filter.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BoardFilter {

 Set<String> get boardIds;
/// Create a copy of BoardFilter
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BoardFilterCopyWith<BoardFilter> get copyWith => _$BoardFilterCopyWithImpl<BoardFilter>(this as BoardFilter, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BoardFilter&&const DeepCollectionEquality().equals(other.boardIds, boardIds));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(boardIds));

@override
String toString() {
  return 'BoardFilter(boardIds: $boardIds)';
}


}

/// @nodoc
abstract mixin class $BoardFilterCopyWith<$Res>  {
  factory $BoardFilterCopyWith(BoardFilter value, $Res Function(BoardFilter) _then) = _$BoardFilterCopyWithImpl;
@useResult
$Res call({
 Set<String> boardIds
});




}
/// @nodoc
class _$BoardFilterCopyWithImpl<$Res>
    implements $BoardFilterCopyWith<$Res> {
  _$BoardFilterCopyWithImpl(this._self, this._then);

  final BoardFilter _self;
  final $Res Function(BoardFilter) _then;

/// Create a copy of BoardFilter
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? boardIds = null,}) {
  return _then(_self.copyWith(
boardIds: null == boardIds ? _self.boardIds : boardIds // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [BoardFilter].
extension BoardFilterPatterns on BoardFilter {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BoardFilter value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BoardFilter() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BoardFilter value)  $default,){
final _that = this;
switch (_that) {
case _BoardFilter():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BoardFilter value)?  $default,){
final _that = this;
switch (_that) {
case _BoardFilter() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Set<String> boardIds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BoardFilter() when $default != null:
return $default(_that.boardIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Set<String> boardIds)  $default,) {final _that = this;
switch (_that) {
case _BoardFilter():
return $default(_that.boardIds);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Set<String> boardIds)?  $default,) {final _that = this;
switch (_that) {
case _BoardFilter() when $default != null:
return $default(_that.boardIds);case _:
  return null;

}
}

}

/// @nodoc


class _BoardFilter extends BoardFilter {
  const _BoardFilter({final  Set<String> boardIds = const {}}): _boardIds = boardIds,super._();
  

 final  Set<String> _boardIds;
@override@JsonKey() Set<String> get boardIds {
  if (_boardIds is EqualUnmodifiableSetView) return _boardIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_boardIds);
}


/// Create a copy of BoardFilter
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BoardFilterCopyWith<_BoardFilter> get copyWith => __$BoardFilterCopyWithImpl<_BoardFilter>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BoardFilter&&const DeepCollectionEquality().equals(other._boardIds, _boardIds));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_boardIds));

@override
String toString() {
  return 'BoardFilter(boardIds: $boardIds)';
}


}

/// @nodoc
abstract mixin class _$BoardFilterCopyWith<$Res> implements $BoardFilterCopyWith<$Res> {
  factory _$BoardFilterCopyWith(_BoardFilter value, $Res Function(_BoardFilter) _then) = __$BoardFilterCopyWithImpl;
@override @useResult
$Res call({
 Set<String> boardIds
});




}
/// @nodoc
class __$BoardFilterCopyWithImpl<$Res>
    implements _$BoardFilterCopyWith<$Res> {
  __$BoardFilterCopyWithImpl(this._self, this._then);

  final _BoardFilter _self;
  final $Res Function(_BoardFilter) _then;

/// Create a copy of BoardFilter
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? boardIds = null,}) {
  return _then(_BoardFilter(
boardIds: null == boardIds ? _self._boardIds : boardIds // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}


}

// dart format on
