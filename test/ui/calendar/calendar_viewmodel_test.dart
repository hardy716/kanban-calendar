// 달력 화면의 ViewModel. 칸반·보드 목록에 이어 Riverpod 없이 도는 세 번째
// 화면 모델이다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다 —
// 그 파일들이 Repository 계약을 따로 검증하고 있으므로, 여기서 또 가짜를
// 만들면 "대역만 통과하는 ViewModel"이 생긴다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/filter/board_filter.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;
import '../board_list/board_list_viewmodel_test.dart' show FakeGroupViewModel;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

/// 스팬의 페이로드([CalendarEntry])가 [CardEntry]라고 가정하고 그 안의
/// `task.id`를 꺼낸다. 날짜·레인 단정에서 "그 태스크가 맞는지" 확인하는
/// 용도라, 카드가 아닌 항목이 들어오면(테스트가 잘못 짠 것이므로) 그대로
/// 캐스트 예외로 떨어뜨린다.
String _idOf(CalendarEntry entry) => (entry as CardEntry).task.id;

/// 스트림만 테스트가 직접 쥐는 [InMemoryTaskRepository].
///
/// dispose가 구독을 끊었는지 보려면 "구독자가 남아 있는가"를 물어야 한다 —
/// 리스너 수만 세면 공허하다. `ChangeNotifier.dispose()`가 리스너 목록을
/// 비우기 때문에, 가드를 떼도 리스너는 어차피 안 불린다.
class _ControlledTaskRepository extends InMemoryTaskRepository {
  final StreamController<List<Task>> allTasks =
      StreamController<List<Task>>.broadcast();

  /// 그룹마다 다른 스트림. 전체(All) 스코프는 개인 1 + 그룹 N개를 동시에
  /// 구독하므로, 각 그룹이 독립된 스트림이어야 합치기가 실제로 검증된다.
  final Map<String, StreamController<List<Task>>> groupTasks = {};

  /// 그룹 쿼리를 몇 번 열었는가. "My에서는 그룹 쿼리를 아예 열지 않는다"를
  /// 보는 데 쓴다 — 열어 놓고 결과가 비는 것과는 전혀 다른 이야기다.
  int groupWatchCount = 0;

  StreamController<List<Task>> groupTasksFor(String groupId) =>
      groupTasks.putIfAbsent(
        groupId,
        () => StreamController<List<Task>>.broadcast(),
      );

  @override
  Stream<List<Task>> watchAll({required String ownerId}) => allTasks.stream;

  @override
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  }) {
    groupWatchCount++;
    return groupTasksFor(groupId).stream;
  }

  @override
  void dispose() {
    allTasks.close();
    for (final c in groupTasks.values) {
      c.close();
    }
    super.dispose();
  }
}

/// 개인·그룹 보드 스트림을 따로 쥐는 대역.
///
/// 달력의 보드 목록이 전체(All)에서 그룹 보드까지 모으는지 보려면 둘이
/// 독립된 스트림이어야 한다.
class _ControlledBoardRepository extends InMemoryBoardRepository {
  final StreamController<List<Board>> personal =
      StreamController<List<Board>>.broadcast();
  final Map<String, StreamController<List<Board>>> groups = {};

  StreamController<List<Board>> groupFor(String groupId) =>
      groups.putIfAbsent(
        groupId,
        () => StreamController<List<Board>>.broadcast(),
      );

  @override
  Stream<List<Board>> watchAll({required String ownerId}) => personal.stream;

  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) =>
      groupFor(groupId).stream;

  @override
  void dispose() {
    personal.close();
    for (final c in groups.values) {
      c.close();
    }
    super.dispose();
  }
}

/// 개인·그룹 히스토리 구독을 **따로** 세는 대역.
///
/// [_RecordingHistoryRepository]는 그룹 쿼리를 빈 스트림으로 흘려보내므로
/// "그룹 기록을 읽는가"를 볼 수 없다. 전체(All) 스코프는 개인 1 + 그룹
/// N개를 동시에 읽으므로 그 구분이 필요하다.
class _ControlledHistoryRepository implements TaskHistoryRepository {
  int groupWatchCount = 0;

  /// 그룹 쿼리가 들고 간 범위들. "기간이 바뀌면 새 범위로 다시 연다"를
  /// 보려면 횟수만으로는 부족하다 — 범위 자체가 달라졌는지 봐야 한다.
  final List<({DateTime from, DateTime to})> groupRanges = [];

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) async* {
    yield const <TaskHistory>[];
  }

  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) async* {
    groupWatchCount++;
    groupRanges.add((from: from, to: to));
    yield const <TaskHistory>[];
  }

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) async =>
      const Result.ok(<TaskHistory>[]);

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async =>
      const Result.ok(null);
}

