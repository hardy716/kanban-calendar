// 달력 라우트의 화면. 13b부터 본문과 네 개의 바가 모두 주입한
// [CalendarViewModel] 하나로 돈다 — 13a 과도기의 두 DI 시스템 공존은
// 끝났다. ProviderScope도 사라졌다 — 마지막까지 그것을 요구했던 AppBar의
// [AppSettingsMenu]가 [ThemeViewModel]·[LocaleViewModel]을 받으면서, 13a가
// 남겨둔 방어용 override들(boardList/allTasks/calendarToday)도 함께
// 지웠다: 심을 컨테이너가 없으면 방어할 것도 없다. 단정은 한 줄도 바뀌지
// 않았다 — 심는 방법만 바뀌었다.
//
// 옛 이름은 test/pages/calendar/calendar_page_test.dart였다 — 대상이
// CalendarPage에서 CalendarScreen으로 옮겨가면서 같이 따라왔다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/board_filter_bar.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_add_button.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_screen.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_view.dart';
import 'package:kanban_board/ui/calendar/widgets/unscheduled_button.dart';
import 'package:kanban_board/ui/core/ui/period_scope_bar.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/ui/settings/widgets/app_settings_menu.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../../data/repositories/settings_repository_test.dart' show InMemorySettingsRepository;


/// 저장소 대역을 끼운 테마 ViewModel.
///
/// 이 파일의 테스트는 테마 **영속**을 보지 않는다 — 저장된 값이 없는 상태로
/// 두면 기본값(dark)으로 시작하므로, 영속이 붙기 전과 똑같이 동작한다.
ThemeViewModel _themeViewModel() =>
    ThemeViewModel(settingsRepository: InMemorySettingsRepository());

