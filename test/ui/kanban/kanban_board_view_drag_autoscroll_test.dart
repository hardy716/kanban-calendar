// 모바일/데스크톱에서 드래그 중 가장자리에 손을 멈춰도 보드가 자동
// 스크롤되지 않아, 화면에 이미 보이는 상태로만 드롭할 수 있는 결함을
// 잡는다. 주입이 단정을 실제로 빨갛게 만드는지가 비공허성 증명이다
// (PLANS/KANBAN_MOBILE_DRAG_AUTOSCROLL.md 8절).
//
// 이동이 일어났는지는 노티파이어의 호출 기록이 아니라 Repository의 상태로
// 본다 — ViewModel과 Repository 사이의 배선까지 함께 지난다.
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
  });

  tearDown(() => tasks.dispose());

  void seed(int tasksPerColumn) {
    tasks.tasksByOwner[ownerId] = [
      for (final status in TaskStatus.values)
        for (var i = 0; i < tasksPerColumn; i++)
          Task(
            id: '${status.name}$i',
            title: '${status.name}$i',
            status: status,
            boardId: boardId,
            createdAt: DateTime(2026, 10, 1),
          ),
    ];
  }

  TaskStatus statusOf(String taskId) =>
      tasks.tasksByOwner[ownerId]!.firstWhere((t) => t.id == taskId).status;

  /// 화면(KanbanScreen)이 아니라 본문만 띄우므로 load를 테스트가 돌린다.
  Future<KanbanViewModel> pumpView(WidgetTester tester) async {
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
    return viewModel;
  }

  /// 'Backlog' 헤더는 모바일 칸 내부 ListView 밖에 있으므로
  /// `Scrollable.of`가 외부 세로 스크롤뷰를 찾는다(함정 4, 5.2절).
  ScrollableState outerScrollable(WidgetTester tester) =>
      Scrollable.of(tester.element(find.text('Backlog')));

  testWidgets('모바일: Fix 칸 카드를 위 가장자리로 끌어 손을 멈추면 자동 스크롤되고 Backlog에 드롭된다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 693);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    seed(3);
    await pumpView(tester);

    final scrollable = outerScrollable(tester);
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final before = scrollable.position.pixels;
    expect(before, greaterThan(100), reason: '모바일 콘텐츠가 뷰포트를 넘어야 테스트가 공허하지 않다');

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('fix2')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveTo(const Offset(195, 30));
    await tester.pump();
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    final after = scrollable.position.pixels;
    expect(
      after,
      lessThan(before - 100),
      reason: '가장자리에 손을 멈춘 채로도 스크롤 한계까지 내려가야 한다',
    );

    await gesture.moveTo(const Offset(195, 150));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('fix2'), TaskStatus.backlog);
  });

  testWidgets('데스크톱: Backlog 카드를 오른쪽 가장자리로 끌면 가로로 자동 스크롤되어 Fix에 드롭된다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    seed(1);
    await pumpView(tester);

    final scrollable = outerScrollable(tester);
    final before = scrollable.position.pixels;
    expect(before, 0);
    expect(
      scrollable.position.maxScrollExtent,
      greaterThan(100),
      reason: '데스크톱 콘텐츠가 뷰포트를 넘어야 테스트가 공허하지 않다',
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('backlog0')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveTo(const Offset(1410, 400));
    await tester.pump();
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    final after = scrollable.position.pixels;
    expect(
      after,
      greaterThan(before + 100),
      reason: '가장자리에 손을 멈춘 채로도 가로 스크롤 한계까지 올라가야 한다',
    );

    await gesture.moveTo(const Offset(1300, 400));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(statusOf('backlog0'), TaskStatus.fix);
  });

  testWidgets('모바일: 스크롤 도중 손을 떼면 그 뒤로 더 스크롤되지 않는다', (tester) async {
    tester.view.physicalSize = const Size(390, 693);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    seed(3);
    await pumpView(tester);

    final scrollable = outerScrollable(tester);
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final before = scrollable.position.pixels;

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('fix2')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveTo(const Offset(195, 30));
    await tester.pump();
    // 짧게만 펌프한다 — 한계까지 다 내려가면 이미 멈춰 있어서 release가
    // 스크롤을 멈췄는지 아닌지 구분이 안 된다(공허한 단정이 된다).
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    final midScroll = scrollable.position.pixels;
    expect(
      midScroll,
      lessThan(before),
      reason: '손을 떼기 전에 이미 스크롤이 진행 중이어야 한다 — 그래야 release가 멈췄는지 구분된다',
    );

    await gesture.up();
    await tester.pump();
    final justAfterUp = scrollable.position.pixels;

    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    final after20Frames = scrollable.position.pixels;

    expect(after20Frames, justAfterUp, reason: '손을 뗀 뒤에는 자동 스크롤이 멈춰야 한다');
  });

  testWidgets('모바일: 드래그 중에도 삭제 존이 뜨지 않는다', (tester) async {
    tester.view.physicalSize = const Size(390, 693);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    seed(1);
    await pumpView(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('backlog0')),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Drop here to delete'), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('데스크톱: 드래그 중에는 삭제 존이 뜬다', (tester) async {
    tester.view.physicalSize = const Size(1440, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    seed(1);
    await pumpView(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('backlog0')),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Drop here to delete'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
