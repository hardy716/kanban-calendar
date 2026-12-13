// 가로 방향에서 본문이 **안전 영역 밖으로** 그려지지 않는지 본다.
//
// iOS QA에서 나온 결함이다. 가로로 돌리면 칸반이 칸을 가로로 세우는데,
// 오른쪽 끝 칸의 카드 X 버튼이 Dynamic Island 뒤로 들어가 눌리지 않았다.
// 섬 아래에 있던 다른 카드의 X는 멀쩡히 보였으므로 겹침이 분명했다.
//
// 반응형 분기 자체는 제대로 동작했다 — 910px는 600을 넘으니 데스크톱
// 레이아웃이 맞다. 빠진 것은 **안전 영역 인셋**이다. 저장소 전체에서
// `SafeArea`를 쓰는 곳이 로그인 화면과 달력의 '날짜 미지정' 버튼 둘뿐이고,
// 칸반·보드 목록·달력 본문에는 없었다. 세로에서는 좌우 인셋이 0이라
// 드러나지 않는다.
//
// 플랫폼으로 가르지 않는다. 웹·데스크톱·노치 없는 안드로이드에서는
// `MediaQuery.padding`이 0이라 `SafeArea`가 아무 일도 하지 않는다 —
// 마지막 그룹이 그 '아무 일도 없음'을 고정한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_list_screen.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/calendar_screen.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_screen.dart';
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

/// iPhone 가로. 오른쪽 59는 Dynamic Island, 아래 21은 홈 인디케이터다.
const _landscape = Size(910, 420);
const _rightInset = 59.0;
const _insets = FakeViewPadding(right: _rightInset, bottom: 21);

const _ownerId = 'u1';
const _boardId = 'b1';