void main() {
  final today = DateTime(2026, 10, 9);

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;
  late CalendarViewModel viewModel;

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner['u1'] = [
      Board(
        id: 'b1',
        name: 'Sprint 1',
        ownerId: 'u1',
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    viewModel = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: today,
      ),
      ownerId: 'u1',
    );
  });

  tearDown(() {
    tasks.dispose();
    boards.dispose();
  });

  /// 라우터가 refresh해도 같은 ViewModel을 돌려준다 — 새로 만들면
  /// [CalendarScreen.didUpdateWidget]이 옛 것을 dispose하는데, 그 자체는
  /// 옳지만 테스트가 어느 인스턴스를 보고 있는지 설명하기 어려워진다.
  ///
  /// [ThemeViewModel]과 [LocaleViewModel]을 심는 이유는 AppBar의 토글
  /// 버튼 둘이다 — 테마도 언어도 건드리지 않는 테스트라도 화면을 세우는
  /// 순간 두 `context.read`가 돈다.
  Widget buildScreen() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => _themeViewModel()),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        home: CalendarScreen(viewModel: viewModel),
      ),
    );
  }

  testWidgets('조립되면 예외 없이 CalendarView·제목·모드 전환·버튼들이 모두 트리에 있다',
      (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CalendarView), findsOneWidget);

    // AppBar 제목은 이제 정적인 "Calendar"다 — "지금 어느 달인지"는
    // PeriodScopeBar의 범위 라벨이 보여준다(ViewModel의 anchor는 주입한
    // 오늘(2026-10-9)에서 출발하므로 'October 2026'이어야 한다). 둘 다
    // 'October 2026'을 그리면 `find.text`가 두 개를 집어 테스트가
    // 깨진다 — 그래서 제목에서 그 글자를 뺐다.
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);

    // CalendarModeMenu(AppBar actions)와 CalendarNavBar(바텀 바)는
    // PeriodScopeBar 하나로 합쳐졌다 — 단위 선택도 앞뒤 이동도 이제
    // 이 위젯 하나가 맡는다(calendar_bottom_bar.dart dartdoc 참고).
    expect(find.byType(PeriodScopeBar), findsOneWidget);
    expect(find.byType(CalendarAddButton), findsOneWidget);
    expect(find.byType(UnscheduledButton), findsOneWidget);
    expect(find.byType(AppSettingsMenu), findsOneWidget);
  });

  testWidgets('화면에서 Next를 누르면 스코프 바의 범위 라벨이 다음 달로 바뀐다', (tester) async {
    // ViewModel 테스트가 아니라 **조립**의 테스트다 — 버튼이 실제로
    // 화면 트리 안에 있고 그 탭이 라벨까지 닿는지를 본다. AppBar 제목은
    // 더 이상 달을 말하지 않는다(정적인 "Calendar") — 그 정보는
    // PeriodScopeBar의 범위 라벨로 옮겨갔다.
    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(find.text('October 2026'), findsOneWidget);

    // PeriodScopeBar의 이동 버튼은 모드별 문구("Next month")가 아니라
    // 범용 문구("Next")다 — 칸반과도 공유하는 바라 "month"를 말할 수 없다.
    // 바의 내용이 Expanded 폭을 넘어 가로 스크롤 안에 있으므로, 탭하기
    // 전에 그 자리로 스크롤해야 한다(month_grid.dart의 "+N more"와 같은
    // 이유).
    await tester.ensureVisible(find.byTooltip('Next'));
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('October 2026'), findsNothing);

    await tester.ensureVisible(find.byTooltip('Today'));
    await tester.tap(find.byTooltip('Today'));
    await tester.pumpAndSettle();

    expect(find.text('October 2026'), findsOneWidget);
  });

  testWidgets('스코프 바에서 Day 칩을 고르면 ViewModel의 mode가 바뀐다', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(viewModel.mode, PeriodUnit.month);

    // 팝업 메뉴가 없다 — PeriodScopeBar는 네 단위를 칩으로 늘 보여준다.
    await tester.ensureVisible(find.text('Day'));
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    expect(viewModel.mode, PeriodUnit.day);
  });

  testWidgets('바텀 바의 "N tasks in view"는 지금 창에 걸치는 수다', (tester) async {
    // 13a/13b 과도기에는 이 숫자가 `calendarFocusProvider`를 거울로 삼는
    // 브리지를 통해 계산됐고, 그 거울이 어긋나면 사용자가 달을 옮겨도
    // 숫자가 오늘이 든 달에 머물렀다. 지금은 같은 ViewModel이 본문과 이
    // 라벨을 함께 그리므로 어긋날 자리가 없다 — 그것을 조립 수준에서
    // 확인한다(브리지 단정을 대신한다).
    tasks.tasksByOwner['u1'] = [
      Task(
        id: 't-oct',
        title: 'In October',
        status: TaskStatus.backlog,
        boardId: 'b1',
        startDate: DateTime(2026, 10, 5),
        dueDate: DateTime(2026, 10, 6),
        createdAt: DateTime(2026, 10, 1),
      ),
    ];

    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(find.text('1 task in view'), findsOneWidget);

    // 10월을 벗어나면 그 태스크는 창 밖이다 — 2026-12는 10월 그리드
    // (09-27 ~ 11-07)에 걸치지 않는다. Next 버튼은 PeriodScopeBar의 가로
    // 스크롤 안에 있어 먼저 그 자리로 스크롤해야 한다.
    await tester.ensureVisible(find.byTooltip('Next'));
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Next'));
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();

    expect(find.text('0 tasks in view'), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 375.0, 390.0]) {
    testWidgets('${width.toInt()}px 폭에서도 상단 바가 넘치지 않는다', (tester) async {
      // 모드 전환 버튼이 글자 라벨(Day/Week/Month)이었을 때 360px에서 22px,
      // 375px에서 6.5px 넘쳤다 — 전체 화면을 좁은 폭에서 그려보는 테스트가
      // 없어서 놓쳤던 리그레션. 그 뒤로 AppSettingsMenu와 날짜 이동 버튼
      // 세 개가 더 들어왔다. 측정값: 세 버튼을 AppBar actions에 함께 두면
      // 360px에서 32px, 375px에서 17px 넘친다(192px짜리 SegmentedButton
      // 때문). 그래서 날짜 이동은 아래 줄로 내렸고, 이 테스트가 그 선택을
      // 되돌리면 빨개진다. 지원 최소 폭은 360이다(2026-10-23 hardys 결정) —
      // 320은 그 하한 밑에서도 말줄임으로 안전하게 degrade하는지 보는 공짜
      // 커버리지일 뿐이고, "320이 초록이니 320도 지원된다"로 읽으면 안 된다.
      // 360 슬롯에 월/연 라벨 12개가 전부 들어간다는 진짜 보증은 이 파일이
      // 아니라 month_label_width_test.dart가 한다.
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('휴대폰 크기 뷰포트(390x844)에서 CalendarView에 실제로 주어지는 높이를 측정한다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    final size = tester.getSize(find.byType(CalendarView));
    // 이 숫자는 README에 적힌 `+N more` 재현 공식의 상수다:
    // `CalendarView 높이 = screenHeight - topInset - 104`,
    // 104 = AppBar(56) + 아래 줄(48). 위젯 테스트의 상단 인셋은 0이다.
    //
    // hardys가 `+N more`를 그대로 두기로 정한 전제가 **본문 높이 불변**이다.
    // 날짜 이동을 새 줄로 올리는 식의 변경은 이 값을 48px 깎아 임계치를
    // 787에서 835로 올리고, 지금 통과하는 iPhone 14(797)까지 미달로
    // 떨어뜨린다. 그래서 기록용 print가 아니라 단정이다.
    expect(size.height, 844 - kToolbarHeight - BoardFilterBar.height);
  });
}
