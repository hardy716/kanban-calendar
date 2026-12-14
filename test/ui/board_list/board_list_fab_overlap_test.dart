// GridView 패딩이 16뿐이라 맨 아래로 스크롤하면 마지막 카드의 Edit/Delete가
// New Board FAB 영역에 들어가고, 그 상태에서 Edit를 누르면 New Board 다이얼로그가
// 열리는 결함을 잡는다 (PLANS/KANBAN_BOARD_LIST_FAB_PADDING.md 4절).
//
// 보드 목록이 공식 아키텍처로 넘어오면서 상태를 심는 방법만 바뀌었다 —
// `boardListProvider` override가 아니라 인메모리 Repository 위의
// [BoardListViewModel] 주입이다. 레이아웃 주장은 한 글자도 바뀌지 않았다.
//
// ProviderScope는 사라졌다 — 마지막까지 그것을 요구했던 AppBar의
// [ThemeToggleButton]이 [ThemeViewModel]을 받는 평범한 위젯이 됐다.
// AppBar의 두 버튼([LogoutButton], [ThemeToggleButton])은 이제 둘 다
// provider에서 의존성을 받는다 — 로그아웃을 누르지 않고 테마를 건드리지
// 않는 테스트라도 화면을 세우는 순간 두 `context.read`가 돈다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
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

const _ownerId = 'u1';

Future<void> _mount(
  WidgetTester tester,
  Size size,
  FakeViewPadding insets, {
  // 비면 이 화면은 My(개인)를 본다. 채우면 그 이름의 그룹을 만들어 즉시
  // 선택해 둔다 — 360px 오버플로 검증(Task 9 필수 검증 2)이 **진짜**
  // AppBar(달력 아이콘·설정·로그아웃·계정 메뉴까지 전부 켜진) 폭 예산
  // 안에서 긴 그룹 이름까지 그리는지 보려면, 그 드롭다운 하나만 떼어
  // 보는 `group_dropdown_test.dart`로는 부족하다.
  String? selectedGroupName,
}) async {
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  addTearDown(boards.dispose);
  addTearDown(tasks.dispose);

  boards.boardsByOwner[_ownerId] = [
    for (var i = 0; i < 12; i++)
      Board(
        id: 'b$i',
        name: 'Board $i',
        ownerId: _ownerId,
        // 목록이 최신순으로 읽히므로, 'Board 0'이 위에 오게 i가 클수록
        // 오래된 보드로 둔다. 개수만 보는 테스트지만 순서를 흔들어 두면
        // "마지막 카드"가 어느 보드인지 설명하기 어려워진다.
        createdAt: DateTime(2026, 10, 1).subtract(Duration(days: i)),
      ),
  ];

  // selectedGroupName이 없으면 이 화면은 My(개인)를 본다 — 그룹
  // Repository는 비어 있어서 그룹이 아예 없고, GroupViewModel.selectedGroupId는
  // 계속 null이다.
  final groupRepository = GroupRepositoryMemory();
  addTearDown(groupRepository.dispose);
  final groupViewModel = GroupViewModel(
    groupRepository: groupRepository,
    settingsRepository: InMemorySettingsRepository(),
    authRepository: AuthRepositoryMemory(demoUserId: _ownerId),
  );
  addTearDown(groupViewModel.dispose);

  final viewModel = BoardListViewModel(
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
    ownerId: _ownerId,
  );

  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.viewPadding = insets;
  tester.view.padding = insets;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthRepository>(
          create: (_) => FakeAuthRepository(),
        ),
        ChangeNotifierProvider(create: (_) => _themeViewModel()),
        ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        ChangeNotifierProvider.value(value: groupViewModel),
        // 그룹 드롭다운의 "그룹 만들기"·"코드로 참여"가 읽는다(Task 10) —
        // 이 파일은 그 둘을 열지 않지만, `BoardListScreen`이 빌드 시점에
        // `GroupDropdown`을 **생성자 인자까지** 조립하므로 심지 않으면
        // ProviderNotFoundException으로 화면 자체가 뜨지 않는다.
        Provider<GroupRepository>.value(value: groupRepository),
        Provider.value(
          value: JoinGroupUseCase(
            inviteRepository: InviteRepositoryMemory(),
          ),
        ),
      ],
      child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        home: BoardListScreen(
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
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  if (selectedGroupName != null) {
    final created = await groupRepository.create(
      ownerId: _ownerId,
      name: selectedGroupName,
    );
    final group = switch (created) {
      Ok(:final value) => value,
      Error(:final error) => throw StateError('그룹을 못 만들었다: $error'),
    };
    // `pumpEventQueue()`가 아니라 `pumpAndSettle()`로 기다린다 — 위젯
    // 테스트 바인딩 아래서는 `Future.delayed` 기반 타이머가 가짜 시계에
    // 묶여 있어, 바인딩을 모르는 `pumpEventQueue()`는 그 시계를 아무도
    // 돌리지 않는 채로 awaiting만 하다가 끝없이 멈춘다(실제로 겪은 행).
    // `tester.pump`류는 그 가짜 시계를 직접 돌려준다.
    await groupViewModel.selectScope(GroupScope(group.id));
    await tester.pumpAndSettle();
  }
}