void main() {
  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner[_ownerId] = [
      Board(
        id: _boardId,
        name: 'Sprint 1',
        ownerId: _ownerId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    // 칸마다 하나씩 둔다 — 가로 레이아웃에서 칸이 화면 오른쪽 끝까지
    // 이어져야 겹침이 드러난다.
    tasks.tasksByOwner[_ownerId] = [
      for (final status in TaskStatus.values)
        Task(
          id: 't-${status.name}',
          title: 'Task ${status.name}',
          status: status,
          boardId: _boardId,
          createdAt: DateTime(2026, 10, 1),
        ),
    ];
  });

  tearDown(() {
    tasks.dispose();
    boards.dispose();
  });

  ThemeViewModel themeViewModel() =>
      ThemeViewModel(settingsRepository: InMemorySettingsRepository());

  Widget wrap(Widget home, {List<SingleChildWidget> extraProviders = const []}) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthRepository>(
            create: (_) => FakeAuthRepository(),
          ),
          ChangeNotifierProvider(create: (_) => themeViewModel()),
          ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
          ...extraProviders,
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: testLocale,
          home: home,
        ),
      );

  Widget kanbanScreen() => wrap(KanbanScreen(
        viewModel: KanbanViewModel(
          taskRepository: tasks,
          boardRepository: boards,
          visibleTasksUseCase: const VisibleTasksUseCase(),
          milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
          periodScopeViewModel: PeriodScopeViewModel(
            settingsRepository: InMemorySettingsRepository(),
            today: DateTime(2026, 10, 9),
          ),
          ownerId: _ownerId,
          boardId: _boardId,
        ),
      ));

  Widget boardListScreen() {
    // 이 화면은 My(개인)를 본다 — 안전 영역 주장은 그룹과 무관하다.
    final groupRepository = GroupRepositoryMemory();
    addTearDown(groupRepository.dispose);
    final groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _ownerId),
    );
    addTearDown(groupViewModel.dispose);

    return wrap(
      BoardListScreen(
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
          ownerId: _ownerId,
        ),
        logoutViewModel: LogoutViewModel(authRepository: FakeAuthRepository()),
        changePasswordViewModel:
            ChangePasswordViewModel(authRepository: FakeAuthRepository()),
        switchAccountViewModel:
            SwitchAccountViewModel(authRepository: FakeAuthRepository()),
        supportsAccountManagement: true,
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
      ),
      extraProviders: [
        ChangeNotifierProvider.value(value: groupViewModel),
        // `GroupDropdown`의 "그룹 만들기"·"코드로 참여" 생성자 인자
        // (Task 10) — 심지 않으면 BoardListScreen 자체가 뜨지 않는다.
        Provider<GroupRepository>.value(value: groupRepository),
        Provider.value(
          value: JoinGroupUseCase(inviteRepository: InviteRepositoryMemory()),
        ),
      ],
    );
  }

  Widget calendarScreen() => wrap(CalendarScreen(
        viewModel: CalendarViewModel(
          taskRepository: tasks,
          boardRepository: boards,
          taskHistoryRepository: TaskHistoryRepositoryMemory(),
          calendarRowsUseCase: const CalendarRowsUseCase(),
          recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
          visibleTasksUseCase: const VisibleTasksUseCase(),
          periodScopeViewModel: PeriodScopeViewModel(
            settingsRepository: InMemorySettingsRepository(),
            today: DateTime(2026, 10, 9),
          ),
          ownerId: _ownerId,
        ),
      ));

  final screens = <String, Widget Function()>{
    '칸반': kanbanScreen,
    '보드 목록': boardListScreen,
    '달력': calendarScreen,
  };

  /// 가로 화면을 [insets]만큼의 안전 영역과 함께 세운다.
  Future<void> pump(
    WidgetTester tester,
    Widget Function() screen, {
    required FakeViewPadding insets,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = _landscape;
    tester.view.viewPadding = insets;
    tester.view.padding = insets;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
  }

  /// **가장 바깥** 스크롤 영역들의 사각형.
  ///
  /// 중첩된 안쪽 스크롤 뷰는 빼야 한다. 칸반의 가로 스크롤 안에서 칸마다
  /// 도는 세로 `ListView`는 오른쪽으로 밀려나 전역 좌표가 화면 밖까지
  /// 뻗지만, 바깥 뷰포트가 거기서 자르므로 실제로 그려지지는 않는다.
  /// 내용이 어디까지 **그려질 수 있는지**를 정하는 것은 가장 바깥 뷰포트다.
  List<Rect> outerScrollRects(WidgetTester tester) => tester
      .widgetList(find.byType(Scrollable))
      .where((w) => find
          .ancestor(of: find.byWidget(w), matching: find.byType(Scrollable))
          .evaluate()
          .isEmpty)
      .map((w) => tester.getRect(find.byWidget(w)))
      .toList();

  group('가로 안전 영역 안에만 그린다', () {
    for (final entry in screens.entries) {
      testWidgets('${entry.key}: 스크롤 영역이 인셋을 침범하지 않는다',
          (tester) async {
        await pump(tester, entry.value, insets: _insets);

        expect(tester.takeException(), isNull);

        final limit = _landscape.width - _rightInset;
        final trespassing =
            outerScrollRects(tester).where((r) => r.right > limit + 0.01).toList();

        expect(trespassing, isEmpty,
            reason: '스크롤 영역이 x=$limit을 넘어 Dynamic Island 아래로 '
                '들어간다 — 거기 그려진 버튼은 눌리지 않는다');
      });
    }
  });

  testWidgets('칸반: 섬 자리로 스크롤해 온 삭제 버튼이 그려지지 않는다',
      (tester) async {
    // iOS에서 실제로 관찰한 모습이다. 위의 뷰포트 검사는 "내용이 어디까지
    // 그려질 수 있는가"를 보는 대리 지표이고, 이것은 **눌러야 하는 것이
    // 눌리는 자리에 있는가**를 직접 본다.
    //
    // 가로로 밀어 와야 한다. 기본 스크롤 위치에서는 삭제 버튼이 섬 자리인
    // [851, 910] 띠에 하나도 걸치지 않아, 그냥 세우기만 하면 이 테스트는
    // 아무것도 보지 못한다.
    await pump(tester, kanbanScreen, insets: _insets);

    // 칸을 가로로 미는 그 뷰포트. 본문에 바깥 스크롤이 둘 이상이면
    // 가장 넓은 것이 그것이다.
    final viewport = outerScrollRects(tester)
        .reduce((a, b) => a.width >= b.width ? a : b);

    // 그 뷰포트를 가진 Scrollable을 집는다. 화면에는 가로 스크롤이 여럿
    // 있다(AppBar의 필터 바도 그중 하나다).
    final horizontal = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .firstWhere((s) => tester.getRect(find.byWidget(s.widget)) == viewport);
    // 107은 눈대중이 아니다 — 이 위치에서 셋째 칸 카드의 삭제 버튼이
    // x=860..876에 선다. 섬 띠 [851, 910]에 정확히 걸치는 자리다.
    horizontal.position.jumpTo(107);
    await tester.pump();

    final limit = _landscape.width - _rightInset;
    final deleteButtons = find.byIcon(Icons.close);

    final rects = [
      for (final element in deleteButtons.evaluate())
        tester.getRect(find.byElementPredicate((e) => e == element)),
    ];

    // 비공허성 둘. 버튼이 있어야 하고, 그중 하나는 섬 띠에 **겹치는
    // 자리까지** 와 있어야 한다 — 그래야 아래 단정에 뜻이 있다.
    expect(rects, isNotEmpty, reason: '삭제 버튼이 하나도 없다');
    expect(
      rects.any((r) => r.right > limit && r.left < _landscape.width),
      isTrue,
      reason: '섬 자리에 걸치는 버튼이 하나도 없다 — 스크롤 위치를 다시 잡아라',
    );

    // 그려지는 것만 본다. 바깥 뷰포트 밖으로 나간 것은 잘려서 보이지 않고,
    // `SafeArea`가 하는 일이 정확히 그 뷰포트를 섬 앞에서 끝내는 것이다.
    final painted = rects.where((r) => r.overlaps(viewport));
    final occluded = painted.where((r) => r.right > limit + 0.01).toList();

    expect(occluded, isEmpty,
        reason: 'Dynamic Island 아래에 그려지는 삭제 버튼이 있다 — 눌리지 않는다');
  });

  group('비공허성 — 인셋이 없으면 내용이 끝까지 닿는다', () {
    for (final entry in screens.entries) {
      testWidgets('${entry.key}: 인셋 0에서는 화면 오른쪽 끝까지 쓴다',
          (tester) async {
        // 이것이 없으면 위 단정은 "내용이 원래 거기까지 안 간다"는 이유로
        // 공짜로 통과할 수 있다. 내용이 실제로 가장자리까지 닿아야
        // 겹침 검사에 뜻이 있다.
        await pump(tester, entry.value, insets: FakeViewPadding.zero);

        final touchesEdge = outerScrollRects(tester)
            .any((r) => (r.right - _landscape.width).abs() < 0.01);

        expect(touchesEdge, isTrue,
            reason: '인셋 0에서도 내용이 오른쪽 끝에 닿지 않는다 — '
                '위 겹침 테스트가 공허하다');
      });
    }
  });

  group('인셋이 없으면 레이아웃이 그대로다 (웹·데스크톱 조건)', () {
    for (final entry in screens.entries) {
      testWidgets('${entry.key}: SafeArea가 아무것도 밀어내지 않는다',
          (tester) async {
        await pump(tester, entry.value, insets: FakeViewPadding.zero);

        expect(tester.takeException(), isNull);

        final hugsBothEdges = outerScrollRects(tester).any(
          (r) => r.left.abs() < 0.01 && (r.right - _landscape.width).abs() < 0.01,
        );

        expect(hugsBothEdges, isTrue,
            reason: '인셋이 0인데 본문이 좌우로 밀렸다 — '
                '웹에서 보이는 모습이 달라진다');
      });
    }
  });
}
