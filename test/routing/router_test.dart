// 라우터의 **리다이렉트 계약**을 검증한다.
//
// 이 계약이 조용히 깨지는 것이 이 앱에서 가장 비싼 회귀다 — 로그인하지
// 않은 사용자가 보드 목록을 열거나(Firestore가 permission-denied를 던진다),
// 로그인에 성공해도 로그인 화면에 남거나, 로그인 경로가 자기 자신으로
// 무한 리다이렉트하는 세 가지가 전부 예외 없이 "그냥 화면이 이상하다"로
// 나타난다.
//
// 진짜 [GoRouter]를 세운다. 리다이렉트는 `GoRouter` 설정 안의 클로저이고
// `GoRouterState`를 외부에서 만들 수 없으므로, 규칙만 떼어 부르는 단위
// 테스트는 불가능하다 — 라우터를 `MaterialApp.router`에 꽂고 실제로
// 이동시켜 최종 위치를 본다. 그래서 라우트 빌더가 요구하는 의존성을 모두
// 심는다(main.dart의 MultiProvider와 같은 구성, 구현만 인메모리 대역이다).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/routing/router.dart';
import 'package:kanban_board/routing/routes.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_screen.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/ui/login/widgets/login_screen.dart';

import '../helpers/localized.dart';

import '../data/repositories/auth_repository_test.dart' show FakeAuthRepository;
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

const _email = 'a@b.co';
const _password = 'pw-123456';

/// 로그인하지 않은 사용자가 열어서는 안 되는 위치 하나. 경로 파라미터가 있는
/// 라우트를 일부러 고른다 — `:boardId`를 치환하는 자리가 [Routes.kanbanOf]
/// 하나뿐임을 같이 쓴다.
final _protected = Routes.kanbanOf('b1');

/// 이미 인증된 [FakeAuthRepository]. 계정을 심고 로그인까지 끝낸 상태다.
Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  auth.seedAccount(email: _email, password: _password);
  await auth.signIn(email: _email, password: _password);
  expect(auth.isAuthenticated, isTrue, reason: '대역이 로그인되지 않았다');
  return auth;
}

