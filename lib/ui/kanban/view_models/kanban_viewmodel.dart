import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/filter/board_filter.dart';
import '../../../domain/models/filter/period_scope.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../domain/use_cases/task/milestone_tasks_use_case.dart';
import '../../../domain/use_cases/task/visible_tasks_use_case.dart';
import '../../../utils/app_error.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';
import '../../group/view_models/group_viewmodel.dart';
import '../../settings/view_models/period_scope_viewmodel.dart';

/// [KanbanViewModel.moveTask]의 인자 묶음.
///
/// [Command1]이 인자를 하나만 받기 때문에 존재한다. 레코드가 아니라 클래스인
/// 이유는 이름이 붙은 타입이어야 뷰에서 `MoveTaskArgs(...)`로 읽히고,
/// 같은 타입 두 개(String, TaskStatus)를 위치로 섞어 넣을 수 없기 때문이다.
@immutable
class MoveTaskArgs {
  const MoveTaskArgs({required this.taskId, required this.status});

  final String taskId;
  final TaskStatus status;
}

/// [KanbanViewModel.createMilestones]의 인자 묶음. [MoveTaskArgs]와 같은
/// 이유로 레코드가 아니라 이름 붙은 클래스다.
///
/// `MilestoneDialog`가 돌려주는 값과 모양이 같지만 **그 타입을 그대로
/// 쓰지 않는다** — `MilestoneDialog`는 `ui/task/widgets/`에 있고,
/// `dependency_rule_test.dart`의 "ui/의 화면 단위는 서로를 모른다" 규칙상
/// `ui/task`는 공유 단위라 다른 화면이 끌어와도 되지만, 이 ViewModel이 굳이
/// 다른 화면의 위젯 타입에 묶일 이유가 없다 — 호출부(위젯)가 그 레코드를
/// 이 클래스로 옮겨 담는다.
@immutable
class MilestoneArgs {
  const MilestoneArgs({
    required this.title,
    required this.anchor,
    required this.offsets,
  });

  final String title;
  final DateTime anchor;
  final List<int> offsets;
}

