import 'dart:async';
// `Color` 하나만 들여온다 — ViewModel이 `package:flutter/material.dart`를
// 끌어오면 위젯 패키지에 묶여 화면 없이 도는 테스트의 전제가 흐려진다.
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/board/board.dart';
import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/models/calendar/calendar_view_mode.dart';
import '../../../domain/models/filter/board_filter.dart';
import '../../../domain/models/calendar/task_span.dart';
import '../../../domain/models/filter/date_range_filter.dart';
import '../../../domain/models/history/task_history.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../../domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import '../../../domain/use_cases/task/visible_tasks_use_case.dart';
import '../../../utils/command.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../core/themes/board_color.dart' as board_color;

/// 카드·히스토리·고스트가 같은 (seriesId, 날짜)를 가리키는지 판정할 때 쓰는 키.
///
/// 세 계층이 전부 이 식 하나로만 겹침을 판정해야 한다 — 식이 세 군데 따로
/// 있으면 한 곳만 날짜 정규화를 고치는 길이 열리고, 그러면 "카드가 이긴다"는
/// 규칙이 계층 조합에 따라 다르게 동작하게 된다.
String _occurrenceKey(String seriesId, DateTime date) =>
    '$seriesId:${dateOnly(date)}';

/// 달력 화면의 상태와 명령.
///
/// 공식 아키텍처로 넘어온 세 번째 화면이다. 예전에는 화면 트리가 provider
/// 여섯 개를(`calendarFocus`, `calendarToday`, `calendarRows`,
/// `boardFilteredTasks`, `boardName`, `boardColor`) 각각 읽었는데, 그것들이
/// 전부 여기로 들어왔다 — 줄 배치는 [CalendarRowsUseCase]로, 색은 순수 함수
/// `boardColorOf`로 Riverpod을 벗어났다.
///
/// 로딩·오류 상태를 **화면이 들고 있지 않다** — [Command]가 들고 있다.
/// 그래서 뷰에는 `_isLoading`도 `_error`도 없고, 실패 처리는 try/catch가
/// 아니라 `command.error`를 읽는 일이 된다.
///
/// 날짜 범위 필터는 다루지 않는다 — 달력이 거르는 축은 보드뿐이고, 날짜는
/// 창(뷰 모드 + 기준 날짜)이 정한다. [VisibleTasksUseCase]에 빈
/// [DateRangeFilter]를 넘기는 이유가 그것이다.
class CalendarViewModel extends ChangeNotifier {
  CalendarViewModel({
    required TaskRepository taskRepository,
    required BoardRepository boardRepository,
    required TaskHistoryRepository taskHistoryRepository,
    required CalendarRowsUseCase calendarRowsUseCase,
    required RecurrenceGhostsUseCase recurrenceGhostsUseCase,
    required VisibleTasksUseCase visibleTasksUseCase,
    required String ownerId,
    DateTime? today,
  })  : _taskRepository = taskRepository,
        _boardRepository = boardRepository,
        _taskHistoryRepository = taskHistoryRepository,
        _calendarRowsUseCase = calendarRowsUseCase,
        _recurrenceGhostsUseCase = recurrenceGhostsUseCase,
        _visibleTasksUseCase = visibleTasksUseCase,
        _ownerId = ownerId,
        _today = dateOnly(today ?? DateTime.now()) {
    _anchor = _today;

    load = Command0(_load);
    addTask = Command1(_addTask);
    updateTask = Command1(_updateTask);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    //
    // 보드 하나가 아니라 소유자의 모든 태스크를 본다 — 달력은 보드 경계를
    // 넘어 하나의 그리드를 그리는 화면이다(옛 `tasksAcrossBoardsProvider`).
    _subscription = _taskRepository
        .watchAll(ownerId: _ownerId)
        .listen(_onTasks, onError: _onStreamError);

    // 히스토리는 태스크와 달리 범위로만 흐른다 — 지금 창(모드+기준일)이
    // 덮는 구간이 바뀔 때마다(모드 전환·페이지 넘김·날짜 포커스) 구독을
    // 다시 연다. [_subscribeHistory]가 그 구독을 연다.
    _subscribeHistory();
  }

  final TaskRepository _taskRepository;
  final BoardRepository _boardRepository;

