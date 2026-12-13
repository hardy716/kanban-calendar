// 달력 본문. Riverpod 없이 [CalendarViewModel]만으로 돈다 — 옛 버전은
// `allTasksProvider`/`boardListProvider`/`calendarFocusProvider`를 override해
// 세웠는데, 그 셋이 전부 ViewModel의 상태가 되었다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_view.dart';
import 'package:kanban_board/ui/calendar/widgets/day_agenda.dart';
import 'package:kanban_board/ui/calendar/widgets/month_grid.dart';
import 'package:kanban_board/ui/calendar/widgets/task_bar.dart';
import 'package:kanban_board/ui/calendar/widgets/week_strip.dart';
import 'package:kanban_board/ui/calendar/widgets/year_grid.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

Task _task({
  required String id,
  String title = 'title',
  String description = '',
  DateTime? start,
  DateTime? due,
}) =>
    Task(
      id: id,
      title: title,
      description: description,
      status: TaskStatus.inProgress,
      boardId: 'b1',
      startDate: start,
      dueDate: due,
      createdAt: DateTime(2026, 10, 1),
    );

void main() {
  const ownerId = 'u1';

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner[ownerId] = [
      Board(
        id: 'b1',
        name: 'Sprint Board',
        ownerId: ownerId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
  });

  tearDown(() {
    tasks.dispose();
    boards.dispose();
  });

  /// [CalendarView]를 ViewModel과 함께 세우고 load까지 끝낸다.
  ///
  /// load를 여기서 실행한다 — 실제 앱에서는 `CalendarScreen.initState`가
  /// 하는 일이고, 이 테스트는 그 화면 없이 본문만 세우기 때문이다.
  Future<CalendarViewModel> pump(
    WidgetTester tester, {
    required List<Task> seed,
    required PeriodUnit mode,
    required DateTime anchor,
    required DateTime today,
    TaskHistoryRepository? history,
  }) async {
    tasks.tasksByOwner[ownerId] = [...seed];

    final viewModel = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: history ?? TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: today,
      ),
      ownerId: ownerId,
    );
    addTearDown(viewModel.dispose);

    viewModel.setViewMode(mode);
    viewModel.focusDay(anchor);
    await viewModel.load.execute();

    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: CalendarView(viewModel: viewModel),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return viewModel;
  }

  group('CalendarView', () {
    testWidgets('month 모드: WeekStrip 6개, 월 안의 태스크는 TaskBar로 그려진다', (tester) async {
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '월간 태스크',
            start: DateTime(2026, 10, 5),
            due: DateTime(2026, 10, 6),
          ),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      expect(find.byType(MonthGrid), findsOneWidget);
      expect(find.byType(WeekStrip), findsNWidgets(6));
      expect(find.byType(TaskBar), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('week 모드: WeekStrip 1개, 그 주 안의 태스크는 TaskBar로 그려진다', (tester) async {
      // 2026-10-14는 수요일. 그 주는 10/11~10/17.
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '주간 태스크',
            start: DateTime(2026, 10, 12),
            due: DateTime(2026, 10, 13),
          ),
        ],
        mode: PeriodUnit.week,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      expect(find.byType(WeekStrip), findsOneWidget);
      expect(find.byType(TaskBar), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('day 모드: DayAgenda가 보드 이름·상태·제목·설명을 모두 보여준다', (tester) async {
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '오늘 할 일',
            description: '설명입니다',
            start: DateTime(2026, 10, 14),
            due: DateTime(2026, 10, 14),
          ),
        ],
        mode: PeriodUnit.day,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      expect(find.byType(DayAgenda), findsOneWidget);
      // 보드 이름은 ViewModel의 boardNameOf에서 온다 — 옛
      // `boardNameProvider`의 자리다.
      expect(find.text('Sprint Board'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('오늘 할 일'), findsOneWidget);
      expect(find.text('설명입니다'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('year 모드: 막대 기반 위젯이 아니라 YearGrid가 뜬다 — 예외도 흰 화면도 아니다',
        (tester) async {
      // Task 7 전에는 CalendarRowsUseCase.windows(year, ...)가 빈 목록을
      // 돌려줘 rows도 비었고, "준비 중" 문구만 떴다. 이제는 YearGrid가
      // (막대가 아니라) 미니 월 12개 + 점으로 그 자리를 채운다.
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '아무 때나',
            start: DateTime(2026, 3, 5),
            due: DateTime(2026, 3, 5),
          ),
        ],
        mode: PeriodUnit.year,
        anchor: DateTime(2026, 6, 15),
        today: DateTime(2026, 6, 15),
      );

      expect(find.byType(MonthGrid), findsNothing);
      expect(find.byType(WeekStrip), findsNothing);
      expect(find.byType(DayAgenda), findsNothing);
      expect(find.byType(YearGrid), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('year 모드: 미니 월 머리글을 탭하면 PeriodScopeViewModel이 month+그 달로 바뀐다',
        (tester) async {
      // 콜백이 불렸는지가 아니라 PeriodScopeViewModel.focus()가 실제로 낸
      // 효과를 본다 — viewModel.scope는 CalendarViewModel이 들고 있지 않고
      // 그 전역 ViewModel에 위임하는 getter다.
      final viewModel = await pump(
        tester,
        seed: const [],
        mode: PeriodUnit.year,
        anchor: DateTime(2026, 6, 15),
        today: DateTime(2026, 6, 15),
      );

      // 영문 로케일이므로 9월 약칭은 'Sep'다.
      await tester.tap(find.text('Sep'));
      await tester.pumpAndSettle();

      expect(viewModel.mode, PeriodUnit.month);
      expect(viewModel.anchor, DateTime(2026, 9, 1));
      expect(viewModel.scope.unit, PeriodUnit.month);
      expect(viewModel.scope.anchor, DateTime(2026, 9, 1));
    });

    testWidgets('year 모드: 날짜 칸을 탭하면 PeriodScopeViewModel이 day+그 날로 바뀐다',
        (tester) async {
      final viewModel = await pump(
        tester,
        seed: const [],
        mode: PeriodUnit.year,
        anchor: DateTime(2026, 6, 15),
        today: DateTime(2026, 6, 15),
      );

      final dayKey =
          Key('yearGridDayNumber:${DateTime(2026, 4, 1).toIso8601String()}:true');
      await tester.tap(find.byKey(dayKey));
      await tester.pumpAndSettle();

      expect(viewModel.mode, PeriodUnit.day);
      expect(viewModel.anchor, DateTime(2026, 4, 1));
      expect(viewModel.scope.unit, PeriodUnit.day);
      expect(viewModel.scope.anchor, DateTime(2026, 4, 1));
    });

    testWidgets('startDate만 있고 dueDate가 없는(open-ended) 태스크는 열림 끝 표시가 뜬다',
        (tester) async {
      await pump(
        tester,
        seed: [_task(id: 't1', title: '끝없는 태스크', start: DateTime(2026, 10, 14))],
        mode: PeriodUnit.week,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      expect(find.byIcon(Icons.arrow_forward), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'month 모드: maxLanes(3)을 넘는 막대는 "+N more"로 뭉치고, 탭하면 그 날로 focus가 day 모드로 바뀐다',
        (tester) async {
      // 같은 날(10/14)에 4개가 겹친다. placeSpans는 clippedStart 동점일 때
      // keyOf(= task.id) 오름차순으로 레인을 배정하므로 a,b,c는 레인
      // 0,1,2(maxLanes=3 안에 들어 보임)에, d는 레인 3(넘침)에 놓인다 — 숨는
      // 건 정확히 1개, 그래서 "+1 more"다.
      final day = DateTime(2026, 10, 14);
      final viewModel = await pump(
        tester,
        seed: [
          _task(id: 'a', title: 'A', start: day, due: day),
          _task(id: 'b', title: 'B', start: day, due: day),
          _task(id: 'c', title: 'C', start: day, due: day),
          _task(id: 'd', title: 'D', start: day, due: day),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      expect(find.byType(TaskBar), findsNWidgets(3));
      expect(find.text('+1 more'), findsOneWidget);

      // maxLanes(3)+1번째 레인은 이 칸 높이에서 SingleChildScrollView가
      // 스크롤해야 보이는 위치에 놓인다 — 탭 전에 실제로 보이는 곳까지
      // 스크롤해야 탭 좌표가 올바른 위젯에 맞는다.
      await tester.ensureVisible(find.text('+1 more'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+1 more'));
      await tester.pumpAndSettle();

      expect(viewModel.mode, PeriodUnit.day);
      expect(viewModel.anchor, day);
      expect(tester.takeException(), isNull);
    });

    testWidgets('에러 상태: load가 실패하면 CalendarView는 에러 UI를 보여주고 예외를 삼킨다',
        (tester) async {
      // 옛 버전은 `allTasksProvider`가 던지는 경로였다. Command는 던지지
      // 않으므로 지금은 Repository의 실패가 `load.error`로 남고, 본문이 그
      // 상태를 읽어 ErrorIndicator를 그린다.
      tasks.failWith = Exception('boom');

      await pump(
        tester,
        seed: const [],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.textContaining('Error loading calendar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('에러 뒤 Retry를 누르면 load를 다시 실행한다', (tester) async {
      tasks.failWith = Exception('boom');

      final viewModel = await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '되살아난 태스크',
            start: DateTime(2026, 10, 5),
            due: DateTime(2026, 10, 5),
          ),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      // 옛 `ref.invalidate(...)`의 자리다 — ViewModel에서는 같은 명령을 한
      // 번 더 실행하는 것이 재시도다.
      tasks.failWith = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(viewModel.load.completed, isTrue);
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(find.text('되살아난 태스크'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('month 모드: 두 줄에 걸친 막대는 경계에서만 이어짐 표시가 뜬다', (tester) async {
      // 10/1~10/14 막대는 row0(9/27~10/3)에서 시작해 row1(10/4~10/10)로
      // 넘어간다(그 다음 row2에서 끝난다). row0에서는 뒤로 이어짐만,
      // row1에서는 앞으로 이어짐만 보여야 한다 — bar_layout_test.dart의
      // §5.3 안정성 테스트를 실제 렌더 트리에서 다시 확인한다.
      await pump(
        tester,
        seed: [
          _task(
            id: 'long',
            title: '긴 태스크',
            start: DateTime(2026, 10, 1),
            due: DateTime(2026, 10, 14),
          ),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      final weekStrips = find.byType(WeekStrip);
      final row0 = weekStrips.at(0);
      final row1 = weekStrips.at(1);

      expect(
        find.descendant(of: row0, matching: find.byIcon(Icons.chevron_right)),
        findsOneWidget,
        reason: 'row0에서 뒤로 이어짐 표시가 있어야 한다',
      );
      expect(
        find.descendant(of: row0, matching: find.byIcon(Icons.chevron_left)),
        findsNothing,
        reason: 'row0은 창 시작과 겹치지 않으니 앞으로 이어짐 표시가 없어야 한다',
      );
      expect(
        find.descendant(of: row1, matching: find.byIcon(Icons.chevron_left)),
        findsOneWidget,
        reason: 'row1에서 앞으로 이어짐 표시가 있어야 한다',
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('T11 Part B: 막대/타일 탭 → TaskDialog', () {
    TextField titleFieldOf(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField).first);

    testWidgets(
        'month 모드: TaskBar를 탭하면 그 태스크의 제목으로 TaskDialog가 열린다(여러 개 중 정확히 그 태스크)',
        (tester) async {
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '첫 번째 태스크',
            start: DateTime(2026, 10, 5),
            due: DateTime(2026, 10, 5),
          ),
          _task(
            id: 't2',
            title: '두 번째 태스크',
            start: DateTime(2026, 10, 7),
            due: DateTime(2026, 10, 7),
          ),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      await tester.tap(find.text('두 번째 태스크'));
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsOneWidget);
      expect(find.text('Edit Task'), findsOneWidget);
      expect(titleFieldOf(tester).controller!.text, '두 번째 태스크');
      expect(tester.takeException(), isNull);
    });

    testWidgets('week 모드: TaskBar를 탭하면 그 태스크의 제목으로 TaskDialog가 열린다',
        (tester) async {
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '주간 태스크',
            start: DateTime(2026, 10, 12),
            due: DateTime(2026, 10, 13),
          ),
        ],
        mode: PeriodUnit.week,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      await tester.tap(find.byType(TaskBar).first);
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsOneWidget);
      expect(titleFieldOf(tester).controller!.text, '주간 태스크');
      expect(tester.takeException(), isNull);
    });

    testWidgets('day 모드: DayAgenda 타일을 탭하면 그 태스크의 제목으로 TaskDialog가 열린다',
        (tester) async {
      await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '오늘 할 일',
            start: DateTime(2026, 10, 14),
            due: DateTime(2026, 10, 14),
          ),
        ],
        mode: PeriodUnit.day,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      await tester.tap(find.byType(Card));
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsOneWidget);
      expect(titleFieldOf(tester).controller!.text, '오늘 할 일');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'end-to-end: 막대를 탭해 열고 상태를 바꿔 Save하면 Repository까지 바뀐 Task가 쓰인다',
        (tester) async {
      final viewModel = await pump(
        tester,
        seed: [
          _task(
            id: 't1',
            title: '상태 바뀔 태스크',
            start: DateTime(2026, 10, 5),
            due: DateTime(2026, 10, 5),
          ),
        ],
        mode: PeriodUnit.month,
        anchor: DateTime(2026, 10, 1),
        today: DateTime(2026, 10, 9),
      );

      await tester.tap(find.byType(TaskBar).first);
      await tester.pumpAndSettle();

      // 액션바가 고정된 뒤로 다이얼로그의 내용 영역이 그만큼 줄어,
      // 상태 선택기가 스크롤 아래에 놓인다. 실제 앱에서도 내려서 누른다.
      await tester.ensureVisible(
          find.byType(DropdownButtonFormField<TaskStatus>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<TaskStatus>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done').last);
      await tester.pumpAndSettle();

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsNothing);
      expect(viewModel.updateTask.completed, isTrue);
      final stored = tasks.tasksByOwner[ownerId]!.single;
      expect(stored.id, 't1');
      expect(stored.status, TaskStatus.done);
      expect(tester.takeException(), isNull);
    });
  });

  group('T14b: 고스트/히스토리 탭 — isInteractive를 풀지 않고도 고스트는 시리즈를 연다', () {
    testWidgets('고스트 막대를 탭하면 그 시리즈의 TaskDialog가 열린다', (tester) async {
      final recurringTask = _task(
        id: 's1',
        title: '반복 태스크',
        start: DateTime(2026, 10, 12),
        due: DateTime(2026, 10, 12),
      ).copyWith(recurrence: const Recurrence.daily());

      await pump(
        tester,
        seed: [recurringTask],
        mode: PeriodUnit.week,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
      );

      final ghostBar = find.byWidgetPredicate(
        (w) => w is TaskBar && w.span.payload is GhostEntry,
      );
      // 고스트가 실제로 떠 있어야 이 테스트가 공허하지 않다 — daily
      // 규칙이 10/13~10/17에 걸쳐 고스트를 펼친다.
      expect(ghostBar, findsAtLeastNWidgets(1));

      await tester.tap(ghostBar.first);
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsOneWidget);
      expect(find.text('Edit Task'), findsOneWidget);
      final titleField = tester.widget<TextField>(find.byType(TextField).first);
      expect(
        titleField.controller!.text,
        '반복 태스크',
        reason: 'onOpenSeries가 seriesId로 실제 태스크를 찾아 열어야 한다',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('히스토리 막대를 탭해도 아무 일도 일어나지 않는다', (tester) async {
      final history = TaskHistoryRepositoryMemory();
      await history.record(
        ownerId: ownerId,
        history: TaskHistory(
          id: 's1_20261012',
          seriesId: 's1',
          boardId: 'b1',
          title: '지난 회차',
          occurrenceDate: DateTime(2026, 10, 12),
          done: true,
        ),
      );

      await pump(
        tester,
        seed: const [],
        mode: PeriodUnit.week,
        anchor: DateTime(2026, 10, 14),
        today: DateTime(2026, 10, 14),
        history: history,
      );

      final historyBar = find.byWidgetPredicate(
        (w) => w is TaskBar && w.span.payload is HistoryEntry,
      );
      expect(historyBar, findsOneWidget, reason: '히스토리 막대가 실제로 떠 있어야 공허하지 않다');

      await tester.tap(historyBar);
      await tester.pumpAndSettle();

      expect(find.byType(TaskDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