/// 칸반 보드 화면의 상태와 명령.
///
/// Riverpod 없이 도는 첫 화면 모델이다. 예전에는 화면이 네 provider를
/// (보드 이름, 보이는 태스크, 날짜 필터, 명령 표면) 각각 watch했는데,
/// 그 넷이 전부 여기로 들어왔다.
///
/// 로딩·오류 상태를 **화면이 들고 있지 않다** — [Command]가 들고 있다.
/// 그래서 뷰에는 `_isLoading`도 `_error`도 없고, 실패 처리는 try/catch가
/// 아니라 `command.error`를 읽는 일이 된다.
///
/// **기간 스코프를 소유하지 않는다.** 달력과 공유하는 전역
/// [PeriodScopeViewModel] 하나가 그 단일 주인이다 — 한때 이 ViewModel이
/// 임의 범위(`DateRangeFilter`)를 직접 들고 있었는데, 그러면 달력이 같은
/// 개념을 또 들고 있는 상태(두 주인)가 되어 화면을 옮기면 기간 감각이
/// 끊겼다(`date_range_filter_bar.dart`의 주석이 기록한 바로 그 버그
/// 모양). 그래서 이 ViewModel은 전역 스코프를 **구독**만 하고, [scope]
/// 같은 getter는 전부 그 스코프로 위임한다.
class KanbanViewModel extends ChangeNotifier {
  KanbanViewModel({
    required TaskRepository taskRepository,
    required BoardRepository boardRepository,
    required VisibleTasksUseCase visibleTasksUseCase,
    required MilestoneTasksUseCase milestoneTasksUseCase,
    required PeriodScopeViewModel periodScopeViewModel,
    required String ownerId,
    required this.boardId,
    GroupViewModel? groupViewModel,
    String? groupId,
  })  : _taskRepository = taskRepository,
        _boardRepository = boardRepository,
        _visibleTasksUseCase = visibleTasksUseCase,
        _milestoneTasksUseCase = milestoneTasksUseCase,
        _periodScope = periodScopeViewModel,
        _ownerId = ownerId,
        _groupViewModel = groupViewModel,
        // "이 보드가 어느 그룹의 것인가"를 한 번 고정한다. 생성자에서
        // 즉시 구독을 시작해야 하므로(바로 아래 주석) 보드 문서를 비동기로
        // 읽어 `board.groupId`를 확인할 시간이 없다.
        //
        // **[groupId]를 명시적으로 받는 것이 우선이다.** 보드 목록이 그
        // 보드의 `groupId`를 알고 있으므로 라우트로 실어 보낸다
        // (`Routes.kanbanOf`). 전역 선택을 믿던 예전 방식은 **전체(All)
        // 스코프에서 깨진다** — 전체를 보는 동안에는 `selectedGroupId`가
        // null이라, 그룹 보드를 열어도 개인 쿼리가 나가 태스크가 하나도
        // 오지 않는다.
        //
        // 인자가 없을 때만 전역 선택으로 떨어진다 — 그룹을 하나만 보던
        // 기존 경로(와 그 전제를 쓰는 수십 개의 테스트)를 그대로 둔다.
        // 전제가 깨져도(딥링크 등) 규칙이 실제 쓰기·읽기를 거부하므로
        // 조용한 데이터 유출로 이어지지 않는다.
        //
        // **이 화면이 살아 있는 동안은 바뀌지 않는다고 본다** — 그룹을
        // 바꾸려면 보드 목록으로 돌아가야 하고, 그러면 `KanbanScreen.
        // didUpdateWidget`이 이 ViewModel을 통째로 버리고 새로 만든다.
        _groupId = groupId ?? groupViewModel?.selectedGroupId {
    load = Command0(_load);
    addTask = Command1(_addTask);
    updateTask = Command1(_updateTask);
    deleteTask = Command1(_deleteTask);
    restoreTask = Command1(_restoreTask);
    moveTask = Command1(_moveTask);
    createMilestones = Command1(_createMilestones);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    //
    // **두 경로를 nullable 인자 하나로 합치지 않는다** — `TaskRepository.
    // watchGroupTasks`가 별도 메서드인 이유(그 dartdoc)와 같다. 그룹
    // 쿼리는 `minRole` whereIn이 접근 조건이라(스파이크 참고) 역할 없이
    // 부르면 문서 수와 무관하게 거부된다 — [_groupRole]이 그 값을
    // 만든다.
    final groupId = _groupId;
    _subscription = groupId == null
        ? _taskRepository
            .watchByBoard(ownerId: _ownerId, boardId: boardId)
            .listen(_onTasks, onError: _onStreamError)
        : _taskRepository
            .watchGroupTasks(
              groupId: groupId,
              myRole: _groupRole,
              boardId: boardId,
            )
            .listen(_onTasks, onError: _onStreamError);

    // 그룹 선택·역할을 듣는다 — [isReadOnly]가 그 둘로 계산되므로, 보는
    // 동안 다른 관리자가 내 역할을 바꾸면(Task 13 Part 1의 바로 그
    // 시나리오) 이 화면도 다시 그려야 한다. nullable인 이유는
    // [AddBoardArgs]·`TaskDialog.boardOptions`와 같은 자리다 — 이 의존성을
    // 전혀 모르는 기존 호출부(개인 보드만 다루는 수십 개의 테스트)가
    // 아무것도 바꾸지 않고 그대로 컴파일되게 한다. null이면 그룹 개념이
    // 아예 없는 것으로 보고 [isReadOnly]가 항상 false다 — My(개인)의
    // 실제 동작과 같다. dispose에서 반드시 뗀다: 이 리스너는 화면보다
    // 오래 사는 앱 전역 ChangeNotifier에 달려 있어서, 떼지 않으면 떠난
    // 보드의 콜백이 다음 역할 변경 때도 불린다 — `_periodScope` 리스너와
    // 같은 이유다.
    _groupViewModel?.addListener(_onGroupChanged);

    // 전역 스코프를 듣는다 — 단위·기준일이 바뀔 때마다(달력에서 바꿨어도!)
    // 보이는 태스크를 다시 계산하라고 화면에 알려야 한다. dispose에서
    // 반드시 떼야 한다: 이 리스너는 화면보다 오래 사는 앱 전역
    // ChangeNotifier에 달려 있어서, 떼지 않으면 떠난 보드의 콜백이 다음
    // 스코프 변경 때 또 불린다(`_notify`의 `_disposed` 가드가 막아주는
    // 것은 notifyListeners 단정 위반뿐이다).
    _periodScope.addListener(_onScopeChanged);
  }

