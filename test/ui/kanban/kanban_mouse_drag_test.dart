// 데스크톱에서 **마우스로 바로 끌어** 카드를 옮길 수 있는지 본다.
//
// pointer_aware_draggable_test.dart는 위젯 하나를 따로 세워 본다. 그
// 테스트가 전부 초록이어도 TaskCard가 그 위젯을 쓰지 않으면 사용자에게는
// 아무것도 달라지지 않는다 — 실제로 macOS 앱에서 카드가 끌리지 않았던
// 것이 그 상태였다. 여기서는 보드 본문을 띄워 끝까지 통하는지 본다.
//
// 이동 여부는 노티파이어 기록이 아니라 Repository 상태로 본다 — ViewModel
// 과 Repository 사이의 배선까지 함께 지난다.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_board_view.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../board_list/board_list_viewmodel_test.dart'
    show FakeGroupViewModel;

void main() {
  const ownerId = 'u1';
  const boardId = 'b1';

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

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
    tasks.tasksByOwner[ownerId] = [
      Task(
        id: 't1',
        title: 'drag me',
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];

    // 아래 viewer/editor 드래그 테스트는 `groupViewModel`에 `g1`을 태워
    // 보낸다 — Task 13.5 전에는 `KanbanViewModel`이 그 선택과 무관하게
    // 항상 개인 `watchByBoard`로 구독했으므로 위의 개인 시드만으로도
    // 카드가 보였다. 지금은 그룹을 보고 있으면 `watchGroupTasks`를
    // 타므로, 그 경로가 실제로 읽을 그룹 태그 보드·태스크도 함께 심어야
    // 한다 — 안 그러면 두 테스트가 "drag me" 카드를 찾지 못해 터진다
    // (바로 이 변경으로 실제로 터졌던 회귀다).
    boards.boardsByOwner[groupOwnerId('g1')] = [
      Board(
        id: boardId,
        name: 'Group Sprint',
        ownerId: groupOwnerId('g1'),
        createdAt: DateTime(2026, 10, 1),
        groupId: 'g1',
        minRole: GroupRole.viewer,
      ),
    ];
    tasks.tasksByOwner[groupOwnerId('g1')] = [
      Task(
        id: 't1',
        title: 'drag me',
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
  });

  tearDown(() => tasks.dispose());

  /// 개인·그룹 두 태그를 가리지 않고 id로 찾는다 — 아래 드래그 테스트가
  /// 개인 보드(`ownerId`)와 그룹 보드(`groupOwnerId('g1')`) 양쪽에서
  /// 돈다.
  TaskStatus statusOf(String id) => tasks.tasksByOwner.values
      .expand((list) => list)
      .firstWhere((t) => t.id == id)
      .status;

  Future<void> pumpView(WidgetTester tester, {GroupViewModel? groupViewModel}) async {
    // 세 칸이 한 화면에 보이는 넓이. 가로 자동 스크롤을 끌어들이지 않고
    // 옆 칸에 바로 놓을 수 있어야 한다.
    tester.view.physicalSize = const Size(1440, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final viewModel = KanbanViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      visibleTasksUseCase: const VisibleTasksUseCase(),
      milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: DateTime(2026, 10, 9),
      ),
      ownerId: ownerId,
      boardId: boardId,
      groupViewModel: groupViewModel,
    );
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,home: Scaffold(body: KanbanBoardView(viewModel: viewModel))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('마우스로 **기다리지 않고** 끌어 옆 칸에 놓으면 상태가 바뀐다',
      (tester) async {
    await pumpView(tester);
    expect(statusOf('t1'), TaskStatus.backlog);

    final from = tester.getCenter(find.text('drag me'));
    final to = tester.getCenter(find.text('Ready'));

    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    // 누르자마자 움직인다. 시간은 한 틱도 흐르지 않는다 — 여기서 누르고
    // 기다려야 한다면 데스크톱 사용자는 카드가 안 끌린다고 느낀다.
    await gesture.moveTo(Offset(from.dx, from.dy + 20));
    await tester.pump();
    await gesture.moveTo(Offset(to.dx, to.dy + 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('t1'), TaskStatus.ready);
  });

  testWidgets('터치는 여전히 길게 눌러야 한다 — 세로 스크롤을 빼앗지 않는다',
      (tester) async {
    await pumpView(tester);

    final from = tester.getCenter(find.text('drag me'));
    final to = tester.getCenter(find.text('Ready'));

    final gesture = await tester.startGesture(from);
    // 지연 없이 바로 끈다.
    await gesture.moveTo(Offset(from.dx, from.dy + 20));
    await tester.pump();
    await gesture.moveTo(Offset(to.dx, to.dy + 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      statusOf('t1'),
      TaskStatus.backlog,
      reason: '터치가 즉시 끌리면 칸반 컬럼을 손가락으로 스크롤할 수 없다',
    );
  });

  testWidgets('터치도 누르고 기다리면 옮길 수 있다', (tester) async {
    await pumpView(tester);

    final from = tester.getCenter(find.text('drag me'));
    final to = tester.getCenter(find.text('Ready'));

    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveTo(Offset(to.dx, to.dy + 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('t1'), TaskStatus.ready);
  });

  // ─────────────────────────────────────────────────────────────────
  // Task 13 필수 검증 1 — viewer는 카드를 끌 수 없다. "핸들러가 null"이
  // 아니라 **제스처를 실제로 시도해서** 콜백이 안 불리는지 본다 — 이
  // 파일의 위 세 테스트가 바로 그 제스처(마우스 즉시 드래그)를 실제로
  // 성공시키는 경로이므로, 그 경로가 viewer에서 막히는지도 같은 방식으로
  // 봐야 "집을 수 없다"를 증명한 것이 된다.
  // ─────────────────────────────────────────────────────────────────

  testWidgets('viewer는 마우스로 끌어도 카드가 옮겨지지 않는다 — Draggable 자체가 없다',
      (tester) async {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.viewer);
    addTearDown(group.dispose);

    await pumpView(tester, groupViewModel: group);
    expect(statusOf('t1'), TaskStatus.backlog);

    // 읽기 전용임을 알리는 배너가 보인다 — 드래그가 조용히 막히기만 하면
    // 고장처럼 보인다는 것이 Task 13의 전제다.
    expect(
      find.text(
        'View only — editor access or higher is required to make changes',
      ),
      findsOneWidget,
    );

    final from = tester.getCenter(find.text('drag me'));
    final to = tester.getCenter(find.text('Ready'));

    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveTo(Offset(from.dx, from.dy + 20));
    await tester.pump();
    await gesture.moveTo(Offset(to.dx, to.dy + 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('t1'), TaskStatus.backlog,
        reason: '카드가 Draggable이 아니므로 어떤 입력으로 끌어도 '
            'onTaskDrop/moveTask가 불리지 않는다');
  });

  testWidgets('editor는 viewer와 달리 여전히 카드를 끌 수 있다', (tester) async {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.editor);
    addTearDown(group.dispose);

    await pumpView(tester, groupViewModel: group);

    final from = tester.getCenter(find.text('drag me'));
    final to = tester.getCenter(find.text('Ready'));

    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveTo(Offset(from.dx, from.dy + 20));
    await tester.pump();
    await gesture.moveTo(Offset(to.dx, to.dy + 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('t1'), TaskStatus.ready,
        reason: 'editor·admin은 Task 13 이전과 동작이 같아야 한다');
  });
}
