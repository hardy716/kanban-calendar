// 보드 목록 AppBar의 "멤버 관리" 아이콘(Task 11)이 실제로 그 그룹의
// `GroupMembersScreen`을 연다는 것을 **진짜 GoRouter**로 확인한다.
// `calendar_navigation_test.dart`와 같은 패턴이다 — `MaterialApp(home:)`로는
// `goNamed`의 효과를 관찰할 수 없으므로 스텁 라우터에 붙인다. 라우트
// 빌더는 `router.dart`의 groupMembers 빌더와 같은 모양(이름으로 그룹을
// 찾아 `GroupMembersViewModel`을 만든다)을 그대로 흉내 낸다 — 이 파일의
// 다른 라우트(`boardList`)도 이미 그렇게 한다(`calendar_navigation_test.
// dart`가 `router.dart`를 import하지 않고 자기 라우트를 다시 짓는 것과
// 같은 이유).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/routing/routes.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/group/view_models/group_members_viewmodel.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/group_members_screen.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../helpers/localized.dart';

import '../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _uid = 'u1';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;
  // 그룹 쪽은 데모 배선(`config/dependencies.dart`)과 같은 모양으로 공유
  // `LocalDataService` 위의 **진짜** 메모리 구현을 쓴다 — 그래야 "그룹을
  // 만들고 선택하면 관리 화면까지 실제로 열리는가"를 끝까지 본다.
  late LocalDataService local;
  late GroupRepository groupRepository;
  late InviteRepository inviteRepository;
  late GroupViewModel groupViewModel;
  late AuthRepository auth;

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
    local = LocalDataService(ownerId: _uid);
    groupRepository = GroupRepositoryMemory(localDataService: local);
    inviteRepository = InviteRepositoryMemory(localDataService: local);
    auth = AuthRepositoryMemory(demoUserId: _uid);
    groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: auth,
    );
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
    groupViewModel.dispose();
  });

  ThemeViewModel themeViewModel() =>
      ThemeViewModel(settingsRepository: InMemorySettingsRepository());

  Widget wrap(GoRouter router) => MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthRepository>.value(value: auth),
          ChangeNotifierProvider.value(value: groupViewModel),
          Provider<GroupRepository>.value(value: groupRepository),
          Provider.value(
            value: JoinGroupUseCase(inviteRepository: inviteRepository),
          ),
          ChangeNotifierProvider(create: (_) => themeViewModel()),
          ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        ],
        child: MaterialApp.router(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: testLocale,
          routerConfig: router,
        ),
      );

  GoRouter stubRouter() => GoRouter(
        initialLocation: Routes.boardListPath,
        routes: [
          GoRoute(
            path: Routes.boardListPath,
            name: Routes.boardListName,
            builder: (context, state) => BoardListScreen(
              viewModel: BoardListViewModel(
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
                ownerId: _uid,
              ),
              logoutViewModel: LogoutViewModel(authRepository: auth),
              deleteAccountViewModel: DeleteAccountViewModel(
                authRepository: auth,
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
                  ChangePasswordViewModel(authRepository: auth),
              switchAccountViewModel:
                  SwitchAccountViewModel(authRepository: auth),
              supportsAccountManagement: true,
            ),
          ),
          GoRoute(
            path: Routes.groupMembersPath,
            name: Routes.groupMembersName,
            builder: (context, state) {
              final groupId = state.pathParameters['groupId']!;
              final group = groupViewModel.myGroups
                  .firstWhere((g) => g.id == groupId);
              return GroupMembersScreen(
                viewModel: GroupMembersViewModel(
                  groupRepository: groupRepository,
                  inviteRepository: inviteRepository,
                  group: group,
                  myUid: _uid,
                ),
              );
            },
          ),
        ],
      );

  testWidgets('그룹을 선택하면 멤버 관리 아이콘이 나타나고, 누르면 그 그룹의 관리 화면이 열린다',
      (tester) async {
    final group = _ok(
      await groupRepository.create(ownerId: _uid, name: '우리 팀'),
    );

    final goRouter = stubRouter();
    addTearDown(goRouter.dispose);
    await tester.pumpWidget(wrap(goRouter));
    await tester.pumpAndSettle();

    // 아직 My를 보는 동안은 아이콘이 없다.
    expect(find.byIcon(Icons.group), findsNothing);

    await groupViewModel.selectScope(GroupScope(group.id));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.group), findsOneWidget,
        reason: '그룹을 선택하면 멤버 관리 아이콘이 나타나야 한다');

    await tester.tap(find.byIcon(Icons.group));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      goRouter.routerDelegate.currentConfiguration.uri.toString(),
      Routes.groupMembersOf(group.id),
    );
    expect(find.byType(GroupMembersScreen), findsOneWidget);
    // 그 그룹의 이름이 AppBar 타이틀로 보인다 — 엉뚱한 그룹을 연 것이
    // 아니라는 증거다.
    expect(find.widgetWithText(AppBar, '우리 팀'), findsOneWidget);
  });

  // 들어가는 길만 있고 나오는 길이 없었다.
  //
  // `/groups/:id/members`는 `/calendar`처럼 **최상위** 라우트라
  // `/boards`의 자식이 아니다(`Routes.groupMembersPath`의 주석 참고).
  // 거기로 `goNamed`로 가면 스택이 교체되어 pop할 곳이 남지 않고, 그러면
  // `AppBar`의 자동 `leading`은 아무것도 그리지 않는다 — 멤버 화면에는
  // 다른 네비게이션 수단도 없어서 앱을 다시 띄우는 것 말고 빠져나올 길이
  // 없었다. 실제로 데모 빌드에서 그 상태에 갇힌 것을 보고 찾았다.
  //
  // `calendar_screen.dart`가 같은 모양의 최상위 라우트에서 이미 같은 결론에
  // 도달해 그 이유를 dartdoc에 적어 두었다 — 명시적 `leading` 뒤로가기.
  // 그 패턴을 여기서 빠뜨린 것이 이 버그다.
  testWidgets('멤버 관리 화면에서 보드 목록으로 돌아올 수 있다', (tester) async {
    final group = _ok(
      await groupRepository.create(ownerId: _uid, name: '우리 팀'),
    );

    final goRouter = stubRouter();
    addTearDown(goRouter.dispose);
    await tester.pumpWidget(wrap(goRouter));
    await tester.pumpAndSettle();

    await groupViewModel.selectScope(GroupScope(group.id));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.group));
    await tester.pumpAndSettle();

    // 비공허성 — 정말로 멤버 화면에 들어와 있다.
    expect(find.byType(GroupMembersScreen), findsOneWidget);

    final back = find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.arrow_back),
    );
    expect(back, findsOneWidget,
        reason: '최상위 라우트라 pop할 곳이 없다 — 명시적 뒤로가기가 없으면 '
            '이 화면에서 영영 빠져나올 수 없다');

    await tester.tap(back);
    await tester.pumpAndSettle();

    expect(
      goRouter.routerDelegate.currentConfiguration.uri.toString(),
      Routes.boardListPath,
    );
    expect(find.byType(GroupMembersScreen), findsNothing);
  });
}