  /// 과거 계층(히스토리)의 단일 진실. 태스크와 달리 범위로만 읽는다 — 시간이
  /// 지나는 것만으로 무한히 쌓이기 때문이다.
  final TaskHistoryRepository _taskHistoryRepository;

  /// 줄 배치는 UseCase가 한다 — 태스크를 구간으로 바꾸고, 모드에 따라 창을
  /// 고르고, 창마다 클리핑·레인 배치를 돌리는 세 단계를 ViewModel 안에 두면
  /// "줄이 왜 이렇게 나왔는지"를 화면을 세워야만 확인할 수 있게 된다.
  final CalendarRowsUseCase _calendarRowsUseCase;

  /// 미래 계층(고스트)을 범위만큼 펼친다. 문서를 읽지도 쓰지도 않는 순수
  /// 계산이다 — 규칙이 이미 카드에 실려 흐르고 있다.
  final RecurrenceGhostsUseCase _recurrenceGhostsUseCase;

  /// 보드 필터는 칸반의 날짜 필터와 같은 UseCase를 쓴다 — 두 규칙을 각자
  /// ViewModel에 복사해 두면 한쪽만 고치는 길이 열린다.
  final VisibleTasksUseCase _visibleTasksUseCase;

  final String _ownerId;

  /// 오늘 날짜의 주입 지점. 옛 `calendarTodayProvider`의 자리다 —
  /// `DateTime.now()`를 코드 안에서 직접 읽으면 고정된 날짜로 테스트할 수가
  /// 없다.
  final DateTime _today;

  final Logger _log = Logger('CalendarViewModel');

  late final StreamSubscription<List<Task>> _subscription;

  /// 히스토리 구독. late가 아니라 nullable이다 — 모드·기준일이 바뀔 때마다
  /// [_subscribeHistory]가 끊고 다시 열어야 하는데, late final은 한 번만
  /// 대입할 수 있다.
  StreamSubscription<List<TaskHistory>>? _historySubscription;

  /// 보드와 태스크를 다시 읽는다. 재시도 버튼도 이 명령을 그대로 쓴다 —
  /// 옛 `ref.invalidate`가 하던 일이 ViewModel에서는 "load를 다시 실행한다"와
  /// 같아져서 별도 명령이 필요 없다.
  late final Command0<void> load;

  /// FAB의 태스크 추가. 만들어진 태스크는 버린다 — 목록은 스트림이 가져온다.
  late final Command1<void, Task> addTask;

  /// 막대·타일·미배치 시트를 탭해 연 [TaskDialog]의 저장. 삭제는 이 화면에
  /// 없다 — 칸반에서만 지운다.
  late final Command1<void, Task> updateTask;

  List<Task> _tasks = const [];
  List<Board> _boards = const [];

  /// 지금 창에서 읽은 히스토리(과거 계층). [_window]가 바뀔 때마다
  /// [_subscribeHistory]가 다시 구독하므로, 이 목록은 항상 "지금 창"의
  /// 것이다 — 옛 창의 값이 섞여 남지 않는다.
  List<TaskHistory> _history = const [];
  CalendarViewMode _mode = CalendarViewMode.month;
  late DateTime _anchor;
  BoardFilter _boardFilter = const BoardFilter();
  bool _disposed = false;

  /// 오늘 날짜. 날짜 칸의 "오늘" 강조와 [goToToday]가 쓴다.
  DateTime get today => _today;

  /// 지금 보고 있는 뷰 모드.
  CalendarViewMode get mode => _mode;

  /// 지금 보고 있는 기준 날짜. 창(월/주/일)이 이 날짜를 품는다.
  DateTime get anchor => _anchor;

  /// 지금 걸린 보드 필터.
  BoardFilter get boardFilter => _boardFilter;

  /// 소유자의 모든 태스크. 필터를 거치지 않은 원본이다.
  List<Task> get tasks => List.unmodifiable(_tasks);

  /// 읽어 온 보드. 이름과 색의 원본이다.
  List<Board> get boards => List.unmodifiable(_boards);

