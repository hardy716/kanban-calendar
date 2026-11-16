import 'dart:async';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../utils/result.dart';
import 'task_repository.dart';

/// 메모리에만 사는 [TaskRepository]. 데모 빌드가 쓴다.
///
/// [BoardRepositoryMemory]와 같은 이유로 존재한다 — 같은 계약의 다른 구현.
/// 영속하지 않으므로 새로고침하면 시드로 돌아간다.
class TaskRepositoryMemory implements TaskRepository {
  /// [seedOwnerId]는 시드 태스크의 소유자다. [Task] 자체는 ownerId를 들고
  /// 있지 않다 — Firestore 문서에는 있지만 도메인 모델에는 없고, 소유자
  /// 필터는 호출부가 인자로 넘긴다. 그래서 id → 소유자를 따로 들고 있는다.
  TaskRepositoryMemory({
    List<Task> seed = const [],
    required String seedOwnerId,
  })  : _tasks = [...seed],
        _owners = {for (final task in seed) task.id: seedOwnerId};

  final List<Task> _tasks;
  final Map<String, String> _owners;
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
    yield _inBoard(ownerId, boardId);
    yield* _changes.stream.map((_) => _inBoard(ownerId, boardId));
  }

  @override
  Stream<List<Task>> watchAll({required String ownerId}) async* {
    yield _sorted(_owned(ownerId));
    yield* _changes.stream.map((_) => _sorted(_owned(ownerId)));
  }

  @override
  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  }) async =>
      Result.ok(_inBoard(ownerId, boardId));

  @override
  Future<Result<List<Task>>> loadAll({required String ownerId}) async =>
      Result.ok(_sorted(_owned(ownerId)));

  @override
  Future<Result<Task>> add({
    required String ownerId,
    required Task task,
  }) async {
    final created = task.copyWith(
      id: 'mem-task-${_nextId++}',
      createdAt: DateTime.now(),
    );
    _tasks.add(created);
    _owners[created.id] = ownerId;
    _changes.add(null);
    return Result.ok(created);
  }

  @override
  Future<Result<void>> update(Task task) async {
    final at = _indexOf(task.id);
    if (at == -1) return Result.error(Exception('no task ${task.id}'));

    _tasks[at] = task.copyWith(updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String taskId) async {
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
    // Undo가 쓴다. **같은 id로** 되살리는 것이 계약이다.
    _tasks.add(task);
    _owners[task.id] = ownerId;
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> move({
    required String taskId,
    required TaskStatus status,
  }) async {
    final at = _indexOf(taskId);
    if (at == -1) return Result.error(Exception('no task $taskId'));

    _tasks[at] = _tasks[at].copyWith(status: status, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<int>> countByBoard({
    required String ownerId,
    required String boardId,
  }) async =>
      Result.ok(_inBoard(ownerId, boardId).length);

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async {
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
    final mine = _owned(ownerId).map((task) => task.id).toSet();
    _tasks.removeWhere((task) => mine.contains(task.id));
    _owners.removeWhere((id, owner) => owner == ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}