void _jumpToMaxScroll(WidgetTester tester) {
  final pos =
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  pos.jumpTo(pos.maxScrollExtent);
}

void main() {
  testWidgets(
      'B-G1: phone, last card Edit opens Edit Board, not New Board',
      (tester) async {
    await _mount(
        tester, const Size(390, 844), const FakeViewPadding(top: 47, bottom: 34));
    _jumpToMaxScroll(tester);
    await tester.pumpAndSettle();

    final edits = find.byTooltip('Edit');
    final lastEdit = edits.at(edits.evaluate().length - 1);
    await tester.tap(lastEdit, warnIfMissed: false);
    await tester.pumpAndSettle();

    // 'New Board' 텍스트는 FAB 라벨로 항상 1개 떠 있다. 2개가 되면 New Board
    // 다이얼로그가 덤으로 열렸다는 뜻이다.
    expect(find.text('Edit Board'), findsOneWidget);
    expect(find.text('New Board'), findsOneWidget);
  });

  testWidgets('B-G2: macOS, last card Edit does not overlap the FAB',
      (tester) async {
    await _mount(tester, const Size(390, 700), FakeViewPadding.zero);
    _jumpToMaxScroll(tester);
    await tester.pumpAndSettle();

    final edits = find.byTooltip('Edit');
    final lastEdit = edits.at(edits.evaluate().length - 1);
    final editRect = tester.getRect(lastEdit);
    final fabRect = tester.getRect(find.byType(FloatingActionButton));

    expect(editRect.overlaps(fabRect), isFalse);
  });

  testWidgets(
      'B-G3 (control): first card Edit always opens Edit Board',
      (tester) async {
    await _mount(
        tester, const Size(390, 844), const FakeViewPadding(top: 47, bottom: 34));
    await tester.tap(find.byTooltip('Edit').first, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Edit Board'), findsOneWidget);
    expect(find.text('New Board'), findsOneWidget);
  });

  testWidgets(
      'Task 9 필수 검증 2 — 진짜 AppBar(달력·설정·로그아웃·계정 메뉴 전부 켠 채) '
      '360px에서 긴 그룹 이름이 오버플로를 내지 않는다', (tester) async {
    // `group_dropdown_test.dart`는 드롭다운 하나만 떼어 360px를 본다 —
    // 이 테스트는 그 폭 예산을 실제로 나눠 먹는 이웃 버튼들(달력 아이콘·
    // AppSettingsMenu·LogoutButton·AccountMenuButton)이 전부 있는
    // 화면에서도 똑같이 안전한지를 본다.
    await _mount(
      tester,
      const Size(360, 844),
      const FakeViewPadding(top: 47, bottom: 34),
      selectedGroupName: '아주 아주 아주 아주 아주 아주 아주 아주 긴 그룹 이름입니다 정말로',
    );

    expect(tester.takeException(), isNull);
  });

  // Task 12 필수 검증 6의 절반(admin 쪽) — 그룹에서도 admin에게는 FAB이
  // 보인다. `groupRepository.create`는 만든 사람을 즉시 admin으로 만든다
  // (`GroupRepositoryMemory.create`의 dartdoc) — Task 9까지는 그룹을 보는
  // 동안 역할과 무관하게 이 FAB이 숨었으므로, admin에게 다시 보이는 것
  // 자체가 Task 12가 연 경로를 증명한다.
  //
  // editor·viewer에게 사라지는 반대쪽은
  // `board_list_viewmodel_test.dart`의 `canManageBoards는 My이거나 그룹
  // admin일 때만 true다`가 본다 — 이 위젯이 가리는 조건은 그 getter
  // 하나뿐이라, ViewModel 단위 테스트가 그 getter의 모든 역할 분기를
  // 이미 증명한다. "같은 그룹을 보는 동안 역할만 바뀌어도 즉시 반영되는가"
  // (Task 13 Part 1 — `GroupViewModel.myRole`이 이제 `_myGroups`에서 직접
  // 유도되므로, 캐시가 따로 없어 이 질문 자체가 성립한다)는
  // `group_viewmodel_test.dart`가 증명한다.
  testWidgets('Task 12 — 그룹 admin에게는 FAB이 보인다', (tester) async {
    await _mount(
      tester,
      const Size(390, 844),
      const FakeViewPadding(top: 47, bottom: 34),
      selectedGroupName: 'Design Team',
    );

    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
