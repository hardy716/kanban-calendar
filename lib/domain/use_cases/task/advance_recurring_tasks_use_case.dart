import 'package:logging/logging.dart';

import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../models/history/task_history.dart';
import '../../models/task/task.dart';
import '../../models/task/task_status.dart';

/// 회차 날짜가 지난 반복 태스크를 다음 회차로 전진시키고, 지나간 회차를
/// 히스토리에 남긴다.
///
/// **시리즈당 카드는 1장이다.** 이 UseCase가 그 한 장을 앞으로 민다 —
/// 회차마다 문서를 만들지 않는다.
///
/// UseCase인 이유는 Repository 둘을 가로지르기 때문이다(태스크를 고치고
/// 히스토리를 쓴다). `DeleteBoardWithTasksUseCase`와 같은 자리다.
///
/// [today]를 인자로 받아 시계를 직접 읽지 않는다 — `Task.isOverdueOn`과
/// 같은 규율이고, 그래야 전진 엔진을 고정된 날짜로 테스트할 수 있다.
class AdvanceRecurringTasksUseCase {
  AdvanceRecurringTasksUseCase({
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
  })  : _tasks = taskRepository,
        _history = historyRepository;

  /// 히스토리를 남기는 최대 회차 수.
  ///
  /// 매일 반복을 3년간 방치한 계정이 첫 실행에서 천 건을 쓰는 일을 막는다.
  /// 윤년을 포함해 1년치가 366일이므로 그 값이다. 상한을 넘는 구간은
  /// **기록 없이 날짜만** 전진시킨다 — 기록이 없는 과거는 달력에 안 뜨지만,
  /// 전진하지 않으면 카드가 영영 과거에 머문다.
  static const int _maxHistoryRecords = 366;

  /// 한 시리즈에서 전진할 수 있는 최대 회차 수. 무한 루프 방어선이다 —
  /// `nextAfter`가 전진하지 않는 규칙(빈 weekdays 등)이 문서에 들어 있어도
  /// 여기서 멈춘다.
  static const int _maxIterations = 4000;

  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final Logger _log = Logger('AdvanceRecurringTasksUseCase');

  /// [tasks] 중 반복이고 회차가 지난 것만 전진시킨다.
  ///
  /// 실패해도 던지지 않는다 — 앱 시작 경로에서 불리므로, 한 시리즈의
  /// 전진이 실패해도 나머지는 계속 가고 앱은 뜬다.
  Future<void> call({
    required String ownerId,
    required List<Task> tasks,
    required DateTime today,
  }) async {
    final normalizedToday = dateOnly(today);

    for (final task in tasks) {
      final recurrence = task.recurrence;
      final due = task.dueDate;
      // 전진의 기준이 dueDate다. 없으면 전진할 수 없다.
      if (recurrence == null || due == null) continue;

      var current = dateOnly(due);
      if (!current.isBefore(normalizedToday)) continue; // '== today'는 오늘 할 일이다

      final records = <TaskHistory>[];
      var first = true;
      var exhausted = false;

      for (var i = 0; i < _maxIterations; i++) {
        if (!current.isBefore(normalizedToday)) break;

        // 카드의 현재 상태를 물려받는 것은 **첫 회차뿐이다.** 여러 회차를
        // 한꺼번에 건너뛰는 경우 2번째 이후는 손댄 적이 없으므로 미이행이다.
        records.add(TaskHistory(
          id: '', // Repository가 결정적 id를 붙인다
          seriesId: task.id,
          boardId: task.boardId,
          title: task.title,
          occurrenceDate: current,
          done: first && task.status == TaskStatus.done,
        ));
        first = false;

        final next = recurrence.nextAfter(current);
        final until = task.recurrenceUntil;
        if (until != null && next.isAfter(dateOnly(until))) {
          // 종료일 밖이다. 마지막 회차에 머물고 반복을 해제한다.
          exhausted = true;
          break;
        }
        if (!next.isAfter(current)) {
          // nextAfter가 전진하지 않았다. 잘못된 규칙이므로 포기한다.
          _log.warning('recurrence did not advance for task ${task.id}');
          exhausted = true;
          break;
        }
        current = next;
      }

      // 상한을 넘는 구간은 기록하지 않는다. 가장 **최근** 회차를 남긴다 —
      // 오래된 쪽을 버리는 것이 달력에서 덜 아쉽다.
      final kept = records.length > _maxHistoryRecords
          ? records.sublist(records.length - _maxHistoryRecords)
          : records;

      for (final record in kept) {
        final result = await _history.record(ownerId: ownerId, history: record);
        if (result case Error(:final error)) {
          _log.warning('history record failed for ${task.id}: $error');
        }
      }

      // 마지막 기록된 회차가 전진 전 위치다. startDate는 dueDate와의
      // 관계(며칠 전인지)를 유지한 채 함께 움직인다.
      final shift = inclusiveDayCount(dateOnly(due), current) - 1;
      final start = task.startDate;

      final advanced = await _tasks.advanceOccurrence(
        taskId: task.id,
        expectedDueDate: dateOnly(due),
        nextDueDate: current,
        nextStartDate: start != null ? addDays(start, shift) : null,
        clearRecurrence: exhausted,
      );

      switch (advanced) {
        case Ok(value: final didAdvance):
          if (!didAdvance) {
            // 다른 기기가 먼저 전진시켰거나 사용자가 날짜를 고쳤다.
            // 히스토리는 이미 멱등하게 기록됐으므로 할 일이 없다.
            _log.fine('advance skipped for ${task.id} — dueDate moved');
          }
        case Error(:final error):
          _log.warning('advance failed for task ${task.id}: $error');
      }
    }
  }
}