  /// [TaskDialog]가 새 태스크에 박아 넣을 보드 id. 뷰가 라우트 인자를 따로
  /// 들고 다니지 않게 여기서 공개한다.
  final String boardId;

  final TaskRepository _taskRepository;
  final BoardRepository _boardRepository;
  final VisibleTasksUseCase _visibleTasksUseCase;
  final MilestoneTasksUseCase _milestoneTasksUseCase;

  /// 단위·기준일의 단일 주인. 달력과 공유하므로 이 ViewModel은 복제하지
  /// 않고 구독만 한다 — [scope]는 이것으로 위임한다.
  final PeriodScopeViewModel _periodScope;

  /// 지금 보고 있는 그룹의 단일 진실. [isReadOnly]는 이것으로 위임한다 —
  /// null이면(이 생성자를 쓰는 기존 개인 보드 호출부, 또는 테스트) 그룹
  /// 개념 자체가 없으므로 항상 false다.
  final GroupViewModel? _groupViewModel;

  /// 이 보드가 속한 그룹. null이면 개인 보드다 — 생성자 초기화 목록의
  /// 주석 참고. 태스크 구독·생성·복원·마일스톤의 분기가 전부 이 하나의
  /// 값만 본다.
  final String? _groupId;

  /// 이 보드의 `minRole` — 보드 자신의 공개범위이지 내 역할이 아니다.
  /// [_load]가 그룹 보드의 첫 스냅샷에서 채운다. 그룹 태스크를
  /// 만들거나(`addGroupTask`) 되살릴 때(`restoreGroupTask`) **그대로
  /// 복사해 쓴다** — 태스크마다 다른 공개범위를 UI가 고르게 하지 않는다는
  /// 계획서 13.5의 계약이다. [_groupId]가 null이면 쓰이지 않는다.
  GroupRole? _boardMinRole;

  final String _ownerId;
  final Logger _log = Logger('KanbanViewModel');

  late final StreamSubscription<List<Task>> _subscription;

  /// 그룹 쿼리의 `myRole` whereIn 인자. [_groupId]가 null이 아닐 때만
  /// 쓰인다. `_groupViewModel.myRole`이 null이면(불변 조건 위반 —
  /// `selectedGroupId`가 있으면 `GroupViewModel.myRole`은 항상 그 그룹의
  /// 역할을 찾아낸다, 그 getter의 dartdoc 참고) viewer로 떨어뜨린다 —
  /// 더 낮은 권한 쪽으로 떨어지므로 과다 노출이 아니라 과소 노출이다.
  GroupRole get _groupRole => _roleInThisGroup ?? GroupRole.viewer;

  /// **이 보드가 속한 그룹에서의** 내 역할.
  ///
  /// `_groupViewModel.myRole`을 그대로 쓰지 않는 이유는 전체(All)
  /// 스코프다 — 전체에서는 전역 선택이 그룹이 아니라 `myRole`이 null이고,
  /// 그렇다고 그 null을 viewer로 떨어뜨리면 실제로는 admin인 사람이
  /// 읽기 전용 화면을 보게 된다. 그래서 [_groupId]로 `myGroups`에서 직접
  /// 찾는다 — `watchMyGroups`가 멤버 문서에서 이미 실어 보낸 값이라
  /// 추가 조회가 없다(`Group.role`의 dartdoc).
  ///
  /// 못 찾으면 null이다. 호출부가 각자 안전한 쪽으로 떨어뜨린다 —
  /// [_groupRole]은 viewer(과소 권한), [isReadOnly]는 true(읽기 전용).
  GroupRole? get _roleInThisGroup {
    final groupId = _groupId;
    final gv = _groupViewModel;
    if (groupId == null || gv == null) return null;
    for (final group in gv.myGroups) {
      if (group.id == groupId) return group.role;
    }
    // 목록에서 못 찾았을 때의 마지막 수단. 그룹 하나를 보고 있던 기존
    // 경로에서는 이 값이 곧 그 그룹의 역할이다.
    return gv.selectedGroupId == groupId ? gv.myRole : null;
  }

