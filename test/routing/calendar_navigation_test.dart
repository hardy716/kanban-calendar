import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/routing/routes.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_screen.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

import '../helpers/localized.dart';

import '../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../data/repositories/settings_repository_test.dart' show InMemorySettingsRepository;


/// 저장소 대역을 끼운 테마 ViewModel.
///
/// 이 파일의 테스트는 테마 **영속**을 보지 않는다 — 저장된 값이 없는 상태로
/// 두면 기본값(dark)으로 시작하므로, 영속이 붙기 전과 똑같이 동작한다.
ThemeViewModel _themeViewModel() =>
    ThemeViewModel(settingsRepository: InMemorySettingsRepository());

/// 보드 목록 라우트는 공식 아키텍처로 넘어갔다 — provider override가 아니라
/// ViewModel을 만들어 넘겨야 한다.
///
/// 라우트 빌더가 다시 돌 때 같은 인스턴스를 돌려준다. 새로 만들면
/// [BoardListScreen.didUpdateWidget]이 옛 것을 dispose하는데, 그 자체는
/// 옳지만 테스트가 어느 인스턴스를 보고 있는지 설명하기 어려워진다.
class _BoardListRoute {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  final groupRepository = GroupRepositoryMemory();

  /// 앱 전역 그룹 선택의 대역. 이 화면은 My(개인)만 본다 — 그룹 목록이
  /// 비어 있으니 `selectedGroupId`는 항상 null이다.
  late final GroupViewModel groupViewModel = GroupViewModel(
    groupRepository: groupRepository,
    settingsRepository: InMemorySettingsRepository(),
    authRepository: AuthRepositoryMemory(demoUserId: 'u1'),
  );

  BoardListViewModel? _viewModel;

  BoardListScreen build() {
    final viewModel = _viewModel ??= BoardListViewModel(
      boardRepository: boards,
      taskRepository: tasks,
      deleteBoardUseCase: DeleteBoardWithTasksUseCase(
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      setBoardVisibilityUseCase: SetBoardVisibilityUseCase(
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      groupViewModel: groupViewModel,
      ownerId: 'u1',
    );
    return BoardListScreen(
      viewModel: viewModel,
      logoutViewModel: LogoutViewModel(authRepository: FakeAuthRepository()),
      deleteAccountViewModel: DeleteAccountViewModel(
        authRepository: FakeAuthRepository(),
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
        groupRepository: groupRepository,
        deleteGroupWithContentUseCase: DeleteGroupWithContentUseCase(
          boardRepository: boards,
          taskRepository: tasks,
          historyRepository: TaskHistoryRepositoryMemory(),
          groupRepository: groupRepository,
        ),
      ),
      changePasswordViewModel:
          ChangePasswordViewModel(authRepository: FakeAuthRepository()),
      switchAccountViewModel:
          SwitchAccountViewModel(authRepository: FakeAuthRepository()),
      supportsAccountManagement: true,
    );
  }

  void dispose() {
    boards.dispose();
    tasks.dispose();
    groupViewModel.dispose();
    groupRepository.dispose();
  }
}

/// 달력 라우트도 공식 아키텍처로 넘어갔다 — provider override가 아니라
/// ViewModel을 만들어 넘겨야 한다. [_BoardListRoute]와 같은 이유로 라우트
/// 빌더가 다시 돌 때 같은 인스턴스를 돌려준다.
///
/// 화면을 떠날 때 [CalendarScreen]이 ViewModel을 dispose한다 — 여기서 또
/// 부르지 않는다.
class _CalendarRoute {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();

  CalendarViewModel? _viewModel;

  CalendarScreen build() {
    final viewModel = _viewModel ??= CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: _today,
      ),
      ownerId: 'u1',
    );
    return CalendarScreen(viewModel: viewModel);
  }

  CalendarViewModel get viewModel => _viewModel!;

  void dispose() {
    boards.dispose();
    tasks.dispose();
  }
}

/// ViewModel에 주입하는 "오늘". 13b부터 달력에서 오늘을 보는 곳은 이것
/// 하나다 — 네 개의 바까지 모두 같은 ViewModel을 받으므로 바와 본문이 다른
/// 달을 가리킬 자리가 없다.
final _today = DateTime(2026, 10, 9);

