import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/filter/board_filter.dart';
import '../../../domain/models/filter/date_range_filter.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../domain/use_cases/task/milestone_tasks_use_case.dart';
import '../../../domain/use_cases/task/visible_tasks_use_case.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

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
class KanbanViewModel extends ChangeNotifier {
  KanbanViewModel({
    required TaskRepository taskRepository,
    required BoardRepository boardRepository,
    required VisibleTasksUseCase visibleTasksUseCase,
    required MilestoneTasksUseCase milestoneTasksUseCase,
    required String ownerId,
    required this.boardId,
  })  : _taskRepository = taskRepository,
        _boardRepository = boardRepository,
        _visibleTasksUseCase = visibleTasksUseCase,
        _milestoneTasksUseCase = milestoneTasksUseCase,
        _ownerId = ownerId {
    load = Command0(_load);
    addTask = Command1(_addTask);
    updateTask = Command1(_updateTask);
    deleteTask = Command1(_deleteTask);
    restoreTask = Command1(_restoreTask);
    moveTask = Command1(_moveTask);
    createMilestones = Command1(_createMilestones);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    _subscription = _taskRepository
        .watchByBoard(ownerId: _ownerId, boardId: boardId)
        .listen(_onTasks, onError: _onStreamError);
  }

  /// [TaskDialog]가 새 태스크에 박아 넣을 보드 id. 뷰가 라우트 인자를 따로
  /// 들고 다니지 않게 여기서 공개한다.
  final String boardId;

  final TaskRepository _taskRepository;
  final BoardRepository _boardRepository;
  final VisibleTasksUseCase _visibleTasksUseCase;
  final MilestoneTasksUseCase _milestoneTasksUseCase;
  final String _ownerId;
  final Logger _log = Logger('KanbanViewModel');

  late final StreamSubscription<List<Task>> _subscription;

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
  DateRangeFilter _dateFilter = const DateRangeFilter();
  String _boardName = '';
  bool _disposed = false;

  /// 보드의 모든 태스크. 필터를 거치지 않은 원본이다.
  List<Task> get tasks => List.unmodifiable(_tasks);

  /// 지금 걸린 날짜 범위 필터.
  DateRangeFilter get dateFilter => _dateFilter;

  /// 화면에 그릴 태스크. [tasks]를 필터로 투영한 것이다.
  ///
  /// 필드로 캐시하지 않는다 — 목록과 필터 중 하나만 갱신되고 캐시가 남는
  /// 경로가 생기고, 그러면 필터 바의 개수와 본문이 어긋난다.
  ///
  /// 보드 필터에는 빈 값을 넘긴다. 칸반은 보드 하나 안이라 보드로 걸 것이
  /// 없고, 빈 [BoardFilter]는 "보드 없음"이 아니라 "전체 보드"다.
  List<Task> get visibleTasks => _visibleTasksUseCase(
        tasks: _tasks,
        dateFilter: _dateFilter,
        boardFilter: const BoardFilter(),
      );

  /// AppBar에 띄울 보드 이름. [load] 전에는 빈 문자열이다.
  String get boardName => _boardName;

  /// 날짜 범위를 바꾼다.
  ///
  /// [Command]가 아니다 — 비동기도 아니고 실패할 수도 없다. 그런 동작까지
  /// Command로 감싸면 뷰가 쓸모없는 running/error를 들여다보게 된다.
  void setDateRange(DateRangeFilter filter) {
    _dateFilter = filter;
    _notify();
  }

  @override
  void dispose() {
    // 손으로 끊는다 — Riverpod의 autoDispose가 하던 일이다. 흘려두면 떠난
    // 보드의 snapshots() 리스너가 계속 돌고, 로그아웃 직후 그 리스너가
    // permission-denied로 터진다.
    _subscription.cancel();
    _disposed = true;

    // 명령들은 dispose하지 않는다. Undo SnackBar는 ScaffoldMessenger에
    // 달려 있어 라우트보다 오래 사는데, 그 버튼이 누르는 것이
    // [restoreTask]다 — dispose하면 그 실행이 Command 자신의
    // notifyListeners에서 단정 위반으로 터진다.
    super.dispose();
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

  /// 만들어진 태스크는 버린다 — 목록은 스트림이 가져온다.
  Future<Result<void>> _addTask(Task task) async {
    final result = await _taskRepository.add(ownerId: _ownerId, task: task);
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _updateTask(Task task) =>
      _taskRepository.update(task);

  Future<Result<void>> _deleteTask(String taskId) =>
      _taskRepository.delete(taskId);

  Future<Result<void>> _restoreTask(Task task) =>
      _taskRepository.restore(ownerId: _ownerId, task: task);

  /// 존재 확인을 여기서 하지 않는다 — 없는 id면 Repository가 실패를
  /// 돌려주고, 그게 `moveTask.error`로 그대로 남는다. 드래그 도중 다른
  /// 기기에서 지워진 태스크를 놓는 경우가 그렇다.
  Future<Result<void>> _moveTask(MoveTaskArgs args) =>
      _taskRepository.move(taskId: args.taskId, status: args.status);

  /// `MilestoneTasksUseCase.call`은 개별 생성 실패를 로그로만 남기고
  /// 예외를 던지지 않는다 — 그래서 여기도 항상 Ok를 돌려준다. 일부만
  /// 실패해도 나머지는 이미 만들어졌으니 "실패했다"고 보고할 것이 없다.
  Future<Result<void>> _createMilestones(MilestoneArgs args) async {
    await _milestoneTasksUseCase(
      ownerId: _ownerId,
      boardId: boardId,
      title: args.title,
      anchor: args.anchor,
      offsets: args.offsets,
    );
    return const Result.ok(null);
  }
}
