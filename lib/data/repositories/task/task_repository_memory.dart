import 'dart:async';

import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../services/local/local_data_service.dart';
import '../../services/model/board_api_model.dart';
import 'task_repository.dart';

/// 메모리에만 사는 [TaskRepository]. 데모 빌드가 쓴다.
///
/// [BoardRepositoryMemory]와 같은 이유로 존재한다 — 같은 계약의 다른 구현.
/// 영속하지 않으므로 새로고침하면 시드로 돌아간다.
class TaskRepositoryMemory implements TaskRepository {
  TaskRepositoryMemory({required LocalDataService localDataService})
      : _local = localDataService;

  final LocalDataService _local;

  /// 첫 접근에서 한 번만 읽는다. 생성자에서 못 읽는 이유는 asset 읽기가
  /// 비동기이고 provider의 `create`는 동기이기 때문이다.
  ///
  /// **플래그가 아니라 Future를 캐시한다.** `if (_seeded) return;` 뒤에
  /// `_seeded = true`를 세우고 await하면, 첫 호출이 asset을 기다리는 동안
  /// 들어온 두 번째 호출이 "이미 했다"를 보고 **빈 목록을 돌려준다.**
  /// 칸반을 보드 목록의 자식 라우트로 옮겨 두 화면이 동시에 읽게 되면서
  /// 실제로 터졌다 — 칸반 AppBar의 보드 이름이 사라졌다.
  /// Future를 캐시하면 두 번째 호출이 같은 작업을 **기다린다.**
  Future<void> _ensureSeeded() => _seeding ??= _seed();

  Future<void>? _seeding;

  Future<void> _seed() async {
    for (final task in await _local.getTasks()) {
      _tasks.add(task);
      _owners[task.id] = _local.ownerId;
    }
  }

  final List<Task> _tasks = [];
  final Map<String, String> _owners = {};
  int _nextId = 1;

  final StreamController<void> _changes =
      StreamController<void>.broadcast(sync: true);

  /// 보드 목록이 최신순으로 읽는 것과 맞춘다.
  List<Task> _sorted(Iterable<Task> tasks) =>
      tasks.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Iterable<Task> _owned(String ownerId) =>
      _tasks.where((task) => _owners[task.id] == ownerId);

  List<Task> _inBoard(String ownerId, String boardId) =>
      _sorted(_owned(ownerId).where((task) => task.boardId == boardId));

  int _indexOf(String taskId) =>
      _tasks.indexWhere((task) => task.id == taskId);

