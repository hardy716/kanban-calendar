// 칸반 화면의 ViewModel. 이 레포에서 **Riverpod 없이** 도는 첫 화면 모델이다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다 —
// 그 파일들이 Repository 계약을 따로 검증하고 있으므로, 여기서 또 가짜를
// 만들면 "대역만 통과하는 ViewModel"이 생긴다.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../board_list/board_list_viewmodel_test.dart'
    show FakeGroupViewModel;

/// 스트림만 테스트가 직접 쥐는 [InMemoryTaskRepository].
///
/// dispose가 구독을 끊었는지 보려면 "구독자가 남아 있는가"를 물어야 한다 —
/// 리스너 수만 세면 공허하다. `ChangeNotifier.dispose()`가 리스너 목록을
/// 비우기 때문에, 가드를 떼도 리스너는 어차피 안 불린다.
class _ControlledTaskRepository extends InMemoryTaskRepository {
  final StreamController<List<Task>> boardTasks =
      StreamController<List<Task>>.broadcast();

  /// Task 13.5 — 그룹 태스크 구독용. [boardTasks]와 따로 두는 이유는
  /// "개인 경로의 구독이 안 끊겼다"와 "그룹 경로의 구독이 안 끊겼다"를
  /// 구분해서 봐야 하기 때문이다 — 하나로 합치면 둘 중 하나만 끊겨도
  /// 공허하게 초록이 된다.
  final StreamController<List<Task>> groupTasks =
      StreamController<List<Task>>.broadcast();

  @override
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      boardTasks.stream;

  @override
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  }) =>
      groupTasks.stream;

  @override
  void dispose() {
    boardTasks.close();
    groupTasks.close();
    super.dispose();
  }
}

/// `addListener`/`removeListener` 호출 자체를 세는 전역 스코프 대역.
///
/// `KanbanViewModel.dispose`가 리스너를 실제로 떼는지 보려면 "지금 리스너가
/// 남아 있는가"를 물어야 한다 — notifyListeners 호출 횟수만 세면 공허하다.
/// `_notify()`의 `_disposed` 가드가 dispose 뒤의 알림을 어차피 막아 주므로,
/// `removeListener`를 빠뜨려도 notifyListeners 기반 관찰로는 차이가 보이지
/// 않는다.
class _TrackingPeriodScope extends PeriodScopeViewModel {
  _TrackingPeriodScope({required super.settingsRepository, super.today});

  int listenerCount = 0;

