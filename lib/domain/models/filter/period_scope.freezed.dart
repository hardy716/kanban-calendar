// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'period_scope.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PeriodScope {

 PeriodUnit get unit; DateTime get anchor;
/// Create a copy of PeriodScope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PeriodScopeCopyWith<PeriodScope> get copyWith => _$PeriodScopeCopyWithImpl<PeriodScope>(this as PeriodScope, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PeriodScope&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.anchor, anchor) || other.anchor == anchor));
}


@override
int get hashCode => Object.hash(runtimeType,unit,anchor);

@override
String toString() {
  return 'PeriodScope(unit: $unit, anchor: $anchor)';
}


}

/// @nodoc
abstract mixin class $PeriodScopeCopyWith<$Res>  {
  factory $PeriodScopeCopyWith(PeriodScope value, $Res Function(PeriodScope) _then) = _$PeriodScopeCopyWithImpl;
@useResult
$Res call({
 PeriodUnit unit, DateTime anchor
});




}
/// @nodoc
class _$PeriodScopeCopyWithImpl<$Res>
    implements $PeriodScopeCopyWith<$Res> {
  _$PeriodScopeCopyWithImpl(this._self, this._then);

  final PeriodScope _self;
  final $Res Function(PeriodScope) _then;

/// Create a copy of PeriodScope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? unit = null,Object? anchor = null,}) {
  return _then(_self.copyWith(
unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as PeriodUnit,anchor: null == anchor ? _self.anchor : anchor // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PeriodScope].
extension PeriodScopePatterns on PeriodScope {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PeriodScope value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PeriodScope() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PeriodScope value)  $default,){
final _that = this;
switch (_that) {
case _PeriodScope():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PeriodScope value)?  $default,){
final _that = this;
switch (_that) {
case _PeriodScope() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PeriodUnit unit,  DateTime anchor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PeriodScope() when $default != null:
return $default(_that.unit,_that.anchor);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PeriodUnit unit,  DateTime anchor)  $default,) {final _that = this;
switch (_that) {
case _PeriodScope():
return $default(_that.unit,_that.anchor);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PeriodUnit unit,  DateTime anchor)?  $default,) {final _that = this;
switch (_that) {
case _PeriodScope() when $default != null:
return $default(_that.unit,_that.anchor);case _:
  return null;

}
}

}

/// @nodoc


class _PeriodScope extends PeriodScope {
  const _PeriodScope({required this.unit, required this.anchor}): super._();
  

@override final  PeriodUnit unit;
@override final  DateTime anchor;

/// Create a copy of PeriodScope
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PeriodScopeCopyWith<_PeriodScope> get copyWith => __$PeriodScopeCopyWithImpl<_PeriodScope>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PeriodScope&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.anchor, anchor) || other.anchor == anchor));
}


@override
int get hashCode => Object.hash(runtimeType,unit,anchor);

@override
String toString() {
  return 'PeriodScope(unit: $unit, anchor: $anchor)';
}


}

/// @nodoc
abstract mixin class _$PeriodScopeCopyWith<$Res> implements $PeriodScopeCopyWith<$Res> {
  factory _$PeriodScopeCopyWith(_PeriodScope value, $Res Function(_PeriodScope) _then) = __$PeriodScopeCopyWithImpl;
@override @useResult
$Res call({
 PeriodUnit unit, DateTime anchor
});




}
/// @nodoc
class __$PeriodScopeCopyWithImpl<$Res>
    implements _$PeriodScopeCopyWith<$Res> {
  __$PeriodScopeCopyWithImpl(this._self, this._then);

  final _PeriodScope _self;
  final $Res Function(_PeriodScope) _then;

/// Create a copy of PeriodScope
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? unit = null,Object? anchor = null,}) {
  return _then(_PeriodScope(
unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as PeriodUnit,anchor: null == anchor ? _self.anchor : anchor // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
