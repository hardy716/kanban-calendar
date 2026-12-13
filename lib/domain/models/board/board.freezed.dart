// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'board.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Board {

 String get id; String get name; String get ownerId; DateTime get createdAt; DateTime? get updatedAt; int? get colorValue;/// 이 보드가 속한 그룹. null이면 개인 보드다 — `groupId`의 유무가
/// 개인/그룹을 가르는 유일한 신호다(`ownerId`는 전송 레이어라 읽는
/// 쪽에서 매번 "group:" 접두사를 파싱하게 만들고 싶지 않다).
 String? get groupId;/// 이 보드를 읽을 수 있는 최소 역할. 개인 보드는 null — 역할 개념이
/// 아예 없다. 그룹 보드는 생성 시 반드시 값이 있어야 한다
/// (`firestore.rules`의 `validRole`이 쓰기에서 강제한다).
 GroupRole? get minRole;
/// Create a copy of Board
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BoardCopyWith<Board> get copyWith => _$BoardCopyWithImpl<Board>(this as Board, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Board&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.colorValue, colorValue) || other.colorValue == colorValue)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.minRole, minRole) || other.minRole == minRole));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,ownerId,createdAt,updatedAt,colorValue,groupId,minRole);

@override
String toString() {
  return 'Board(id: $id, name: $name, ownerId: $ownerId, createdAt: $createdAt, updatedAt: $updatedAt, colorValue: $colorValue, groupId: $groupId, minRole: $minRole)';
}


}

/// @nodoc
abstract mixin class $BoardCopyWith<$Res>  {
  factory $BoardCopyWith(Board value, $Res Function(Board) _then) = _$BoardCopyWithImpl;
@useResult
$Res call({
 String id, String name, String ownerId, DateTime createdAt, DateTime? updatedAt, int? colorValue, String? groupId, GroupRole? minRole
});




}
/// @nodoc
class _$BoardCopyWithImpl<$Res>
    implements $BoardCopyWith<$Res> {
  _$BoardCopyWithImpl(this._self, this._then);

  final Board _self;
  final $Res Function(Board) _then;

/// Create a copy of Board
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? ownerId = null,Object? createdAt = null,Object? updatedAt = freezed,Object? colorValue = freezed,Object? groupId = freezed,Object? minRole = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ownerId: null == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,colorValue: freezed == colorValue ? _self.colorValue : colorValue // ignore: cast_nullable_to_non_nullable
as int?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String?,minRole: freezed == minRole ? _self.minRole : minRole // ignore: cast_nullable_to_non_nullable
as GroupRole?,
  ));
}

}


/// Adds pattern-matching-related methods to [Board].
extension BoardPatterns on Board {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Board value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Board() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Board value)  $default,){
final _that = this;
switch (_that) {
case _Board():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Board value)?  $default,){
final _that = this;
switch (_that) {
case _Board() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String ownerId,  DateTime createdAt,  DateTime? updatedAt,  int? colorValue,  String? groupId,  GroupRole? minRole)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Board() when $default != null:
return $default(_that.id,_that.name,_that.ownerId,_that.createdAt,_that.updatedAt,_that.colorValue,_that.groupId,_that.minRole);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String ownerId,  DateTime createdAt,  DateTime? updatedAt,  int? colorValue,  String? groupId,  GroupRole? minRole)  $default,) {final _that = this;
switch (_that) {
case _Board():
return $default(_that.id,_that.name,_that.ownerId,_that.createdAt,_that.updatedAt,_that.colorValue,_that.groupId,_that.minRole);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String ownerId,  DateTime createdAt,  DateTime? updatedAt,  int? colorValue,  String? groupId,  GroupRole? minRole)?  $default,) {final _that = this;
switch (_that) {
case _Board() when $default != null:
return $default(_that.id,_that.name,_that.ownerId,_that.createdAt,_that.updatedAt,_that.colorValue,_that.groupId,_that.minRole);case _:
  return null;

}
}

}

/// @nodoc


class _Board implements Board {
  const _Board({required this.id, required this.name, required this.ownerId, required this.createdAt, this.updatedAt, this.colorValue, this.groupId, this.minRole});
  

@override final  String id;
@override final  String name;
@override final  String ownerId;
@override final  DateTime createdAt;
@override final  DateTime? updatedAt;
@override final  int? colorValue;
/// 이 보드가 속한 그룹. null이면 개인 보드다 — `groupId`의 유무가
/// 개인/그룹을 가르는 유일한 신호다(`ownerId`는 전송 레이어라 읽는
/// 쪽에서 매번 "group:" 접두사를 파싱하게 만들고 싶지 않다).
@override final  String? groupId;
/// 이 보드를 읽을 수 있는 최소 역할. 개인 보드는 null — 역할 개념이
/// 아예 없다. 그룹 보드는 생성 시 반드시 값이 있어야 한다
/// (`firestore.rules`의 `validRole`이 쓰기에서 강제한다).
@override final  GroupRole? minRole;

/// Create a copy of Board
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BoardCopyWith<_Board> get copyWith => __$BoardCopyWithImpl<_Board>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Board&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.colorValue, colorValue) || other.colorValue == colorValue)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.minRole, minRole) || other.minRole == minRole));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,ownerId,createdAt,updatedAt,colorValue,groupId,minRole);

@override
String toString() {
  return 'Board(id: $id, name: $name, ownerId: $ownerId, createdAt: $createdAt, updatedAt: $updatedAt, colorValue: $colorValue, groupId: $groupId, minRole: $minRole)';
}


}

/// @nodoc
abstract mixin class _$BoardCopyWith<$Res> implements $BoardCopyWith<$Res> {
  factory _$BoardCopyWith(_Board value, $Res Function(_Board) _then) = __$BoardCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String ownerId, DateTime createdAt, DateTime? updatedAt, int? colorValue, String? groupId, GroupRole? minRole
});




}
/// @nodoc
class __$BoardCopyWithImpl<$Res>
    implements _$BoardCopyWith<$Res> {
  __$BoardCopyWithImpl(this._self, this._then);

  final _Board _self;
  final $Res Function(_Board) _then;

/// Create a copy of Board
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? ownerId = null,Object? createdAt = null,Object? updatedAt = freezed,Object? colorValue = freezed,Object? groupId = freezed,Object? minRole = freezed,}) {
  return _then(_Board(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ownerId: null == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,colorValue: freezed == colorValue ? _self.colorValue : colorValue // ignore: cast_nullable_to_non_nullable
as int?,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String?,minRole: freezed == minRole ? _self.minRole : minRole // ignore: cast_nullable_to_non_nullable
as GroupRole?,
  ));
}


}

// dart format on