/// 히스토리 구독을 기록하는 대역.
///
/// `watchRange`를 부를 때마다 `(ownerId, from, to)`를 적어 두고, 그 호출이
/// 돌려준 스트림이 몇 번 구독됐고(`listenCount`) 몇 번 끊겼는지(`cancelCount`)
/// 센다 — "읽는 범위가 그리는 범위를 따라가는가"(#3)와 "모드/기준일이
/// 바뀔 때 옛 구독을 끊는가"(#4)를 보는 데 필요한 것이 이 둘뿐이다.
class _RecordingHistoryRepository implements TaskHistoryRepository {
  final List<({String ownerId, DateTime from, DateTime to})> watchCalls = [];
  int listenCount = 0;
  int cancelCount = 0;
  List<TaskHistory> seeded = const [];

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) {
    watchCalls.add((ownerId: ownerId, from: from, to: to));
    late StreamController<List<TaskHistory>> controller;
    controller = StreamController<List<TaskHistory>>(
      onListen: () {
        listenCount++;
        controller.add(seeded);
      },
      onCancel: () => cancelCount++,
    );
    return controller.stream;
  }

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) async =>
      Result.ok(seeded);

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async =>
      const Result.ok(null);

  /// 이 대역은 개인 범위 스코프 전환만 본다 — 그룹 삭제는 이 테스트의
  /// 관심사가 아니다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async =>
      const Result.ok(null);

  /// 이 대역은 개인 범위 스코프 전환만 본다 — 그룹 쿼리는 이 테스트의
  /// 관심사가 아니다. 빈 스트림이면 충분하다.
  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) async* {
    yield const <TaskHistory>[];
  }

  /// 이 대역도 스코프 전환만 본다 — Task 12의 공개범위 일괄 수정은 이
  /// 테스트의 관심사가 아니다.
  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async =>
      const Result.ok(null);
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
  late TaskHistoryRepository history;

  /// 전역 스코프의 단일 인스턴스. `buildViewModel`이 기본으로 이것을
  /// 넘긴다 — 테스트가 `periodScope.setUnit(...)` 등으로 **진짜 경로를
  /// 통해** 스코프를 바꿔보고 ViewModel이 따라오는지 볼 수 있어야 한다
  /// (#3·#4 검증: 필드를 직접 대입하는 것은 가짜 경로다).
  late PeriodScopeViewModel periodScope;

  CalendarViewModel buildViewModel({
    TaskRepository? taskRepository,
    TaskHistoryRepository? taskHistoryRepository,
    PeriodScopeViewModel? periodScopeViewModel,
    GroupViewModel? groupViewModel,
    BoardRepository? boardRepository,
  }) =>
      CalendarViewModel(
        taskRepository: taskRepository ?? tasks,
        boardRepository: boardRepository ?? boards,
        taskHistoryRepository: taskHistoryRepository ?? history,
        calendarRowsUseCase: const CalendarRowsUseCase(),
        recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
        visibleTasksUseCase: const VisibleTasksUseCase(),
        periodScopeViewModel: periodScopeViewModel ?? periodScope,
        ownerId: ownerId,
        groupViewModel: groupViewModel,
      );

  setUp(() {
    tasks = InMemoryTaskRepository();
    boards = InMemoryBoardRepository();
    history = TaskHistoryRepositoryMemory();
    periodScope = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: today,
    );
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
    expect(viewModel.mode, PeriodUnit.month);
    expect(viewModel.anchor, today);
    expect(viewModel.today, today);
  });

  test('setViewMode는 모드를 바꾸고 알린다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.setViewMode(PeriodUnit.week);

    expect(viewModel.mode, PeriodUnit.week);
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

    // 단위를 바꿔도 기준일은 그대로다 — setUnit이 "오늘로" 가는 제스처가
    // 아니기 때문이다(PeriodScopeViewModel.setUnit의 dartdoc). 9/9를 보던
    // 중에 주 단위로 바꾸면 9/9가 든 주에서 출발해야 한다.
    viewModel.setViewMode(PeriodUnit.week);
    viewModel.next();
    expect(viewModel.anchor, DateTime(2026, 9, 16), reason: 'week는 7일');

    viewModel.setViewMode(PeriodUnit.day);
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
      taskHistoryRepository: history,
      calendarRowsUseCase: const CalendarRowsUseCase(),
      recurrenceGhostsUseCase: const RecurrenceGhostsUseCase(),
      yearDensityUseCase: const YearDensityUseCase(),
      visibleTasksUseCase: const VisibleTasksUseCase(),
      periodScopeViewModel: PeriodScopeViewModel(
        settingsRepository: InMemorySettingsRepository(),
        today: DateTime(2026, 10, 31),
      ),
      ownerId: ownerId,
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

    expect(viewModel.mode, PeriodUnit.day);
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
    // 배치 로직을 숨겨 들고 있지 않다는 증거다. 이 테스트의 태스크는
    // 반복이 아니고 히스토리도 비어 있으므로 entries는 카드뿐이다.
    final expected = const CalendarRowsUseCase()(
      entries: [for (final t in viewModel.visibleTasks) CalendarEntry.card(t)],
      mode: PeriodUnit.month,
      anchor: today,
    );

    expect(viewModel.rows.length, 6, reason: 'month는 6줄');
    expect(viewModel.rows.length, expected.length);
    for (var i = 0; i < expected.length; i++) {
      expect(viewModel.rows[i].start, expected[i].start);
      expect(viewModel.rows[i].end, expected[i].end);
      expect(
        viewModel.rows[i].spans.map((s) => _idOf(s.payload)),
        expected[i].spans.map((s) => _idOf(s.payload)),
      );
    }
    expect(
      viewModel.rows.expand((row) => row.spans).map((s) => _idOf(s.payload)),
      contains('t1'),
    );

    viewModel.setViewMode(PeriodUnit.day);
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
      viewModel.rows.expand((row) => row.spans).map((s) => _idOf(s.payload)),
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

  group('Task 14 — 달력 3계층', () {
    test('겹침 규칙: 같은 (seriesId, 날짜)에 카드와 히스토리가 있으면 카드만 그려진다', () async {
      // s1의 dueDate(10/7)와 같은 날짜의 히스토리 기록을 동시에 둔다 —
      // 전진 패스가 히스토리만 쓰고 전진에 실패한 중간 상태를 흉내 낸다.
      // 이 상태에서도 막대가 두 겹으로 그려지면 안 된다(스펙 §5.3).
      tasks.tasksByOwner[ownerId] = [
        task(
          id: 's1',
          title: '반복 태스크',
          startDate: DateTime(2026, 10, 7),
          dueDate: DateTime(2026, 10, 7),
        ),
      ];
      await history.record(
        ownerId: ownerId,
        history: TaskHistory(
          id: 's1_20261007',
          seriesId: 's1',
          boardId: 'b1',
          title: '반복 태스크',
          occurrenceDate: DateTime(2026, 10, 7),
          done: true,
        ),
      );

      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();
      // 히스토리 스트림이 흘러들어올 시간을 준다 — TaskHistoryRepositoryMemory의
      // watchRange는 async* generator라 첫 값이 마이크로태스크 하나 뒤에 온다.
      await pumpEventQueue();

      final entriesOnThatDay = viewModel.rows
          .expand((row) => row.spans)
          .where((s) => s.start == DateTime(2026, 10, 7))
          .map((s) => s.payload)
          .toList();

      expect(
        entriesOnThatDay,
        hasLength(1),
        reason: '카드와 히스토리가 겹치면 하나만 그려야 한다 — 그렇지 않으면 막대가 두 겹이다',
      );
      expect(entriesOnThatDay.single, isA<CardEntry>(), reason: '겹치면 카드가 이긴다');
    });

    test('히스토리를 읽는 범위는 지금 창(그리는 범위)과 정확히 같다', () {
      final recording = _RecordingHistoryRepository();
      final viewModel =
          buildViewModel(taskHistoryRepository: recording);
      addTearDown(viewModel.dispose);

      const useCase = CalendarRowsUseCase();

      final monthWindows = useCase.windows(PeriodUnit.month, today);
      expect(recording.watchCalls.last.ownerId, ownerId);
      expect(recording.watchCalls.last.from, monthWindows.first.start);
      expect(recording.watchCalls.last.to, monthWindows.last.end);

      // 모드를 바꾸면 창도 바뀐다 — 읽는 범위도 같이 움직여야 한다.
      viewModel.setViewMode(PeriodUnit.week);
      final weekWindows = useCase.windows(PeriodUnit.week, today);
      expect(recording.watchCalls.last.from, weekWindows.first.start);
      expect(recording.watchCalls.last.to, weekWindows.last.end);

      // 기준일을 옮겨도 마찬가지다.
      viewModel.next();
      final movedAnchor = DateTime(today.year, today.month, today.day + 7);
      final movedWeekWindows =
          useCase.windows(PeriodUnit.week, movedAnchor);
      expect(recording.watchCalls.last.from, movedWeekWindows.first.start);
      expect(recording.watchCalls.last.to, movedWeekWindows.last.end);

      // day 모드로 열어도 마찬가지다 — openDay는 모드와 기준일을 동시에
      // 바꾸지만 구독은 최종 창 하나만 반영해야 한다.
      viewModel.openDay(DateTime(2026, 10, 20));
      final dayWindows = useCase.windows(PeriodUnit.day, DateTime(2026, 10, 20));
      expect(recording.watchCalls.last.from, dayWindows.first.start);
      expect(recording.watchCalls.last.to, dayWindows.last.end);
    });

    test('모드·기준일이 바뀔 때마다 옛 히스토리 구독을 끊은 뒤에 새로 연다 — 구독이 쌓이지 않는다', () {
      final recording = _RecordingHistoryRepository();
      final viewModel = buildViewModel(taskHistoryRepository: recording);
      // addTearDown을 쓰지 않는다 — 이 테스트는 dispose 자체를 단정하므로
      // 직접 한 번만 부른다(addTearDown과 겹치면 이중 dispose로 터진다).

      expect(recording.listenCount, 1, reason: '생성자에서 한 번 구독한다');
      expect(recording.cancelCount, 0);

      viewModel.setViewMode(PeriodUnit.week);
      expect(recording.listenCount, 2);
      expect(
        recording.cancelCount,
        1,
        reason: '새 구독을 열기 전에 옛 구독을 끊어야 한다 — day 뷰로 바꿨는데 '
            '예전 month 창의 스트림이 계속 돌면 과도하게 읽는다',
      );

      viewModel.next();
      expect(recording.listenCount, 3);
      expect(recording.cancelCount, 2);

      viewModel.focusDay(DateTime(2026, 10, 20));
      expect(recording.listenCount, 4);
      expect(recording.cancelCount, 3);

      // openDay는 모드+기준일을 한 번에 바꾸지만 구독은 한 번만 다시
      // 열어야 한다(두 번 열면 중간 상태의 구독 하나가 낭비된다).
      viewModel.openDay(DateTime(2026, 10, 21));
      expect(recording.listenCount, 5);
      expect(recording.cancelCount, 4);

      viewModel.goToToday();
      expect(recording.listenCount, 6);
      expect(recording.cancelCount, 5);

      viewModel.dispose();
      expect(
        recording.cancelCount,
        6,
        reason: 'dispose는 마지막까지 살아있는 구독도 끊어야 한다 — 안 끊으면 떠난 '
            '화면이 지금 창의 히스토리 스트림을 계속 받는다',
      );
    });

    test(
        '전역 스코프를 "다른 화면"(칸반)이 바꿔도 히스토리 구독이 그 범위를 따라간다',
        () {
      // 지금까지의 테스트는 viewModel.setViewMode/.next() 등 **이 화면의
      // 메서드**를 거쳤다 — 그 메서드들이 내부적으로 periodScope를
      // 호출하므로 당연히 통과한다. 이 테스트는 그 경로를 건너뛰고
      // periodScope 자체를 직접 조작한다 — 칸반이 단위를 바꾸거나
      // 페이지를 넘길 때와 같은 경로다. ViewModel이 자기 메서드를 통해서만
      // 반응하는 게 아니라 **전역 ChangeNotifier를 실제로 구독**하고
      // 있다는 증거는 이 경로로만 나온다.
      final recording = _RecordingHistoryRepository();
      final viewModel = buildViewModel(taskHistoryRepository: recording);
      addTearDown(viewModel.dispose);

      const useCase = CalendarRowsUseCase();
      final monthWindows = useCase.windows(PeriodUnit.month, today);
      expect(recording.watchCalls.last.from, monthWindows.first.start);
      expect(recording.watchCalls.last.to, monthWindows.last.end);

      // 칸반이 단위를 연으로 바꿨다고 가정한다.
      periodScope.setUnit(PeriodUnit.year);
      expect(viewModel.mode, PeriodUnit.year, reason: 'ViewModel도 같은 스코프를 본다');
      // year는 CalendarRowsUseCase.windows가 빈 목록을 돌려주므로
      // PeriodScope.toRange()(1/1~12/31)로 대신 읽는다 — _window의 폴백.
      expect(recording.watchCalls.last.from, DateTime(2026, 1, 1));
      expect(recording.watchCalls.last.to, DateTime(2026, 12, 31));

      // 칸반이 그 상태에서 기준일을 옮겼다고 가정한다.
      periodScope.shift(1);
      expect(viewModel.anchor, DateTime(2027, 10, 9));
      expect(recording.watchCalls.last.from, DateTime(2027, 1, 1));
      expect(recording.watchCalls.last.to, DateTime(2027, 12, 31));
    });

    test('dispose는 전역 스코프의 리스너도 뗀다 — 떠난 화면이 다음 변경에 반응하지 않는다',
        () {
      final recording = _RecordingHistoryRepository();
      final viewModel = buildViewModel(taskHistoryRepository: recording);

      final listenCountAtDispose = recording.listenCount;
      viewModel.dispose();

      // dispose 뒤에 "다른 화면"(칸반)이 전역 스코프를 계속 바꾼다. 리스너가
      // 제대로 떼어지지 않았다면 이 호출이 떠난 ViewModel의 _onScopeChanged를
      // 불러 새 히스토리 구독을 열거나(listenCount 증가), 이미 dispose된
      // ChangeNotifier에 notifyListeners를 호출해 단정 위반으로 터진다.
      expect(() => periodScope.setUnit(PeriodUnit.week), returnsNormally);
      expect(() => periodScope.shift(1), returnsNormally);
      expect(() => periodScope.goToToday(), returnsNormally);

      expect(
        recording.listenCount,
        listenCountAtDispose,
        reason: 'dispose 뒤에는 전역 스코프가 바뀌어도 새 히스토리 구독을 열면 안 된다 — '
            '리스너가 떼어졌다는 뜻이다',
      );
    });

    test('반복이 아닌 태스크·카드 자신의 날짜에는 고스트가 생기지 않는다', () async {
      tasks.tasksByOwner[ownerId] = [
        // 반복이 아니다 — 고스트가 전혀 없어야 한다.
        task(
          id: 'plain',
          startDate: DateTime(2026, 10, 5),
          dueDate: DateTime(2026, 10, 5),
        ),
      ];

      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      final entries =
          viewModel.rows.expand((row) => row.spans).map((s) => s.payload);
      expect(entries, everyElement(isA<CardEntry>()));
    });

    test('날짜가 하나도 없는 태스크는 rows에 나타나지 않고 unscheduledTasks에 남는다',
        () async {
      tasks.tasksByOwner[ownerId] = [task(id: 'unscheduled')];

      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      expect(
        viewModel.rows.expand((row) => row.spans),
        isEmpty,
        reason: '날짜가 없는 태스크는 어느 줄에도 들어가지 않는다',
      );
      expect(viewModel.unscheduledTasks.map((t) => t.id), ['unscheduled']);
    });

    test(
        '부분 실패한 전진의 중간 상태: 히스토리가 차지한 날에는 고스트도 생기지 않는다',
        () async {
      // 코드 리뷰가 잡은 시나리오: 전진 패스가 D0·D1의 히스토리는 썼지만
      // advanceOccurrence 자체(태스크 문서의 dueDate 갱신)가 네트워크
      // 오류로 실패해 로그만 남기고 끝난 상태다. 그래서 Task.dueDate는
      // D0에 멈춰 있는데 히스토리는 D0·D1 둘 다 있다.
      //
      // RecurrenceGhostsUseCase는 그 멈춘 dueDate(D0)를 "지금 회차"로 보고
      // nextAfter(D0)부터 미래를 펼친다 — daily 규칙이면 D1이 첫 고스트다.
      // 고치지 않으면 이미 히스토리로 기록된(=지나간) D1이 "다가올
      // 회차"(고스트)로 다시 보인다.
      final d0 = DateTime(2026, 10, 7);
      final d1 = DateTime(2026, 10, 8);

      tasks.tasksByOwner[ownerId] = [
        task(id: 's1', title: '반복 태스크', startDate: d0, dueDate: d0)
            .copyWith(recurrence: const Recurrence.daily()),
      ];
      await history.record(
        ownerId: ownerId,
        history: TaskHistory(
          id: 's1_20261007',
          seriesId: 's1',
          boardId: 'b1',
          title: '반복 태스크',
          occurrenceDate: d0,
          done: true,
        ),
      );
      await history.record(
        ownerId: ownerId,
        history: TaskHistory(
          id: 's1_20261008',
          seriesId: 's1',
          boardId: 'b1',
          title: '반복 태스크',
          occurrenceDate: d1,
          done: false,
        ),
      );

      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();
      await pumpEventQueue();

      String? seriesIdOf(CalendarEntry e) => switch (e) {
            CardEntry(:final task) => task.id,
            HistoryEntry(:final history) => history.seriesId,
            GhostEntry(:final seriesId) => seriesId,
          };

      final seriesEntries = viewModel.rows
          .expand((row) => row.spans)
          .map((s) => s.payload)
          .where((e) => seriesIdOf(e) == 's1')
          .toList();

      // daily 규칙은 recurrenceUntil이 없으므로 D1 다음에도(D2, D3, ...
      // 창 끝까지) 전부 합법적인 고스트다 — 거기까지 막으면 안 된다.
      // 이 테스트가 잡는 것은 오직 D1 하나다: 카드도 고스트도 아니고
      // 히스토리가 이미 차지한 날이라서다.
      final entriesOnD1 =
          seriesEntries.where((e) => e.start == d1).toList();
      expect(
        entriesOnD1,
        hasLength(1),
        reason: 'D1에는 막대가 정확히 하나여야 한다 — 히스토리와 고스트가 '
            '겹치면 둘이 된다',
      );
      expect(
        entriesOnD1.single,
        isA<HistoryEntry>(),
        reason: 'D1의 막대는 히스토리여야 한다 — 거기 고스트가 끼면 안 된다',
      );
      expect(
        seriesEntries.whereType<GhostEntry>().map((g) => g.date),
        isNot(contains(d1)),
        reason: 'D1은 이미 히스토리가 차지했으니 고스트가 생기면 안 된다',
      );

      final entriesOnD0 =
          seriesEntries.where((e) => e.start == d0).toList();
      expect(
        entriesOnD0,
        hasLength(1),
        reason: 'D0에도 막대가 정확히 하나(카드)여야 한다 — 카드가 이긴다',
      );
      expect(entriesOnD0.single, isA<CardEntry>());

      // 대조군: D2 이후는 막지 않았는지 확인한다 — 고스트 전체를
      // 지워버리는 과도한 수정이 아니라는 증거다.
      expect(
        seriesEntries.whereType<GhostEntry>(),
        isNotEmpty,
        reason: '아직 히스토리가 없는 미래 날짜(D2 이후)는 여전히 고스트여야 한다',
      );
    });
  });

  group('Task 7 — 년 뷰 밀도(yearDensity)', () {
    test('카드·히스토리·고스트 세 계층이 모두 점으로 잡힌다', () async {
      final year = today.year; // 2026

      tasks.tasksByOwner[ownerId] = [
        // 카드만 있는 날 — 2026-03-05.
        task(
          id: 'card-only',
          startDate: DateTime(year, 3, 5),
          dueDate: DateTime(year, 3, 5),
        ),
        // 매일 반복 — dueDate(5/1) 자리는 카드가 차지하고, 5/2부터는
        // 카드 문서가 없는 고스트다.
        task(
          id: 'daily',
          startDate: DateTime(year, 5, 1),
          dueDate: DateTime(year, 5, 1),
        ).copyWith(recurrence: const Recurrence.daily()),
      ];
      // 히스토리만 있는 날 — 2026-02-10. 어느 카드와도 안 겹치는 시리즈다.
      await history.record(
        ownerId: ownerId,
        history: TaskHistory(
          id: 'hist-only_20260210',
          seriesId: 'hist-only-series',
          boardId: 'b1',
          title: '지난 회차',
          occurrenceDate: DateTime(year, 2, 10),
          done: true,
        ),
      );

      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.load.execute();

      // year 모드로 바꿔야 히스토리 구독과 고스트 펼치기 범위가 그 해
      // 전체(toRange())로 넓어진다 — month 모드로 둔 채 읽으면 10월
      // 창만 보이므로 2월·5월 데이터가 애초에 들어오지 않는다.
      viewModel.setViewMode(PeriodUnit.year);
      await pumpEventQueue();

      final density = viewModel.yearDensity;

      expect(
        density.contains(DateTime(year, 3, 5)),
        isTrue,
        reason: '카드만 있는 날에도 점이 있어야 한다',
      );
      expect(
        density.contains(DateTime(year, 2, 10)),
        isTrue,
        reason: '히스토리만 있는 날에도 점이 있어야 한다 — 그렇지 않으면 년 뷰가 '
            '반복의 지난 기록을 숨기는 셈이다',
      );
      expect(
        density.contains(DateTime(year, 5, 2)),
        isTrue,
        reason: '고스트만 있는 날(매일 반복의 다음 회차)에도 점이 있어야 한다 — '
            '년 뷰가 정확히 드러내려는 대상이 이것이다',
      );
    });

    test('focusMonth는 전역 스코프를 month 단위로 그 달에 맞춘다', () {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);

      viewModel.setViewMode(PeriodUnit.year);
      viewModel.focusMonth(DateTime(2026, 9, 1, 13, 30));

      expect(periodScope.scope.unit, PeriodUnit.month);
      expect(periodScope.scope.anchor, DateTime(2026, 9, 1), reason: '시각 성분은 버린다');
      expect(viewModel.mode, PeriodUnit.month);
      expect(viewModel.anchor, DateTime(2026, 9, 1));
    });
  });

  // 전체(All) 스코프 — 달력이 그룹 태스크도 함께 본다.
  //
  // 1.1.0 설계는 "달력은 개인 전용"으로 못 박았었다. 전체가 달력까지
  // 덮기로 하면서 그 결정을 되돌렸다 — 저장소에는 그룹 메서드가 이미
  // 있었고 달력만 쓰지 않고 있었다.
  group('전체 스코프', () {
    late _ControlledTaskRepository repo;

    Group g(String id, GroupRole role) => Group(
          id: id,
          name: id,
          ownerId: ownerId,
          createdAt: DateTime(2026, 1, 1),
          role: role,
        );

    setUp(() => repo = _ControlledTaskRepository());
    tearDown(() => repo.dispose());

    test('개인 태스크와 그룹 태스크가 함께 보인다', () async {
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel =
          buildViewModel(taskRepository: repo, groupViewModel: group);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      repo.allTasks.add([task(id: '개인')]);
      repo.groupTasksFor('g1').add([task(id: '팀')]);
      await pumpEventQueue();

      expect(viewModel.tasks.map((t) => t.id), containsAll(['개인', '팀']));
    });

    test('My에서는 그룹 쿼리를 아예 열지 않는다 — 1.0.0과 같은 동작', () async {
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)]);
      addTearDown(group.dispose);

      final viewModel =
          buildViewModel(taskRepository: repo, groupViewModel: group);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      expect(repo.groupWatchCount, 0,
          reason: '열어 놓고 결과가 비는 것과 아예 열지 않는 것은 다르다 — '
              '그룹 쿼리 하나가 읽기 비용이다');
    });

    test('groupViewModel이 없으면 개인 전용이다 — 기존 호출부가 그대로 돈다',
        () async {
      final viewModel = buildViewModel(taskRepository: repo);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      repo.allTasks.add([task(id: '개인')]);
      await pumpEventQueue();

      expect(repo.groupWatchCount, 0);
      expect(viewModel.tasks.map((t) => t.id), ['개인']);
    });

    test('스코프를 My로 좁히면 그룹 태스크가 사라진다', () async {
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel =
          buildViewModel(taskRepository: repo, groupViewModel: group);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();
      repo.allTasks.add([task(id: '개인')]);
      repo.groupTasksFor('g1').add([task(id: '팀')]);
      await pumpEventQueue();
      expect(viewModel.tasks.length, 2, reason: '비공허성 — 정말로 섞여 있었다');

      group.pushScope(const MyScope());
      await pumpEventQueue();

      expect(viewModel.tasks.map((t) => t.id), ['개인']);
      expect(repo.groupTasksFor('g1').hasListener, isFalse);
    });

    test('개인 기록과 그룹 기록이 함께 보인다', () async {
      final historyRepo = _ControlledHistoryRepository();
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        taskRepository: repo,
        taskHistoryRepository: historyRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      expect(historyRepo.groupWatchCount, 1,
          reason: '그룹 기록도 읽어야 한다 — 그룹 태스크만 보이고 그 과거가 '
              '비면 달력이 내부적으로 어긋난다');
    });

    test('My에서는 그룹 기록 쿼리를 열지 않는다', () async {
      final historyRepo = _ControlledHistoryRepository();
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)]);
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        taskRepository: repo,
        taskHistoryRepository: historyRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      expect(historyRepo.groupWatchCount, 0);
    });

    test('기간이 바뀌면 그룹 기록도 새 범위로 다시 연다', () async {
      final historyRepo = _ControlledHistoryRepository();
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        taskRepository: repo,
        taskHistoryRepository: historyRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();
      final before = historyRepo.groupWatchCount;
      final firstRange = historyRepo.groupRanges.last;

      viewModel.setViewMode(PeriodUnit.year);
      await pumpEventQueue();

      expect(historyRepo.groupWatchCount, greaterThan(before),
          reason: '범위가 달라졌는데 옛 구독을 그대로 두면 지난 범위의 '
              '기록만 계속 흐른다 — 출처 키는 그대로라 sync로는 못 잡는다');
      expect(historyRepo.groupRanges.last.from,
          isNot(equals(firstRange.from)),
          reason: '새 구독이 정말로 새 범위를 들고 가야 한다');
    });

    test('보드 필터 선택지에 그룹 보드도 들어온다', () async {
      final boardRepo = _ControlledBoardRepository();
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        taskRepository: repo,
        boardRepository: boardRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      boardRepo.personal.add([board(id: '개인보드')]);
      boardRepo.groupFor('g1').add([board(id: '팀보드')]);
      await pumpEventQueue();

      expect(viewModel.boardOptions.map((o) => o.id),
          containsAll(['개인보드', '팀보드']),
          reason: '그룹 태스크는 그려지는데 그 보드를 모르면 이름·색·필터가 '
              '전부 어긋난다');
    });

    test('load는 그룹·전체에서 개인 목록으로 덮어쓰지 않는다', () async {
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel =
          buildViewModel(taskRepository: repo, groupViewModel: group);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();
      repo.allTasks.add([task(id: '개인')]);
      repo.groupTasksFor('g1').add([task(id: '팀')]);
      await pumpEventQueue();

      await viewModel.load.execute();
      await pumpEventQueue();

      expect(viewModel.tasks.map((t) => t.id), containsAll(['개인', '팀']),
          reason: 'loadAll(ownerId:)은 개인 문서만 읽는다 — 그것으로 덮으면 '
              '다음 스냅샷이 올 때까지 그룹 태스크가 사라진다');
    });

    test('그룹 보드에 만들면 그룹 태스크가 된다 — 보드의 minRole을 복사한다',
        () async {
      final boardRepo = _ControlledBoardRepository();
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.admin)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        boardRepository: boardRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      boardRepo.groupFor('g1').add([
        Board(
          id: '팀보드',
          name: '팀보드',
          ownerId: 'group:g1',
          groupId: 'g1',
          minRole: GroupRole.editor,
          createdAt: DateTime(2026, 10, 1),
        ),
      ]);
      await pumpEventQueue();

      await viewModel.addTask.execute(task(id: '새', boardId: '팀보드'));

      expect(viewModel.addTask.completed, isTrue);
      final call = tasks.addGroupTaskCalls.single;
      expect(call.groupId, 'g1');
      expect(call.minRole, GroupRole.editor,
          reason: '보드의 공개범위를 그대로 따른다 — 내 역할(admin)이 아니다. '
              '내 역할을 쓰면 보드의 공개범위가 만든 사람마다 갈라진다');
      expect(
        (tasks.tasksByOwner[ownerId] ?? const []).map((t) => t.title),
        isNot(contains('새')),
        reason: '개인 쪽에 만들어지면 안 된다(setUp이 심어 둔 t1은 그대로 '
            '남아 있는 것이 정상이다)',
      );
    });

    test('개인 보드에 만들면 예전처럼 개인 태스크다', () async {
      final boardRepo = _ControlledBoardRepository();
      final group = FakeGroupViewModel()..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel = buildViewModel(
        boardRepository: boardRepo,
        groupViewModel: group,
      );
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      boardRepo.personal.add([board(id: '개인보드')]);
      await pumpEventQueue();

      await viewModel.addTask.execute(task(id: '새', boardId: '개인보드'));

      expect(
        tasks.tasksByOwner[ownerId]!.map((t) => t.title),
        contains('새'),
      );
      expect(tasks.addGroupTaskCalls, isEmpty,
          reason: '개인 보드는 그룹 경로를 타지 않는다');
    });

    test('dispose는 그룹 태스크 구독까지 끊는다', () async {
      final group = FakeGroupViewModel()
        ..pushGroups([g('g1', GroupRole.editor)])
        ..pushScope(const AllScope());
      addTearDown(group.dispose);

      final viewModel =
          buildViewModel(taskRepository: repo, groupViewModel: group);
      await pumpEventQueue();
      expect(repo.groupTasksFor('g1').hasListener, isTrue);

      viewModel.dispose();

      expect(repo.allTasks.hasListener, isFalse);
      expect(repo.groupTasksFor('g1').hasListener, isFalse);
    });
  });
}
