import '../task/task.dart';

/// 태스크 하나가 달력 위에서 차지할 구간.
///
/// [openEnded]가 true면 마감일이 없다는 뜻이다 — 막대가 미래로 계속
/// 이어진다는 표시로, 렌더러가 이 값을 보고 끝 쪽에 continuation 표시를
/// 그릴 수 있게 한다. `bar_layout.dart`의 `continuesAfter`와는 다른
/// 레이어의 정보다: `continuesAfter`는 그리기 창(window)에 걸려 잘렸는지를
/// 말하고, 여기 [openEnded]는 태스크 자체가 원래 끝이 없다는 뜻이다.
({DateTime start, DateTime end, bool openEnded})? taskSpanOf(Task task) {
  final start = task.startDate;
  final due = task.dueDate;

  if (start != null && due != null) {
    // 마감일이 시작일보다 앞서는(뒤집힌) 태스크는 하루짜리 막대로
    // 눌러 담는다 — end가 start보다 앞서는 구간은 어디서도 만들지 않는다.
    if (due.isBefore(start)) {
      return (start: start, end: start, openEnded: false);
    }
    return (start: start, end: due, openEnded: false);
  }

  if (start == null && due != null) {
    return (start: due, end: due, openEnded: false);
  }

  if (start != null && due == null) {
    return (start: start, end: start, openEnded: true);
  }

  // start == null && due == null — Unscheduled.
  return null;
}
