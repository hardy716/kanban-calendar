// 다른 계정으로 갈아타는 흐름을 **라우터까지 세워** 본다.
//
// 이 테스트가 위젯 하나가 아니라 앱 전체를 세우는 이유가 있다. 전환은
// `AuthRepository`의 현재 사용자를 바꾸는데, 화면들의 ViewModel은
// `ownerId`를 **라우트가 만들어질 때** 받는다
// (`router.dart`: `ownerId: context.read<AuthRepository>().userId ?? ''`).
// 그리고 go_router는 위치가 그대로면 라우트를 다시 만들지 않는다 —
// `router_refresh_state_test.dart`가 그 성질을 못 박고 있다(달력이 보고
// 있던 달이 리프레시에도 유지된다).
//
// 그래서 "로그인은 됐는데 화면은 옛 계정의 보드를 그대로 보여준다"가
// 구조적으로 가능하다. 다이얼로그만 테스트하면 그것을 볼 수 없다 —
// ViewModel은 올바른 답을 돌려주고 초록이 된다.
//
// **여기서 덮지 못하는 것 하나.** 대역에는 네트워크 지연이 없어서 전환의
// 두 호출이 한 마이크로태스크에 끝난다. 실제 Firebase에서는 그 사이에
// 프레임이 여럿 지나가고, 라우터가 화면을 먼저 철거해 ViewModel이
// `dispose`된 뒤에 명령이 돌아온다 — 폐기된 `Command`에 알리면 단정
// 위반으로 터진다. 그 경로는 `test/utils/command_test.dart`의
// '실행 도중 폐기돼도 완료할 때 던지지 않는다'가 지킨다. 지연을 흉내 낸
// 위젯 테스트도 써 봤지만 `endOfFrame` 대기와 가짜 시계가 맞물려 러너가
// 멈춘다 — 느려서가 아니라 정착 조건이 영영 만족되지 않는다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/routing/router.dart';
import 'package:kanban_board/ui/account/widgets/account_menu_button.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

import '../../helpers/localized.dart';
import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _alice = 'alice@example.com';
const _bob = 'bob@example.com';
const _password = 'pw-123456!a';

/// 계정 저장소가 없는 배선(데모)을 흉내 내는 대역.
class _NoAccountStoreAuth extends FakeAuthRepository {
  @override
  bool get supportsAccountManagement => false;
}

/// `FakeAuthRepository.userId`의 규칙. 보드를 심을 때 같은 식을 쓴다.
String _uidOf(String email) => 'uid-$email';

Board _board(String name, String owner) => Board(
      id: 'b-$owner',
      name: name,
      ownerId: _uidOf(owner),
      createdAt: DateTime(2026, 1, 1),
    );

/// 두 계정을 심고 [_alice]로 로그인한 상태의 대역.
Future<FakeAuthRepository> _signedInAsAlice() async {
  final auth = FakeAuthRepository()
    ..seedAccount(email: _alice, password: _password)
    ..seedAccount(email: _bob, password: _password);
  await auth.signIn(email: _alice, password: _password);
  expect(auth.isAuthenticated, isTrue, reason: '대역이 로그인되지 않았다');
  return auth;
}

Future<InMemoryBoardRepository> _mount(
  WidgetTester tester,
  AuthRepository auth,
) async {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  addTearDown(boards.dispose);
  addTearDown(tasks.dispose);

  // 계정마다 **자기 이름이 적힌** 보드를 하나씩. 화면에 어느 쪽이 떠 있는지가
  // 곧 "지금 어느 계정으로 보고 있는가"다.
  boards.boardsByOwner[_uidOf(_alice)] = [_board('앨리스의 보드', _alice)];
  boards.boardsByOwner[_uidOf(_bob)] = [_board('밥의 보드', _bob)];

  final goRouter = router(auth);
  addTearDown(goRouter.dispose);

  final groupRepository = GroupRepositoryMemory();
  addTearDown(groupRepository.dispose);
  // 진짜 `auth`를 물린다 — 계정을 전환하면 GroupViewModel도 그 uid를
  // 따라가야 한다는 주장(`GroupViewModel`의 머리말)을 이 파일의 실제
  // 계정 전환 플로우로도 확인한다.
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
        Provider<TaskHistoryRepository>.value(
          value: TaskHistoryRepositoryMemory(),
        ),
        Provider.value(value: const VisibleTasksUseCase()),
        Provider.value(value: MilestoneTasksUseCase(taskRepository: tasks)),
        Provider.value(value: const CalendarRowsUseCase()),
        ChangeNotifierProvider(
          create: (_) =>
              ThemeViewModel(settingsRepository: InMemorySettingsRepository()),
        ),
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

  return boards;
}

/// ⋮ 메뉴를 열고 '다른 계정으로 로그인'을 눌러 창을 띄운다.
Future<void> _openSwitchDialog(WidgetTester tester) async {
  await tester.tap(find.byType(AccountMenuButton));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Switch account'));
  await tester.pumpAndSettle();

  expect(find.text('Switch Account'), findsOneWidget,
      reason: '전환 창이 열리지 않았다 — 이 테스트의 전제가 깨졌다');
}

