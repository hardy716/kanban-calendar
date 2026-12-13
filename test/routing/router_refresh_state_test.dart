// 라우터가 `refresh`될 때 **화면 상태가 살아남는가**를 본다.
//
// 걱정의 출처: `refreshListenable: authRepository`는 리다이렉트 계약의
// 핵심인데(`router_test.dart` 참고), 라우트 빌더가 매번 ViewModel을 `new`
// 한다. 빌더가 리프레시마다 다시 돈다면 달력이 보고 있던 달, 보드 필터,
// 칸반의 날짜 범위가 사용자가 아무것도 누르지 않았는데 날아간다 —
// `AuthRepository`는 Firebase의 `authStateChanges`를 중계하고 그 스트림은
// 로그인·로그아웃만이 아니라 **토큰 갱신에도** 흐르기 때문이다.
//
// **실제로는 날아가지 않는다.** go_router는 위치가 그대로면 라우트를 다시
// 만들지 않아서, 리프레시가 와도 같은 Widget이 살아 있고 ViewModel도 그대로다.
// Riverpod을 걷어내며 상태가 ViewModel로 내려온 뒤에도 이 성질이 유지되는지는
// 구조상 자명하지 않았으므로, 두 경로(알림·직접 refresh)를 테스트로 못 박는다.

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
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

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

Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  auth.seedAccount(email: _email, password: _password);
  await auth.signIn(email: _email, password: _password);
  expect(auth.isAuthenticated, isTrue, reason: '대역이 로그인되지 않았다');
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

/// 달력이 **어느 범위를 보고 있는지**를 보여주는 라벨. 한때 AppBar
/// 제목이었지만, PeriodScopeBar가 그 정보(범위 라벨)를 떠맡으며 제목은
/// 정적인 "Calendar"로 바뀌었다 — 그래서 더는 "AppBar 안의 첫 Text"로
/// 찾을 수 없다(그 첫 Text가 이제 "Calendar"다). `period_scope_bar.dart`가
/// 이 라벨에 단 key로 겨냥한다.
String _monthLabel(WidgetTester tester) {
  final label = find.byKey(const Key('periodScopeRangeLabel'));
  expect(label, findsOneWidget, reason: '달력 화면이 아니다');
  return (tester.widget<Text>(label)).data!;
}

void main() {
  testWidgets(
      '라우터가 refresh돼도 달력이 보고 있던 달이 유지된다',
      (tester) async {
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.calendarPath);
    await tester.pumpAndSettle();

    final thisMonth = _monthLabel(tester);

    // 다음 달로 넘긴다. 이 한 번의 탭이 유일한 사용자 조작이다.
    await tester.ensureVisible(find.byIcon(Icons.chevron_right));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    final movedTo = _monthLabel(tester);
    expect(
      movedTo,
      isNot(thisMonth),
      reason: '다음 달 버튼이 동작하지 않았다 — 이 테스트의 전제가 깨졌다',
    );

    // 사용자가 아무것도 하지 않은 채 AuthRepository가 알린다.
    // 실제로는 Firebase 토큰 갱신이 `authStateChanges`를 흘릴 때 일어난다.
    // 로그인 상태는 바뀌지 않는다 — 알림만 간다.
    await auth.checkEmailVerified();
    await tester.pumpAndSettle();

    expect(
      _monthLabel(tester),
      movedTo,
      reason: '라우터 refresh가 ViewModel을 새로 만들어 보고 있던 달이 '
          '오늘로 되돌아갔다. 사용자는 아무것도 누르지 않았다.',
    );
  });
  testWidgets(
      'goRouter.refresh()를 직접 불러도 보고 있던 달이 유지된다',
      (tester) async {
    // 위 테스트는 `refreshListenable`이 실제로 빌더를 다시 돌리는지에 달려
    // 있다. go_router가 위치가 같으면 아무것도 하지 않을 수도 있어서,
    // 리프레시 자체를 직접 불러 기전을 분리해 확인한다.
    final auth = await _signedIn();
    final goRouter = await _mount(tester, auth);

    goRouter.go(Routes.calendarPath);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byIcon(Icons.chevron_right));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    final movedTo = _monthLabel(tester);

    goRouter.refresh();
    await tester.pumpAndSettle();

    expect(
      _monthLabel(tester),
      movedTo,
      reason: 'refresh가 라우트 빌더를 다시 돌려 ViewModel이 새로 만들어졌고, '
          '보고 있던 달이 오늘로 되돌아갔다.',
    );
  });
}
