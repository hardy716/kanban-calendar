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
import '../../../domain/models/filter/board_filter.dart';
import '../../../domain/models/calendar/task_span.dart';
import '../../../domain/models/filter/date_range_filter.dart';
import '../../../domain/models/filter/period_scope.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/history/task_history.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../../domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import '../../../domain/use_cases/calendar/year_density_use_case.dart';
import '../../../domain/use_cases/task/visible_tasks_use_case.dart';
import '../../../utils/command.dart';
import '../../core/scoped_stream_merger.dart';
import '../../group/view_models/group_viewmodel.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../core/themes/board_color.dart' as board_color;
import '../../settings/view_models/period_scope_viewmodel.dart';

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
///
/// **모드·기준일을 소유하지 않는다.** 칸반과 공유하는 전역
/// [PeriodScopeViewModel] 하나가 그 둘의 단일 주인이다 — 한때 이 ViewModel이
/// `_mode`/`_anchor`를 직접 들고 있었는데, 그러면 칸반이 같은 개념을 또
/// 들고 있는 상태(두 주인)가 되어 화면을 옮기면 기간 감각이 끊겼다
/// (`date_range_filter_bar.dart`의 주석이 기록한 바로 그 버그 모양). 그래서
/// 이 ViewModel은 전역 스코프를 **구독**만 하고, [mode]·[anchor] 같은
/// getter는 전부 그 스코프로 위임한다.
class CalendarViewModel extends ChangeNotifier {
  CalendarViewModel({
    required TaskRepository taskRepository,
    required BoardRepository boardRepository,
    required TaskHistoryRepository taskHistoryRepository,
    required CalendarRowsUseCase calendarRowsUseCase,
    required RecurrenceGhostsUseCase recurrenceGhostsUseCase,
    required VisibleTasksUseCase visibleTasksUseCase,
    required YearDensityUseCase yearDensityUseCase,
    required PeriodScopeViewModel periodScopeViewModel,
    required String ownerId,
    GroupViewModel? groupViewModel,
  })  : _groupViewModel = groupViewModel,
        _taskRepository = taskRepository,
        _boardRepository = boardRepository,
        _yearDensityUseCase = yearDensityUseCase,
        _taskHistoryRepository = taskHistoryRepository,
        _calendarRowsUseCase = calendarRowsUseCase,
        _recurrenceGhostsUseCase = recurrenceGhostsUseCase,
        _visibleTasksUseCase = visibleTasksUseCase,
        _periodScope = periodScopeViewModel,
        _ownerId = ownerId {
    load = Command0(_load);
    addTask = Command1(_addTask);
    updateTask = Command1(_updateTask);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    //
    // 보드 하나가 아니라 **스코프 전체**의 태스크를 본다 — 달력은 보드
    // 경계를 넘어 하나의 그리드를 그리는 화면이다(옛
    // `tasksAcrossBoardsProvider`). 그룹 쿼리에 `boardId`를 주지 않는 것도
    // 같은 이유다.
    //
    // 1.1.0 설계는 "달력은 개인 전용"으로 못 박았었다(§7.6의 화면 목록에
    // 달력이 없었다). 전체(All) 스코프가 달력까지 덮기로 하면서 그 결정을
    // 되돌렸다 — 저장소에는 그룹 메서드가 이미 있었고, 달력만 쓰지 않고
    // 있었다.
    _taskSources = ScopedStreamMerger<Task>(
      personal: () => _taskRepository.watchAll(ownerId: _ownerId),
      group: (groupId, role) =>
          _taskRepository.watchGroupTasks(groupId: groupId, myRole: role),
      onChanged: _onTaskSourcesChanged,
      onError: _onStreamError,
    );

    // 보드도 스코프를 따른다. 보드 목록이 쓰이는 곳은 셋인데(보드 필터
    // 선택지, 막대에 쓰는 이름·색, "전체 보드" 판정) 전체에서 그룹 보드가
    // 빠지면 셋 다 어긋난다 — 그룹 태스크는 그려지는데 그 보드 이름을
    // 모르는 식이다.
    //
    // 1회성 `loadAll`이 아니라 watch인 이유: 그룹 보드에는 1회성 로드
    // API가 없다(`BoardRepository`의 머리말).
    _boardSources = ScopedStreamMerger<Board>(
      personal: () => _boardRepository.watchAll(ownerId: _ownerId),
      group: (groupId, role) =>
          _boardRepository.watchGroupBoards(groupId: groupId, myRole: role),
      onChanged: _onBoardSourcesChanged,
      onError: _onStreamError,
    );

    _syncScopedSources();

    // 그룹 선택을 듣는다 — 스코프가 바뀌면 다른 컬렉션을 구독해야 한다.
    // `_periodScope` 리스너와 같은 이유로 dispose에서 반드시 뗀다.
    _groupViewModel?.addListener(_onGroupChanged);

    // 전역 스코프를 듣는다 — 단위·기준일이 바뀔 때마다(칸반에서 바꿨어도!)
    // 히스토리 구독을 다시 걸고 화면에 알려야 한다. dispose에서 반드시
    // 떼야 한다: 이 리스너는 화면보다 오래 사는 앱 전역 ChangeNotifier에
    // 달려 있어서, 떼지 않으면 떠난 화면의 콜백이 다음 스코프 변경 때 또
    // 불리고(그 안의 `_subscribeHistory`가 dispose된 뒤에도 새 구독을 연다),
    // `_notify`의 `_disposed` 가드가 막아주는 것은 notifyListeners 단정
    // 위반뿐이다.
    _periodScope.addListener(_onScopeChanged);

    // 히스토리는 태스크와 달리 범위로만 흐른다 — 지금 창(모드+기준일)이
    // 덮는 구간이 바뀔 때마다(모드 전환·페이지 넘김·날짜 포커스) 구독을
    // 다시 연다. [_subscribeHistory]가 그 구독을 연다.
    //
    // 두 스트림 함수가 **호출 시점의** `_window`를 읽는다 — 여기서 창을
    // 캡처해 두면 재구독이 영원히 첫 창의 범위로만 돈다.
    _historySources = ScopedStreamMerger<TaskHistory>(
      personal: () => _taskHistoryRepository.watchRange(
        ownerId: _ownerId,
        from: _window.start,
        to: _window.end,
      ),
      group: (groupId, role) => _taskHistoryRepository.watchGroupHistory(
        groupId: groupId,
        myRole: role,
        from: _window.start,
        to: _window.end,
      ),
      onChanged: _onHistorySourcesChanged,
      onError: _onHistoryStreamError,
    );
    _subscribeHistory();
  }