/// 창에 자격을 채우고 로그인을 누른다.
Future<void> _submit(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'), password);
  await tester.pumpAndSettle();

  await tester.tap(find.widgetWithText(FilledButton, 'Login'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('전환하면 화면이 새 계정의 보드로 바뀐다', (tester) async {
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    expect(find.text('앨리스의 보드'), findsOneWidget);

    await _openSwitchDialog(tester);
    await _submit(tester, email: _bob, password: _password);

    // 전환 도중 화면이 뜯기면서 ViewModel이 dispose된다. 그 뒤에 명령이
    // 완료되며 notifyListeners를 부르면 단정 위반으로 터진다.
    expect(tester.takeException(), isNull,
        reason: '전환 도중 예외가 올라왔다');

    // 세션이 바뀌었다.
    expect(auth.email, _bob);

    // **그리고 화면도 바뀌었다.** 이쪽이 이 테스트의 존재 이유다 — 세션만
    // 보면 ViewModel이 옛 ownerId를 든 채로도 초록이 된다.
    expect(find.text('밥의 보드'), findsOneWidget);
    expect(find.text('앨리스의 보드'), findsNothing);
  });

  testWidgets('계정 저장소가 없는 배선에서는 계정 메뉴가 통째로 없다',
      (tester) async {
    // 데모가 그 배선이다. 거기서는 셋 다 뜻이 없다 — 전환할 다른 계정도,
    // 바꿀 비밀번호도, 지울 계정 레코드도 없다
    // (`AuthRepository.supportsAccountManagement` 참고).
    //
    // 항목만 가리지 않고 **버튼째** 없앤다. 눌렀을 때 빈 메뉴가 뜨는 것이
    // 더 나쁘기 때문이다.
    //
    // **화면은 "데모인가"를 묻지 않는다.** 저장소의 답이 조립 지점을 거쳐
    // 내려올 뿐이라, 위젯에 데모 분기가 남지 않는다. 그 성질을 지킨다.
    final auth = _NoAccountStoreAuth()
      ..seedAccount(email: _alice, password: _password);
    await auth.signIn(email: _alice, password: _password);
    await _mount(tester, auth);

    expect(find.byType(AccountMenuButton), findsOneWidget,
        reason: '위젯은 트리에 있고, 자기가 그릴 것이 없다고 판단한다');
    expect(find.byIcon(Icons.more_vert), findsNothing);

    // 로그인·로그아웃은 남는다 — 세션을 켜고 끄는 일은 계정 저장소가
    // 없어도 말이 된다.
    expect(find.byIcon(Icons.logout), findsOneWidget);
  });

  testWidgets('전환은 보드 목록에서만 닿는다 — 깊은 경로 문제가 없다',
      (tester) async {
    // 칸반 경로는 `/boards/:boardId`이고 그 id는 **옛 사용자의** 보드다.
    // 거기서 전환할 수 있다면 새 사용자가 존재하지 않는 보드에 남아
    // 빈 화면이나 permission-denied를 보게 된다. 지금은 계정 메뉴가 보드
    // 목록 AppBar에만 있어서 그 상황이 생기지 않는다.
    //
    // 이 테스트는 그 전제를 지킨다 — 나중에 칸반 AppBar에 계정 메뉴를
    // 달면 여기서 빨개지고, 그때 `boardId`를 어떻게 할지 정해야 한다.
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await tester.tap(find.text('앨리스의 보드'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountMenuButton), findsNothing,
        reason: '칸반 AppBar에는 계정 메뉴가 없다 — 이 테스트의 전제가 바뀌었다');
  });

  testWidgets('같은 계정이면 안내하고 아무것도 바꾸지 않는다', (tester) async {
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await _openSwitchDialog(tester);
    await _submit(tester, email: _alice, password: _password);

    expect(find.text('You are already signed in with this account.'),
        findsOneWidget);
    // 창이 닫히지 않는다 — 고쳐 칠 수 있어야 한다.
    expect(find.text('Switch Account'), findsOneWidget);
    expect(auth.email, _alice);
    expect(find.text('앨리스의 보드'), findsOneWidget);
  });

  testWidgets('대소문자만 다른 주소도 같은 계정으로 본다', (tester) async {
    // 서버에 보내면 같은 계정으로 다시 로그인되고 사용자는 아무것도 바뀌지
    // 않은 화면을 본다 — 그 전에 거른다.
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await _openSwitchDialog(tester);
    await _submit(tester, email: 'Alice@Example.com', password: _password);

    expect(find.text('You are already signed in with this account.'),
        findsOneWidget);
  });

  testWidgets('비밀번호가 틀리면 쓰던 세션을 잃지 않는다', (tester) async {
    // 이 흐름의 가장 중요한 성질이다. 먼저 로그아웃하는 구현이었다면
    // 오타 한 번에 돌아갈 곳 없이 로그인 화면에 떨어진다.
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await _openSwitchDialog(tester);
    await _submit(tester, email: _bob, password: 'wrong-123!a');

    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(auth.email, _alice, reason: '실패했는데 세션이 바뀌었다');
    expect(auth.isAuthenticated, isTrue, reason: '실패했는데 로그아웃됐다');
    expect(find.text('앨리스의 보드'), findsOneWidget);
  });

  testWidgets('이메일 형식과 비밀번호 정책을 창에서 먼저 거른다', (tester) async {
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await _openSwitchDialog(tester);
    await _submit(tester, email: 'not-an-email', password: 'abc');

    expect(find.text('Please enter a valid email'), findsOneWidget);
    expect(find.text('Use at least 6 characters'), findsOneWidget);
    // 서버로 가지 않았다.
    expect(auth.email, _alice);
  });

  testWidgets('취소하면 아무 일도 일어나지 않는다', (tester) async {
    final auth = await _signedInAsAlice();
    await _mount(tester, auth);

    await _openSwitchDialog(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Switch Account'), findsNothing);
    expect(auth.email, _alice);
  });
}
