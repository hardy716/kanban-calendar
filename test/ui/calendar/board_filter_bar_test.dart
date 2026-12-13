// 달력 상단의 보드 필터 칩 바. 13b부터 Riverpod을 읽지 않는다 — 값과
// 콜백만 받는 잎 위젯이고, 그 값을 공급하는 주인은 [CalendarViewModel]이다.
// 그래서 이 테스트는 provider override 대신 ViewModel을 세워 주입한다
// (`date_range_filter_bar` 쪽과 같은 모양).
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/board_filter_bar.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

void main() {
  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner['u1'] = [
      for (var i = 1; i <= 3; i++)
        Board(
          id: 'b$i',
          name: 'Sprint $i',
          ownerId: 'u1',
          createdAt: DateTime(2026, 10, 1),
        ),
    ];
  });

  tearDown(() {
    tasks.dispose();
    boards.dispose();
  });

  Future<CalendarViewModel> pumpBar(
    WidgetTester tester, {
    int visibleCount = 5,
  }) async {
    final viewModel = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: DateTime(2026, 10, 9),
      ),
      ownerId: 'u1',
    );
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    // 개수는 리터럴로 넘긴다 — 이 바는 창(뷰 모드 + 기준 날짜)을 모르고
    // 받은 숫자를 그리기만 한다. 그 숫자가 어떻게 계산되는지는
    // calendar_viewmodel_test의 visibleTaskCount 테스트가 본다.
    //
    // 바 자체는 ViewModel을 듣지 않으므로(잎 위젯) 다시 그려 줄 자리가
    // 필요하다. 실제 화면에서 그 자리는 CalendarBottomBar다.
    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => BoardFilterBar(
              boardOptions: viewModel.boardOptions,
              selection: viewModel.boardFilter,
              visibleCount: visibleCount,
              colorOf: viewModel.boardColorOf,
              onToggle: viewModel.toggleBoard,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    return viewModel;
  }

  void setNarrowSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('360px 폭에서 여러 보드 칩을 그려도 오버플로가 없다', (tester) async {
    setNarrowSurface(tester);

    await pumpBar(tester);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilterChip, 'Sprint 1'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Sprint 2'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Sprint 3'), findsOneWidget);
    expect(find.text('5 tasks in view'), findsOneWidget);
  });

  testWidgets(
    '기본 상태(빈 boardIds = 전체)에서 모든 칩이 selected로 그려진다',
    (tester) async {
      setNarrowSurface(tester);

      await pumpBar(tester);

      final chips = tester.widgetList<FilterChip>(find.byType(FilterChip));
      expect(chips, hasLength(3));
      for (final chip in chips) {
        expect(chip.selected, isTrue);
      }
    },
  );

  testWidgets(
    '칩마다 보드 색 점(avatar)이 항상 보인다 — boardColorOf의 폴백 색과 같다',
    (tester) async {
      setNarrowSurface(tester);

      await pumpBar(tester);

      final avatar = tester.widget<CircleAvatar>(
        find.descendant(
          of: find.widgetWithText(FilterChip, 'Sprint 1'),
          matching: find.byType(CircleAvatar),
        ),
      );

      expect(avatar.backgroundColor, boardColorFromHash('b1'));
    },
  );

  testWidgets(
    '칩을 탭하면 빈 집합(=전체)에서 그 보드만 뺀 집합이 되고, 다시 탭하면(전체 복귀) 정규화되어 빈 집합으로 돌아온다',
    (tester) async {
      setNarrowSurface(tester);

      final viewModel = await pumpBar(tester);

      expect(viewModel.boardFilter.boardIds, isEmpty);

      // 기본 상태는 전체가 보이는 것이므로, Sprint 2 칩은 이미 selected다.
      // 탭하면 그 보드를 "끄는" 동작이라 전체에서 b2만 뺀 집합이 된다.
      await tester.tap(find.widgetWithText(FilterChip, 'Sprint 2'));
      await tester.pumpAndSettle();

      expect(viewModel.boardFilter.boardIds, {'b1', 'b3'});

      // 다시 탭하면 b2를 되돌려 전체를 다시 덮으므로 빈 집합으로 정규화된다.
      await tester.tap(find.widgetWithText(FilterChip, 'Sprint 2'));
      await tester.pumpAndSettle();

      expect(viewModel.boardFilter.boardIds, isEmpty);
    },
  );
}
