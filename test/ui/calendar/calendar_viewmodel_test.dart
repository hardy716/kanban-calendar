// 달력 화면의 ViewModel. 칸반·보드 목록에 이어 Riverpod 없이 도는 세 번째
// 화면 모델이다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다 —
// 그 파일들이 Repository 계약을 따로 검증하고 있으므로, 여기서 또 가짜를
// 만들면 "대역만 통과하는 ViewModel"이 생긴다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/calendar/calendar_view_mode.dart';
import 'package:kanban_board/domain/models/filter/board_filter.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

/// 스트림만 테스트가 직접 쥐는 [InMemoryTaskRepository].
///
/// dispose가 구독을 끊었는지 보려면 "구독자가 남아 있는가"를 물어야 한다 —
/// 리스너 수만 세면 공허하다. `ChangeNotifier.dispose()`가 리스너 목록을
/// 비우기 때문에, 가드를 떼도 리스너는 어차피 안 불린다.
class _ControlledTaskRepository extends InMemoryTaskRepository {
  final StreamController<List<Task>> allTasks =
      StreamController<List<Task>>.broadcast();

  @override
  Stream<List<Task>> watchAll({required String ownerId}) => allTasks.stream;

  @override
  void dispose() {
    allTasks.close();
    super.dispose();
  }
}

