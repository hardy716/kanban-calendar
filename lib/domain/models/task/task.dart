import 'package:freezed_annotation/freezed_annotation.dart';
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
