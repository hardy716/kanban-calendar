import 'package:logging/logging.dart';

import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/dates.dart';
import '../../models/group/group_role.dart';
import '../../models/task/task.dart';
import '../../models/task/task_status.dart';
import '../../../utils/result.dart';

/// 기준일로부터 N일 뒤의 **단발** 태스크들을 만든다. `D+100`·`D+365` 같은
/// 기념일 마일스톤이다.
///
/// **반복이 아니다.** `Recurrence`에 들어가지 않고 영속 모델도 없다 —
/// 그 자리에서 평범한 태스크 N개를 만들고 끝난다. 만들어진 것은 1.0.0에서도
/// 그냥 태스크다.
///
/// 한계: 기준일을 나중에 고쳐도 만들어진 태스크가 따라 움직이지 않는다.
/// 기념일의 기준일(연애 시작일, 입사일)은 거의 바뀌지 않으므로 받아들인다.
/// 매년 반복되는 생일은 `Recurrence.yearly`가 덮는다.
///
/// **개인([call])과 그룹([callGroup])은 따로 둔다** — `KanbanViewModel`의
/// `_addTask`·`_createMilestones` 분기와 같은 이유다. `MilestoneAddButton`이
/// `isReadOnly`가 아닐 때(그룹의 editor·admin 포함) 떠 있으므로 그룹
/// 보드에서도 실제로 불릴 수 있는 경로이고, `call`에 `groupId?`를 끼워
/// 넣으면 그 판단이 이 UseCase 안에 또 하나 생겨 호출부(KanbanViewModel)의
/// 판단과 어긋날 길이 생긴다.
class MilestoneTasksUseCase {
  MilestoneTasksUseCase({required TaskRepository taskRepository})
      : _tasks = taskRepository;

  final TaskRepository _tasks;
  final Logger _log = Logger('MilestoneTasksUseCase');

  Future<void> call({
    required String ownerId,
    required String boardId,
    required String title,
    required DateTime anchor,
    required List<int> offsets,
  }) =>
      _run(
        boardId: boardId,
        title: title,
        anchor: anchor,
        offsets: offsets,
        write: (task) => _tasks.add(ownerId: ownerId, task: task),
      );

  /// 그룹 보드의 마일스톤. [minRole]은 **호출부가 보드에서 복사한 값**
  /// 이어야 한다 — `TaskRepository.addGroupTask`의 계약과 같다. 태스크마다
  /// 다른 공개범위를 이 UseCase가 고르지 않는다.
  Future<void> callGroup({
    required String groupId,
    required GroupRole minRole,
    required String boardId,
    required String title,
    required DateTime anchor,
    required List<int> offsets,
  }) =>
      _run(
        boardId: boardId,
        title: title,
        anchor: anchor,
        offsets: offsets,
        write: (task) => _tasks.addGroupTask(
          groupId: groupId,
          minRole: minRole,
          task: task,
        ),
      );

  Future<void> _run({
    required String boardId,
    required String title,
    required DateTime anchor,
    required List<int> offsets,
    required Future<Result<Task>> Function(Task task) write,
  }) async {
    final base = dateOnly(anchor);
    // 중복 오프셋은 같은 날 같은 제목의 태스크를 두 개 만든다.
    final unique = offsets.toSet().toList()..sort();

    for (final offset in unique) {
      final due = addDays(base, offset);
      final result = await write(
        Task(
          // Repository가 Firestore의 id로 바꿔 돌려준다.
          id: '',
          // 어느 회차인지 제목에 남긴다 — 달력에서 막대 셋이 나란히 뜰 때
          // 구분할 방법이 이것뿐이다.
          title: '$title D+$offset',
          status: TaskStatus.backlog,
          boardId: boardId,
          dueDate: due,
          createdAt: DateTime.now(),
        ),
      );

      if (result case Error(:final error)) {
        _log.warning('milestone D+$offset failed: $error');
      }
    }
  }
}