/// `boardList`/`calendar` 두 라우트만 등록한 스텁 라우터로 앱을 마운트한다.
/// `go_router`는 실제 `Router` 위젯에 붙어 있어야 `goNamed`/`pushNamed`가
/// 관찰 가능한 효과를 낸다 — 평범한 `MaterialApp(home: ...)`로는 네비게이션을
/// 테스트할 수 없다(예외도 던지지 않고 그냥 조용히 아무 일도 안 일어난다).
/// 이 파일의 모든 테스트가 이 하나의 패턴을 공유한다.
GoRouter _stubRouter() => GoRouter(
      initialLocation: Routes.calendarPath,
      routes: [
        GoRoute(
          path: Routes.boardListPath,
          name: Routes.boardListName,
          builder: (context, state) => _boardListRoute.build(),
        ),
        GoRoute(
          path: Routes.calendarPath,
          name: Routes.calendarName,
          builder: (context, state) => _calendarRoute.build(),
        ),
      ],
    );

Widget _buildApp(GoRouter router) =>
    _withDeps(MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        routerConfig: router));

/// 두 화면의 AppBar 버튼들이 쓸 의존성을 심는다 — [LogoutButton]의
/// [AuthRepository]와 [AppSettingsMenu]의 [ThemeViewModel]·[LocaleViewModel]이다.
///
/// Task 14·15에서 그 두 버튼이 공식 아키텍처로 넘어가며 생긴 요구다 —
/// 로그아웃을 누르지 않고 테마를 건드리지 않는 테스트라도 화면을 세우는
/// 순간 두 `context.read`가 돈다. 반대로 `ProviderScope`는 이제 필요 없다:
/// 이 트리에 Riverpod을 읽는 위젯이 하나도 남지 않았다(라우터를 만들던
/// `appRouterProvider`는 Task 16에서 사라졌고, 이 파일은 그 override를 쓴
/// 적도 없다 — 늘 스텁 라우터를 `MaterialApp.router`에 직접 꽂았다).
///
/// 진짜 라우터의 리다이렉트 계약은 `test/routing/router_test.dart`가 본다 —
/// 이 파일은 두 화면의 네비게이션 버튼과 AppBar 폭만 본다.
Widget _withDeps(Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthRepository>(
          create: (_) => FakeAuthRepository(),
        ),
        ChangeNotifierProvider(create: (_) => _themeViewModel()),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        // 보드 목록 AppBar의 그룹 드롭다운이 읽는다 — `_boardListRoute`의
        // 인스턴스와 같아야 한다(머리말 참고).
        ChangeNotifierProvider.value(value: _boardListRoute.groupViewModel),
        // `GroupDropdown`의 "그룹 만들기"·"코드로 참여" 생성자 인자
        // (Task 10) — 심지 않으면 BoardListScreen 자체가 뜨지 않는다.
        Provider<GroupRepository>.value(value: _boardListRoute.groupRepository),
        Provider.value(
          value: JoinGroupUseCase(inviteRepository: InviteRepositoryMemory()),
        ),
      ],
      child: child,
    );

/// 두 라우트가 쓰는 Repository·ViewModel. 테스트마다 새로 만든다.
late _BoardListRoute _boardListRoute;
late _CalendarRoute _calendarRoute;

