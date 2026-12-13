// 칸반 화면의 ViewModel. 이 레포에서 **Riverpod 없이** 도는 첫 화면 모델이다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다 —
// 그 파일들이 Repository 계약을 따로 검증하고 있으므로, 여기서 또 가짜를
// 만들면 "대역만 통과하는 ViewModel"이 생긴다.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/filter/date_range_filter.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

/// 스트림만 테스트가 직접 쥐는 [InMemoryTaskRepository].
///
/// dispose가 구독을 끊었는지 보려면 "구독자가 남아 있는가"를 물어야 한다 —
/// 리스너 수만 세면 공허하다. `ChangeNotifier.dispose()`가 리스너 목록을
/// 비우기 때문에, 가드를 떼도 리스너는 어차피 안 불린다.
class _ControlledTaskRepository extends InMemoryTaskRepository {
  final StreamController<List<Task>> boardTasks =
      StreamController<List<Task>>.broadcast();

  @override
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      boardTasks.stream;

  @override
  void dispose() {
    boardTasks.close();
    super.dispose();
  }
}

void main() {
  const ownerId = 'u1';
  const boardId = 'b1';

  Task task({
    required String id,
    String? title,
    TaskStatus status = TaskStatus.backlog,
    DateTime? startDate,
    DateTime? dueDate,
  }) =>
      Task(
        id: id,
        title: title ?? id,
        status: status,
        boardId: boardId,
        startDate: startDate,
        dueDate: dueDate,
        createdAt: DateTime(2026, 10, 1),
      );

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  KanbanViewModel buildViewModel({TaskRepository? taskRepository}) =>
      KanbanViewModel(
        taskRepository: taskRepository ?? tasks,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: taskRepository ?? tasks),
        ownerId: ownerId,
        boardId: boardId,
      );

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner[ownerId] = [
      Board(
        id: boardId,
        name: 'Sprint 1',
        ownerId: ownerId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    tasks.tasksByOwner[ownerId] = [task(id: 't1', title: 'Write spec')];
  });

  tearDown(() => tasks.dispose());

  test('load 전에는 목록이 비어 있고 명령도 돌지 않는다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    expect(viewModel.tasks, isEmpty);
    expect(viewModel.load.running, isFalse);
    expect(viewModel.load.completed, isFalse);
    expect(viewModel.load.error, isFalse);
  });

  test('load가 끝나면 completed이고 목록이 채워진다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();

    expect(viewModel.load.completed, isTrue);
    expect(viewModel.load.running, isFalse);
    expect(viewModel.tasks.map((t) => t.id), ['t1']);
  });

  test('boardName은 보드 Repository에서 온다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    expect(viewModel.boardName, isEmpty);

    await viewModel.load.execute();

    expect(viewModel.boardName, 'Sprint 1');
  });

  test('addTask는 Repository까지 쓴다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.addTask.execute(task(id: 'ignored', title: 'Write docs'));

    expect(viewModel.addTask.completed, isTrue);
    expect(
      tasks.tasksByOwner[ownerId]!.map((t) => t.title),
      contains('Write docs'),
    );
  });

  test('updateTask·deleteTask도 Repository까지 쓴다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.updateTask.execute(
      viewModel.tasks.single.copyWith(title: 'Rewritten'),
    );
    expect(viewModel.updateTask.completed, isTrue);
    expect(tasks.tasksByOwner[ownerId]!.single.title, 'Rewritten');

    await viewModel.deleteTask.execute('t1');
    expect(viewModel.deleteTask.completed, isTrue);
    expect(tasks.tasksByOwner[ownerId], isEmpty);
  });

  test('moveTask는 상태를 바꾼다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.moveTask
        .execute(const MoveTaskArgs(taskId: 't1', status: TaskStatus.done));

    expect(viewModel.moveTask.completed, isTrue);
    expect(tasks.tasksByOwner[ownerId]!.single.status, TaskStatus.done);
  });

  test('없는 id로 moveTask하면 completed가 아니라 error로 끝난다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    // 드래그 도중 다른 기기에서 지워진 태스크를 놓는 경우다. 예외로 터지는
    // 것도, 성공한 척하는 것도 아니라 error로 남아야 한다.
    await viewModel.moveTask
        .execute(const MoveTaskArgs(taskId: 'gone', status: TaskStatus.done));

    expect(viewModel.moveTask.error, isTrue);
    expect(viewModel.moveTask.completed, isFalse);
  });

  test('Repository가 실패하면 execute가 던지지 않고 명령이 error로 남는다', () async {
    tasks.failWith = Exception('boom');
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // execute 자체는 절대 던지지 않는다 — 뷰가 try/catch가 아니라
    // command.error를 읽게 하는 것이 Command의 계약이다.
    await expectLater(viewModel.load.execute(), completes);
    expect(viewModel.load.error, isTrue);
    expect(viewModel.load.completed, isFalse);

    await expectLater(
      viewModel.addTask.execute(task(id: 'x')),
      completes,
    );
    expect(viewModel.addTask.error, isTrue);
  });

  test('visibleTasks는 날짜 필터를 적용하고 tasks는 그대로 둔다', () async {
    tasks.tasksByOwner[ownerId] = [
      task(
        id: 'inside',
        startDate: DateTime(2026, 10, 2),
        dueDate: DateTime(2026, 10, 2),
      ),
      task(
        id: 'outside',
        startDate: DateTime(2026, 11, 20),
        dueDate: DateTime(2026, 11, 20),
      ),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(viewModel.visibleTasks.length, 2, reason: '필터 전에는 둘 다 보인다');

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.setDateRange(
      DateRangeFilter(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 15)),
    );

    expect(notifications, 1, reason: '필터 변경은 화면에 알려야 한다');
    expect(viewModel.visibleTasks.map((t) => t.id), ['inside']);
    expect(
      viewModel.tasks.map((t) => t.id),
      containsAll(['inside', 'outside']),
      reason: 'visibleTasks는 투영이다 — 원본 목록을 깎지 않는다',
    );
  });

  test('dispose는 태스크 스트림 구독을 끊는다', () async {
    final controlled = _ControlledTaskRepository();
    controlled.tasksByOwner[ownerId] = [task(id: 't1')];
    addTearDown(controlled.dispose);

    final viewModel = buildViewModel(taskRepository: controlled);
    await viewModel.load.execute();

    expect(
      controlled.boardTasks.hasListener,
      isTrue,
      reason: '구독이 실제로 있어야 이 테스트가 공허하지 않다',
    );

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.dispose();

    // Riverpod의 autoDispose가 하던 일을 손으로 해야 한다. 안 끊으면 떠난
    // 보드의 snapshots() 리스너가 계속 돌고, 로그아웃 뒤 permission-denied로
    // 터진다.
    expect(controlled.boardTasks.hasListener, isFalse);

    controlled.boardTasks.add([task(id: 'late')]);
    await Future<void>.delayed(Duration.zero);

    expect(notifications, 0);
    expect(viewModel.tasks.map((t) => t.id), isNot(contains('late')));
  });

  test('load가 진행 중인 채로 dispose해도 터지지 않는다', () async {
    final viewModel = buildViewModel();

    // 로딩 중에 보드를 떠나는 가장 평범한 순서다. _disposed 가드가 없으면
    // dispose된 ChangeNotifier의 notifyListeners가 단정을 깨고, 그 예외가
    // execute() 밖으로 새어 나온다.
    final pending = viewModel.load.execute();
    viewModel.dispose();

    await expectLater(pending, completes);
  });

  test('화면을 떠난 뒤의 Undo — dispose된 ViewModel에서 restoreTask가 터지지 않는다',
      () async {
    final viewModel = buildViewModel();
    await viewModel.load.execute();
    final deleted = viewModel.tasks.single;
    await viewModel.deleteTask.execute(deleted.id);

    var notifications = 0;
    viewModel.addListener(() => notifications++);
    viewModel.dispose();

    // 예전에는 Riverpod이 "Cannot use ref after the widget was disposed"를
    // 던졌다. ViewModel로 옮기면서 그 예외는 사라지지만 상황은 남는다 —
    // Undo SnackBar는 라우트보다 오래 산다.
    await expectLater(viewModel.restoreTask.execute(deleted), completes);

    expect(viewModel.restoreTask.completed, isTrue);
    expect(notifications, 0);
    // 떠난 뒤에도 복원 자체는 **되어야** 한다. 조용히 삼키면 사용자가 누른
    // Undo가 아무 일도 하지 않는다.
    expect(
      tasks.tasksByOwner[ownerId]!.map((t) => t.id),
      contains(deleted.id),
    );
  });
}
