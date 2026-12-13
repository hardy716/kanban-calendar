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
import 'package:kanban_board/domain/models/filter/date_range_filter.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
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

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  /// 하루짜리 태스크(start == due) — 날짜 범위를 좁혔을 때 보이는 개수가
  /// 실제로 바뀌는지(공허하지 않음) 확인하는 데 쓴다. start/due를 같은 날로
  /// 둬야 DateRangeFilter.matches의 위쪽 경계 검사(start.isAfter(to))가
  /// 실제로 걸린다 — due만 있고 start가 없으면 그 검사가 항상 통과해 범위
  /// 밖 태스크까지 매치된다.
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

  KanbanViewModel buildViewModel() => KanbanViewModel(
        taskRepository: tasks,
        boardRepository: boards,
        visibleTasksUseCase: const VisibleTasksUseCase(),
        milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
        ownerId: ownerId,
        boardId: boardId,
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

  testWidgets('에러 상태에서 필터 바 개수는 0이고 예외가 올라오지 않는다', (tester) async {
    tasks.failWith = Exception('boom');
    final viewModel = buildViewModel()
      // 비활성 상태에서는 개수 자체가 렌더되지 않으므로 필터를 걸어 둔다.
      ..setDateRange(
        DateRangeFilter(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 15)),
      );

    await tester.pumpWidget(buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('0 tasks'), findsOneWidget);
  });

  testWidgets(
      '필터가 바뀌면 FilterBarSlot·KanbanBoardView만 리빌드되고 KanbanScreen은 리빌드되지 않는다',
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

    // KanbanScreen.build()는 FilterBarSlot(viewModel: ...)를 매번 새로
    // 만든다 — const가 아니기 때문에 이 객체 동일성 비교가 성립한다.
    final slotBefore = tester.widget<FilterBarSlot>(find.byType(FilterBarSlot));

    viewModel.setDateRange(
      DateRangeFilter(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 2)),
    );
    await tester.pumpAndSettle();

    final slotAfter = tester.widget<FilterBarSlot>(find.byType(FilterBarSlot));

    // 공허하지 않다 — 필터 변경이 실제로 화면에 반영됐다(5개 중 2개만
    // 범위에 든다).
    expect(find.text('2 tasks'), findsOneWidget);

    expect(
      identical(slotBefore, slotAfter),
      isTrue,
      reason:
          'KanbanScreen.build() re-ran — a filter change leaked up to the screen',
    );
  });

  testWidgets('필터가 걸려 빈 상태일 때 "Clear filter"를 누르면 날짜 필터가 지워진다',
      (tester) async {
    // 태스크(2026-10-01, 날짜 없음)가 전부 걸러지도록 범위를 2027년으로 둔다.
    final viewModel = buildViewModel()
      ..setDateRange(
        DateRangeFilter(from: DateTime(2027, 1, 1), to: DateTime(2027, 1, 31)),
      );

    await tester.pumpWidget(buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(viewModel.dateFilter.isActive, isTrue);
    expect(find.text('No tasks in the selected date range'), findsOneWidget);

    await tester.tap(find.text('Clear filter'));
    await tester.pumpAndSettle();

    expect(viewModel.dateFilter.isActive, isFalse);
    expect(find.text('No tasks in the selected date range'), findsNothing);
  });
}