  /// 보드 필터를 통과한 태스크.
  ///
  /// 필드로 캐시하지 않는다 — 목록과 필터 중 하나만 갱신되고 캐시가 남는
  /// 경로가 생기고, 그러면 필터 바의 개수와 본문이 어긋난다.
  ///
  /// 날짜 필터에는 빈 값을 넘긴다. 달력에서 "어느 날짜를 보는가"는 필터가
  /// 아니라 창([mode] + [anchor])이 정하고, 그 클리핑은
  /// [CalendarRowsUseCase]가 한다.
  List<Task> get visibleTasks => _visibleTasksUseCase(
        tasks: _tasks,
        dateFilter: const DateRangeFilter(),
        boardFilter: _boardFilter,
      );

  /// 지금 모드·기준일이 덮는 창 경계(첫 줄의 시작 ~ 마지막 줄의 끝).
  ///
  /// [CalendarRowsUseCase.windows]를 그대로 불러서 얻는다 — 여기서 다시
  /// 계산하면 히스토리를 읽는 범위([_subscribeHistory])와 고스트를 펼치는
  /// 범위([_entries])가 그리는 범위와 어긋날 수 있다. 세 자리가 전부 같은
  /// 식 하나를 거쳐야 "읽은 범위 == 그린 범위"가 보장된다.
  ({DateTime start, DateTime end}) get _window {
    final windows = _calendarRowsUseCase.windows(_mode, _anchor);
    return (start: windows.first.start, end: windows.last.end);
  }

  /// 보드 필터를 통과한 히스토리. [visibleTasks]와 같은 규칙이다 — 빈
  /// 집합은 "전체"다.
  List<TaskHistory> get _visibleHistory => _boardFilter.boardIds.isEmpty
      ? _history
      : _history
          .where((h) => _boardFilter.boardIds.contains(h.boardId))
          .toList();

  /// 달력이 그리는 세 계층(과거·현재·미래)을 합친다.
  ///
  /// 겹침 규칙: 같은 (seriesId, 날짜)를 카드가 차지하면 히스토리도
  /// 고스트도 그 자리에 그리지 않는다(스펙 §5.3) — 전진 패스가 히스토리만
  /// 쓰고 전진에 실패한 중간 상태에서도 막대가 두 겹으로 그려지지 않는다.
  /// seriesId는 시리즈당 카드가 1장이므로 곧 `task.id`다.
  ///
  /// **고스트도 히스토리의 점유를 봐야 한다.** 전진이 부분 실패하면(문서
  /// 쓰기는 됐지만 advanceOccurrence 자체가 실패) `Task.dueDate`가 지나간
  /// 날짜에 멈춰 선 채로 히스토리만 다음 회차까지 쌓일 수 있다 —
  /// [RecurrenceGhostsUseCase]는 그 멈춘 dueDate를 "지금 회차"로 보고
  /// 거기서부터 미래를 펼치므로, 이미 히스토리로 기록된(=지나간) 날이
  /// "다가올 회차"(고스트)로 다시 보이는 결과가 나온다. 그래서 점유
  /// 집합(`occupied`)을 카드 → 히스토리 순으로 채우고, 고스트는 맨
  /// 마지막에 그 전체 집합으로 거른다 — 세 계층이 같은 키 하나로만
  /// 겹침을 판정하게 하기 위해서다.
  List<CalendarEntry> _entries(List<Task> tasks, List<TaskHistory> history) {
    final occupied = <String>{};
    final entries = <CalendarEntry>[];

    for (final task in tasks) {
      entries.add(CalendarEntry.card(task));
      if (task.dueDate case final due?) {
        occupied.add(_occurrenceKey(task.id, due));
      }
    }

    for (final h in history) {
      final key = _occurrenceKey(h.seriesId, h.occurrenceDate);
      if (occupied.contains(key)) continue; // 카드가 이미 이 자리를 차지한다
      entries.add(CalendarEntry.history(h));
      occupied.add(key);
    }

    final window = _window;
    for (final ghost in _recurrenceGhostsUseCase(
      tasks: tasks,
      from: window.start,
      to: window.end,
    )) {
      if (ghost case GhostEntry(:final seriesId, :final date)) {
        if (occupied.contains(_occurrenceKey(seriesId, date))) continue;
      }
      entries.add(ghost);
    }

    return entries;
  }