void main() {
  const ownerId = 'u1';
  final today = DateTime(2026, 10, 9);

  Task task({
    required String id,
    String? title,
    String boardId = 'b1',
    TaskStatus status = TaskStatus.backlog,
    DateTime? startDate,
    DateTime? dueDate,
  }) =>
      Task(
        id: id,
        title: title ?? id,
        status: status,
        boardId: boardId,
        startDate: startDate,
        dueDate: dueDate,
        createdAt: DateTime(2026, 10, 1),
      );

  Board board({required String id, String? name, int? colorValue}) => Board(
        id: id,
        name: name ?? id,
        ownerId: ownerId,
        createdAt: DateTime(2026, 10, 1),
        colorValue: colorValue,
      );

  late InMemoryTaskRepository tasks;
  late InMemoryBoardRepository boards;

  CalendarViewModel buildViewModel({TaskRepository? taskRepository}) =>
      CalendarViewModel(
        taskRepository: taskRepository ?? tasks,
        boardRepository: boards,
        calendarRowsUseCase: const CalendarRowsUseCase(),
        visibleTasksUseCase: const VisibleTasksUseCase(),
        ownerId: ownerId,
        today: today,
      );

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    boards.boardsByOwner[ownerId] = [board(id: 'b1', name: 'Sprint 1')];
    tasks.tasksByOwner[ownerId] = [
      task(
        id: 't1',
        title: 'Write spec',
        startDate: DateTime(2026, 10, 5),
        dueDate: DateTime(2026, 10, 6),
      ),
    ];
  });

  tearDown(() => tasks.dispose());

  test('기본 뷰 모드는 month고 기준 날짜는 오늘이다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // 옛 CalendarFocus.build()가 `mode: month, anchor: calendarToday`였다.
    expect(viewModel.mode, CalendarViewMode.month);
    expect(viewModel.anchor, today);
    expect(viewModel.today, today);
  });

  test('setViewMode는 모드를 바꾸고 알린다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.setViewMode(CalendarViewMode.week);

    expect(viewModel.mode, CalendarViewMode.week);
    expect(notifications, 1, reason: '모드 변경은 화면에 알려야 한다');
  });

  test('previous·next는 모드에 따라 한 칸씩 옮기고 goToToday는 오늘로 되돌린다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.next();
    expect(viewModel.anchor, DateTime(2026, 11, 9), reason: 'month는 한 달');
    viewModel.previous();
    viewModel.previous();
    expect(viewModel.anchor, DateTime(2026, 9, 9));

    viewModel.setViewMode(CalendarViewMode.week);
    viewModel.next();
    expect(viewModel.anchor, DateTime(2026, 9, 16), reason: 'week는 7일');

    viewModel.setViewMode(CalendarViewMode.day);
    viewModel.next();
    expect(viewModel.anchor, DateTime(2026, 9, 17), reason: 'day는 하루');

    viewModel.goToToday();
    expect(viewModel.anchor, today);
    expect(notifications, 8, reason: '옮길 때마다 알려야 한다');
  });

  test('31일에서 next를 눌러도 달을 건너뛰지 않는다', () {
    final viewModel = CalendarViewModel(
      taskRepository: tasks,
      boardRepository: boards,
      calendarRowsUseCase: const CalendarRowsUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      ownerId: ownerId,
      today: DateTime(2026, 10, 31),
    );
    addTearDown(viewModel.dispose);

    // 클램프 전에는 DateTime(2026, 11, 31) = 12월 1일이 되어 11월을
    // 건너뛰었다.
    viewModel.next();

    expect(viewModel.anchor, DateTime(2026, 11, 30));
  });

  test('openDay는 그 날로 옮기고 day 모드로 바꾼다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // "+N more"를 탭했을 때의 동작이다 — 날짜 이동과 모드 전환이 한 번에
    // 일어나야 화면이 중간 상태(month 모드 + 옮겨진 날짜)로 한 프레임 깜빡이지
    // 않는다.
    viewModel.openDay(DateTime(2026, 10, 14, 13, 30));

    expect(viewModel.mode, CalendarViewMode.day);
    expect(viewModel.anchor, DateTime(2026, 10, 14), reason: '시각 성분은 버린다');
  });

  test('rows는 CalendarRowsUseCase가 만든 줄이다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // 줄 자체는 창이 정하므로 load 전에도 6줄이 나온다 — 비어 있는 것은
    // 막대(spans)뿐이다.
    expect(viewModel.rows, hasLength(6));
    expect(viewModel.rows.expand((row) => row.spans), isEmpty);

    await viewModel.load.execute();

    // UseCase를 직접 불러 같은 답이 나오는지 본다 — ViewModel이 자기만의
    // 배치 로직을 숨겨 들고 있지 않다는 증거다.
    final expected = const CalendarRowsUseCase()(
      tasks: viewModel.visibleTasks,
      mode: CalendarViewMode.month,
      anchor: today,
    );

    expect(viewModel.rows.length, 6, reason: 'month는 6줄');
    expect(viewModel.rows.length, expected.length);
    for (var i = 0; i < expected.length; i++) {
      expect(viewModel.rows[i].start, expected[i].start);
      expect(viewModel.rows[i].end, expected[i].end);
      expect(
        viewModel.rows[i].spans.map((s) => s.payload.id),
        expected[i].spans.map((s) => s.payload.id),
      );
    }
    expect(
      viewModel.rows.expand((row) => row.spans).map((s) => s.payload.id),
      contains('t1'),
    );

    viewModel.setViewMode(CalendarViewMode.day);
    expect(viewModel.rows.length, 1, reason: 'day는 한 줄');
  });

  test('보드 필터를 걸면 rows에서 그 보드의 태스크가 빠진다', () async {
    boards.boardsByOwner[ownerId] = [
      board(id: 'b1', name: 'Sprint 1'),
      board(id: 'b2', name: 'Sprint 2'),
    ];
    tasks.tasksByOwner[ownerId] = [
      task(
        id: 't1',
        boardId: 'b1',
        startDate: DateTime(2026, 10, 5),
        dueDate: DateTime(2026, 10, 5),
      ),
      task(
        id: 't2',
        boardId: 'b2',
        startDate: DateTime(2026, 10, 6),
        dueDate: DateTime(2026, 10, 6),
      ),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(viewModel.visibleTasks.map((t) => t.id), containsAll(['t1', 't2']));

    viewModel.setBoardFilter(const BoardFilter(boardIds: {'b1'}));

    expect(viewModel.visibleTasks.map((t) => t.id), ['t1']);
    expect(
      viewModel.rows.expand((row) => row.spans).map((s) => s.payload.id),
      ['t1'],
    );
    expect(
      viewModel.tasks.map((t) => t.id),
      containsAll(['t1', 't2']),
      reason: 'visibleTasks는 투영이다 — 원본 목록을 깎지 않는다',
    );
  });

  test('load가 끝나면 completed이고 목록이 채워진다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();

    expect(viewModel.load.completed, isTrue);
    expect(viewModel.load.running, isFalse);
    expect(viewModel.tasks.map((t) => t.id), ['t1']);
    expect(viewModel.boards.map((b) => b.id), ['b1']);
  });

  test('Repository가 실패하면 execute가 던지지 않고 load가 error로 남는다', () async {
    tasks.failWith = Exception('boom');
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // execute 자체는 절대 던지지 않는다 — 뷰가 try/catch가 아니라
    // command.error를 읽게 하는 것이 Command의 계약이다.
    await expectLater(viewModel.load.execute(), completes);

    expect(viewModel.load.error, isTrue);
    expect(viewModel.load.completed, isFalse);
  });

  test('보드 Repository가 실패해도 load가 error로 남는다', () async {
    boards.failWith = Exception('boom');
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    await expectLater(viewModel.load.execute(), completes);

    expect(viewModel.load.error, isTrue);
  });

  test('boardNameOf·boardColorOf — 저장된 색은 그 색, 없으면 해시 폴백', () async {
    boards.boardsByOwner[ownerId] = [
      board(id: 'explicit', name: 'Explicit', colorValue: 0xFFFFFFFF),
      board(id: 'hashed', name: 'Hashed'),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(viewModel.boardNameOf('explicit'), 'Explicit');
    expect(viewModel.boardColorOf('explicit'), const Color(0xFFFFFFFF));

    expect(viewModel.boardNameOf('hashed'), 'Hashed');
    expect(viewModel.boardColorOf('hashed'), boardColorFromHash('hashed'));
    expect(
      viewModel.boardColorOf('hashed'),
      isNot(const Color(0xFFFFFFFF)),
      reason: '폴백이 저장된 색과 우연히 같으면 이 테스트가 공허해진다',
    );

    // 아직 못 읽은 보드(다른 기기에서 막 만들어진 경우)도 색은 나와야 한다 —
    // 막대가 색 없이 그려질 수는 없다.
    expect(viewModel.boardNameOf('unknown'), isEmpty);
    expect(viewModel.boardColorOf('unknown'), boardColorFromHash('unknown'));
  });

  test('boardOptions는 TaskDialog가 받는 (id, name) 목록이다', () async {
    boards.boardsByOwner[ownerId] = [board(id: 'b1', name: 'Sprint 1')];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(viewModel.boardOptions, [(id: 'b1', name: 'Sprint 1')]);
  });

  group('보드 칩 토글 — 빈 집합은 "전체"다', () {
    setUp(() {
      boards.boardsByOwner[ownerId] = [
        board(id: 'b1', name: 'Sprint 1'),
        board(id: 'b2', name: 'Sprint 2'),
      ];
    });

    test('아무것도 안 고른 상태에서 토글하면 그 보드만 빠진다', () async {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      expect(viewModel.boardFilter.boardIds, isEmpty, reason: '기본은 전체다');

      var notifications = 0;
      viewModel.addListener(() => notifications++);

      viewModel.toggleBoard('b1');

      // 빈 집합은 "전체 보임"이라 b1 칩은 이미 선택된 것으로 그려져 있다 —
      // 그 칩을 누르는 것은 끄기다. 이 분기를 반대로 구현하면(=토글한
      // 보드만 켜기) 화면이 통째로 뒤집힌다.
      expect(viewModel.boardFilter.boardIds, {'b2'});
      expect(notifications, 1, reason: '필터 변경은 화면에 알려야 한다');
    });

    test('토글이 전체를 다시 덮으면 빈 집합으로 정규화한다', () async {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      viewModel.setBoardFilter(const BoardFilter(boardIds: {'b2'}));
      viewModel.toggleBoard('b1');

      // {b1, b2}로 저장하지 않는다 — 그러면 나중에 생긴 b3가 필터에 없어서
      // 조용히 사라진다. 전체는 언제나 빈 집합으로 표현한다.
      expect(viewModel.boardFilter.boardIds, isEmpty);
    });

    test('마지막 하나 남은 보드를 끄는 것은 no-op이다', () async {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      viewModel.setBoardFilter(const BoardFilter(boardIds: {'b1'}));

      var notifications = 0;
      viewModel.addListener(() => notifications++);

      viewModel.toggleBoard('b1');

      // 빈 집합은 "전체"이므로, 마지막 선택을 끄는 것을 그대로 받아들이면
      // 아무것도 안 보이는 대신 전부 다시 보이게 된다 — 그래서 거른다.
      expect(viewModel.boardFilter.boardIds, {'b1'});
      expect(notifications, 0, reason: '아무것도 바뀌지 않았으면 알리지도 않는다');
    });
  });

  test('visibleTaskCount는 창에 걸치는 서로 다른 태스크 수다', () async {
    tasks.tasksByOwner[ownerId] = [
      // 10월 창(2026-09-27 ~ 2026-11-07) 안에서 세 줄에 걸친다. month 모드는
      // 줄마다 placeSpans를 따로 부르므로 스팬이 줄 수만큼 생긴다 — 그걸
      // 그대로 세면 태스크 하나를 셋으로 센다.
      task(
        id: 'spanning',
        startDate: DateTime(2026, 10, 5),
        dueDate: DateTime(2026, 10, 20),
      ),
      // 창을 완전히 벗어난다. 옛 라벨은 보드 필터만 통과한 전체를 세서
      // 이것까지 포함했다 — 1년에 50개면 10월에 막대 7개를 그려 놓고
      // "50 task(s)"라고 적혔다.
      task(
        id: 'outside',
        startDate: DateTime(2026, 12, 1),
        dueDate: DateTime(2026, 12, 5),
      ),
      // 날짜가 없어 어느 줄에도 들어가지 않는다.
      task(id: 'unscheduled'),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(
      viewModel.visibleTasks,
      hasLength(3),
      reason: '보드 필터는 셋 다 통과시킨다 — 세는 축이 다르다는 것이 요점이다',
    );
    expect(
      viewModel.rows.expand((row) => row.spans).length,
      greaterThan(1),
      reason: '여러 줄에 걸친 막대가 실제로 줄 수만큼 스팬을 만들어야 '
          '중복 제거를 검사하는 의미가 있다',
    );

    expect(viewModel.visibleTaskCount, 1);
  });

  test('unscheduledTasks는 날짜가 하나도 없는 태스크만, 보드 필터를 통과한 것만 돌려준다',
      () async {
    boards.boardsByOwner[ownerId] = [
      board(id: 'b1', name: 'Sprint 1'),
      board(id: 'b2', name: 'Sprint 2'),
    ];
    tasks.tasksByOwner[ownerId] = [
      task(
        id: 'dated',
        startDate: DateTime(2026, 10, 5),
        dueDate: DateTime(2026, 10, 6),
      ),
      // 마감일만 있어도 하루짜리 막대가 되므로 미배치가 아니다.
      task(id: 'due-only', dueDate: DateTime(2026, 10, 7)),
      task(id: 'none-b1'),
      task(id: 'none-b2', boardId: 'b2'),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    expect(
      viewModel.unscheduledTasks.map((t) => t.id),
      containsAll(['none-b1', 'none-b2']),
    );
    expect(viewModel.unscheduledTasks, hasLength(2));
    expect(viewModel.unscheduledCount, 2);

    viewModel.setBoardFilter(const BoardFilter(boardIds: {'b1'}));

    // 옛 provider도 보드 필터를 통과한 목록에서 걸렀다 — 칩으로 끈 보드의
    // 미배치 태스크가 시트에 남아 있으면 필터가 반쪽만 듣는 셈이 된다.
    expect(viewModel.unscheduledTasks.map((t) => t.id), ['none-b1']);
    expect(viewModel.unscheduledCount, 1);
  });

  test('addTask는 Repository까지 쓰고, 실패는 error로 남는다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    // FAB가 쓰는 명령이다. 13a까지는 달력에 추가가 없어서 이 명령 자체가
    // 없었다.
    await viewModel.addTask.execute(task(id: 'ignored', title: 'From FAB'));

    expect(viewModel.addTask.completed, isTrue);
    expect(
      tasks.tasksByOwner[ownerId]!.map((t) => t.title),
      contains('From FAB'),
    );

    tasks.failWith = Exception('boom');
    await expectLater(
      viewModel.addTask.execute(task(id: 'ignored2', title: 'Doomed')),
      completes,
    );
    expect(viewModel.addTask.error, isTrue);
  });

  test('updateTask는 Repository까지 쓰고, 실패는 error로 남는다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.updateTask
        .execute(viewModel.tasks.single.copyWith(title: 'Rewritten'));

    expect(viewModel.updateTask.completed, isTrue);
    expect(tasks.tasksByOwner[ownerId]!.single.title, 'Rewritten');

    await expectLater(
      viewModel.updateTask.execute(task(id: 'gone')),
      completes,
    );
    expect(viewModel.updateTask.error, isTrue);
  });

  test('dispose는 태스크 스트림 구독을 끊는다', () async {
    final controlled = _ControlledTaskRepository();
    controlled.tasksByOwner[ownerId] = [task(id: 't1')];
    addTearDown(controlled.dispose);

    final viewModel = buildViewModel(taskRepository: controlled);
    await viewModel.load.execute();

    expect(
      controlled.allTasks.hasListener,
      isTrue,
      reason: '구독이 실제로 있어야 이 테스트가 공허하지 않다',
    );

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.dispose();

    // Riverpod의 autoDispose가 하던 일을 손으로 해야 한다. 안 끊으면 떠난
    // 화면의 snapshots() 리스너가 계속 돌고, 로그아웃 뒤 permission-denied로
    // 터진다.
    expect(controlled.allTasks.hasListener, isFalse);

    controlled.allTasks.add([task(id: 'late')]);
    await Future<void>.delayed(Duration.zero);

    expect(notifications, 0);
    expect(viewModel.tasks.map((t) => t.id), isNot(contains('late')));
  });

  test('load가 진행 중인 채로 dispose해도 터지지 않는다', () async {
    final viewModel = buildViewModel();

    // 로딩 중에 화면을 떠나는 가장 평범한 순서다. _disposed 가드가 없으면
    // dispose된 ChangeNotifier의 notifyListeners가 단정을 깨고, 그 예외가
    // execute() 밖으로 새어 나온다.
    final pending = viewModel.load.execute();
    viewModel.dispose();

    await expectLater(pending, completes);
  });
}
