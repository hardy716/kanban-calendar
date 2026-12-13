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
import 'package:provider/provider.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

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
    WidgetTester tester, Size size, FakeViewPadding insets) async {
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

  final viewModel = BoardListViewModel(
    boardRepository: boards,
    taskRepository: tasks,
    deleteBoardUseCase: DeleteBoardWithTasksUseCase(
      boardRepository: boards,
      taskRepository: tasks,
      historyRepository: TaskHistoryRepositoryMemory(),
    ),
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
}