  /// 지금 창에 그릴 줄들. month는 6줄, week/day는 1줄이다.
  List<CalendarRow> get rows => _calendarRowsUseCase(
        entries: _entries(visibleTasks, _visibleHistory),
        mode: _mode,
        anchor: _anchor,
      );

  /// 지금 창에 실제로 걸치는 **서로 다른** 태스크 수. 바텀 바의
  /// "N task(s) in view"가 쓴다.
  ///
  /// [rows]를 원본으로 삼는다 — `placeSpans`가 창을 완전히 벗어난 막대를
  /// 이미 버려 주므로 미배치 태스크와 창 밖 태스크가 둘 다 자동으로 빠진다.
  /// 단 month 모드는 줄마다 배치를 따로 돌려 여러 줄에 걸친 태스크가 줄
  /// 수만큼 스팬을 만든다 — 그래서 스팬 개수가 아니라 `task.id`의 distinct
  /// 개수를 센다.
  ///
  /// [visibleTasks]의 길이를 쓰지 않는다. 옛 라벨이 그것을 셌고, 그래서 1년에
  /// 흩어진 50개가 10월에 막대 7개를 그려 놓고 "50 task(s)"로 찍혔다.
  ///
  /// **카드만 센다.** 히스토리·고스트는 Task가 아니다 — 지나간 회차 기록과
  /// 계산된 미래 회차까지 세면 반복 태스크 하나가 "N task(s)"를 부풀린다.
  int get visibleTaskCount => {
        for (final row in rows)
          for (final span in row.spans)
            if (span.payload case CardEntry(:final task)) task.id,
      }.length;

  /// 날짜가 하나도 없어 그리드/주/일 어디에도 그릴 수 없는 태스크.
  ///
  /// [visibleTasks]에서 거른다 — 칩으로 끈 보드의 미배치 태스크가 시트에
  /// 남아 있으면 보드 필터가 반쪽만 듣는 셈이 된다(옛
  /// `calendarUnscheduledTasksProvider`도 보드 필터를 통과한 목록에서
  /// 걸렀다).
  List<Task> get unscheduledTasks =>
      [for (final task in visibleTasks) if (taskSpanOf(task) == null) task];

  /// [unscheduledTasks]의 수. 0이면 버튼 자체를 그리지 않는다.
  int get unscheduledCount => unscheduledTasks.length;

  /// 보드 선택기(`TaskDialog`)에 넘길 선택지.
  ///
  /// `TaskBoardOption`을 import하지 않고 같은 모양의 레코드를 돌려준다 —
  /// 구조적 타이핑으로 그대로 넘어가고, ViewModel이 위젯 파일에 묶이지
  /// 않는다.
  List<({String id, String name})> get boardOptions =>
      [for (final board in _boards) (id: board.id, name: board.name)];

  /// [boardId]의 이름. 아직 못 읽은 보드는 빈 문자열이다 — 옛
  /// `boardNameProvider`와 같은 동작이다.
  String boardNameOf(String boardId) {
    final matches = _boards.where((board) => board.id == boardId);
    return matches.isEmpty ? '' : matches.first.name;
  }

  /// [boardId]의 색. 보드에 저장된 `colorValue`가 있으면 그 색, 없으면 해시
  /// 폴백이다 — 색 결정의 단일 진실은 `ui/core/themes/board_color.dart`다.
  ///
  /// 아직 못 읽은 보드도 색은 돌려준다. 막대를 색 없이 그릴 수는 없고,
  /// 해시 폴백은 보드 데이터 없이도 계산된다.
  Color boardColorOf(String boardId) {
    final matches = _boards.where((board) => board.id == boardId);
    if (matches.isEmpty) return board_color.boardColorFromHash(boardId);
    return board_color.boardColorOf(matches.first);
  }

  /// 뷰 모드를 바꾼다.
  ///
  /// [Command]가 아니다 — 비동기도 아니고 실패할 수도 없다. 그런 동작까지
  /// Command로 감싸면 뷰가 쓸모없는 running/error를 들여다보게 된다.
  /// [previous]·[next]·[goToToday]·[openDay]·[setBoardFilter]도 같은 이유다.
  void setViewMode(CalendarViewMode mode) {
    _mode = mode;
    // 모드가 바뀌면 창도 바뀐다(월↔주↔일 경계가 다르다) — 히스토리 구독도
    // 그 창을 따라가야 한다.
    _subscribeHistory();
    _notify();
  }

