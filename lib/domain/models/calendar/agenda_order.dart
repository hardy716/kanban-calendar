import '../task/task.dart';

/// day 모드 목록에서 태스크 하나를 다른 태스크와 비교한다.
///
/// `status.index` 오름차순이 먼저고, 같은 status 안에서는 `title` 오름차순이다.
/// `placeSpans`(bar_layout.dart)는 시작일 오름차순→끝일 내림차순을 1·2순위
/// 타이브레이크로 쓰는데, 하루짜리 창에서는 모든 막대가 그 날 하루로 잘려
/// 두 키가 항상 같다 — 그래서 최종 타이브레이크인 `task.id`만 실질적으로
/// 순서를 정하게 된다(Firestore 문서 id는 사용자에게 사실상 무작위다). 이
/// 비교자는 그 자리를 대신해 day 모드 목록에만 적용된다.
///
/// `status.index`를 그대로 쓰므로 `TaskStatus`의 선언 순서(backlog, ready,
/// inProgress, inReview, done, fix)가 그대로 노출된다 — `fix`가 `done` 뒤에
/// 온다. 칸반 보드 칸 순서(`TaskStatus.values`를 좌→우로 그리는 것과 동일한
/// 순서, `pages/kanban/widgets/kanban_board_view.dart` 참고)와 일치시키려는
/// 의도적 선택이다. "작업 재개 필요"가 "완료" 뒤에 오는 게 이상해 보일 수
/// 있지만, 그걸 바꾸는 건 제품 결정이라 이 함수의 범위 밖이다.
///
/// Flutter나 위젯을 몰라야 위젯 테스트 하니스 없이 단위 테스트할 수 있다 —
/// 같은 레이어의 `domain/models/task`만 import한다(`task_span.dart`와 같은 간선).
int compareAgendaOrder(Task a, Task b) {
  final byStatus = a.status.index.compareTo(b.status.index);
  if (byStatus != 0) return byStatus;
  return a.title.compareTo(b.title);
}
