/// 태스크가 놓인 칸. 칸반 보드의 열이자 달력 배지의 분류다.
///
/// **표시 문구를 들고 있지 않다.** 한때 각 값이 `label`('Backlog', 'In
/// Progress' …)을 생성자 인자로 받았는데, 그것은 영어 UI 문구가 도메인
/// 모델에 박혀 있다는 뜻이었다 — 한국어를 추가할 자리가 없었고, 열거형을
/// 보는 사람은 그 문구가 화면에 그대로 나간다는 사실을 알 수 없었다.
/// 지금은 `ui/core/ui/status_label.dart`가 로케일을 받아 문구를 고른다.
/// `AppError`(원인)와 `errorMessage`(문구)를 나눈 것과 같은 선이다.
///
/// 저장에는 [Enum.name]을 쓴다(`TaskStatus.values.byName`) — 표시 문구가
/// 아니라 식별자다. 그래서 라벨을 떼어내도 이미 저장된 문서는 그대로 읽힌다.
/// 값의 **이름**을 바꾸는 것은 반대로 마이그레이션이 필요한 변경이다.
///
/// 선언 순서가 칸반 열의 좌→우 순서다(`TaskStatus.values`를 그 순서로
/// 그린다). `domain/models/calendar/agenda_order.dart`도 같은 순서에 기댄다.
enum TaskStatus {
  backlog,
  ready,
  inProgress,
  inReview,
  done,
  fix,
}