/// 진짜 라우터를 세워 돌려준다. 라우트 빌더의 의존성은 모두 인메모리다.
Future<GoRouter> _mount(WidgetTester tester, AuthRepository auth) async {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  addTearDown(boards.dispose);
  addTearDown(tasks.dispose);

  final goRouter = router(auth);
  addTearDown(goRouter.dispose);

  final groupRepository = GroupRepositoryMemory();
  addTearDown(groupRepository.dispose);
  final groupViewModel = GroupViewModel(
    groupRepository: groupRepository,
    settingsRepository: InMemorySettingsRepository(),
    authRepository: auth,
  );
  addTearDown(groupViewModel.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthRepository>.value(value: auth),
        // 보드 목록 AppBar의 그룹 드롭다운이 읽는다.
        ChangeNotifierProvider.value(value: groupViewModel),
        // `GroupDropdown`의 "그룹 만들기"·"코드로 참여" 생성자 인자
        // (Task 10) — 심지 않으면 BoardListScreen 자체가 뜨지 않는다.
        Provider<GroupRepository>.value(value: groupRepository),
        Provider.value(
          value: JoinGroupUseCase(inviteRepository: InviteRepositoryMemory()),
        ),
        Provider<BoardRepository>.value(value: boards),
        Provider<TaskRepository>.value(value: tasks),
        Provider.value(
          value: DeleteBoardWithTasksUseCase(
            boardRepository: boards,
            taskRepository: tasks,
            historyRepository: TaskHistoryRepositoryMemory(),
          ),
        ),
        // `BoardListViewModel`이 Task 12부터 읽는다 — 심지 않으면
        // `router.dart`의 `context.read()`가 터진다.
        Provider.value(
          value: SetBoardVisibilityUseCase(
            boardRepository: boards,
            taskRepository: tasks,
            historyRepository: TaskHistoryRepositoryMemory(),
          ),
        ),
        // 계정 탈퇴 화면이 Task 15부터 읽는다 — 심지 않으면 `router.dart`의
        // `context.read()`가 터진다(위와 같은 이유).
        Provider.value(
          value: DeleteGroupWithContentUseCase(
            boardRepository: boards,
            taskRepository: tasks,
            historyRepository: TaskHistoryRepositoryMemory(),
            groupRepository: groupRepository,
          ),
        ),
        Provider.value(value: const VisibleTasksUseCase()),
        Provider<TaskHistoryRepository>.value(value: TaskHistoryRepositoryMemory()),
        Provider.value(value: const CalendarRowsUseCase()),
        Provider.value(value: const RecurrenceGhostsUseCase()),
        Provider.value(value: const YearDensityUseCase()),
        ChangeNotifierProvider(create: (_) => _themeViewModel()),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        // 실제 router()가 칸반·달력 양쪽에 공유하는 전역 스코프를 읽는다 —
        // 심지 않으면 ProviderNotFoundException으로 라우트 빌더가 터진다.
        ChangeNotifierProvider(
          create: (_) => PeriodScopeViewModel(
            settingsRepository: InMemorySettingsRepository(),
          ),
        ),
      ],
      child: MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        routerConfig: goRouter),
    ),
  );
  await tester.pumpAndSettle();

  return goRouter;
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  testWidgets('로그아웃 상태에서 보호된 위치는 로그인으로 보낸다', (tester) async {
    final goRouter = await _mount(tester, FakeAuthRepository());

    goRouter.go(_protected);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_location(goRouter), Routes.loginPath);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('로그아웃 상태에서 로그인 경로 자신은 리다이렉트하지 않는다',
      (tester) async {
    // 로그인 경로가 **도달 가능**해야 한다는 계약이다. 로그아웃 분기의
    // 목적지가 로그인 경로가 아닌 다른 곳을 가리키게 되면 이 테스트가
    // 깨진다.
    //
    // 반대로 `!isLoginRoute` 가드만 떼는 것은 이 테스트로 잡히지 않는다 —
    // go_router가 현재 위치와 같은 곳으로의 리다이렉트를 스스로 무시한다
    // (configuration.dart: `routeRedirectLocation != prevLocation`). 그래서
    // 그 가드는 루프를 막는 장치가 아니라 의도를 적어둔 것이다. 실제로
    // 떼어 보고 확인했다.
    final goRouter = await _mount(tester, FakeAuthRepository());

    expect(_location(goRouter), Routes.loginPath);

    goRouter.go(Routes.loginPath);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_location(goRouter), Routes.loginPath);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('인증된 상태에서 로그인 경로는 보드 목록으로 보낸다', (tester) async {
    // initialLocation이 로그인 경로이므로 첫 프레임부터 리다이렉트가 돈다.
    final goRouter = await _mount(tester, await _signedIn());

    expect(tester.takeException(), isNull);
    expect(_location(goRouter), Routes.boardListPath);
    expect(find.byType(BoardListScreen), findsOneWidget);
  });

  testWidgets('인증된 상태에서 보호된 위치는 그대로 둔다', (tester) async {
    // 리다이렉트 목적지(/boards)가 아닌 다른 보호된 위치를 고른다 —
    // /boards로 보는 테스트는 "그대로 뒀다"와 "/boards로 보냈다"를 구분할 수
    // 없다.
    final goRouter = await _mount(tester, await _signedIn());

    goRouter.go(Routes.calendarPath);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_location(goRouter), Routes.calendarPath);
    expect(find.byType(CalendarScreen), findsOneWidget);
  });

  testWidgets('refreshListenable: 로그인하면 라우터를 다시 만들지 않아도 옮겨간다',
      (tester) async {
    // 옛 `MyApp`이 손으로 하던 일이다 — [AuthRepository]에 리스너를 달고
    // `router.refresh()`를 불렀다. 이제 `refreshListenable: authRepository`가
    // 한다. 이 테스트가 그 선을 지킨다: 같은 라우터 인스턴스를 그대로 두고
    // 대역만 로그인시켜도 리다이렉트 결과가 바뀌어야 한다.
    final auth = FakeAuthRepository();
    auth.seedAccount(email: _email, password: _password);

    final goRouter = await _mount(tester, auth);
    expect(_location(goRouter), Routes.loginPath);
    expect(find.byType(LoginScreen), findsOneWidget);

    await auth.signIn(email: _email, password: _password);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_location(goRouter), Routes.boardListPath);
    expect(find.byType(BoardListScreen), findsOneWidget);
  });
}