  /// 보드 전체를 다시 읽는다. 재시도 버튼도 이 명령을 그대로 쓴다 —
  /// 옛 `TaskActions.refresh()`가 하던 일(provider invalidate)이 ViewModel
  /// 에서는 "load를 다시 실행한다"와 같아져서 별도 명령이 필요 없다.
  late final Command0<void> load;
  late final Command1<void, Task> addTask;
  late final Command1<void, Task> updateTask;
  late final Command1<void, String> deleteTask;

  /// 삭제를 되돌린다. 태스크 전체를 받는다 — id만으로는 복원할 데이터를
  /// 만들 수 없다(지워진 뒤에는 어디서도 다시 읽을 수 없다).
  late final Command1<void, Task> restoreTask;
  late final Command1<void, MoveTaskArgs> moveTask;

  /// `D+N` 기념일 마일스톤을 만든다. 만들어진 것들은 평범한 태스크라
  /// 결과를 기다리지 않아도 [_taskRepository]의 스트림이 알아서 목록에
  /// 올린다 — [addTask]가 "만들어진 태스크는 버린다"고 적어 둔 것과 같다.
  late final Command1<void, MilestoneArgs> createMilestones;

  List<Task> _tasks = const [];
  String _boardName = '';
  bool _disposed = false;

  /// 보드의 모든 태스크. 필터를 거치지 않은 원본이다.
  List<Task> get tasks => List.unmodifiable(_tasks);

  /// 지금 보고 있는 기간 스코프. [PeriodScopeBar]가 그리는 데 쓴다.
  PeriodScope get scope => _periodScope.scope;

  /// 화면에 그릴 태스크. [tasks]를 필터로 투영한 것이다.
  ///
  /// 필드로 캐시하지 않는다 — 목록과 스코프 중 하나만 갱신되고 캐시가 남는
  /// 경로가 생기고, 그러면 필터 바의 개수와 본문이 어긋난다.
  ///
  /// 보드 필터에는 빈 값을 넘긴다. 칸반은 보드 하나 안이라 보드로 걸 것이
  /// 없고, 빈 [BoardFilter]는 "보드 없음"이 아니라 "전체 보드"다.
  ///
  /// [includeUndated]는 true다. 스코프는 임의 필터와 달리 **항상** 켜져
  /// 있으므로, 시작일·마감일이 둘 다 없는 태스크까지 걸러 버리면 backlog의
  /// 본체(날짜 없는 할 일)가 영영 사라진다 — [VisibleTasksUseCase]의
  /// dartdoc 참고.
  List<Task> get visibleTasks => _visibleTasksUseCase(
        tasks: _tasks,
        dateFilter: _periodScope.scope.toRange(),
        boardFilter: const BoardFilter(),
        includeUndated: true,
      );

  /// AppBar에 띄울 보드 이름. [load] 전에는 빈 문자열이다.
  String get boardName => _boardName;

