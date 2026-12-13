// 칸반에서 **뒤로 갈 스택이 있는지** 본다.
//
// iOS QA 결함 2다. 칸반에서 왼쪽 가장자리를 스와이프해도 보드 목록으로
// 돌아가지 않았다. AppBar의 화살표는 동작했으므로 "돌아갈 수 없다"가 아니라
// **"iOS가 기대하는 방법으로 돌아갈 수 없다"**가 정확한 증상이다.
//
// 원인은 라우팅 구조였다. 다섯 라우트가 전부 형제 최상위였고 이동은
// `goNamed`다. `go`는 스택에 쌓지 않고 갈아끼우므로 pop할 것이 없고,
// pop할 것이 없으면 `CupertinoPageRoute`의 뒤로 스와이프 조건이 성립하지
// 않는다. 화살표가 동작한 것은 그것이 pop이 아니라 또 한 번의 `go`였기
// 때문이다.
//
// **제스처를 직접 흉내 내지 않는다.** 스와이프 동작은 Flutter가 보장하는
// 것이고, 이 앱이 틀린 것은 그 전제(`canPop`)였다. 그래서 전제를 본다 —
// 전제가 서면 제스처는 프레임워크가 플랫폼에 맞춰 붙인다(iOS는 가장자리
// 스와이프, 안드로이드는 시스템 뒤로 가기, 웹은 브라우저 뒤로 가기).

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
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/routing/router.dart';
import 'package:kanban_board/routing/routes.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_screen.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

import '../helpers/localized.dart';

import '../data/repositories/auth_repository_test.dart' show FakeAuthRepository;
import '../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _email = 'a@b.co';
const _password = 'pw-123456';
const _ownerId = 'u1';
const _boardId = 'b1';

Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  auth.seedAccount(email: _email, password: _password);
  await auth.signIn(email: _email, password: _password);
  return auth;
}

/// 진짜 라우터를 세운다. 보드 하나를 심어 칸반이 실제로 열리게 한다.
Future<GoRouter> _mount(WidgetTester tester, AuthRepository auth) async {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  addTearDown(boards.dispose);
  addTearDown(tasks.dispose);

  boards.boardsByOwner[auth.userId ?? _ownerId] = [
    Board(
      id: _boardId,
      name: 'Sprint 1',
      ownerId: auth.userId ?? _ownerId,
      createdAt: DateTime(2026, 10, 1),
    ),
  ];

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
        // `context.read()`가 터진다(위 둘과 같은 이유).
        Provider.value(
          value: DeleteGroupWithContentUseCase(
            boardRepository: boards,
            taskRepository: tasks,
            historyRepository: TaskHistoryRepositoryMemory(),
            groupRepository: groupRepository,
          ),
        ),
        Provider.value(value: const VisibleTasksUseCase()),
        Provider.value(
          value: MilestoneTasksUseCase(taskRepository: tasks),
        ),
        Provider<TaskHistoryRepository>.value(value: TaskHistoryRepositoryMemory()),
        Provider.value(value: const CalendarRowsUseCase()),
        Provider.value(value: const RecurrenceGhostsUseCase()),
        ChangeNotifierProvider(
            create: (_) =>
                ThemeViewModel(settingsRepository: InMemorySettingsRepository())),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        // 칸반·달력이 공유하는 전역 스코프 — router.dart가 둘 다 이것을
        // context.read()로 읽는다.
        ChangeNotifierProvider(
          create: (_) => PeriodScopeViewModel(
            settingsRepository: InMemorySettingsRepository(),
          ),
          lazy: false,
        ),
      ],
      child: MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        routerConfig: goRouter,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return goRouter;
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  testWidgets('보드를 열면 보드 목록이 아래에 남아 뒤로 갈 수 있다',
      (tester) async {
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.boardListPath);
    await tester.pumpAndSettle();
    expect(find.byType(BoardListScreen), findsOneWidget,
        reason: '전제가 깨졌다 — 보드 목록에서 시작해야 한다');

    goRouter.go(Routes.kanbanOf(_boardId));
    await tester.pumpAndSettle();

    expect(find.byType(KanbanScreen), findsOneWidget);
    expect(goRouter.canPop(), isTrue,
        reason: '칸반 아래에 돌아갈 라우트가 없다. pop할 것이 없으면 iOS의 '
            '가장자리 스와이프도, 안드로이드의 시스템 뒤로 가기도 동작하지 '
            '않는다');
  });

  testWidgets('pop하면 보드 목록으로 돌아온다', (tester) async {
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.kanbanOf(_boardId));
    await tester.pumpAndSettle();

    goRouter.pop();
    await tester.pumpAndSettle();

    expect(_location(goRouter), Routes.boardListPath);
    expect(find.byType(BoardListScreen), findsOneWidget);
    expect(find.byType(KanbanScreen), findsNothing);
  });

  testWidgets('주소로 바로 연 칸반에도 돌아갈 스택이 있다', (tester) async {
    // 딥링크·새로고침 경로다. 보드 목록을 거치지 않고 `/boards/b1`에
    // 도착해도 아래에 목록이 깔려 있어야 한다 — 없으면 그 사용자만
    // 뒤로 갈 수 없다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.kanbanOf(_boardId));
    await tester.pumpAndSettle();

    expect(goRouter.canPop(), isTrue,
        reason: '주소로 바로 연 칸반 아래에 보드 목록이 깔리지 않았다');
  });

  testWidgets('보드 목록 자신은 더 뒤로 갈 곳이 없다', (tester) async {
    // 비공허성. `canPop`이 어디서나 참이면 위 단정들은 아무것도 말하지
    // 않는다. 스택의 바닥에서는 거짓이어야 한다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.boardListPath);
    await tester.pumpAndSettle();

    expect(goRouter.canPop(), isFalse,
        reason: '보드 목록 아래에 무언가가 깔려 있다 — 뒤로 가면 어디로 '
            '가는지 설명할 수 없다');
  });

  testWidgets('칸반 AppBar의 뒤로가기는 여전히 보드 목록으로 간다',
      (tester) async {
    // 화살표는 제스처가 없는 데스크톱·웹과, 제스처를 모르는 사용자를 위해
    // 남는다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.kanbanOf(_boardId));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(_location(goRouter), Routes.boardListPath);
    expect(find.byType(BoardListScreen), findsOneWidget);
  });

  testWidgets('뒤로 갔을 때 보드 목록이 다시 만들어지지 않는다', (tester) async {
    // 스택을 가지면 따라오는 이득이다. 목록이 칸반 아래에 **살아 있으므로**
    // 돌아갈 때 다시 만들 필요가 없다 — 스크롤 위치가 남고 Firestore를
    // 다시 읽지 않는다. 형제 최상위였을 때는 목록이 통째로 사라졌다가
    // 새로 생겼다.
    //
    // 이 단정은 화살표가 pop이냐 go냐를 가르지 **않는다**. 자식 라우트가
    // 된 뒤로는 go_router가 부모 페이지를 그대로 두므로 둘 다 통과한다.
    // 가르는 것은 중첩 자체다 — 중첩을 풀면 빨개진다.
    //
    // State 객체의 동일성으로 본다. 다시 만들어졌다면 다른 인스턴스다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.boardListPath);
    await tester.pumpAndSettle();
    final before = tester.state(find.byType(BoardListScreen));

    goRouter.go(Routes.kanbanOf(_boardId));
    await tester.pumpAndSettle();
    expect(find.byType(KanbanScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(tester.state(find.byType(BoardListScreen)), same(before),
        reason: '보드 목록이 다시 만들어졌다 — pop이 아니라 go로 돌아갔다');
  });
}