  /// 앱 전역 "지금 보고 있는 스코프". 이 화면의 주인이 아니다 — 듣기만
  /// 한다(`GroupViewModel`의 머리말).
  ///
  /// **nullable인 이유**는 `KanbanViewModel`과 같다 — 개인만 다루는 기존
  /// 호출부(달력 테스트 수십 개)가 아무것도 바꾸지 않고 그대로 컴파일되게
  /// 한다. null이면 [MyScope]로 본다: 1.0.0과 똑같은 동작이다.
  final GroupViewModel? _groupViewModel;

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

  /// 년 뷰가 점을 찍을 날짜 집합을 계산한다. [yearDensity] getter가 쓴다.
  final YearDensityUseCase _yearDensityUseCase;

  /// 모드·기준일의 단일 주인. 칸반과 공유하므로 이 ViewModel은 복제하지
  /// 않고 구독만 한다 — [today]·[mode]·[anchor]·[scope]는 전부 이것으로
  /// 위임한다.
  final PeriodScopeViewModel _periodScope;

  final String _ownerId;

  final Logger _log = Logger('CalendarViewModel');

  /// 스코프가 요구하는 태스크 출처들. My는 하나, 전체는 개인 + 그룹마다
  /// 하나다 — 왜 하나로 합칠 수 없는지는 [ScopedStreamMerger]의 머리말.
  late final ScopedStreamMerger<Task> _taskSources;

