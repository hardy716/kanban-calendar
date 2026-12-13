// 칸반 화면의 조립 게이트. Riverpod ProviderScope override로 상태를 심던
// 자리가 ViewModel 주입으로 바뀌었다 — override가 아니라 인메모리
// Repository를 심는다.
//
// ProviderScope는 사라졌다 — 마지막까지 그것을 요구했던 AppBar의
// [ThemeToggleButton]이 [ThemeViewModel]을 받는 평범한 위젯이 되면서,
// 이 트리에 Riverpod을 읽는 위젯이 하나도 남지 않았다. 대신 그 버튼이 쓸
// ViewModel을 심는다 — 화면을 세우기만 해도 `context.read`가 돈다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/kanban/widgets/filter_bar_slot.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_board_view.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_screen.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../board_list/board_list_viewmodel_test.dart'
    show FakeGroupViewModel;
import '../../data/repositories/settings_repository_test.dart' show InMemorySettingsRepository;


/// 저장소 대역을 끼운 테마 ViewModel.
///
/// 이 파일의 테스트는 테마 **영속**을 보지 않는다 — 저장된 값이 없는 상태로
/// 두면 기본값(dark)으로 시작하므로, 영속이 붙기 전과 똑같이 동작한다.
ThemeViewModel _themeViewModel() =>
    ThemeViewModel(settingsRepository: InMemorySettingsRepository());