void main() {
  setUp(() {
    _boardListRoute = _BoardListRoute();
    _calendarRoute = _CalendarRoute();
  });
  tearDown(() {
    _boardListRoute.dispose();
    _calendarRoute.dispose();
  });

  testWidgets('calendar 아이콘을 누르면 /calendar로 이동한다', (tester) async {
    final stubRouter = GoRouter(
      initialLocation: Routes.boardListPath,
      routes: [
        GoRoute(
          path: Routes.boardListPath,
          name: Routes.boardListName,
          builder: (context, state) => _boardListRoute.build(),
        ),
        GoRoute(
          path: Routes.calendarPath,
          name: Routes.calendarName,
          builder: (context, state) => _calendarRoute.build(),
        ),
      ],
    );

    await tester.pumpWidget(
      _withDeps(MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        routerConfig: stubRouter)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Calendar'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      stubRouter.routerDelegate.currentConfiguration.uri.toString(),
      Routes.calendarPath,
    );
    expect(find.byType(CalendarScreen), findsOneWidget);
  });

  testWidgets('캘린더 AppBar의 뒤로가기를 누르면 /boards로 이동한다', (tester) async {
    // T4: `/calendar`는 최상위 라우트라 pop할 스택이 없다 — `goNamed`로
    // `/boards`까지 가는 명시적 `leading` 버튼이 필요한 이유(calendar_page.dart
    // dartdoc). 이 테스트는 반드시 `MaterialApp.router` + 스텁 라우터로
    // 마운트해야 한다 — 평범한 `MaterialApp(home: ...)`는 `goNamed`의 효과를
    // 전혀 관찰하지 못한다(예외도 없이 조용히 실패한다).
    final stubRouter = _stubRouter();

    await tester.pumpWidget(_buildApp(stubRouter));
    await tester.pumpAndSettle();

    expect(find.byType(CalendarScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Boards'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      stubRouter.routerDelegate.currentConfiguration.uri.toString(),
      Routes.boardListPath,
    );
    expect(find.byType(BoardListScreen), findsOneWidget);
  });

  testWidgets('스코프 바에서 Week 칩을 고르면 ViewModel의 mode가 week로 바뀐다',
      (tester) async {
    final stubRouter = _stubRouter();

    await tester.pumpWidget(_buildApp(stubRouter));
    await tester.pumpAndSettle();

    expect(_calendarRoute.viewModel.mode, PeriodUnit.month);

    // 팝업 메뉴가 없다 — CalendarModeMenu·CalendarNavBar가 PeriodScopeBar
    // 하나로 합쳐지며 단위 칩이 항상 보인다. 가로 스크롤 안에 있을 수
    // 있으니 탭 전에 그 자리로 스크롤한다.
    await tester.ensureVisible(find.text('Week'));
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_calendarRoute.viewModel.mode, PeriodUnit.week);
  });

  // T4(원래 주석): 뒤로가기(leading, 56px 기본 너비)가 들어오고
  // SegmentedButton(192px)이 PopupMenuButton 하나(48px)로 바뀐 뒤에도
  // 320~390px 폭에서 AppBar가 넘치지 않아야 한다는 보증이었다.
  //
  // **Task 5에서 예산이 다시 줄었다.** CalendarModeMenu 자체가
  // PeriodScopeBar로 흡수되며 AppBar actions에서 사라졌다 — 이제 actions는
  // AppSettingsMenu 하나뿐이다. 그래서 예산은 144 = leading(56) +
  // AppSettingsMenu(48) + trailing SizedBox(8) + NavigationToolbar 기본
  // middleSpacing(2 * 16)이다(192에서 CalendarModeMenu의 48을 뺀 값).
  // 제목도 더 이상 동적 월 라벨이 아니라 정적 "Calendar"다 — PeriodScopeBar가
  // "지금 어느 달인지"를 대신 보여주므로(calendar_screen.dart dartdoc) 그
  // 폭 보증은 이 파일이 아니라 period_scope_bar_test.dart가 진다.
  final widthToSlot = {320.0: 176.0, 360.0: 216.0, 375.0: 231.0, 390.0: 246.0};

  for (final entry in widthToSlot.entries) {
    final width = entry.key;
    final expectedSlot = entry.value;

    testWidgets('${width.toInt()}px 폭에서 넘치지 않고 title 슬롯은 W-144다',
        (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final stubRouter = _stubRouter();
      await tester.pumpWidget(_buildApp(stubRouter));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // 제목은 이제 정적인 "Calendar"다 — 그 글자로 타이틀 박스를 겨냥한다.
      final titleBox = tester.renderObject<RenderBox>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Calendar'),
        ),
      );
      expect(titleBox.constraints.maxWidth, width - 144);
      expect(width - 144, expectedSlot);
    });
  }
}
