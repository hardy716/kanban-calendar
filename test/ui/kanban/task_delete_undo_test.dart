// 태스크 삭제에 Undo를 붙인 라운드의 게이트
// (PLANS/KANBAN_TASK_DELETE_UNDO.md 5절).
//
// **실제 ViewModel**을 돌린다 — 명령을 가짜로 갈아끼우면 ViewModel과
// Repository 사이의 배선이 테스트 밖으로 빠져서, 호출부만 바꿔도 초록이
// 된다. 그래서 가짜는 Repository 한 겹뿐이다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/ui/error_feedback.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_board_view.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

void main() {
  const ownerId = 'u1';
  const boardId = 'b1';

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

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
      for (final status in TaskStatus.values)
        Task(
          id: '${status.name}0',
          title: '${status.name}0',
          status: status,
          boardId: boardId,
          createdAt: DateTime(2026, 10, 1),
        ),
    ];
  });

  tearDown(() => tasks.dispose());

  Future<KanbanViewModel> loadedViewModel() async {
    final viewModel = KanbanViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      visibleTasksUseCase: const VisibleTasksUseCase(),
      milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: DateTime(2026, 10, 9),
      ),
      ownerId: ownerId,
      boardId: boardId,
    );
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();
    return viewModel;
  }

  Widget buildView(KanbanViewModel viewModel,
          {GlobalKey<NavigatorState>? nav}) =>
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        navigatorKey: nav,
        home: Scaffold(body: KanbanBoardView(viewModel: viewModel)),
      );

  /// 보드를 라우트 뒤에 두고, 라우트 pop으로 실제 dispose를 일으킨다.
  /// `pumpWidget`으로 트리를 갈아끼우면 'setState() called when widget tree
  /// was locked'라는 프레임워크 오류가 나는데, 그건 테스트 기법의 함정이고
  /// 수정의 결함이 아니다(계획서 1절).
  Widget buildRoutedView(
    KanbanViewModel viewModel,
    GlobalKey<NavigatorState> nav,
  ) =>
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        navigatorKey: nav,
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                builder: (_) =>
                    Scaffold(body: KanbanBoardView(viewModel: viewModel)),
              )),
              child: const Text('open board'),
            ),
          ),
        ),
      );

  /// 카드 제목 텍스트의 부모 InkWell 중 ×버튼을 감싼 안쪽 것을 찾는다
  /// (task_card.dart). 카드 하나당 ×는 하나뿐이다.
  Finder deleteButtonOf(String title) => find.descendant(
        of: find
            .ancestor(of: find.text(title), matching: find.byType(InkWell))
            .last,
        matching: find.byIcon(Icons.close),
      );

  List<String> storedIds() =>
      tasks.tasksByOwner[ownerId]!.map((task) => task.id).toList();

  testWidgets('U-G1: 카드 ×로 지우면 Undo 액션이 뜬다 (E1)', (tester) async {
    await tester.pumpWidget(buildView(await loadedViewModel()));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();

    expect(storedIds(), isNot(contains('backlog0')));
    expect(find.text('Task deleted'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
  });

  testWidgets('U-G2: Undo를 누르면 원래 id의 Task 전체가 복원 경로로 간다', (tester) async {
    await tester.pumpWidget(buildView(await loadedViewModel()));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    // id만 넘기면 복원할 데이터를 만들 수 없다 — U4(콜백 타입 String→Task)가
    // 실제로 필요하다는 증거다. 인메모리 Repository의 add는 새 id를
    // 발급하므로, id가 그대로라는 것이 restore 경로를 탔다는 증거이기도
    // 하다.
    final restored =
        tasks.tasksByOwner[ownerId]!.firstWhere((t) => t.id == 'backlog0');
    expect(restored.title, 'backlog0');
    expect(restored.status, TaskStatus.backlog);
    expect(restored.boardId, boardId);
  });

  testWidgets('U-G3: 드래그로 삭제 존에 떨궈도 같은 Undo 경로를 탄다 (E2, 데스크톱)',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildView(await loadedViewModel()));
    await tester.pumpAndSettle();

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('backlog0')));
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveTo(const Offset(600, 400));
    await tester.pump();
    expect(find.text('Drop here to delete'), findsOneWidget,
        reason: '삭제 존이 떠야 이 테스트가 공허하지 않다');
    await gesture.moveTo(tester.getCenter(find.text('Drop here to delete')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(storedIds(), isNot(contains('backlog0')));
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
  });

  testWidgets('U-G4: 삭제가 실패하면 에러만 뜨고 Undo는 없다', (tester) async {
    final viewModel = await loadedViewModel();
    // load 뒤에 심는다 — 먼저 심으면 보드가 에러 화면이 되어 카드가 없다.
    tasks.failWith = const PermissionDenied();

    await tester.pumpWidget(buildView(viewModel));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();

    // 문구 자체가 아니라 **그 원인의 문구**를 겨냥한다 — 번역이 바뀌어도
    // 이 테스트가 보려는 것(권한 실패를 사용자에게 알린다)은 그대로다.
    // 로케일은 `testLocale`(en)로 고정돼 있다.
    final l10n = AppLocalizations.of(
        tester.element(find.byType(KanbanBoardView)));
    expect(find.text(errorMessage(const PermissionDenied(), l10n)),
        findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('Task deleted'), findsNothing);
  });

  testWidgets('U-G5: 보드를 떠나면 Undo 기회가 닫힌다', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(buildRoutedView(await loadedViewModel(), nav));

    await tester.tap(find.text('open board'));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    nav.currentState!.pop();
    await tester.pumpAndSettle();

    // ScaffoldMessenger는 라우트보다 위에 있어서, 안 치우면 떠난 보드의
    // 태스크를 되돌리는 버튼이 그대로 남는다.
    expect(find.text('Undo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('U-G6: 둘을 연달아 지우고 떠나도 터지지 않는다 — 큐에 쌓이지 않는다',
      (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(buildRoutedView(await loadedViewModel(), nav));

    await tester.tap(find.text('open board'));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();
    await tester.tap(deleteButtonOf('ready0'));
    await tester.pumpAndSettle();

    expect(storedIds(), isNot(contains('backlog0')));
    expect(storedIds(), isNot(contains('ready0')));
    // 하나만 떠 있어야 한다. 두 번째가 큐에 쌓이면 그 컨트롤러의 close()가
    // '_snackBars.first == controller' 단정을 깬다.
    expect(find.text('Task deleted'), findsOneWidget);

    nav.currentState!.pop();
    await tester.pumpAndSettle();

    expect(find.text('Undo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('U-G8: Undo를 누른 뒤 보드를 떠나도 터지지 않는다', (tester) async {
    // 닫힌 SnackBar의 컨트롤러를 dispose에서 close()하면
    // StateError('No element')다 — 삭제 → Undo → 뒤로가기라는 가장 평범한
    // 순서에서 그대로 터진다. bar.closed에서 핸들을 버리는 것이 그 유일한
    // 방어선이고, 이 테스트가 그것을 명시적으로 짚는다.
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(buildRoutedView(await loadedViewModel(), nav));

    await tester.tap(find.text('open board'));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(storedIds(), contains('backlog0'));

    nav.currentState!.pop();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('U-G7: Undo는 5초 뒤 스스로 사라진다 (persist:false)', (tester) async {
    await tester.pumpWidget(buildView(await loadedViewModel()));
    await tester.pumpAndSettle();

    await tester.tap(deleteButtonOf('backlog0'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    // 단순 pump(6s) 한 번으로는 타임아웃을 보지 못한다 — 타이머는 진입
    // 애니메이션이 끝난 뒤에야 걸리므로, 먼저 settle시켜 애니메이션을
    // 끝낸 다음 시간을 흘려야 한다.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // persist를 생략하면 action이 있다는 이유로 영구히 남는다
    // (snack_bar.dart:303 persist = persist ?? action != null).
    expect(find.text('Undo'), findsNothing);
  });
}