  @override
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  }) async* {
    await _ensureSeeded();
    yield _inBoard(ownerId, boardId);
    yield* _changes.stream.map((_) => _inBoard(ownerId, boardId));
  }

  @override
  Stream<List<Task>> watchAll({required String ownerId}) async* {
    await _ensureSeeded();
    yield _sorted(_owned(ownerId));
    yield* _changes.stream.map((_) => _sorted(_owned(ownerId)));
  }

  /// `BoardRepositoryMemory.watchGroupBoards`와 같은 수다: 그룹 쓰기 경로가
  /// 데모에 아직 없어(Task 10·12의 몫) `_owners`에는 `groupOwnerId(groupId)`
  /// 태그만 들어갈 수 있다. 그 태그로 기존 `_owned`·`_inBoard`를 그대로
  /// 재사용한다 — 개인 쿼리와 똑같이 "ownerId 동등"으로 가른다는 점에서
  /// 메커니즘이 일관적이다.
  ///
  /// [myRole]은 받기만 하고 거르는 데 쓰지 않는다 — 단일 사용자 데모에는
  /// 역할별로 숨길 범위가 없다.
  @override
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  }) async* {
    await _ensureSeeded();
    final tag = groupOwnerId(groupId);
    List<Task> filtered() =>
        boardId == null ? _sorted(_owned(tag)) : _inBoard(tag, boardId);

    yield filtered();
    yield* _changes.stream.map((_) => filtered());
  }

  @override
  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    await _ensureSeeded();
    return Result.ok(_inBoard(ownerId, boardId));
  }

  @override
  Future<Result<List<Task>>> loadAll({required String ownerId}) async {
    await _ensureSeeded();
    return Result.ok(_sorted(_owned(ownerId)));
  }

  @override
  Future<Result<Task>> add({
    required String ownerId,
    required Task task,
  }) async {
    await _ensureSeeded();
    final created = task.copyWith(
      id: 'mem-task-${_nextId++}',
      createdAt: DateTime.now(),
    );
    _tasks.add(created);
    _owners[created.id] = ownerId;
    _changes.add(null);
    return Result.ok(created);
  }

  /// 데모 빌드의 그룹 태스크 생성. `minRole`은 받기만 하고 쓰지 않는다 —
  /// `Task` 모델에 그 필드가 없다(`watchGroupTasks`의 dartdoc 참고). 그룹
  /// 소유 표시는 `_owners`의 `groupOwnerId(groupId)` 태그 하나로 충분하다
  /// — 개인 `add`와 메커니즘이 같다.
  @override
  Future<Result<Task>> addGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  }) async {
    await _ensureSeeded();
    final created = task.copyWith(
      id: 'mem-task-${_nextId++}',
      createdAt: DateTime.now(),
    );
    _tasks.add(created);
    _owners[created.id] = groupOwnerId(groupId);
    _changes.add(null);
    return Result.ok(created);
  }

  @override
  Future<Result<void>> update(Task task) async {
    await _ensureSeeded();
    final at = _indexOf(task.id);
    if (at == -1) return Result.error(Exception('no task ${task.id}'));

    _tasks[at] = task.copyWith(updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String taskId) async {
    await _ensureSeeded();
    final at = _indexOf(taskId);
    if (at == -1) return Result.error(Exception('no task $taskId'));

    _tasks.removeAt(at);
    _owners.remove(taskId);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> restore({
    required String ownerId,
    required Task task,
  }) async {
    await _ensureSeeded();
    // Undo가 쓴다. **같은 id로** 되살리는 것이 계약이다.
    _tasks.add(task);
    _owners[task.id] = ownerId;
    _changes.add(null);
    return const Result.ok(null);
  }

  /// [restore]와 [addGroupTask]가 갈리는 것과 같은 이유 — 그룹 보드에서
  /// 지운 태스크의 Undo도 `groupOwnerId(groupId)` 태그로 되살린다.
  @override
  Future<Result<void>> restoreGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  }) async {
    await _ensureSeeded();
    _tasks.add(task);
    _owners[task.id] = groupOwnerId(groupId);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> move({
    required String taskId,
    required TaskStatus status,
  }) async {
    await _ensureSeeded();
    final at = _indexOf(taskId);
    if (at == -1) return Result.error(Exception('no task $taskId'));

    _tasks[at] = _tasks[at].copyWith(status: status, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<bool>> advanceOccurrence({
    required String taskId,
    required DateTime expectedDueDate,
    required DateTime nextDueDate,
    required DateTime? nextStartDate,
    required bool clearRecurrence,
  }) async {
    await _ensureSeeded();
    // 메모리에는 경쟁이 없다. 같은 **의미**(기대한 날짜와 다르면 쓰지 않는다)
    // 만 지켜 호출부가 두 구현에서 같게 동작하도록 한다.
    final index = _indexOf(taskId);
    if (index < 0) return const Result.ok(false);

    final current = _tasks[index].dueDate;
    if (current == null || !isSameDate(current, expectedDueDate)) {
      return const Result.ok(false);
    }

    _tasks[index] = _tasks[index].copyWith(
      dueDate: dateOnly(nextDueDate),
      startDate: nextStartDate != null ? dateOnly(nextStartDate) : null,
      status: TaskStatus.backlog,
      recurrence: clearRecurrence ? null : _tasks[index].recurrence,
      updatedAt: DateTime.now(),
    );
    _changes.add(null);
    return const Result.ok(true);
  }

  @override
  Future<Result<int>> countByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    await _ensureSeeded();
    return Result.ok(_inBoard(ownerId, boardId).length);
  }

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    await _ensureSeeded();
    for (final task in _inBoard(ownerId, boardId)) {
      _owners.remove(task.id);
    }
    _tasks.removeWhere(
      (task) => task.boardId == boardId && !_owners.containsKey(task.id),
    );
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    await _ensureSeeded();
    final mine = _owned(ownerId).map((task) => task.id).toSet();
    _tasks.removeWhere((task) => mine.contains(task.id));
    _owners.removeWhere((id, owner) => owner == ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// 데모 빌드의 그룹 삭제 경로. `groupOwnerId(groupId)` 태그로 가른다 —
  /// [deleteByOwner]와 같은 메커니즘, 범위만 그룹으로 좁혔다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    await _ensureSeeded();
    final tag = groupOwnerId(groupId);
    final mine = _owned(tag).map((task) => task.id).toSet();
    _tasks.removeWhere((task) => mine.contains(task.id));
    _owners.removeWhere((id, owner) => owner == tag);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// 데모 빌드에는 아무것도 하지 않는다 — `Task` 모델에는 애초에
  /// `minRole` 필드가 없다(전송 레이어 전용, `watchGroupTasks`의 dartdoc
  /// 참고). 그룹 보드 공개범위를 바꾸는 화면(Task 12)은 이 메모리 구현
  /// 위에서 실제로 뭔가 숨기거나 드러낼 수 없는 단일 사용자 데모라,
  /// 호출은 받아 성공만 돌려준다. 실제 동작은 Firebase 구현이 맡는다.
  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async {
    await _ensureSeeded();
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}
