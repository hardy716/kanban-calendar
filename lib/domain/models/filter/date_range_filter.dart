import 'package:freezed_annotation/freezed_annotation.dart';

import '../task/task.dart';

part 'date_range_filter.freezed.dart';

/// 태스크 기간과 겹치는지 판정하는 날짜 범위 필터.
///
/// [from]과 [to]는 각각 생략할 수 있고, 생략하면 그 방향으로 열린 구간이 된다.
@freezed
sealed class DateRangeFilter with _$DateRangeFilter {
  const DateRangeFilter._();

  const factory DateRangeFilter({DateTime? from, DateTime? to}) =
      _DateRangeFilter;

  bool get isActive => from != null || to != null;

  /// 태스크 기간 [startDate, dueDate]가 이 범위와 겹치면 true.
  ///
  /// 태스크 쪽 날짜도 열린 구간으로 취급한다 — 시작일이 없으면 과거로 열리고,
  /// 마감일이 없으면 미래로 열린다. 그래서 별도 분기 없이 아래 두 줄이
  /// 네 가지 조합(둘 다 있음/시작만/마감만/없음)을 모두 처리한다.
  bool matches(Task task) {
    // freezed 게터는 null 승격이 되지 않으므로 지역 변수로 받는다.
    final f = from;
    final t = to;
    if (f == null && t == null) return true;

    final start = task.startDate;
    final due = task.dueDate;
    if (start == null && due == null) return false;

    // 태스크 기간의 끝이 범위 시작보다 앞서면 겹치지 않는다.
    if (f != null && due != null && due.isBefore(f)) return false;
    // 태스크 기간의 시작이 범위 끝보다 뒤면 겹치지 않는다.
    if (t != null && start != null && start.isAfter(t)) return false;

    return true;
  }
}
