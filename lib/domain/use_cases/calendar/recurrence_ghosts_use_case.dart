import '../../../utils/dates.dart';
import '../../models/calendar/calendar_entry.dart';
import '../../models/task/task.dart';

/// 반복 태스크의 **미래 회차**를 보이는 범위만큼 펼친다.
///
/// 문서를 읽지도 쓰지도 않는다 — 규칙이 이미 카드에 실려 흐르고 있으므로
/// 순수 계산이다. 이것이 "달력에서 생일이 미리 보인다"를 공짜로 만든다.
///
/// 카드 자신의 날짜는 펼치지 않는다. 그 자리는 실제 `Task`가 차지하고,
/// 겹치면 **카드가 이긴다**(스펙 §5.3).
///
/// 상한을 두지 않는 이유: 범위 자체가 회차 수를 묶는다. 월 모드 × 매일
/// 반복은 최대 31개다.
///
/// **년 모드도 이 UseCase를 부른다.** 막대를 그리지 않을 뿐(년은
/// `year_grid`가 "이 날 뭔가 있나" 불리언만 찍는다) 그 불리언을 채우려면
/// 결국 그 해의 고스트가 어느 날에 떨어지는지 알아야 하고, 그걸 아는
/// 유일한 길이 이 펼치기다. 범위가 최대 366일(윤년)로 늘어났을 뿐이고,
/// [_maxPerSeries](400)는 매일 반복이 1년 내내 돌아도 여유가 있다.
class RecurrenceGhostsUseCase {
  const RecurrenceGhostsUseCase();

  /// 한 시리즈에서 펼칠 수 있는 최대 회차 수. 무한 루프 방어선이다 —
  /// `nextAfter`가 전진하지 않는 규칙이 문서에 들어 있어도 여기서 멈춘다.
  /// 매일 반복 × 1년(366)에 여유를 둔 값이다.
  static const int _maxPerSeries = 400;

  List<CalendarEntry> call({
    required List<Task> tasks,
    required DateTime from,
    required DateTime to,
  }) {
    final rangeStart = dateOnly(from);
    final rangeEnd = dateOnly(to);
    final entries = <CalendarEntry>[];

    for (final task in tasks) {
      final recurrence = task.recurrence;
      final due = task.dueDate;
      if (recurrence == null || due == null) continue;

      final until = task.recurrenceUntil;
      var current = dateOnly(due);

      for (var i = 0; i < _maxPerSeries; i++) {
        final next = recurrence.nextAfter(current);
        if (!next.isAfter(current)) break; // 전진하지 않는 규칙 — 포기한다
        current = next;

        if (until != null && current.isAfter(dateOnly(until))) break;
        if (current.isAfter(rangeEnd)) break;
        if (current.isBefore(rangeStart)) continue; // 범위에 닿기 전까지 건너뛴다

        entries.add(CalendarEntry.ghost(
          seriesId: task.id,
          boardId: task.boardId,
          title: task.title,
          date: current,
        ));
      }
    }

    return entries;
  }
}