  @override
  void addListener(VoidCallback listener) {
    listenerCount++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listenerCount--;
    super.removeListener(listener);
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

  /// 전역 스코프의 단일 인스턴스. `buildViewModel`이 기본으로 이것을
  /// 넘긴다 — 테스트가 `periodScope.setUnit(...)` 등으로 **진짜 경로를
  /// 통해** 스코프를 바꿔보고 ViewModel이 따라오는지 볼 수 있어야 한다.
  late PeriodScopeViewModel periodScope;

  KanbanViewModel buildViewModel({
    TaskRepository? taskRepository,
    PeriodScopeViewModel? periodScopeViewModel,
    GroupViewModel? groupViewModel,
    String? groupId,
  }) =>
      KanbanViewModel(
        taskRepository: taskRepository ?? tasks,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: taskRepository ?? tasks),
        periodScopeViewModel: periodScopeViewModel ?? periodScope,
        ownerId: ownerId,
        boardId: boardId,
        groupViewModel: groupViewModel,
        groupId: groupId,
      );

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    periodScope = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 10, 9),
    );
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

  test('visibleTasks는 전역 스코프를 적용하고 tasks는 그대로 둔다', () async {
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

    // 기본 단위는 month, 기준일은 2026-10-9다 — 10월 안의 'inside'만
    // 걸리고 11월의 'outside'는 빠진다.
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(viewModel.visibleTasks.map((t) => t.id), ['inside']);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    // 스코프를 넓히면(월 → 년) 둘 다 걸린다 — 전역 ViewModel을 통해서다,
    // 칸반 자신의 setter를 통해서가 아니다.
    periodScope.setUnit(PeriodUnit.year);

    expect(notifications, greaterThanOrEqualTo(1), reason: '스코프 변경은 화면에 알려야 한다');
    expect(
      viewModel.visibleTasks.map((t) => t.id),
      containsAll(['inside', 'outside']),
    );
    expect(
      viewModel.tasks.map((t) => t.id),
      containsAll(['inside', 'outside']),
      reason: 'visibleTasks는 투영이다 — 원본 목록을 깎지 않는다',
    );
  });

  test('날짜 없는 태스크는 스코프가 좁아도 항상 보인다', () async {
    // 상시 켜진 스코프가 includeUndated 없이 돌면 날짜 없는 할 일이
    // 영영 사라진다 — backlog의 본체가 바로 그것이다.
    tasks.tasksByOwner[ownerId] = [
      task(id: 'undated'),
      task(
        id: 'outside',
        startDate: DateTime(2020, 1, 1),
        dueDate: DateTime(2020, 1, 1),
      ),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    // 네 단위 전부에서 날짜 없는 태스크는 빠지지 않는다 — day가 가장
    // 좁지만 다른 단위로도 한 번씩 확인한다(연쇄적으로 단위만 바꾼다,
    // 기준일은 today로 고정돼 있다).
    for (final unit in PeriodUnit.values) {
      periodScope.setUnit(unit);
      expect(
        viewModel.visibleTasks.map((t) => t.id),
        ['undated'],
        reason: '$unit 단위에서도 날짜 없는 태스크는 보여야 한다',
      );
    }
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

  test('dispose는 전역 스코프 리스너도 끊는다', () async {
    // periodScope는 이 ViewModel보다 오래 사는 앱 전역 ChangeNotifier다.
    // 떼지 않으면 전역 스코프가 떠난 보드의 콜백을 계속 쥐고 있는다.
    //
    // notifications 카운터로 보지 않는다 — `_onScopeChanged`가 하는
    // 일이라고는 `_notify()`뿐이고, 그 메서드 자신의 `_disposed` 가드가
    // dispose 뒤에는 어차피 notifyListeners를 막아준다. 그래서
    // `removeListener`를 빼먹어도 notifications는 여전히 0으로 보여
    // 테스트가 공허해진다 — addListener/removeListener 호출 자체를
    // 세는 대역을 쓴다.
    final tracking = _TrackingPeriodScope(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 10, 9),
    );
    final viewModel = buildViewModel(periodScopeViewModel: tracking);
    await viewModel.load.execute();

    expect(tracking.listenerCount, 1, reason: '생성자가 리스너를 하나 단다');

    viewModel.dispose();

    expect(
      tracking.listenerCount,
      0,
      reason: 'dispose가 리스너를 떼지 않으면 전역 스코프가 떠난 보드의 '
          '콜백을 계속 쥔다',
    );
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

  // ─────────────────────────────────────────────────────────────────
  // Task 13 — isReadOnly. GroupViewModel을 직접 세우지 않는다
  // (`FakeGroupViewModel`의 dartdoc 참고) — 이 파일의 관심사는
  // KanbanViewModel이 그 ViewModel의 상태에 올바르게 반응하는가다.
  // ─────────────────────────────────────────────────────────────────

  test('groupViewModel이 없으면(개인 보드 호출부) isReadOnly는 항상 false다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    expect(viewModel.isReadOnly, isFalse);
  });

  test('My를 보고 있으면(selectedGroupId == null) 역할이 viewer여도 '
      'isReadOnly는 false다 — My에는 역할 개념이 없다', () {
    final group = FakeGroupViewModel()..myRole = GroupRole.viewer;
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    expect(group.selectedGroupId, isNull);
    expect(viewModel.isReadOnly, isFalse);
  });

  test('그룹을 보고 있고 내 역할이 viewer이면 isReadOnly는 true다', () {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.viewer);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    expect(viewModel.isReadOnly, isTrue);
  });

  for (final role in [GroupRole.editor, GroupRole.admin]) {
    test('그룹에서 ${role.name}는 isReadOnly가 false다', () {
      final group = FakeGroupViewModel()
        ..pushState(groupId: 'g1', role: role);
      addTearDown(group.dispose);
      final viewModel = buildViewModel(groupViewModel: group);
      addTearDown(viewModel.dispose);

      expect(viewModel.isReadOnly, isFalse);
    });
  }

  test(
      '필수 검증(Part 1 연계) — 그룹을 바꾸지 않아도 강등되면 isReadOnly가 '
      '그 자리에서 true로 바뀐다', () {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    expect(viewModel.isReadOnly, isFalse);

    // selectGroup을 다시 부르지 않는다 — pushState는 "그룹은 그대로,
    // 역할만 바뀌는" 스트림 재방출을 흉내 낸다(FakeGroupViewModel의
    // dartdoc).
    group.pushState(groupId: 'g1', role: GroupRole.viewer);

    expect(viewModel.isReadOnly, isTrue,
        reason: 'KanbanViewModel이 GroupViewModel을 구독하고 있어야 '
            '그룹 전환 없이도 강등이 반영된다');
  });

  test('dispose는 GroupViewModel 리스너도 뗀다 — 떠난 보드가 다음 역할 '
      '변경에 반응하지 않는다', () {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);

    var notifications = 0;
    viewModel.addListener(() => notifications++);
    viewModel.dispose();

    // dispose 뒤에 역할이 바뀌어도 dispose된 ChangeNotifier의
    // notifyListeners가 불리면 안 된다 — 불리면 단정 위반으로 터진다는
    // 것이 `_notify`의 `_disposed` 가드가 막는 일이고, 리스너 자체가
    // 아예 안 불리는 것이 `removeListener`가 하는 일이다. 둘 다 터지지
    // 않고 notifications가 그대로인 것으로 확인한다.
    expect(() => group.pushState(groupId: 'g1', role: GroupRole.viewer),
        returnsNormally);
    expect(notifications, 0);
  });

  // ─────────────────────────────────────────────────────────────────
  // Task 13.5 — 칸반이 그룹 태스크를 읽고 쓴다. 위 Task 13 블록과 달리
  // 여기서는 `load.execute()`를 실제로 돌려 **Repository를 거쳐** 그룹
  // 보드의 이름·minRole이 채워지는지, 그 값으로 쓰기가 나가는지를 본다.
  // ─────────────────────────────────────────────────────────────────

  /// [boards]에 그룹 보드를 하나 심는다. `minRole`이 [boardMinRole]
  /// (보드 자신의 공개범위)이라는 점이 중요하다 — 아래 테스트들이 이
  /// 값과 "내 역할"(FakeGroupViewModel.myRole)을 **일부러 다르게** 둬서,
  /// KanbanViewModel이 태스크를 쓸 때 내 역할이 아니라 **보드의 값**을
  /// 복사하는지를 구분해서 본다.
  void seedGroupBoard({
    required String groupId,
    required GroupRole boardMinRole,
  }) {
    boards.boardsByOwner[groupOwnerId(groupId)] = [
      Board(
        id: boardId,
        name: 'Group Board',
        ownerId: groupOwnerId(groupId),
        createdAt: DateTime(2026, 10, 1),
        groupId: groupId,
        minRole: boardMinRole,
      ),
    ];
  }

  test('그룹 보드를 열면 그 보드의 그룹 태스크가 Repository를 통해 실제로 '
      '보인다 — 개인 태스크는 섞이지 않는다', () async {
    seedGroupBoard(groupId: 'g1', boardMinRole: GroupRole.viewer);
    await tasks.addGroupTask(
      groupId: 'g1',
      minRole: GroupRole.viewer,
      task: task(id: 'ignored', title: '그룹 태스크'),
    );

    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();

    expect(viewModel.load.completed, isTrue);
    expect(viewModel.boardName, 'Group Board');
    expect(viewModel.tasks.map((t) => t.title), ['그룹 태스크']);
    // setUp()이 심어 둔 개인 태스크('Write spec', ownerId: u1)가 섞이지
    // 않는다.
    expect(viewModel.tasks.map((t) => t.id), isNot(contains('t1')));
  });

  test('개인 보드는 그대로다 — groupViewModel이 있어도 selectedGroupId가 '
      'null(My)이면 개인 경로를 그대로 탄다', () async {
    final group = FakeGroupViewModel(); // selectedGroupId == null (My)
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();

    // setUp()의 개인 태스크('t1')가 그대로 보인다 — 가장 아픈 회귀.
    expect(viewModel.tasks.map((t) => t.id), ['t1']);
  });

  test('그룹 태스크 생성은 ownerId·groupId·minRole을 보드에서 복사해 쓴다 '
      '— 내 역할이 아니라', () async {
    // 보드의 minRole은 editor, 내 역할은 admin — 서로 다르게 둬서 "내
    // 역할을 쓴다"는 틀린 구현을 이 테스트가 잡아낸다.
    seedGroupBoard(groupId: 'g1', boardMinRole: GroupRole.editor);
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();
    await viewModel.addTask.execute(task(id: 'ignored', title: '새 태스크'));

    expect(viewModel.addTask.completed, isTrue);
    expect(tasks.addGroupTaskCalls, hasLength(1));
    expect(tasks.addGroupTaskCalls.single.groupId, 'g1');
    expect(tasks.addGroupTaskCalls.single.minRole, GroupRole.editor,
        reason: '보드의 minRole(editor)을 써야 한다 — 내 역할(admin)이 아니라');
    expect(
      tasks.tasksByOwner[groupOwnerId('g1')]!.map((t) => t.title),
      contains('새 태스크'),
    );
  });

  test('보드의 minRole을 아직 모르면(load 전) addTask가 추측하지 않고 '
      '실패한다', () async {
    seedGroupBoard(groupId: 'g1', boardMinRole: GroupRole.viewer);
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    // load.execute()를 부르지 않는다 — _boardMinRole이 아직 null이다.
    await viewModel.addTask.execute(task(id: 'ignored', title: '너무 이른 태스크'));

    expect(viewModel.addTask.error, isTrue);
    expect(viewModel.addTask.completed, isFalse);
    expect(tasks.addGroupTaskCalls, isEmpty,
        reason: 'minRole을 추측해 쓰면 안 된다 — 아예 쓰지 않아야 한다');
  });

  test('viewer는 addTask를 호출해도(규칙 쪽 방어) 쓰기가 그룹 쿼리로 '
      '나간다 — UI 가림은 Task 13의 몫이고 여기서는 경로만 본다', () async {
    // 이 테스트는 "규칙이 막는다"를 흉내 내지 않는다(이 대역은 규칙을
    // 모른다) — viewer도 Repository 호출 경로 자체는 그룹 경로를 타는지
    // 만 본다. 실제 거부는 firestore_rules_test가 에뮬레이터로 본다.
    seedGroupBoard(groupId: 'g1', boardMinRole: GroupRole.viewer);
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.viewer);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();
    await viewModel.addTask.execute(task(id: 'ignored', title: 'viewer 시도'));

    expect(tasks.addGroupTaskCalls.single.groupId, 'g1');
  });

  test('dispose는 그룹 태스크 스트림 구독도 끊는다', () async {
    final controlled = _ControlledTaskRepository();
    addTearDown(controlled.dispose);

    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);

    final viewModel = buildViewModel(
      taskRepository: controlled,
      groupViewModel: group,
    );

    expect(
      controlled.groupTasks.hasListener,
      isTrue,
      reason: '구독이 실제로 있어야 이 테스트가 공허하지 않다',
    );
    expect(controlled.boardTasks.hasListener, isFalse,
        reason: '그룹 보드이므로 개인 경로는 전혀 구독하지 않아야 한다');

    viewModel.dispose();

    // Riverpod의 autoDispose가 하던 일을 손으로 해야 한다. 안 끊으면 떠난
    // 그룹 보드의 snapshots() 리스너가 계속 돈다.
    expect(controlled.groupTasks.hasListener, isFalse);
  });

  test('그룹 보드에서 삭제 Undo(restoreTask)도 groupId·minRole을 함께 '
      '쓴다', () async {
    seedGroupBoard(groupId: 'g1', boardMinRole: GroupRole.editor);
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);
    final viewModel = buildViewModel(groupViewModel: group);
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();
    await viewModel.addTask.execute(task(id: 'ignored', title: '지울 태스크'));
    final created = tasks.tasksByOwner[groupOwnerId('g1')]!.single;

    await viewModel.deleteTask.execute(created.id);
    expect(tasks.tasksByOwner[groupOwnerId('g1')], isEmpty);

    await viewModel.restoreTask.execute(created);

    expect(viewModel.restoreTask.completed, isTrue);
    expect(
      tasks.tasksByOwner[groupOwnerId('g1')]!.map((t) => t.id),
      contains(created.id),
    );
  });

  // 전체(All) 스코프에서 그룹 보드를 여는 경로.
  //
  // 예전에는 칸반이 전역 선택(`selectedGroupId`)으로 "이 보드가 그룹
  // 것인가"를 짐작했다. 전체를 보는 동안에는 그 값이 null이라 그룹
  // 보드를 열어도 **개인 쿼리가 나가 태스크가 하나도 오지 않는다.**
  // 이제 보드 목록이 보드의 groupId를 라우트로 실어 보낸다.
  group('전체 스코프에서 연 그룹 보드', () {
    test('전역 선택이 전체여도 groupId를 받으면 그룹 쿼리를 연다', () async {
      final repo = _ControlledTaskRepository();
      addTearDown(repo.dispose);
      final group = FakeGroupViewModel()
        ..pushScope(const AllScope())
        ..pushGroups([
          Group(
            id: 'g1',
            name: '우리 팀',
            ownerId: ownerId,
            createdAt: DateTime(2026, 1, 1),
            role: GroupRole.editor,
          ),
        ]);
      addTearDown(group.dispose);

      // 비공허성 — 전역 선택은 정말로 그룹이 아니다.
      expect(group.selectedGroupId, isNull);

      final viewModel = KanbanViewModel(
        taskRepository: repo,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: repo),
        periodScopeViewModel: periodScope,
        ownerId: ownerId,
        boardId: boardId,
        groupViewModel: group,
        groupId: 'g1',
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      expect(repo.groupTasks.hasListener, isTrue,
          reason: '보드가 그룹 것이면 전역 선택과 무관하게 그룹 쿼리여야 한다');
      expect(repo.boardTasks.hasListener, isFalse);
    });

    test('역할은 그 그룹에서 찾는다 — 전역 myRole이 null이어도 편집할 수 있다',
        () async {
      final group = FakeGroupViewModel()
        ..pushScope(const AllScope())
        ..pushGroups([
          Group(
            id: 'g1',
            name: '우리 팀',
            ownerId: ownerId,
            createdAt: DateTime(2026, 1, 1),
            role: GroupRole.admin,
          ),
        ]);
      addTearDown(group.dispose);

      final viewModel = buildViewModel(groupViewModel: group, groupId: 'g1');
      addTearDown(viewModel.dispose);

      expect(group.myRole, isNull,
          reason: '비공허성 — 전역 역할은 비어 있다(전체를 보는 중이므로)');
      expect(viewModel.isReadOnly, isFalse,
          reason: 'myGroups에서 이 그룹의 역할(admin)을 찾아야 한다 — '
              '전역 myRole의 null을 viewer로 떨어뜨리면 관리자가 읽기 전용 '
              '화면을 보게 된다');
    });

    test('역할을 못 찾으면 읽기 전용으로 닫는다', () async {
      final group = FakeGroupViewModel()..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(groupViewModel: group, groupId: 'g1');
      addTearDown(viewModel.dispose);

      expect(viewModel.isReadOnly, isTrue,
          reason: '편집 UI를 열어 두고 규칙이 거부하는 것보다, 역할이 '
              '도착할 때까지 읽기 전용으로 보이는 쪽이 낫다');
    });
  });
}
