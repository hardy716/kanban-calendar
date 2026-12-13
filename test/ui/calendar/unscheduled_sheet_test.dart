// 미배치 태스크 시트. 13b부터 Riverpod을 읽지 않는다 — 버튼과 시트가 모두
// [CalendarViewModel]을 받는다. 그래서 이 테스트는 provider override 대신
// ViewModel을 세워 주입한다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/calendar/widgets/unscheduled_button.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

/// update 호출을 기록하고 그대로 흘려보낸다 — 옛 `_RecordingAllTasks`가
/// 하던 일이다. 기록만 하고 진짜 쓰기를 건너뛰면 "시트가 사라지는지"까지
/// 볼 수 없다.
class _RecordingTaskRepository extends InMemoryTaskRepository {
  _RecordingTaskRepository({required this.onUpdate});

  final void Function(Task) onUpdate;

  @override
  Future<Result<void>> update(Task task) {
    onUpdate(task);
    return super.update(task);
  }
}

Task _unscheduledTask({required String id, String title = '날짜 없는 일'}) => Task(
      id: id,
      title: title,
      status: TaskStatus.backlog,
      boardId: 'b1',
      createdAt: DateTime(2026, 10, 1),
    );

void main() {
  // showDialog의 Save/Cancel 버튼은 기본 800x600 테스트 뷰포트에서는
  // 히트테스트가 안 된다 — 더 큰 뷰포트로 키우고, 버튼을 찾은 뒤에도
  // tester.ensureVisible로 스크롤해 보여야 탭이 먹힌다(두 조건 다 필요).
  void setSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// [inColumn]이 true면 `CalendarScreen`과 같은 모양으로 세운다 —
  /// Column 맨 위에 버튼, 그 아래를 Expanded가 채운다. 높이 계약을 보는
  /// 테스트에는 이 배치가 필수다: [Align]은 느슨한 제약을 받으면 그대로
  /// 펼쳐지므로, Center 안에 두면 버튼이 화면 높이 전부를 차지한 것으로
  /// 측정된다(Column의 주축은 무제한이라 자식 높이로 줄어든다).
  Future<void> pumpButton(
    WidgetTester tester, {
    required List<Task> tasks,
    void Function(Task)? onUpdate,
    bool inColumn = false,
  }) async {
    final taskRepository =
        _RecordingTaskRepository(onUpdate: onUpdate ?? (_) {});
    taskRepository.tasksByOwner['u1'] = [...tasks];
    addTearDown(taskRepository.dispose);

    final boards = InMemoryBoardRepository();
    boards.boardsByOwner['u1'] = [
      Board(
        id: 'b1',
        name: 'Sprint Board',
        ownerId: 'u1',
        createdAt: DateTime(2026, 10, 1),
      ),
    ];
    addTearDown(boards.dispose);

    final viewModel = CalendarViewModel(
      taskRepository: taskRepository,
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
      ownerId: 'u1',
    );
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    final button = UnscheduledButton(viewModel: viewModel);

    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        home: Scaffold(
          body: inColumn
              ? Column(
                  children: [button, const Expanded(child: SizedBox())],
                )
              : Center(child: button),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('버튼을 눌러 시트를 열고 태스크를 탭하면 TaskDialog가 뜬다', (tester) async {
    setSurface(tester);

    await pumpButton(
      tester,
      tasks: [_unscheduledTask(id: 't1', title: '날짜 없는 일')],
    );

    await tester.tap(find.text('Unscheduled (1)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('날짜 없는 일'));
    await tester.pumpAndSettle();

    expect(find.byType(TaskDialog), findsOneWidget);
    // TaskDialog는 TextFormField가 아니라 평범한 TextField를 쓴다 — 여기서
    // 찾는 위젯 타입을 TextFormField로 바꾸면 조용히 못 찾는다.
    expect(find.byType(TextField).first, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'end-to-end: 시트에서 태스크를 탭해 다이얼로그를 열고 Save하면 viewModel.updateTask가 호출된다',
      (tester) async {
    setSurface(tester);
    final updated = <Task>[];

    await pumpButton(
      tester,
      tasks: [_unscheduledTask(id: 't1', title: '날짜 없는 일')],
      onUpdate: updated.add,
    );

    await tester.tap(find.text('Unscheduled (1)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('날짜 없는 일'));
    await tester.pumpAndSettle();

    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.byType(TaskDialog), findsNothing);
    expect(updated, hasLength(1));
    expect(updated.single.id, 't1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('미배치 태스크가 없으면 버튼을 그리지 않는다 — 세로를 0px 쓴다', (tester) async {
    setSurface(tester);

    // 레이아웃 계약이다: 이 버튼은 CalendarScreen의 Column 맨 위에 있어서
    // 비어 있을 때 세로를 쓰면 CalendarView의 높이가 줄고 월간 뷰
    // `+N more` 임계치가 올라간다.
    await pumpButton(tester, tasks: const [], inColumn: true);

    expect(find.byType(OutlinedButton), findsNothing);
    expect(tester.getSize(find.byType(UnscheduledButton)), Size.zero);
  });

  testWidgets('미배치 태스크가 있으면 세로 64px을 쓴다', (tester) async {
    setSurface(tester);

    // 같은 레이아웃 계약의 반대편이다. 64 = 세로 패딩(8+8) + OutlinedButton
    // 높이(48). README의 `+N more` 임계치 두 값(미배치 없을 때 787, 있을 때
    // 851)의 차이가 정확히 이 64다 — 패딩이나 버튼 크기를 손대면 그 문서가
    // 조용히 틀린 값이 된다.
    await pumpButton(
      tester,
      tasks: [_unscheduledTask(id: 't1')],
      inColumn: true,
    );

    expect(tester.getSize(find.byType(UnscheduledButton)).height, 64);
  });
}
