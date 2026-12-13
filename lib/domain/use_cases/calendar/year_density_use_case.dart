import '../../../utils/dates.dart';
import '../../models/calendar/calendar_entry.dart';

/// 년 뷰가 점을 찍을 날짜들.
///
/// **불리언이다 — 개수를 세지 않는다.** 년 뷰가 막대를 그리지 않는 이유가
/// 이것이다: 매일 반복 하나만 있어도 365개의 막대를 레인 배치하려 들고,
/// 미니 월 그리드의 칸에는 그릴 자리가 없다. "이 날 뭔가 있나"만 알면
/// 점 하나를 찍을 수 있고, 탭하면 월·일 모드로 들어가 자세히 본다.
///
/// 비용이 항목 수 × 그 항목이 걸친 일수에 선형이다. `placeSpans`의
/// 레인 배치를 돌리지 않으므로 년 범위에서도 가볍다.
class YearDensityUseCase {
  const YearDensityUseCase();

  /// 한 항목이 덮을 수 있는 최대 일수. 방어선이다 — 시작일이 1970년인
  /// 문서가 섞여 있어도 한 해를 넘겨 돌지 않는다. 윤년(366일)까지
  /// 클램프 없이 한 바퀴 돌 여유를 둔 값이다.
  static const int _maxDaysPerEntry = 366;

  Set<DateTime> call({
    required List<CalendarEntry> entries,
    required int year,
  }) {
    final first = DateTime(year, 1, 1);
    final last = DateTime(year, 12, 31);
    final days = <DateTime>{};

    for (final entry in entries) {
      final start = entry.start;
      final end = entry.end;
      if (start == null || end == null) continue;

      // 해의 경계로 잘라 넣는다. 해를 걸친 태스크는 이쪽 조각만 센다.
      //
      // `dateOnly`를 여기서 다시 거는 이유: [CalendarEntry.start]/[end]는
      // 카드([CardEntry])일 때 `task.startDate`/`dueDate`를 그대로 돌려줘
      // 시각 성분이 남아 있을 수 있다(히스토리·고스트는 이미 자정으로
      // 정규화해 돌려준다 — 그 getter의 분기 참고). 자정을 안 걸면 예를
      // 들어 `12/31 23:00` 시작이 `isBefore(first)` 판정에서 자정 기준
      // 경계와 어긋나는 결과를 낼 수 있다.
      var cursor = start.isBefore(first) ? first : dateOnly(start);
      final stop = end.isAfter(last) ? last : dateOnly(end);
      if (cursor.isAfter(stop)) continue;

      for (var i = 0; i <= _maxDaysPerEntry; i++) {
        if (cursor.isAfter(stop)) break;
        days.add(cursor);
        cursor = addDays(cursor, 1);
      }
    }

    return days;
  }
}
