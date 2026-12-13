import '../../../utils/dates.dart';
import '../../models/calendar/bar_layout.dart';
import '../../models/calendar/calendar_entry.dart';
import '../../models/filter/period_scope.dart';

/// 달력 그리드 한 줄. [spans]는 이미 레인이 배치된 막대들이다.
typedef CalendarRow = ({
  DateTime start,
  DateTime end,
  List<PlacedSpan<CalendarEntry>> spans,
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
///
/// 페이로드는 [CalendarEntry]다 — 과거(히스토리)·현재(카드)·미래(고스트)
/// 세 계층을 한 배치 알고리즘으로 섞어 그린다. 배치 로직([placeSpans]) 자체는
/// 이미 제네릭이라 손대지 않았다 — 바뀐 것은 무엇을 담느냐뿐이다.
class CalendarRowsUseCase {
  const CalendarRowsUseCase();

  /// month는 6줄 각각을 **독립적으로** 배치한다 — 줄마다 따로
  /// [placeSpans]를 불러야 여러 줄에 걸친 막대가 같은 레인을 유지한다.
  /// week/day는 줄이 하나뿐이라 한 번만 부른다.
  ///
  /// 날짜가 하나도 없는 항목([CalendarEntry.start]/[CalendarEntry.end]가
  /// null)은 어느 줄에도 들어가지 않는다. 그런 항목을 따로 보여주는 책임은
  /// 호출부에 있다 — 지금은 카드([CardEntry])만 날짜가 없을 수 있다.
  List<CalendarRow> call({
    required List<CalendarEntry> entries,
    required PeriodUnit mode,
    required DateTime anchor,
  }) {
    final spans = <Span<CalendarEntry>>[
      for (final entry in entries)
        if (entry.start case final start?)
          if (entry.end case final end?)
            (payload: entry, start: start, end: end),
    ];

    return [
      for (final window in windows(mode, anchor))
        (
          start: window.start,
          end: window.end,
          spans: placeSpans(spans, window.start, window.end, (e) => e.layoutKey),
        ),
    ];
  }

  /// 뷰 모드·기준일이 덮는 창 경계.
  ///
  /// **공개 메서드다.** [CalendarViewModel]이 히스토리를 읽을 범위를 정할 때
  /// 이 식을 그대로 불러 쓴다 — 복제하면 읽는 범위와 그리는 범위가 어긋나고,
  /// 그러면 달력에 막대가 비거나(읽은 범위가 좁음) 과도하게 읽는다(넓음).
  ///
  /// **년은 빈 목록을 돌려준다.** 년 뷰는 줄 기반이 아니다 — 일자별 점을
  /// 찍는 `year_grid`가 따로 그린다(그 위젯 안에서는 `placeSpans`의 레인
  /// 배치가 필요 없다). 빈 목록은 "이 단위는 줄 기반이 아니다"를 뜻하고,
  /// 호출부(`calendar_view.dart`)가 그 신호를 보고 년 전용 위젯으로
  /// 분기한다.
  List<({DateTime start, DateTime end})> windows(
    PeriodUnit mode,
    DateTime anchor,
  ) {
    switch (mode) {
      case PeriodUnit.year:
        return const [];
      case PeriodUnit.month:
        return monthWeekRows(anchor);
      case PeriodUnit.week:
        final start = startOfWeek(anchor);
        return [(start: start, end: addDays(start, 6))];
      case PeriodUnit.day:
        return [(start: dateOnly(anchor), end: dateOnly(anchor))];
    }
  }
}
