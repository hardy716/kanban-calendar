// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'recurrence.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Recurrence {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Recurrence);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'Recurrence()';
}


}

/// @nodoc
class $RecurrenceCopyWith<$Res>  {
$RecurrenceCopyWith(Recurrence _, $Res Function(Recurrence) __);
}


/// Adds pattern-matching-related methods to [Recurrence].
extension RecurrencePatterns on Recurrence {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( DailyRecurrence value)?  daily,TResult Function( WeeklyRecurrence value)?  weekly,TResult Function( MonthlyRecurrence value)?  monthly,TResult Function( YearlyRecurrence value)?  yearly,required TResult orElse(),}){
final _that = this;
switch (_that) {
case DailyRecurrence() when daily != null:
return daily(_that);case WeeklyRecurrence() when weekly != null:
return weekly(_that);case MonthlyRecurrence() when monthly != null:
return monthly(_that);case YearlyRecurrence() when yearly != null:
return yearly(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( DailyRecurrence value)  daily,required TResult Function( WeeklyRecurrence value)  weekly,required TResult Function( MonthlyRecurrence value)  monthly,required TResult Function( YearlyRecurrence value)  yearly,}){
final _that = this;
switch (_that) {
case DailyRecurrence():
return daily(_that);case WeeklyRecurrence():
return weekly(_that);case MonthlyRecurrence():
return monthly(_that);case YearlyRecurrence():
return yearly(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( DailyRecurrence value)?  daily,TResult? Function( WeeklyRecurrence value)?  weekly,TResult? Function( MonthlyRecurrence value)?  monthly,TResult? Function( YearlyRecurrence value)?  yearly,}){
final _that = this;
switch (_that) {
case DailyRecurrence() when daily != null:
return daily(_that);case WeeklyRecurrence() when weekly != null:
return weekly(_that);case MonthlyRecurrence() when monthly != null:
return monthly(_that);case YearlyRecurrence() when yearly != null:
return yearly(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  daily,TResult Function( Set<int> weekdays)?  weekly,TResult Function( int dayOfMonth)?  monthly,TResult Function( int month,  int day)?  yearly,required TResult orElse(),}) {final _that = this;
switch (_that) {
case DailyRecurrence() when daily != null:
return daily();case WeeklyRecurrence() when weekly != null:
return weekly(_that.weekdays);case MonthlyRecurrence() when monthly != null:
return monthly(_that.dayOfMonth);case YearlyRecurrence() when yearly != null:
return yearly(_that.month,_that.day);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  daily,required TResult Function( Set<int> weekdays)  weekly,required TResult Function( int dayOfMonth)  monthly,required TResult Function( int month,  int day)  yearly,}) {final _that = this;
switch (_that) {
case DailyRecurrence():
return daily();case WeeklyRecurrence():
return weekly(_that.weekdays);case MonthlyRecurrence():
return monthly(_that.dayOfMonth);case YearlyRecurrence():
return yearly(_that.month,_that.day);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  daily,TResult? Function( Set<int> weekdays)?  weekly,TResult? Function( int dayOfMonth)?  monthly,TResult? Function( int month,  int day)?  yearly,}) {final _that = this;
switch (_that) {
case DailyRecurrence() when daily != null:
return daily();case WeeklyRecurrence() when weekly != null:
return weekly(_that.weekdays);case MonthlyRecurrence() when monthly != null:
return monthly(_that.dayOfMonth);case YearlyRecurrence() when yearly != null:
return yearly(_that.month,_that.day);case _:
  return null;

}
}

}

/// @nodoc


class DailyRecurrence extends Recurrence {
  const DailyRecurrence(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DailyRecurrence);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'Recurrence.daily()';
}


}




/// @nodoc


class WeeklyRecurrence extends Recurrence {
  const WeeklyRecurrence({required final  Set<int> weekdays}): _weekdays = weekdays,super._();
  

 final  Set<int> _weekdays;
 Set<int> get weekdays {
  if (_weekdays is EqualUnmodifiableSetView) return _weekdays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_weekdays);
}


/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WeeklyRecurrenceCopyWith<WeeklyRecurrence> get copyWith => _$WeeklyRecurrenceCopyWithImpl<WeeklyRecurrence>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WeeklyRecurrence&&const DeepCollectionEquality().equals(other._weekdays, _weekdays));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_weekdays));

