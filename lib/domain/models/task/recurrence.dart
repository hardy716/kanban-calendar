import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../utils/dates.dart';

part 'recurrence.freezed.dart';

/// 태스크가 반복되는 주기.
///
/// **시리즈당 카드는 1장이다.** 이 규칙은 회차 문서를 미리 만들지 않고,
/// `AdvanceRecurringTasksUseCase`가 날짜가 지날 때마다 카드 하나를 전진시킨다.
/// 칸반 제품 중 미래 회차를 미리 늘어놓는 곳이 없는 이유와 같다 — 열이 6개인
/// 이 앱에서는 backlog가 범람한다.
///
/// `간격`(격주·3일마다)과 횟수 기반 종료는 **의도적으로 없다.** 요청된 네
/// 형태가 전부 간격 1이고, 나중에 필드 추가만으로 들어온다.
@freezed
sealed class Recurrence with _$Recurrence {
  const Recurrence._();

  const factory Recurrence.daily() = DailyRecurrence;

  /// [weekdays]는 `DateTime.monday`(1) ~ `DateTime.sunday`(7).
  const factory Recurrence.weekly({required Set<int> weekdays}) =
      WeeklyRecurrence;

  /// [dayOfMonth]가 그 달에 없으면 마지막 날로 당긴다(31일 → 2월 28/29일).
  const factory Recurrence.monthly({required int dayOfMonth}) =
      MonthlyRecurrence;

  const factory Recurrence.yearly({required int month, required int day}) =
      YearlyRecurrence;

  /// [from] **다음**에 오는 회차. [from] 자신은 포함하지 않는다.
  ///
  /// 시계를 읽지 않는 순수 함수다 — `Task.isOverdueOn`과 같은 규율이고,
  /// 그래야 전진 엔진을 고정된 날짜로 테스트할 수 있다.
  ///
  /// 날짜 산술은 전부 `utils/dates.dart`를 거친다. `Duration` 가산을 쓰지
  /// 않는 이유(일광절약시각)와 월말 클램프가 왜 필요한지는 그 파일에 적혀 있다.
  DateTime nextAfter(DateTime from) {
    final d = dateOnly(from);
    return switch (this) {
      DailyRecurrence() => addDays(d, 1),
      WeeklyRecurrence(:final weekdays) => _nextWeekday(d, weekdays),
      MonthlyRecurrence(:final dayOfMonth) => _nextMonthly(d, dayOfMonth),
      YearlyRecurrence(:final month, :final day) => _nextYearly(d, month, day),
    };
  }

  /// 하루씩 최대 7번 전진하며 [weekdays]에 걸리는 첫 날을 찾는다.
  ///
  /// 산술로 유도하지 않는 이유는 요일 집합이 임의이기 때문이다 — 7번 안에
  /// 반드시 끝나므로(집합이 비어 있지 않은 한) 루프가 가장 읽기 쉽다.
  /// 빈 집합은 생성 UI가 막는다.
  DateTime _nextWeekday(DateTime from, Set<int> weekdays) {
    for (var i = 1; i <= 7; i++) {
      final candidate = addDays(from, i);
      if (weekdays.contains(candidate.weekday)) return candidate;
    }
    // 빈 집합이 여기까지 온 경우. 일주일 뒤로 두어 무한 루프를 막는다.
    return addDays(from, 7);
  }

  DateTime _nextMonthly(DateTime from, int dayOfMonth) {
    final clampedThisMonth = _clampToMonth(from.year, from.month, dayOfMonth);
    if (clampedThisMonth.isAfter(from)) return clampedThisMonth;

    final nextMonth = addMonths(DateTime(from.year, from.month), 1);
    return _clampToMonth(nextMonth.year, nextMonth.month, dayOfMonth);
  }

  DateTime _nextYearly(DateTime from, int month, int day) {
    final thisYear = _clampToMonth(from.year, month, day);
    if (thisYear.isAfter(from)) return thisYear;
    return _clampToMonth(from.year + 1, month, day);
  }

  /// [day]가 그 달에 없으면 마지막 날로 당긴다. 스펙 §4.4.
  ///
  /// 양쪽 끝을 모두 클램프하는 이유는 `DateTime` 생성자가 범위를 벗어난 day를
  /// **조용히 이웃 달로 정규화**하기 때문이다. `DateTime(2026, 12, 0)`은
  /// 11월 30일이 되므로, day가 0 이하이면 결과가 `from`보다 앞서거나 같아져
  /// `nextAfter`가 선언한 "다음 회차"라는 계약이 깨진다 — 실제로
  /// `monthly(dayOfMonth: 0)`은 같은 날짜를 영원히 돌려주는 고정점이었다.
  ///
  /// 큰 쪽(99일, 13월)은 이미 안전하다. `last` 가지를 타고 그 가지는
  /// 단조롭기 때문이다. 위험한 것은 0 이하뿐이다.
  DateTime _clampToMonth(int year, int month, int day) {
    final safeMonth = month < 1 ? 1 : (month > 12 ? 12 : month);
    final last = daysInMonth(year, safeMonth);
    final safeDay = day < 1 ? 1 : (day < last ? day : last);
    return DateTime(year, safeMonth, safeDay);
  }
}