  /// 스코프가 요구하는 보드 출처들. 보드 필터 선택지와 막대의 이름·색이
  /// 여기서 온다.
  late final ScopedStreamMerger<Board> _boardSources;

  /// 스코프가 요구하는 히스토리 출처들.
  ///
  /// 태스크와 달리 **기간이 쿼리에 들어간다** — 창이 바뀔 때마다 같은
  /// 출처를 새 범위로 다시 열어야 하고, 그것이 [_subscribeHistory]가
  /// `sync`가 아니라 `reopenAll`을 쓰는 이유다.
  late final ScopedStreamMerger<TaskHistory> _historySources;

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
  BoardFilter _boardFilter = const BoardFilter();
  bool _disposed = false;

  /// 오늘 날짜. 날짜 칸의 "오늘" 강조와 [goToToday]가 쓴다. 전역 스코프의
  /// `today`를 그대로 넘긴다 — 이 ViewModel 자신은 더 이상 오늘을 주입받지
  /// 않는다(한때 받던 `today` 생성자 인자가 바로 이 자리였다).
  DateTime get today => _periodScope.today;

  /// 지금 보고 있는 뷰 단위. 전역 스코프로 위임한다.
  PeriodUnit get mode => _periodScope.scope.unit;

  /// 지금 보고 있는 기준 날짜. 창(월/주/일)이 이 날짜를 품는다.
  DateTime get anchor => _periodScope.scope.anchor;