  /// 보드 필터를 바꾼다.
  void setBoardFilter(BoardFilter filter) {
    if (filter == _boardFilter) return;
    _boardFilter = filter;
    _notify();
  }

  /// [boardId] 칩의 선택 상태를 뒤집는다. 옛 `BoardFilterSelection.toggle`과
  /// 같은 규칙이며, 전체 보드 목록을 인자로 받지 않는다 — 보드를 이 모델이
  /// 이미 들고 있다(옛 노티파이어는 `task_filter -> board` 간선을 만들지
  /// 않으려고 호출부에서 받아야 했다).
  ///
  /// 빈 집합은 "전체"를 뜻하므로([BoardFilter] dartdoc) 칩 표시도 빈 집합일
  /// 때 모두 선택된 것으로 그린다. 그래서 이 토글은 "지금 보이는 집합"을
  /// 기준으로 움직인다 — 빈 집합이면 모든 보드가 보이는 집합이고, 아니면
  /// [boardFilter]의 집합 자체가 보이는 집합이다.
  ///
  /// 규칙:
  /// - 보이는 집합에 [boardId]가 있으면 빼고, 없으면 더한다.
  /// - 결과가 보드 전체와 같아지면 빈 집합으로 정규화한다 — 그래야 "필터를
  ///   손댄 뒤 새로 생긴 보드"도 빈 집합(=전체)을 통해 그대로 보인다.
  /// - 결과가 비면 아무것도 하지 않는다(no-op). 빈 집합은 "전체"라서, 마지막
  ///   선택을 끄는 순간 오히려 전부 다시 보이게 되는 역설이 생긴다.
  void toggleBoard(String boardId) {
    final allBoardIds = {for (final board in _boards) board.id};
    final visible =
        _boardFilter.boardIds.isEmpty ? allBoardIds : _boardFilter.boardIds;
    final next = visible.contains(boardId)
        ? ({...visible}..remove(boardId))
        : {...visible, boardId};

    if (next.isEmpty) return;
    if (next.length == allBoardIds.length) {
      setBoardFilter(const BoardFilter());
      return;
    }
    setBoardFilter(BoardFilter(boardIds: next));
  }

  /// 기준 날짜를 [day]로 옮긴다. 시각 성분은 버린다.
  void focusDay(DateTime day) {
    _anchor = dateOnly(day);
    // 기준일이 바뀌면 창도 옮겨간다 — 히스토리 구독도 따라간다.
    _subscribeHistory();
    _notify();
  }

  /// 기준 날짜를 오늘로 되돌린다.
  void goToToday() {
    _anchor = _today;
    _subscribeHistory();
    _notify();
  }

  /// [day]로 옮기면서 day 모드로 바꾼다. "+N more"를 탭했을 때의 동작이다.
  ///
  /// 두 변경을 한 번에 알린다 — [focusDay]와 [setViewMode]를 잇달아 부르면
  /// 화면이 "month 모드 + 옮겨진 날짜"라는 중간 상태를 한 프레임 그린다.
  void openDay(DateTime day) {
    _anchor = dateOnly(day);
    _mode = CalendarViewMode.day;
    _subscribeHistory();
    _notify();
  }

  /// 뷰 모드에 따라 한 칸 앞으로: day는 1일, week는 7일, month는 1개월.
  void next() => _step(1);

  /// 뷰 모드에 따라 한 칸 뒤로.
  void previous() => _step(-1);

  @override
  void dispose() {
    // 손으로 끊는다 — Riverpod의 autoDispose가 하던 일이다. 흘려두면 떠난
    // 화면의 snapshots() 리스너가 계속 돌고, 로그아웃 직후 그 리스너가
    // permission-denied로 터진다.
    _subscription.cancel();
    // 히스토리 구독도 같은 이유로 끊는다 — 안 끊으면 떠난 화면이 지금 창의
    // 히스토리 스트림을 계속 흘려받는다.
    _historySubscription?.cancel();
    _disposed = true;

    // 명령들은 dispose하지 않는다 — 칸반·보드 목록과 같은 이유다. 다이얼로그가
    // 라우트보다 오래 살 수 있고(바깥을 탭해 닫히기 전에 라우터가 refresh하는
    // 경우), 그 다이얼로그가 실행하는 [updateTask]가 dispose되어 있으면
    // Command 자신의 notifyListeners에서 단정 위반으로 터진다.
    super.dispose();
  }

