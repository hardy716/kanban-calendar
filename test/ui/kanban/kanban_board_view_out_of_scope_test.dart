// 보드에 태스크가 있지만 지금 스코프에는 하나도 걸리지 않는 상태의 게이트.
//
// 이 상태를 "보드가 진짜로 비어 있다"와 구분해야 한다 — 구분하지 못하면
// 사용자가 "12월에 할 일이 없다"와 "이 보드에 원래 아무것도 없다"를 같은
// 화면으로 본다. 그래서 테스트도 **둘을 같이** 짚는다: 있어야 할 때 있고,
// 없어야 할 때(진짜 빈 보드, 날짜 없는 태스크만 있는 보드) 없다는 것을
// 둘 다 확인하지 않으면 "오버레이가 항상 뜬다"는 퇴행이 초록으로 보인다.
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
  final today = DateTime(2026, 10, 9);

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;
  late PeriodScopeViewModel periodScope;

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    periodScope = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: today,
    );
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

  Future<KanbanViewModel> loadedViewModel() async {
    final viewModel = KanbanViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      visibleTasksUseCase: const VisibleTasksUseCase(),
      milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
      periodScopeViewModel: periodScope,
      ownerId: ownerId,
      boardId: boardId,
    );
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();
    return viewModel;
  }

  Widget buildView(KanbanViewModel viewModel, {Locale locale = testLocale}) =>
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: locale,
        home: Scaffold(body: KanbanBoardView(viewModel: viewModel)),
      );

  testWidgets(
      '보드에 태스크가 있지만 전부 스코프 밖이면 오버레이가 뜨고, '
      '"오늘로"를 누르면 기준일이 오늘로 돌아와 태스크가 다시 보인다',
      (tester) async {
    // today(10/9)가 속한 달 안의 태스크 하나 — 기준일을 다른 달로 보내
    // 스코프 밖이 되게 한 뒤, "오늘로"가 today가 속한 달로 되돌려 다시
    // 보이게 하는지를 본다.
    tasks.tasksByOwner[ownerId] = [
      Task(
        id: 't1',
        title: 'October task',
        status: TaskStatus.backlog,
        boardId: boardId,
        startDate: DateTime(2026, 10, 15),
        dueDate: DateTime(2026, 10, 15),
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    // month 단위, 기준일을 10월에서 두 칸 미래(12월)로 보낸다 — 10월 15일
    // 태스크가 확실히 스코프 밖에 있다.
    periodScope.shift(2);

    final viewModel = await loadedViewModel();
    await tester.pumpWidget(buildView(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('October task'), findsNothing, reason: '12월 스코프 밖이다');
    expect(find.text('Nothing to show in this period'), findsOneWidget);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(periodScope.scope.anchor, today, reason: '"오늘로"가 기준일을 되돌려야 한다');
    expect(
      find.text('Nothing to show in this period'),
      findsNothing,
      reason: '오늘(10/9)로 돌아오면 10월 태스크가 다시 걸린다',
    );
    expect(find.text('October task'), findsOneWidget, reason: '태스크가 다시 보여야 한다');
  });

  testWidgets('진짜로 빈 보드는 오버레이가 뜨지 않는다', (tester) async {
    tasks.tasksByOwner[ownerId] = [];

    final viewModel = await loadedViewModel();
    await tester.pumpWidget(buildView(viewModel));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 공허하지 않다 — 오버레이 문구가 **없다**는 것을 직접 짚는다. 이
    // 문구가 항상 뜨도록 퇴행해도 "있어야 할 때 있다"는 테스트만으로는
    // 잡히지 않는다.
    expect(find.text('Nothing to show in this period'), findsNothing);
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('날짜 없는 태스크만 있는 보드는 오버레이가 뜨지 않는다 — 그 카드가 이미 보인다',
      (tester) async {
    tasks.tasksByOwner[ownerId] = [
      Task(
        id: 'undated',
        title: 'No date task',
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];

    final viewModel = await loadedViewModel();
    await tester.pumpWidget(buildView(viewModel));
    await tester.pumpAndSettle();

    // 날짜 없는 태스크는 includeUndated 예외로 항상 보인다 — 화면에 카드가
    // 떠 있는데 "표시할 게 없다"고 말하면 거짓말이 된다.
    expect(find.text('No date task'), findsOneWidget);
    expect(find.text('Nothing to show in this period'), findsNothing);
  });

  testWidgets('두 로케일 모두 오버레이 문구를 그린다', (tester) async {
    tasks.tasksByOwner[ownerId] = [
      Task(
        id: 't1',
        title: 'November task',
        status: TaskStatus.backlog,
        boardId: boardId,
        startDate: DateTime(2026, 11, 20),
        dueDate: DateTime(2026, 11, 20),
        createdAt: DateTime(2026, 10, 1),
      ),
    ];

    for (final entry in {
      const Locale('en'): 'Nothing to show in this period',
      const Locale('ko'): '이 기간에는 표시할 태스크가 없습니다',
    }.entries) {
      final freshTasks = InMemoryTaskRepository()
        ..tasksByOwner[ownerId] = tasks.tasksByOwner[ownerId]!;
      addTearDown(freshTasks.dispose);
      final freshScope = PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: today,
      )..shift(-1); // 9월로 — 11월 태스크는 스코프 밖이다.
      final viewModel = KanbanViewModel(
        taskRepository: freshTasks,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: freshTasks),
        periodScopeViewModel: freshScope,
        ownerId: ownerId,
        boardId: boardId,
      );
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      await tester.pumpWidget(buildView(viewModel, locale: entry.key));
      await tester.pumpAndSettle();

      expect(
        find.text(entry.value),
        findsOneWidget,
        reason: '${entry.key.languageCode} 로케일에서 오버레이 문구가 보여야 한다',
      );
    }
  });
}