@override
String toString() {
  return 'Recurrence.weekly(weekdays: $weekdays)';
}


}

/// @nodoc
abstract mixin class $WeeklyRecurrenceCopyWith<$Res> implements $RecurrenceCopyWith<$Res> {
  factory $WeeklyRecurrenceCopyWith(WeeklyRecurrence value, $Res Function(WeeklyRecurrence) _then) = _$WeeklyRecurrenceCopyWithImpl;
@useResult
$Res call({
 Set<int> weekdays
});




}
/// @nodoc
class _$WeeklyRecurrenceCopyWithImpl<$Res>
    implements $WeeklyRecurrenceCopyWith<$Res> {
  _$WeeklyRecurrenceCopyWithImpl(this._self, this._then);

  final WeeklyRecurrence _self;
  final $Res Function(WeeklyRecurrence) _then;

/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? weekdays = null,}) {
  return _then(WeeklyRecurrence(
weekdays: null == weekdays ? _self._weekdays : weekdays // ignore: cast_nullable_to_non_nullable
as Set<int>,
  ));
}


}

/// @nodoc


class MonthlyRecurrence extends Recurrence {
  const MonthlyRecurrence({required this.dayOfMonth}): super._();
  

 final  int dayOfMonth;

/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MonthlyRecurrenceCopyWith<MonthlyRecurrence> get copyWith => _$MonthlyRecurrenceCopyWithImpl<MonthlyRecurrence>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MonthlyRecurrence&&(identical(other.dayOfMonth, dayOfMonth) || other.dayOfMonth == dayOfMonth));
}


@override
int get hashCode => Object.hash(runtimeType,dayOfMonth);

@override
String toString() {
  return 'Recurrence.monthly(dayOfMonth: $dayOfMonth)';
}


}

/// @nodoc
abstract mixin class $MonthlyRecurrenceCopyWith<$Res> implements $RecurrenceCopyWith<$Res> {
  factory $MonthlyRecurrenceCopyWith(MonthlyRecurrence value, $Res Function(MonthlyRecurrence) _then) = _$MonthlyRecurrenceCopyWithImpl;
@useResult
$Res call({
 int dayOfMonth
});




}
/// @nodoc
class _$MonthlyRecurrenceCopyWithImpl<$Res>
    implements $MonthlyRecurrenceCopyWith<$Res> {
  _$MonthlyRecurrenceCopyWithImpl(this._self, this._then);

  final MonthlyRecurrence _self;
  final $Res Function(MonthlyRecurrence) _then;

/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? dayOfMonth = null,}) {
  return _then(MonthlyRecurrence(
dayOfMonth: null == dayOfMonth ? _self.dayOfMonth : dayOfMonth // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class YearlyRecurrence extends Recurrence {
  const YearlyRecurrence({required this.month, required this.day}): super._();
  

 final  int month;
 final  int day;

/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$YearlyRecurrenceCopyWith<YearlyRecurrence> get copyWith => _$YearlyRecurrenceCopyWithImpl<YearlyRecurrence>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is YearlyRecurrence&&(identical(other.month, month) || other.month == month)&&(identical(other.day, day) || other.day == day));
}


@override
int get hashCode => Object.hash(runtimeType,month,day);

@override
String toString() {
  return 'Recurrence.yearly(month: $month, day: $day)';
}


}

/// @nodoc
abstract mixin class $YearlyRecurrenceCopyWith<$Res> implements $RecurrenceCopyWith<$Res> {
  factory $YearlyRecurrenceCopyWith(YearlyRecurrence value, $Res Function(YearlyRecurrence) _then) = _$YearlyRecurrenceCopyWithImpl;
@useResult
$Res call({
 int month, int day
});




}
/// @nodoc
class _$YearlyRecurrenceCopyWithImpl<$Res>
    implements $YearlyRecurrenceCopyWith<$Res> {
  _$YearlyRecurrenceCopyWithImpl(this._self, this._then);

  final YearlyRecurrence _self;
  final $Res Function(YearlyRecurrence) _then;

/// Create a copy of Recurrence
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? month = null,Object? day = null,}) {
  return _then(YearlyRecurrence(
month: null == month ? _self.month : month // ignore: cast_nullable_to_non_nullable
as int,day: null == day ? _self.day : day // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
