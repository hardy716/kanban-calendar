import 'package:freezed_annotation/freezed_annotation.dart';
import 'recurrence.dart';
import 'task_status.dart';

part 'task.freezed.dart';

@freezed
sealed class Task with _$Task {
  const Task._();

  const factory Task({
    required String id,
    required String title,
    @Default('') String description,
    required TaskStatus status,
    required String boardId,
    DateTime? startDate,
    DateTime? dueDate,
    required DateTime createdAt,
    DateTime? updatedAt,
    /// 반복 규칙. null이면 평범한 단발 태스크다.
    ///
    /// 시리즈당 카드가 1장이므로 **이 태스크 자체가 시리즈**고, 시리즈 id는
    /// 이 태스크의 [id]다. 별도 컬렉션을 두지 않는 이유 —
    /// 조인도, 고아 문서도, 추가 스트림도 생기지 않는다.
    Recurrence? recurrence,
    /// 반복 종료일. null이면 무한히 반복한다.
    DateTime? recurrenceUntil,
  }) = _Task;

  /// 마감일이 [today]보다 앞서고 아직 완료 상태가 아니면 true.
  ///
  /// '오늘'을 인자로 받아 시계를 직접 읽지 않는다 — 그래야 단위 테스트가 된다.
  /// [today]는 자정으로 정규화된 날짜를 넘긴다. 마감일이 오늘인 태스크는
  /// 아직 하루가 남았으므로 지난 것으로 보지 않는다.
  bool isOverdueOn(DateTime today) {
    final due = dueDate;
    if (due == null || status == TaskStatus.done) return false;
    return due.isBefore(today);
  }
}