  /// **드래그·추가·수정 수단을 가려야 하는가**(Task 13 — viewer 읽기
  /// 전용 UI). 규칙이 막는 조작을 UI가 먼저 가리지 않으면 거부당하는
  /// 조작이 버그처럼 보인다는 것이 이 Task 전체의 전제다.
  ///
  /// [_groupViewModel]이 null이면(개인 보드만 다루는 호출부) 항상
  /// false다 — My(개인)에는 역할 개념이 없다는 계약을 "null이면 안전한
  /// 기본값"으로 만든 것이다. 그 외에는 **지금 보고 있는 그룹에서 내
  /// 역할이 viewer인가**만 본다. editor·admin은 이 화면에서 달라질 것이
  /// 없다.
  ///
  /// `_groupViewModel.selectedGroupId`·`myRole`을 그대로 믿는다 — 이
  /// 화면은 그 그룹의 보드 목록을 거쳐 들어왔으므로 둘 다 "지금 이
  /// 보드가 속한 그룹"을 가리킨다는 전제다. `BoardListViewModel.
  /// canManageBoards`·`_boardOwnerId`가 이미 같은 전제로 움직이고
  /// 있고, 전제가 깨져도(예: 깊은 링크) 규칙이 실제 쓰기를 거부하므로
  /// 조용한 데이터 유출로 이어지지 않는다.
  bool get isReadOnly {
    final gv = _groupViewModel;
    if (gv == null) return false;
    // 개인 보드다 — 역할 개념이 없다. 전체(All) 스코프를 보는 중이어도
    // 이 보드 자신이 그룹 것이 아니면 여기서 끝난다.
    if (_groupId == null) return false;
    // 그룹 보드인데 역할을 모르면 **읽기 전용으로 닫는다.** 편집 UI를
    // 열어 두고 규칙이 거부하는 것보다, 잠깐 읽기 전용으로 보이다가
    // 역할이 도착해 풀리는 쪽이 낫다(`_roleInThisGroup`의 dartdoc).
    final role = _roleInThisGroup;
    return role == null || role == GroupRole.viewer;
  }

  /// 뷰 단위를 바꾼다. 전역 스코프의 [PeriodScopeViewModel.setUnit]으로
  /// 위임한다.
  ///
  /// [Command]가 아니다 — 비동기도 아니고(호출부 입장에서는 결과를 기다릴
  /// 필요가 없다) 실패할 수도 없다. 그런 동작까지 Command로 감싸면 뷰가
  /// 쓸모없는 running/error를 들여다보게 된다. [shift]·[goToToday]도 같은
  /// 이유다.
  void setUnit(PeriodUnit unit) => _periodScope.setUnit(unit);

  /// 앞뒤로 한 칸 움직인다. -1은 이전, 1은 다음이다.
  void shift(int direction) => _periodScope.shift(direction);

  /// 기준일을 오늘로 되돌린다.
  void goToToday() => _periodScope.goToToday();

  @override
  void dispose() {
    // 손으로 끊는다 — Riverpod의 autoDispose가 하던 일이다. 흘려두면 떠난
    // 보드의 snapshots() 리스너가 계속 돌고, 로그아웃 직후 그 리스너가
    // permission-denied로 터진다.
    _subscription.cancel();
    // 전역 스코프 리스너도 뗀다 — 이 ViewModel보다 오래 사는
    // ChangeNotifier에 매달아 둔 것이므로, 떼지 않으면 다음 스코프 변경이
    // 떠난 보드의 콜백을 또 부른다.
    _periodScope.removeListener(_onScopeChanged);
    // 그룹 선택·역할 리스너도 같은 이유로 뗀다 — 생성자의 주석 참고.
    _groupViewModel?.removeListener(_onGroupChanged);
    _disposed = true;

    // 명령들은 dispose하지 않는다. Undo SnackBar는 ScaffoldMessenger에
    // 달려 있어 라우트보다 오래 사는데, 그 버튼이 누르는 것이
    // [restoreTask]다 — dispose하면 그 실행이 Command 자신의
    // notifyListeners에서 단정 위반으로 터진다.
    super.dispose();
  }

  /// 전역 스코프가 바뀔 때마다(이 보드가 직접 바꿨든, 달력이 바꿨든)
  /// 호출된다. [visibleTasks]가 그 스코프로 다시 계산되도록 화면에
  /// 알린다.
  ///
  /// `_disposed` 가드를 넣지 않는다 — `_onTasks`의 가드와 이유가 다르다.
  /// 그쪽은 **스트림** 콜백이라 `cancel()` 이후에도 이미 비행 중이던
  /// 이벤트가 도착할 수 있다(비동기 경합). 여기는
  /// `ChangeNotifier.removeListener`로, 한 번 떼면 그 뒤의
  /// `notifyListeners()`는 동기적으로 이 콜백을 아예 건드리지 않는다 —
  /// `dispose()`가 그것을 떼는 한 이 메서드가 dispose 뒤에 불릴 경로 자체가
  /// 없다. 가드를 넣으면 오히려 `removeListener`를 빠뜨리는 회귀를
  /// 조용히 숨긴다.
  void _onScopeChanged() {
    _notify();
  }

