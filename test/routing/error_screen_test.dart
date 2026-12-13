// 알 수 없는 주소로 들어온 사용자가 **무엇을 보고 어디로 갈 수 있는지**를 본다.
//
// 배포 전 QA에서 잡았다. `ErrorScreen`이 `const Placeholder()` 한 줄이라,
// `/#/nope`을 연 사용자는 빈 화면에 대각선 두 줄을 봤고 돌아갈 길도 없었다.
// 포트폴리오 링크를 잘못 적거나 옛 링크를 누른 사람이 처음 만나는 화면이
// 그것이었다.
//
// 라우터를 진짜로 세워서 본다. 위젯만 단독으로 세우면 "그 주소가 실제로 이
// 화면에 도달하는가"라는, 결함의 절반을 놓친다.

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
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/routing/router.dart';
import 'package:kanban_board/routing/routes.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/core/ui/error_screen.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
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

Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  auth.seedAccount(email: _email, password: _password);
  await auth.signIn(email: _email, password: _password);
  return auth;
}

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
        ChangeNotifierProvider(
          create: (_) =>
              ThemeViewModel(settingsRepository: InMemorySettingsRepository()),
        ),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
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
  testWidgets('알 수 없는 주소는 오류 화면에 닿는다', (tester) async {
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go('/nope');
    await tester.pumpAndSettle();

    expect(find.byType(ErrorScreen), findsOneWidget);
  });

  testWidgets('무슨 일인지 설명하고 돌아갈 버튼을 준다', (tester) async {
    // 비어 있지 않다는 것만으로는 부족하다. `Placeholder`도 "무언가"는
    // 그렸다 — 다만 읽을 것도 누를 것도 없었다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go('/nope');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(
      find.text('The address may be wrong, or the page may have moved.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Go to my boards'), findsOneWidget);
  });

  testWidgets('버튼을 누르면 보드 목록으로 돌아간다', (tester) async {
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go('/nope');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Go to my boards'));
    await tester.pumpAndSettle();

    expect(_location(goRouter), Routes.boardListPath);
    expect(find.byType(BoardListScreen), findsOneWidget);
  });

  testWidgets('로그아웃 상태에서는 오류 화면에 닿기 전에 로그인으로 간다',
      (tester) async {
    // 리다이렉트가 먼저 걸린다. 알 수 없는 주소라도 세션이 없으면
    // 로그인으로 보내는 것이 맞다 — 오류 화면에서 "내 보드로 가기"를
    // 누르는 것과 같은 결과이고, 한 단계 덜 거친다.
    //
    // 이 단정이 서 있어야 `ErrorScreen`이 세션을 몰라도 되는 이유가
    // 설명된다. 로그인한 사용자만 이 화면을 본다.
    final goRouter = await _mount(tester, FakeAuthRepository());

    goRouter.go('/nope');
    await tester.pumpAndSettle();

    expect(_location(goRouter), Routes.loginPath);
    expect(find.byType(ErrorScreen), findsNothing);
  });

  testWidgets('문구가 ARB에서 온다 — 한국어로도 뜬다', (tester) async {
    // 영어만 보면 문자열을 위젯에 박아 두어도 통과한다.
    final auth = await _signedIn();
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
          ChangeNotifierProvider(
            create: (_) => ThemeViewModel(
                settingsRepository: InMemorySettingsRepository()),
          ),
          ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        ],
        child: MaterialApp.router(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: const Locale('ko'),
          routerConfig: goRouter,
        ),
      ),
    );
    await tester.pumpAndSettle();

    goRouter.go('/nope');
    await tester.pumpAndSettle();

    expect(find.text('페이지를 찾을 수 없습니다'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '내 보드로 가기'), findsOneWidget);
  });
}