void main() {
  const ownerId = 'u1';
  const boardId = 'b1';
  final today = DateTime(2026, 10, 9);

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  /// 전역 스코프의 단일 인스턴스. `buildViewModel`이 기본으로 이것을
  /// 넘긴다 — 테스트가 `periodScope.setUnit(...)` 등 **진짜 경로**로
  /// 스코프를 바꿔 보고 화면이 따라오는지 볼 수 있어야 한다.
  late PeriodScopeViewModel periodScope;

  /// 하루짜리 태스크(start == due). 특정 날에만 걸리는 태스크를 만들어
  /// 스코프를 좁혔을 때 보이는 목록이 실제로 바뀌는지(공허하지 않음)
  /// 확인하는 데 쓴다.
  Task oneDay(String id, DateTime? day) => Task(
        id: id,
        title: id,
        status: TaskStatus.backlog,
        boardId: boardId,
        startDate: day,
        dueDate: day,
        createdAt: DateTime(2026, 10, 1),
      );

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    periodScope = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: today,
    );
    boards.boardsByOwner[ownerId] = [
      Board(
        id: boardId,
        name: 'Sprint 1',
        ownerId: ownerId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    tasks.tasksByOwner[ownerId] = [
      Task(
        id: 't1',
        title: 'Write spec',
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
  });

  tearDown(() => tasks.dispose());

  KanbanViewModel buildViewModel({
    PeriodScopeViewModel? periodScopeViewModel,
    GroupViewModel? groupViewModel,
  }) =>
      KanbanViewModel(
        taskRepository: tasks,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
        periodScopeViewModel: periodScopeViewModel ?? periodScope,
        ownerId: ownerId,
        boardId: boardId,
        groupViewModel: groupViewModel,
      );

  // 화면이 dispose에서 ViewModel을 끊으므로 테스트가 따로 끊지 않는다.
  Widget buildScreen(KanbanViewModel viewModel) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => _themeViewModel()),
          ChangeNotifierProvider(create: (_) => localeViewModelForTest()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: testLocale,
          home: KanbanScreen(viewModel: viewModel),
        ),
      );

  testWidgets(
      '데이터 상태로 조립되면 제목에 보드 이름이 뜨고 FilterBarSlot·KanbanBoardView가 트리에 있다',
      (tester) async {
    await tester.pumpWidget(buildScreen(buildViewModel()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Sprint 1'), findsOneWidget);
    expect(find.byType(FilterBarSlot), findsOneWidget);
    expect(find.byType(KanbanBoardView), findsOneWidget);
    expect(find.text('Write spec'), findsOneWidget);
  });

  testWidgets('에러 상태에서 Retry를 누르면 load가 다시 실행된다', (tester) async {
    tasks.failWith = Exception('boom');

    await tester.pumpWidget(buildScreen(buildViewModel()));
    await tester.pumpAndSettle();

    expect(find.text('Error loading tasks'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Write spec'), findsNothing);

    // 옛 테스트는 provider의 build 호출 수를 셌다. 이제는 명령을 한 번 더
    // 실행했다는 **관찰 가능한 결과**로 본다 — 실패를 치우고 다시 누르면
    // 목록이 뜬다.
    tasks.failWith = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Error loading tasks'), findsNothing);
    expect(find.text('Write spec'), findsOneWidget);
  });

  testWidgets('에러 상태에서도 기간 스코프 바가 예외 없이 그려진다', (tester) async {
    // 옛 테스트는 DateRangeFilterBar의 "N tasks" 표시를 짚었다 —
    // PeriodScopeBar는 개수를 보여주지 않으므로(임의 범위가 없어졌으니
    // "몇 개 보이는지"도 그 바의 일이 아니다), 여기서는 본문이 비어 있는
    // 동안에도 바 자체가 안전하게 그려지는지만 본다.
    tasks.failWith = Exception('boom');

    await tester.pumpWidget(buildScreen(buildViewModel()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(FilterBarSlot), findsOneWidget);
    // 기본 단위는 month다 — 단위 칩 라벨이 실제로 그려졌는지 짚는다.
    expect(find.text('Month'), findsOneWidget);
  });

  testWidgets(
      '스코프가 바뀌면 FilterBarSlot·KanbanBoardView만 리빌드되고 KanbanScreen은 리빌드되지 않는다',
      (tester) async {
    tasks.tasksByOwner[ownerId] = [
      oneDay('t1', DateTime(2026, 10, 1)),
      oneDay('t2', DateTime(2026, 10, 2)),
      oneDay('t3', DateTime(2026, 10, 5)),
      oneDay('t4', DateTime(2026, 10, 10)),
      oneDay('t5', null),
    ];

    final viewModel = buildViewModel();
    await tester.pumpWidget(buildScreen(viewModel));
    await tester.pumpAndSettle();

    // 기본 month 스코프(기준일 10/9)는 10월 전체를 덮으므로 t1~t4가 모두
    // 보이고, 날짜 없는 t5도 항상 보인다.
    expect(find.text('t1'), findsOneWidget);
    expect(find.text('t4'), findsOneWidget);
    expect(find.text('t5'), findsOneWidget);

    // KanbanScreen.build()는 FilterBarSlot(viewModel: ...)를 매번 새로
    // 만든다 — const가 아니기 때문에 이 객체 동일성 비교가 성립한다.
    final slotBefore = tester.widget<FilterBarSlot>(find.byType(FilterBarSlot));

    // 전역 스코프를 **진짜 경로**로 좁힌다 — day 단위는 기준일을 유지하므로
    // (PeriodScopeViewModel.setUnit의 dartdoc) 10/9 하루만 남는다.
    periodScope.setUnit(PeriodUnit.day);
    await tester.pumpAndSettle();

    final slotAfter = tester.widget<FilterBarSlot>(find.byType(FilterBarSlot));

    // 공허하지 않다 — 스코프 변경이 실제로 화면에 반영됐다. 10/9에 걸치는
    // 태스크가 없으니 날짜 있는 넷은 전부 빠지고, 날짜 없는 t5만 남는다.
    expect(find.text('t1'), findsNothing);
    expect(find.text('t4'), findsNothing);
    expect(find.text('t5'), findsOneWidget, reason: '날짜 없는 태스크는 스코프와 무관하게 항상 보인다');

    expect(
      identical(slotBefore, slotAfter),
      isTrue,
      reason:
          'KanbanScreen.build() re-ran — a scope change leaked up to the screen',
    );
  });

  testWidgets(
      '모든 태스크가 스코프 밖으로 나가면 "이 기간에는 없다" 안내가 뜨지만, '
      '임의 범위 피커 시절의 옛 문구("필터 지우기")는 쓰지 않는다',
      (tester) async {
    // 임의 범위 피커와 함께 "선택한 기간에 태스크가 없습니다 + 필터
    // 지우기" 오버레이도 없어졌다 — 지울 필터가 더 이상 없다. 하지만
    // 안내 자체가 없어진 것은 아니다: 보드에 태스크가 있는데 전부 스코프
    // 밖으로 나가면(tasks.isNotEmpty && visibleTasks.isEmpty) "이 기간에는
    // 표시할 태스크가 없습니다" + "오늘로" 오버레이가 새로 뜬다 —
    // `kanban_board_view_out_of_scope_test.dart`가 그 동작 자체를 짚고,
    // 여기서는 화면 조립 수준에서 옛 문구가 되살아나지 않는지만 본다.
    tasks.tasksByOwner[ownerId] = [oneDay('t1', DateTime(2026, 10, 1))];

    final viewModel = buildViewModel();
    await tester.pumpWidget(buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('t1'), findsOneWidget, reason: 'month 스코프 안에 있다');

    // day 단위(기준일 10/9 유지)로 좁히면 10/1짜리 태스크가 빠진다 —
    // 날짜 없는 태스크가 하나도 없으므로 보드 전체가 빈다.
    periodScope.setUnit(PeriodUnit.day);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('t1'), findsNothing);
    expect(find.text('Nothing to show in this period'), findsOneWidget,
        reason: '태스크는 있지만(1개) 지금 스코프에는 하나도 안 걸린다');
    expect(find.text('No tasks in the selected date range'), findsNothing,
        reason: '임의 범위 피커 시절의 옛 문구는 되살아나면 안 된다');
    expect(find.text('Clear filter'), findsNothing,
        reason: '지울 필터가 없으니 그 버튼도 없다');
    // 본문은 여전히 KanbanBoardView다 — 다른 화면으로 바뀌지 않는다.
    expect(find.byType(KanbanBoardView), findsOneWidget);
  });

  // ─────────────────────────────────────────────────────────────────
  // Task 13 필수 검증 2·5·8 — viewer에게는 추가 버튼이 없다. editor·admin·
  // 개인 보드(My)는 그대로다.
  // ─────────────────────────────────────────────────────────────────

  testWidgets('viewer에게는 태스크 추가 FAB도 마일스톤 FAB도 없다', (tester) async {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.viewer);
    addTearDown(group.dispose);

    await tester.pumpWidget(
      buildScreen(buildViewModel(groupViewModel: group)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing,
        reason: '태스크 추가·마일스톤 추가 FAB 둘 다 없어야 한다');
    expect(find.text('Add Task'), findsNothing);
  });

  for (final role in [GroupRole.editor, GroupRole.admin]) {
    testWidgets('그룹에서 ${role.name}는 여전히 추가 FAB이 보인다', (tester) async {
      final group = FakeGroupViewModel()
        ..pushState(groupId: 'g1', role: role);
      addTearDown(group.dispose);

      await tester.pumpWidget(
        buildScreen(buildViewModel(groupViewModel: group)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Add Task'), findsOneWidget);
    });
  }

  testWidgets(
      '필수 검증 8 — 개인 보드(My)는 영향이 없다: groupViewModel이 없어도 '
      '추가 FAB이 그대로 보인다', (tester) async {
    await tester.pumpWidget(buildScreen(buildViewModel()));
    await tester.pumpAndSettle();

    expect(find.text('Add Task'), findsOneWidget,
        reason: 'My에는 역할 개념이 없다 — groupViewModel을 아예 넘기지 '
            '않는 이 화면 호출부가 이미 그 사실을 UI로 증명한다');
  });

  testWidgets(
      '그룹을 바꾸지 않아도 강등되면 FAB이 그 자리에서 사라진다(Part 1 연계)',
      (tester) async {
    final group = FakeGroupViewModel()
      ..pushState(groupId: 'g1', role: GroupRole.admin);
    addTearDown(group.dispose);

    await tester.pumpWidget(
      buildScreen(buildViewModel(groupViewModel: group)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add Task'), findsOneWidget);

    group.pushState(groupId: 'g1', role: GroupRole.viewer);
    await tester.pumpAndSettle();

    expect(find.text('Add Task'), findsNothing);
  });
}
