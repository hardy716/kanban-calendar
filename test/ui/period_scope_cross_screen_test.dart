// 칸반과 달력이 **같은** 전역 스코프를 본다는 것을, 둘을 실제로 같이
// 세워서 증명한다.
//
// `kanban_viewmodel_test.dart`와 `calendar_viewmodel_test.dart`는 각자
// 자신의 ViewModel이 공유 `PeriodScopeViewModel`을 구독하는지는 보지만,
// "한 화면에서 바꾸면 다른 화면이 실제로 따라오는가"는 두 ViewModel을
// 같이 세워야만 공허하지 않다 — 이 리팩터의 전체 목적이 바로 그
// 일치이므로, 그 자체를 짚는 테스트 하나를 따로 둔다.
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/kanban/view_models/kanban_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

void main() {
  const ownerId = 'u1';
  const boardId = 'b1';
  final today = DateTime(2026, 10, 9);

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;
  late PeriodScopeViewModel periodScope;
  late KanbanViewModel kanban;
  late CalendarViewModel calendar;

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

    // 하나뿐인 전역 스코프 — 두 ViewModel이 **같은 인스턴스**를 받는다.
    // 각자 복제본을 만들면 이 테스트가 통과해도 아무것도 증명하지 못한다.
    periodScope = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: today,
    );

    kanban = KanbanViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      visibleTasksUseCase: const VisibleTasksUseCase(),
      milestoneTasksUseCase: MilestoneTasksUseCase(taskRepository: tasks),
      periodScopeViewModel: periodScope,
      ownerId: ownerId,
      boardId: boardId,
    );
    calendar = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      taskHistoryRepository: TaskHistoryRepositoryMemory(),
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: periodScope,
      ownerId: ownerId,
    );
  });

  tearDown(() {
    kanban.dispose();
    calendar.dispose();
    tasks.dispose();
  });

  test('칸반에서 단위를 바꾸면 달력이 같은 단위를 읽는다', () {
    expect(kanban.scope.unit, PeriodUnit.month);
    expect(calendar.mode, PeriodUnit.month, reason: '시작부터 같은 스코프를 본다');

    // 칸반 **자신의 setter**를 통해서다 — 화면이 전역 스코프를 직접 만지지
    // 않고 자기 ViewModel에게만 말해도 결과가 퍼져야 한다.
    kanban.setUnit(PeriodUnit.week);

    expect(calendar.mode, PeriodUnit.week, reason: '칸반이 바꾼 단위를 달력도 읽는다');
    expect(kanban.scope.unit, PeriodUnit.week);
  });

  test('달력에서 기준일을 옮기면 칸반이 같은 범위를 읽는다', () {
    calendar.setViewMode(PeriodUnit.day);
    calendar.next(); // 10/9 -> 10/10

    expect(kanban.scope.anchor, DateTime(2026, 10, 10));
    expect(kanban.scope.unit, PeriodUnit.day);
    expect(
      kanban.scope.toRange(),
      calendar.scope.toRange(),
      reason: '두 화면이 같은 DateRangeFilter로 환원돼야 한다',
    );
  });

  test('칸반에서 오늘로 되돌리면 달력도 오늘로 되돌아온다', () {
    calendar.next();
    calendar.next();
    expect(kanban.scope.anchor, isNot(today));

    kanban.goToToday();

    expect(calendar.anchor, today);
  });
}