  /// 그룹 선택이나 내 역할이 바뀔 때마다 호출된다. [isReadOnly]가 그
  /// 둘로 계산되므로, 다시 계산하라고 화면에 알리기만 하면 된다 — 값
  /// 자체를 캐시하지 않는다(위 [_onScopeChanged]와 같은 이유). 같은
  /// 그룹을 보는 동안 역할만 바뀌어도 이 콜백이 불린다는 것이
  /// `GroupViewModel.myRole`이 스트림에서 직접 유도되는(Task 13 Part 1)
  /// 핵심 효과다 — 그룹을 다시 선택할 필요가 없다.
  void _onGroupChanged() {
    _notify();
  }

  /// dispose 뒤에는 알리지 않는다.
  ///
  /// 진행 중인 비동기 콜백이 화면보다 오래 살 수 있다 — 로딩 중에 보드를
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
    _log.warning('task stream failed for board $boardId', error, stackTrace);
  }

  Future<Result<void>> _load() async {
    final groupId = _groupId;
    if (groupId == null) {
      final boards = await _boardRepository.loadAll(ownerId: _ownerId);
      switch (boards) {
        case Ok(:final value):
          // 이름 하나만 쓴다. Repository에 "이름만 읽기"를 새로 만들지 않는
          // 이유는 보드 목록 화면이 이미 같은 쿼리를 쓰고 있어서다.
          final matches = value.where((board) => board.id == boardId);
          _boardName = matches.isEmpty ? '' : matches.first.name;
        case Error(:final error):
          return Result.error(error);
      }

      final tasks = await _taskRepository.loadByBoard(
        ownerId: _ownerId,
        boardId: boardId,
      );
      switch (tasks) {
        case Ok(:final value):
          _tasks = value;
          _notify();
          return const Result.ok(null);
        case Error(:final error):
          return Result.error(error);
      }
    }

    // 그룹 보드: 1회성 전체 로드 API가 없다(`BoardRepository`의 머리말 —
    // 그룹 범위에는 watch만 있다. `BoardListViewModel._load`가 그룹을
    // 보는 동안 하는 일과 같은 이유). 보드 이름·[_boardMinRole]은 그
    // 스트림의 첫 스냅샷으로 얻고, 태스크 목록은 생성자에서 이미 연
    // `watchGroupTasks` 구독이 채운다 — 여기서 또 긁으면 같은 데이터를
    // 두 경로로 받는 꼴이 된다.
    try {
      final boards = await _boardRepository
          .watchGroupBoards(groupId: groupId, myRole: _groupRole)
          .first;
      final matches = boards.where((board) => board.id == boardId);
      if (matches.isNotEmpty) {
        final board = matches.first;
        _boardName = board.name;
        _boardMinRole = board.minRole;
        _notify();
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('failed to load group board $boardId', e, s);
      return Result.error(Unexpected(e, s));
    }
  }

  /// 만들어진 태스크는 버린다 — 목록은 스트림이 가져온다.
  ///
  /// **두 경로를 nullable 인자 하나로 합치지 않는다** — 생성자의
  /// 구독 분기와 같은 이유다. [_boardMinRole]이 아직 없으면([_load]가
  /// 안 끝났거나 보드를 못 찾았다) 아무 값이나 추측해 쓰지 않는다 —
  /// 추측이 틀리면 규칙이 보드와 비교해 거부하므로(안전하지만 혼란스러운
  /// 실패) 추측 자체를 하지 않고 바로 실패를 알린다.
  Future<Result<void>> _addTask(Task task) async {
    final groupId = _groupId;
    if (groupId == null) {
      final result = await _taskRepository.add(ownerId: _ownerId, task: task);
      return switch (result) {
        Ok() => const Result.ok(null),
        Error(:final error) => Result.error(error),
      };
    }

    final minRole = _boardMinRole;
    if (minRole == null) {
      return Result.error(
        Unexpected(
          StateError('보드의 minRole을 아직 모른다 — load가 끝나지 않았다'),
          StackTrace.current,
        ),
      );
    }

    final result = await _taskRepository.addGroupTask(
      groupId: groupId,
      minRole: minRole,
      task: task,
    );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  /// `update`는 개인·그룹에서 같은 메서드다 — [Task.toFirestore]가
  /// `ownerId`·`groupId`·`minRole`을 애초에 쓰지 않으므로, `.update()`의
  /// 병합 특성상 그룹 태스크의 세 필드는 건드려지지 않은 채 그대로
  /// 남는다. 규칙의 그룹 수정 검사(`request.resource.data.groupId ==
  /// resource.data.groupId` 등)도 병합된 결과를 보므로 자동으로 통과한다.
  Future<Result<void>> _updateTask(Task task) =>
      _taskRepository.update(task);

  /// `delete`도 같은 이유로 분기가 필요 없다 — 규칙이 `resource.data`
  /// (이미 저장된 문서)로 개인/그룹을 가르지, 클라이언트가 보내는 값으로
  /// 가르지 않는다.
  Future<Result<void>> _deleteTask(String taskId) =>
      _taskRepository.delete(taskId);

  /// Undo. [_addTask]와 같은 이유로 그룹 보드에서는 `restoreGroupTask`를
  /// 쓴다 — [restore]가 되살리는 문서에 `groupId`·`minRole`이 없으면
  /// 규칙의 `isGroupDoc` 검사를 통과하지 못해 개인 생성 규칙으로
  /// 떨어지고, 그 규칙은 `ownerId`가 `"group:<gid>"`인 문서를 거부한다.
  Future<Result<void>> _restoreTask(Task task) async {
    final groupId = _groupId;
    if (groupId == null) {
      return _taskRepository.restore(ownerId: _ownerId, task: task);
    }

    final minRole = _boardMinRole;
    if (minRole == null) {
      return Result.error(
        Unexpected(
          StateError('보드의 minRole을 아직 모른다 — load가 끝나지 않았다'),
          StackTrace.current,
        ),
      );
    }

    return _taskRepository.restoreGroupTask(
      groupId: groupId,
      minRole: minRole,
      task: task,
    );
  }

  /// 존재 확인을 여기서 하지 않는다 — 없는 id면 Repository가 실패를
  /// 돌려주고, 그게 `moveTask.error`로 그대로 남는다. 드래그 도중 다른
  /// 기기에서 지워진 태스크를 놓는 경우가 그렇다. [_updateTask]와 같은
  /// 이유로 그룹/개인 분기가 필요 없다 — `status`·`updatedAt`만 쓰므로
  /// 그룹 태스크의 `groupId`·`minRole`은 건드려지지 않는다.
  Future<Result<void>> _moveTask(MoveTaskArgs args) =>
      _taskRepository.move(taskId: args.taskId, status: args.status);

  /// `MilestoneTasksUseCase.call`/`callGroup`은 개별 생성 실패를 로그로만
  /// 남기고 예외를 던지지 않는다 — 그래서 여기도 항상 Ok를 돌려준다.
  /// 일부만 실패해도 나머지는 이미 만들어졌으니 "실패했다"고 보고할 것이
  /// 없다. [_addTask]와 같은 이유로 `callGroup`은 추측한 minRole을 쓰지
  /// 않는다.
  Future<Result<void>> _createMilestones(MilestoneArgs args) async {
    final groupId = _groupId;
    if (groupId == null) {
      await _milestoneTasksUseCase(
        ownerId: _ownerId,
        boardId: boardId,
        title: args.title,
        anchor: args.anchor,
        offsets: args.offsets,
      );
      return const Result.ok(null);
    }

    final minRole = _boardMinRole;
    if (minRole == null) {
      return Result.error(
        Unexpected(
          StateError('보드의 minRole을 아직 모른다 — load가 끝나지 않았다'),
          StackTrace.current,
        ),
      );
    }

    await _milestoneTasksUseCase.callGroup(
      groupId: groupId,
      minRole: minRole,
      boardId: boardId,
      title: args.title,
      anchor: args.anchor,
      offsets: args.offsets,
    );
    return const Result.ok(null);
  }
}
