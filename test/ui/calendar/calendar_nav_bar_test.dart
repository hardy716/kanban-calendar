import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/calendar_view_mode.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_nav_bar.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

void main() {
  /// 버튼을 UI로 눌러서 [CalendarViewModel]의 호출부를 고정한다. ViewModel
  /// 자체를 직접 부르는 테스트는 `test/ui/calendar/calendar_viewmodel_test.dart`에
  /// 있고, 그 테스트는 **호출부가 전부 지워져도 초록**이다 — 실제로 T9~T12
  /// 동안 그 상태로 머지돼 있었다.
  ///
  /// 옛 버전은 `calendarFocusProvider`를 `select`로 watch해야 autoDispose가
  /// 상태를 버리지 않았다. 그 걱정이 사라졌다 — 상태를 ViewModel이 들고
  /// 있으므로 아무도 듣지 않아도 증발하지 않는다. 그래도 툴팁이 모드를
  /// 따라가야 하므로 [CalendarNavBar]는 여전히 ViewModel을 듣는다.
  Future<CalendarViewModel> pump(WidgetTester tester, DateTime today) async {
    final tasks = InMemoryTaskRepository();
    final boards = InMemoryBoardRepository();
    addTearDown(tasks.dispose);
    addTearDown(boards.dispose);

    final viewModel = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      ownerId: 'u1',
      today: today,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        home: Scaffold(body: CalendarNavBar(viewModel: viewModel)),
      ),
    );
    await tester.pumpAndSettle();
    return viewModel;
  }

  testWidgets('Next를 누르면 month 모드에서 다음 달로 간다', (tester) async {
    final viewModel = await pump(tester, DateTime(2026, 10, 9));
    expect(viewModel.anchor, DateTime(2026, 10, 9));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    expect(viewModel.anchor, DateTime(2026, 11, 9));
  });

  testWidgets('Previous를 누르면 month 모드에서 이전 달로 간다', (tester) async {
    final viewModel = await pump(tester, DateTime(2026, 10, 9));

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(viewModel.anchor, DateTime(2026, 9, 9));
  });

  testWidgets('Today를 누르면 어디에 있든 오늘로 돌아온다', (tester) async {
    final viewModel = await pump(tester, DateTime(2026, 10, 9));

    await tester.tap(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(viewModel.anchor, DateTime(2026, 12, 9));

    await tester.tap(find.byTooltip('Today'));
    await tester.pumpAndSettle();

    expect(viewModel.anchor, DateTime(2026, 10, 9));
  });

  testWidgets('day 모드에서는 Next/Previous가 하루씩 움직인다', (tester) async {
    final viewModel = await pump(tester, DateTime(2026, 10, 9));
    viewModel.setViewMode(CalendarViewMode.day);
    await tester.pumpAndSettle();

    // 툴팁이 모드와 같이 바뀐다 — 한 번 누르면 얼마나 움직이는지가 버튼에
    // 적혀 있어야 한다. 이 단정이 그 연결을 고정한다.
    expect(find.byTooltip('Next month'), findsNothing);

    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(viewModel.anchor, DateTime(2026, 10, 10));

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(viewModel.anchor, DateTime(2026, 10, 9));
  });

  testWidgets('week 모드에서는 Next/Previous가 7일씩 움직인다', (tester) async {
    final viewModel = await pump(tester, DateTime(2026, 10, 9));
    viewModel.setViewMode(CalendarViewMode.week);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(viewModel.anchor, DateTime(2026, 10, 16));
  });

  testWidgets('31일에서 Next를 눌러도 달을 건너뛰지 않는다', (tester) async {
    // 클램프 전에는 DateTime(2026, 11, 31) = 12월 1일이 되어 11월을
    // 건너뛰었다. 이 경로를 UI로도 한 번 지나가 둔다.
    final viewModel = await pump(tester, DateTime(2026, 10, 31));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    expect(viewModel.anchor, DateTime(2026, 11, 30));
  });
}
