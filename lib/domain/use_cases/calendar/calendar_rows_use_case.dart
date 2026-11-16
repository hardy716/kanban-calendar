import '../../../utils/dates.dart';
import '../../models/calendar/bar_layout.dart';
import '../../models/calendar/calendar_view_mode.dart';
import '../../models/calendar/task_span.dart';
import '../../models/task/task.dart';

/// 달력 그리드 한 줄. [spans]는 이미 레인이 배치된 막대들이다.
typedef CalendarRow = ({
  DateTime start,
  DateTime end,
  List<PlacedSpan<Task>> spans,
});

/// 뷰 모드·기준 날짜를 받아 배치까지 끝난 줄 목록을 만든다.
///
/// UseCase인 이유는 계산이 지나치게 복잡하기 때문이다 — 공식 가이드가
/// UseCase를 두라는 두 번째 조건이다. 태스크를 구간으로 바꾸고, 모드에
/// 따라 창을 고르고, 창마다 클리핑·레인 배치를 돌리는 세 단계가 한
/// 덩어리로 묶여 있다. ViewModel 안에 두면 "줄이 왜 이렇게 나왔는지"를
/// Riverpod 컨테이너를 세워야만 확인할 수 있게 된다.
///
/// Riverpod을 모른다 — provider 배선(어떤 태스크 목록을 볼지, 결과를
/// 캐시할지)은 CalendarViewModel의 몫이다.
class CalendarRowsUseCase {
  const CalendarRowsUseCase();

  /// month는 6줄 각각을 **독립적으로** 배치한다 — 줄마다 따로
  /// [placeSpans]를 불러야 여러 줄에 걸친 막대가 같은 레인을 유지한다.
  /// week/day는 줄이 하나뿐이라 한 번만 부른다.
  ///
  /// 날짜가 하나도 없는 태스크([taskSpanOf]가 null)는 어느 줄에도 들어가지
  /// 않는다. 그런 태스크를 따로 보여주는 책임은 호출부에 있다.
  List<CalendarRow> call({
    required List<Task> tasks,
    required CalendarViewMode mode,
    required DateTime anchor,
  }) {
    final spans = <Span<Task>>[
      for (final task in tasks)
        if (taskSpanOf(task) case final span?)
          (payload: task, start: span.start, end: span.end),
    ];

    return [
      for (final window in _windows(mode, anchor))
        (
          start: window.start,
          end: window.end,
          spans: placeSpans(spans, window.start, window.end, (t) => t.id),
        ),
    ];
  }

  List<({DateTime start, DateTime end})> _windows(
    CalendarViewMode mode,
    DateTime anchor,
  ) {
    switch (mode) {
      case CalendarViewMode.month:
        return monthWeekRows(anchor);
      case CalendarViewMode.week:
        final start = startOfWeek(anchor);
        return [(start: start, end: addDays(start, 6))];
      case CalendarViewMode.day:
        return [(start: dateOnly(anchor), end: dateOnly(anchor))];
    }
  }
}