  /// 지금 스코프 전체. [PeriodScopeBar]가 그리는 데 쓴다.
  PeriodScope get scope => _periodScope.scope;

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
  ///
  /// **년은 [CalendarRowsUseCase.windows]가 빈 목록을 돌려준다** — 줄
  /// 기반이 아니기 때문이다(년은 `year_grid`가 그린다, Task 7). 그래도
  /// 히스토리 구독·고스트 펼치기에는 "이 스코프가 덮는 날짜 범위"가
  /// 필요하므로 그때는 [PeriodScope.toRange]로 대신한다. month/week/day에는
  /// 쓰지 않는다 — 그 셋의 그리드 창은 인접 달의 삐져나온 날짜까지
  /// 포함해서 `toRange()`(달력월 경계)보다 넓고, 그 차이가 바로 막대가
  /// 비는 이유가 된다.
  ({DateTime start, DateTime end}) get _window {
    final windows = _calendarRowsUseCase.windows(mode, anchor);
    if (windows.isEmpty) {
      final range = scope.toRange();
      return (start: range.from!, end: range.to!);
    }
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

  /// 지금 창에 그릴 줄들. month는 6줄, week/day는 1줄, year는 빈 목록이다
  /// (년은 줄 기반이 아니다 — `CalendarRowsUseCase.windows`의 dartdoc 참고).
  List<CalendarRow> get rows => _calendarRowsUseCase(
        entries: _entries(visibleTasks, _visibleHistory),
        mode: mode,
        anchor: anchor,
      );

  /// 년 뷰가 점을 찍을 날짜들. `YearGrid`가 쓴다.
  ///
  /// [_entries]를 그대로 재사용한다 — `rows`와 달리 `placeSpans`의 레인
  /// 배치는 거치지 않고 카드+히스토리+고스트가 섞인 원시 목록을 그대로
  /// [YearDensityUseCase]에 넘긴다. [_entries]가 고스트를 펼치는 범위는
  /// [_window]인데, year 모드에서는 `CalendarRowsUseCase.windows`가 빈
  /// 목록을 돌려주므로 [_window]가 `scope.toRange()`(1/1~12/31)로
  /// 대신한다 — 그래서 여기서 범위를 따로 또 정할 필요가 없다.
  ///
  /// `anchor.year`를 쓴다. [mode]가 year가 아닐 때 불러도(예: 다음 뷰를
  /// 미리 그릴 때) 지금 기준일이 속한 해를 돌려줄 뿐 예외를 던지지 않는다.
  Set<DateTime> get yearDensity => _yearDensityUseCase(
        entries: _entries(visibleTasks, _visibleHistory),
        year: anchor.year,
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

  /// 뷰 단위를 바꾼다. 전역 스코프의 [PeriodScopeViewModel.setUnit]으로
  /// 위임한다 — 기준일을 오늘로 되돌리는 것까지 포함해 그 메서드의 계약을
  /// 그대로 물려받는다.
  ///
  /// [Command]가 아니다 — 비동기도 아니고(호출부 입장에서는 결과를 기다릴
  /// 필요가 없다) 실패할 수도 없다. 그런 동작까지 Command로 감싸면 뷰가
  /// 쓸모없는 running/error를 들여다보게 된다.
  /// [previous]·[next]·[goToToday]·[openDay]·[setBoardFilter]도 같은 이유다.
  void setViewMode(PeriodUnit mode) {
    _periodScope.setUnit(mode);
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

  /// 기준 날짜를 [day]로 옮긴다. 모드는 그대로 둔다. 시각 성분은 버린다.
  ///
  /// [PeriodScopeViewModel.focus]를 단위는 지금 값 그대로, 기준일만 바꿔
  /// 부른다 — `setUnit`을 썼다면 기준일이 오늘로 되돌아가 버려 맞지 않는다.
  void focusDay(DateTime day) {
    _periodScope.focus(unit: mode, anchor: day);
  }

  /// 기준 날짜를 오늘로 되돌린다.
  void goToToday() {
    _periodScope.goToToday();
  }

  /// [day]로 옮기면서 day 모드로 바꾼다. "+N more"를 탭했을 때의 동작이다.
  ///
  /// [PeriodScopeViewModel.focus] 한 번으로 단위·기준일을 **함께** 바꾼다 —
  /// `focusDay`와 `setViewMode`를 잇달아 부르면(또는 `_anchor`·`_mode`를
  /// 따로 대입하면) 화면이 "month 모드 + 옮겨진 날짜"라는 중간 상태를 한
  /// 프레임 그린다.
  void openDay(DateTime day) {
    _periodScope.focus(unit: PeriodUnit.day, anchor: day);
  }

  /// [month]로 옮기면서 month 모드로 바꾼다. 년 뷰에서 미니 월 머리글을
  /// 탭했을 때의 동작이다 — `openDay`와 같은 모양으로 단위·기준일을 한
  /// 번에 바꿔 "year 모드 + 옮겨진 날짜" 중간 상태가 그려지지 않게 한다.
  void focusMonth(DateTime month) {
    _periodScope.focus(unit: PeriodUnit.month, anchor: month);
  }

  /// 뷰 단위에 따라 한 칸 앞으로: day는 1일, week는 7일, month는 1개월,
  /// year는 1년. [PeriodScope.shift]로 위임한다 — 전진 로직의 단일
  /// 진실이다.
  void next() => _periodScope.shift(1);

  /// 뷰 단위에 따라 한 칸 뒤로.
  void previous() => _periodScope.shift(-1);

  @override
  void dispose() {
    // 손으로 끊는다 — Riverpod의 autoDispose가 하던 일이다. 흘려두면 떠난
    // 화면의 snapshots() 리스너가 계속 돌고, 로그아웃 직후 그 리스너가
    // permission-denied로 터진다.
    // 전체 스코프에서는 태스크 구독이 여럿이다 — 일괄 정리는 merger가
    // 맡는다.
    _taskSources.dispose();
    _boardSources.dispose();
    // 히스토리 구독도 같은 이유로 끊는다 — 안 끊으면 떠난 화면이 지금 창의
    // 히스토리 스트림을 계속 흘려받는다.
    _historySources.dispose();
    // 그룹 선택 리스너도 뗀다 — `_periodScope`와 같은 이유다.
    _groupViewModel?.removeListener(_onGroupChanged);
    // 전역 스코프 리스너도 뗀다 — 이 ViewModel보다 오래 사는
    // ChangeNotifier에 매달아 둔 것이므로, 떼지 않으면 다음 스코프 변경이
    // 떠난 화면의 콜백을 또 부른다.
    _periodScope.removeListener(_onScopeChanged);
    _disposed = true;

    // 명령들은 dispose하지 않는다 — 칸반·보드 목록과 같은 이유다. 다이얼로그가
    // 라우트보다 오래 살 수 있고(바깥을 탭해 닫히기 전에 라우터가 refresh하는
    // 경우), 그 다이얼로그가 실행하는 [updateTask]가 dispose되어 있으면
    // Command 자신의 notifyListeners에서 단정 위반으로 터진다.
    super.dispose();
  }

  /// 전역 스코프가 바뀔 때마다(이 화면이 직접 바꿨든, 칸반이 바꿨든) 호출된다.
  /// 창이 바뀌었으니 히스토리 구독을 다시 걸고, 본문을 다시 그리라고
  /// 알린다.
  ///
  /// `_disposed` 가드를 넣지 않는다 — `_onHistory`/`_onTasks`의 가드와
  /// 이유가 다르다. 그 둘은 **스트림** 콜백이라 `cancel()` 이후에도 이미
  /// 비행 중이던 이벤트가 도착할 수 있다(비동기 경합). 여기는
  /// `ChangeNotifier.removeListener`로, 한 번 떼면 그 뒤의
  /// `notifyListeners()`는 동기적으로 이 콜백을 아예 건드리지 않는다 —
  /// `dispose()`가 그것을 떼는 한 이 메서드가 dispose 뒤에 불릴 경로
  /// 자체가 없다. 가드를 넣으면 오히려 `removeListener`를 빠뜨리는
  /// 회귀를 조용히 숨긴다.
  void _onScopeChanged() {
    _subscribeHistory();
    _notify();
  }

  /// 지금 창([_window])의 히스토리를 구독한다. 먼저 구독 중이던 것을
  /// 끊은 **뒤에** 새로 연다 — 순서를 바꾸면 한 프레임 동안 두 범위의
  /// 리스너가 동시에 살아서, 모드/기준일을 빠르게 연타할 때 구독이
  /// 쌓인다(day 뷰로 바꿨는데 예전 month 창의 히스토리 스트림이 계속
  /// 돈다).
  /// 히스토리 구독을 지금 창·지금 스코프에 맞게 다시 연다.
  ///
  /// **[ScopedStreamMerger.reopenAll]을 쓴다** — `sync`는 출처 키만 보므로
  /// "같은 출처인데 쿼리 인자가 달라졌다"를 알아채지 못한다. 히스토리가
  /// 정확히 그 모양이다: 기간(`from`/`to`)이 쿼리에 들어가지만 출처 키는
  /// 그대로라, `sync`로는 창을 넘겨도 옛 범위의 기록만 계속 흐른다.
  ///
  /// 스트림을 만드는 함수가 **호출 시점의** `_window`를 읽는 것이 핵심이다
  /// — 생성자에서 창을 캡처해 두면 이 재구독이 의미를 잃는다.
  void _subscribeHistory() {
    final group = _groupViewModel;
    _historySources.reopenAll(
      group?.scope ?? const MyScope(),
      group?.myGroups ?? const [],
      group?.myRole,
    );
  }

  /// 히스토리 출처들의 합친 결과가 바뀌었다.
  void _onHistorySourcesChanged() {
    if (_disposed) return;
    _history = _historySources.items;
    _notify();
  }

  /// 태스크 스트림 실패와 같은 규율 — 로그만 남기고 마지막 값을 유지한다.
  void _onHistoryStreamError(
    String sourceKey,
    Object error,
    StackTrace stackTrace,
  ) {
    _log.warning(
      'history stream failed (source=$sourceKey, owner=$_ownerId)',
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

  /// 태스크 출처들의 합친 결과가 바뀌었다.
  void _onTaskSourcesChanged() {
    if (_disposed) return;
    _tasks = _taskSources.items;
    _notify();
  }

  /// 보드 출처들의 합친 결과가 바뀌었다.
  void _onBoardSourcesChanged() {
    if (_disposed) return;
    _boards = _boardSources.items;
    _notify();
  }

  /// 그룹 선택이 바뀌었다 — 스코프를 타는 구독들을 다시 맞춘다.
  ///
  /// 히스토리까지 함께 다시 연다. 그것만 빼면 스코프를 바꿨을 때 태스크와
  /// 보드는 새 스코프인데 과거 기록만 옛 스코프로 남는다.
  void _onGroupChanged() {
    _syncScopedSources();
    _subscribeHistory();
  }

  /// 지금 스코프에 맞게 태스크·보드 구독 집합을 맞춘다.
  ///
  /// `_groupViewModel`이 null이면 개인 전용이다 — 1.0.0과 같은 동작이고,
  /// 그룹 쿼리는 한 번도 열리지 않는다.
  void _syncScopedSources() {
    final group = _groupViewModel;
    final scope = group?.scope ?? const MyScope();
    final myGroups = group?.myGroups ?? const <Group>[];
    final myRole = group?.myRole;
    _taskSources.sync(scope, myGroups, myRole);
    _boardSources.sync(scope, myGroups, myRole);
  }

  /// 스트림 실패는 로그만 남기고 마지막 목록을 유지한다.
  ///
  /// 명령의 실패와 섞지 않는다 — 뷰의 오류 표시는 [load]의 결과를 보고,
  /// 재시도도 [load]가 받는다. 스트림이 회복하면 다음 이벤트로 알아서
  /// 되돌아온다.
  void _onStreamError(String sourceKey, Object error, StackTrace stackTrace) {
    _log.warning(
      'task stream failed (source=$sourceKey, owner=$_ownerId)',
      error,
      stackTrace,
    );
  }

  Future<Result<void>> _load() async {
    // **개인 전용 1회성 로드는 My를 보고 있을 때만 탄다.**
    //
    // 그룹·전체에서는 `loadAll(ownerId:)`가 개인 문서만 읽으므로, 그 결과로
    // `_tasks`를 덮으면 이미 합쳐져 있던 그룹 태스크가 다음 스냅샷이 올
    // 때까지 사라진다. 그룹 범위에는 1회성 로드 API 자체가 없기도 하다
    // (`BoardRepository`의 머리말 — 그룹에는 watch만 있다). 그래서 그때는
    // 구독에 맡기고 "로딩이 끝났다"는 Command 상태만 맞춘다 —
    // `BoardListViewModel._load`가 그룹 범위에서 하는 일과 같은 모양이다.
    if ((_groupViewModel?.scope ?? const MyScope()) is! MyScope) {
      return const Result.ok(null);
    }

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
  ///
  /// **대상 보드가 그룹 것이면 그룹 태스크로 만든다.** 달력의 추가 흐름은
  /// 보드를 먼저 고르므로 추측할 필요가 없다 — 그 보드가 `groupId`와
  /// `minRole`을 들고 있다. 공개범위를 **보드에서 복사하는** 것이 규율이다
  /// (`KanbanViewModel`의 그룹 태스크 생성과 같다): 내 역할을 쓰면 admin이
  /// 만든 태스크만 admin에게 보이는 식으로 보드의 공개범위가 조용히
  /// 갈라진다.
  Future<Result<void>> _addTask(Task task) async {
    final board = _boardOf(task.boardId);
    final groupId = board?.groupId;

    // 보드를 못 찾으면 개인 경로다 — 그쪽이 안전한 기본값이다(그 사람
    // 자신의 데이터이고, 규칙도 자기 문서 생성은 막지 않는다).
    final result = groupId == null
        ? await _taskRepository.add(ownerId: _ownerId, task: task)
        : await _taskRepository.addGroupTask(
            groupId: groupId,
            minRole: board!.minRole ?? GroupRole.viewer,
            task: task,
          );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  /// [boardId]의 보드. 모르면 null이다.
  Board? _boardOf(String boardId) {
    for (final board in _boards) {
      if (board.id == boardId) return board;
    }
    return null;
  }

  Future<Result<void>> _updateTask(Task task) =>
      _taskRepository.update(task);
}