  void _step(int direction) {
    _anchor = switch (_mode) {
      CalendarViewMode.day =>
        DateTime(_anchor.year, _anchor.month, _anchor.day + direction),
      CalendarViewMode.week =>
        DateTime(_anchor.year, _anchor.month, _anchor.day + direction * 7),
      // 월 이동은 일수가 아니라 month 필드를 옮기고 day를 대상 달의 마지막
      // 날로 클램프한다 — 생성자는 month의 범위 초과만 정규화하고 day는
      // 다음 달로 넘쳐 흐르게 두기 때문이다(10/31에서 +1달이 12/1이 된다).
      CalendarViewMode.month => addMonths(_anchor, direction),
    };
    // 한 칸 옮길 때마다 창이 바뀐다 — 히스토리 구독도 그 창을 따라간다.
    _subscribeHistory();
    _notify();
  }

  /// 지금 창([_window])의 히스토리를 구독한다. 먼저 구독 중이던 것을
  /// 끊은 **뒤에** 새로 연다 — 순서를 바꾸면 한 프레임 동안 두 범위의
  /// 리스너가 동시에 살아서, 모드/기준일을 빠르게 연타할 때 구독이
  /// 쌓인다(day 뷰로 바꿨는데 예전 month 창의 히스토리 스트림이 계속
  /// 돈다).
  void _subscribeHistory() {
    final window = _window;
    _historySubscription?.cancel();
    _historySubscription = _taskHistoryRepository
        .watchRange(ownerId: _ownerId, from: window.start, to: window.end)
        .listen(_onHistory, onError: _onHistoryStreamError);
  }

  void _onHistory(List<TaskHistory> history) {
    if (_disposed) return;
    _history = history;
    _notify();
  }

  /// 태스크 스트림 실패와 같은 규율 — 로그만 남기고 마지막 값을 유지한다.
  void _onHistoryStreamError(Object error, StackTrace stackTrace) {
    _log.warning(
      'history stream failed for owner $_ownerId',
      error,
      stackTrace,
    );
  }

  /// dispose 뒤에는 알리지 않는다.
  ///
  /// 진행 중인 비동기 콜백이 화면보다 오래 살 수 있다 — 로딩 중에 화면을
  /// 떠나면 [load]의 Future가 dispose 뒤에 끝난다. dispose된
  /// `ChangeNotifier`의 `notifyListeners()`는 단정을 깨고, 그 예외는
  /// 아무도 await하지 않는 Future 위에서 터진다.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  void _onTasks(List<Task> tasks) {
    if (_disposed) return;
    _tasks = tasks;
    _notify();
  }

  /// 스트림 실패는 로그만 남기고 마지막 목록을 유지한다.
  ///
  /// 명령의 실패와 섞지 않는다 — 뷰의 오류 표시는 [load]의 결과를 보고,
  /// 재시도도 [load]가 받는다. 스트림이 회복하면 다음 이벤트로 알아서
  /// 되돌아온다.
  void _onStreamError(Object error, StackTrace stackTrace) {
    _log.warning('task stream failed for owner $_ownerId', error, stackTrace);
  }

  Future<Result<void>> _load() async {
    final boards = await _boardRepository.loadAll(ownerId: _ownerId);
    switch (boards) {
      case Ok(:final value):
        _boards = value;
      case Error(:final error):
        return Result.error(error);
    }

    final tasks = await _taskRepository.loadAll(ownerId: _ownerId);
    switch (tasks) {
      case Ok(:final value):
        _tasks = value;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// 만들어진 태스크는 버린다 — 목록은 스트림이 가져온다(칸반과 같은 모양).
  Future<Result<void>> _addTask(Task task) async {
    final result = await _taskRepository.add(ownerId: _ownerId, task: task);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _updateTask(Task task) =>
      _taskRepository.update(task);
}
