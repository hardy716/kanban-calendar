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
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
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
  });

  tearDown(() => tasks.dispose());

  TaskStatus statusOf(String id) =>
      tasks.tasksByOwner[ownerId]!.firstWhere((t) => t.id == id).status;

  Future<void> pumpView(WidgetTester tester) async {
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
}
