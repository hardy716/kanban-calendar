// [TaskRepository]의 **계약**을 검증한다.
//
// 여기 있는 [InMemoryTaskRepository]는 테스트용 대역이지만, 이 파일은 그
// 대역이 계약을 지키는지를 본다. Firebase 구현이 같은 계약을 지키는지는
// task_repository_firebase_test.dart가 FakeFirebaseFirestore에 물려 따로
// 확인한다 — 둘 중 하나만으로는 부족하다. 대역만 보면 쿼리를 틀려도
// 초록이고, 구현만 보면 뒤이은 ViewModel 테스트가 기댈 대역이 검증되지
// 않는다.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/result.dart';

/// 메모리에 들고 있는 [TaskRepository]. ViewModel 테스트가 쓴다.
///
/// 공개인 이유가 전부다 — 이 레포에 abstract 선언이 0개였던 동안 가짜를
/// 끼울 이음새가 없어 ViewModel을 단위 테스트할 수 없었다.
class InMemoryTaskRepository implements TaskRepository {
  /// 소유자별 태스크. 테스트가 직접 심을 수 있게 열어 둔다.
  final Map<String, List<Task>> tasksByOwner = {};

  /// 모든 메서드가 이 값을 먼저 보고 실패를 돌려준다. 실패 경로를 타는
  /// ViewModel 테스트가 쓴다.
  Exception? failWith;

  int _nextId = 1;

  final StreamController<void> _changes =
      StreamController<void>.broadcast(sync: true);

  List<Task> _owned(String ownerId) =>
      tasksByOwner.putIfAbsent(ownerId, () => <Task>[]);

  /// 보드 목록이 최신순으로 읽는 것과 맞춘다.
  List<Task> _sorted(Iterable<Task> tasks) =>
      tasks.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  ({String ownerId, int index})? _locate(String taskId) {
    for (final entry in tasksByOwner.entries) {
      final index = entry.value.indexWhere((task) => task.id == taskId);
      if (index != -1) return (ownerId: entry.key, index: index);
    }
    return null;
  }

  @override
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  }) async* {
    List<Task> current() => _sorted(
          _owned(ownerId).where((task) => task.boardId == boardId),
        );

    yield current();
    yield* _changes.stream.map((_) => current());
  }

  @override
  Stream<List<Task>> watchAll({required String ownerId}) async* {
    yield _sorted(_owned(ownerId));
    yield* _changes.stream.map((_) => _sorted(_owned(ownerId)));
  }

  /// Task 모델에는 `groupId`·`minRole` 필드가 없다(전송 레이어 전용 —
  /// `task_api_model.dart` 참고) — 이 대역에도 없다. 그래서 `groupOwnerId`
  /// 태그를 `tasksByOwner`의 키로 써서 그룹을 가른다. [myRole]은 받기만
  /// 하고 거르는 데 쓰지 않는다 — 역할별 minRole 필터링은 실제 문서
  /// 필드로 거르는 FakeFirebaseFirestore 테스트
  /// (`task_repository_firebase_test.dart`)의 몫이다.
  @override
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  }) async* {
    final tag = groupOwnerId(groupId);
    List<Task> current() => _sorted(
          _owned(tag).where((task) => boardId == null || task.boardId == boardId),
        );

    yield current();
    yield* _changes.stream.map((_) => current());
  }

  @override
  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return Result.ok(
      _sorted(_owned(ownerId).where((task) => task.boardId == boardId)),
    );
  }

  @override
  Future<Result<List<Task>>> loadAll({required String ownerId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return Result.ok(_sorted(_owned(ownerId)));
  }

  @override
  Future<Result<Task>> add({
    required String ownerId,
    required Task task,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    // Firestore가 id를 발급하는 것과 같다 — 넘긴 id는 버린다.
    final created = task.copyWith(id: 'mem-${_nextId++}');
    _owned(ownerId).add(created);
    _changes.add(null);
    return Result.ok(created);
  }

  /// 호출된 (groupId, minRole, title)을 전부 적어 둔다 — `Task` 모델에는
  /// `minRole` 필드가 없어([minRoleUpdateCalls]와 같은 이유) 되돌아온
  /// 태스크만 봐서는 호출부가 어떤 minRole을 넘겼는지 알 수 없다.
  /// `KanbanViewModel` 테스트가 "보드에서 복사한 값으로 호출했는가"를
  /// 이 목록으로 확인한다.
  final List<({String groupId, GroupRole minRole, String title})>
      addGroupTaskCalls = [];

  @override
  Future<Result<Task>> addGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    addGroupTaskCalls
        .add((groupId: groupId, minRole: minRole, title: task.title));
    final created = task.copyWith(id: 'mem-${_nextId++}');
    _owned(groupOwnerId(groupId)).add(created);
    _changes.add(null);
    return Result.ok(created);
  }

  @override
  Future<Result<void>> update(Task task) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(task.id);
    if (at == null) return Result.error(Exception('no task ${task.id}'));

    tasksByOwner[at.ownerId]![at.index] = task;
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String taskId) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(taskId);
    if (at == null) return Result.error(Exception('no task $taskId'));

    tasksByOwner[at.ownerId]!.removeAt(at.index);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> restore({
    required String ownerId,
    required Task task,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    // 같은 id로 되살린다 — [add]와 다른 점이 이것뿐이다.
    _owned(ownerId).removeWhere((existing) => existing.id == task.id);
    _owned(ownerId).add(task);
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
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final tag = groupOwnerId(groupId);
    _owned(tag).removeWhere((existing) => existing.id == task.id);
    _owned(tag).add(task);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> move({
    required String taskId,
    required TaskStatus status,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(taskId);
    if (at == null) return Result.error(Exception('no task $taskId'));

    final tasks = tasksByOwner[at.ownerId]!;
    tasks[at.index] = tasks[at.index].copyWith(status: status);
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
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(taskId);
    if (at == null) return const Result.ok(false);

    final tasks = tasksByOwner[at.ownerId]!;
    final current = tasks[at.index].dueDate;
    if (current == null ||
        current.year != expectedDueDate.year ||
        current.month != expectedDueDate.month ||
        current.day != expectedDueDate.day) {
      return const Result.ok(false);
    }

    tasks[at.index] = tasks[at.index].copyWith(
      dueDate: nextDueDate,
      startDate: nextStartDate,
      status: TaskStatus.backlog,
      recurrence: clearRecurrence ? null : tasks[at.index].recurrence,
    );
    _changes.add(null);
    return const Result.ok(true);
  }

  @override
  Future<Result<int>> countByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return Result.ok(
      _owned(ownerId).where((task) => task.boardId == boardId).length,
    );
  }

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    _owned(ownerId).removeWhere((task) => task.boardId == boardId);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    tasksByOwner.remove(ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// `deleteByOwner`와 같은 모양 — `groupOwnerId(groupId)` 태그로 좁혔다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    tasksByOwner.remove(groupOwnerId(groupId));
    _changes.add(null);
    return const Result.ok(null);
  }

  /// 호출된 (groupId, boardId, minRole)을 전부 적어 둔다 — `Task` 모델에는
  /// `minRole` 필드가 없어(`watchGroupTasks`의 dartdoc 참고) 실제로 값을
  /// 바꿀 수는 없지만, `SetBoardVisibilityUseCase` 같은 호출부가 "이
  /// 메서드를 불렀는가"·"어떤 값으로 불렀는가"를 보는 테스트는 이 목록으로
  /// 충분하다.
  final List<({String groupId, String boardId, GroupRole minRole})>
      minRoleUpdateCalls = [];

  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    minRoleUpdateCalls
        .add((groupId: groupId, boardId: boardId, minRole: minRole));
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}

Task _task({
  String id = 't1',
  String title = 'Write tests',
  String boardId = 'b1',
  TaskStatus status = TaskStatus.backlog,
  DateTime? createdAt,
}) =>
    Task(
      id: id,
      title: title,
      boardId: boardId,
      status: status,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
    );

/// 성공만 꺼낸다. 실패면 테스트를 실패시킨다.
T _value<T>(Result<T> result) {
  switch (result) {
    case Ok(:final value):
      return value;
    case Error(:final error):
      fail('expected Ok but got Error($error)');
  }
}

void main() {
  late InMemoryTaskRepository repository;

  setUp(() => repository = InMemoryTaskRepository());
  tearDown(() => repository.dispose());

  test('add는 비어 있지 않은 id를 가진 태스크를 돌려준다', () async {
    final created = _value(
      await repository.add(ownerId: 'o1', task: _task(id: '')),
    );

    expect(created.id, isNotEmpty);
    expect(created.title, 'Write tests');

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(loaded.single.id, created.id);
  });

  test('add한 태스크는 다른 소유자에게 보이지 않는다', () async {
    await repository.add(ownerId: 'o1', task: _task());

    expect(_value(await repository.loadAll(ownerId: 'o2')), isEmpty);
  });

  test('move는 상태만 바꾸고 다른 필드는 그대로 둔다', () async {
    final created = _value(
      await repository.add(
        ownerId: 'o1',
        task: _task(title: 'Keep me', status: TaskStatus.backlog),
      ),
    );

    expect(
      await repository.move(taskId: created.id, status: TaskStatus.done),
      isA<Ok<void>>(),
    );

    final moved = _value(await repository.loadAll(ownerId: 'o1')).single;
    expect(moved.status, TaskStatus.done);
    // 상태 말고는 아무것도 달라지지 않았다.
    expect(moved, created.copyWith(status: TaskStatus.done));
  });

  test('없는 id로 move하면 실패한다', () async {
    expect(
      await repository.move(taskId: 'ghost', status: TaskStatus.done),
      isA<Error<void>>(),
    );
  });

  test('deleteByBoard는 그 보드의 태스크만 지운다', () async {
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1'));
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1'));
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b2'));

    expect(
      await repository.deleteByBoard(ownerId: 'o1', boardId: 'b1'),
      isA<Ok<void>>(),
    );

    final remaining = _value(await repository.loadAll(ownerId: 'o1'));
    expect(remaining.map((task) => task.boardId), ['b2']);
  });

  test('countByBoard는 그 보드의 태스크만 센다', () async {
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1'));
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1'));
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b2'));
    await repository.add(ownerId: 'o2', task: _task(boardId: 'b1'));

    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b1')), 2);
    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b2')), 1);
    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b3')), 0);
  });

  test('loadByBoard는 그 소유자의 그 보드만 돌려준다', () async {
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1', title: 'mine'));
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b2', title: 'other board'));
    await repository.add(ownerId: 'o2', task: _task(boardId: 'b1', title: 'other owner'));

    final loaded = _value(
      await repository.loadByBoard(ownerId: 'o1', boardId: 'b1'),
    );
    expect(loaded.map((task) => task.title), ['mine']);
  });

  test('delete한 태스크를 restore하면 같은 id로 돌아온다', () async {
    final created = _value(await repository.add(ownerId: 'o1', task: _task()));

    await repository.delete(created.id);
    expect(_value(await repository.loadAll(ownerId: 'o1')), isEmpty);

    await repository.restore(ownerId: 'o1', task: created);
    expect(_value(await repository.loadAll(ownerId: 'o1')).single, created);
  });

  // Plan 03 Task 7 필수 검증 3·4 — 그룹 쿼리는 개인 태스크를, 개인
  // 쿼리는 그룹 태스크를 섞지 않는다. 역할별 minRole 필터링(viewer가
  // editor 전용 태스크를 못 받는지)은 실제 문서 필드가 있는
  // task_repository_firebase_test.dart가 본다 — 이 대역은 `groupOwnerId`
  // 태그 하나로만 가르므로 그 구분을 표현할 수 없다.
  group('watchGroupTasks', () {
    test('그룹 쿼리 결과에 개인 태스크가 섞이지 않는다', () async {
      await repository.add(ownerId: 'o1', task: _task(title: 'personal'));
      await repository.add(
        ownerId: groupOwnerId('grp'),
        task: _task(title: 'group'),
      );

      final loaded = await repository
          .watchGroupTasks(groupId: 'grp', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((t) => t.title), ['group']);
    });

    test('개인 쿼리 결과에 그룹 태스크가 섞이지 않는다', () async {
      await repository.add(ownerId: 'o1', task: _task(title: 'personal'));
      await repository.add(
        ownerId: groupOwnerId('grp'),
        task: _task(title: 'group'),
      );

      final loaded = _value(await repository.loadAll(ownerId: 'o1'));

      expect(loaded.map((t) => t.title), ['personal']);
    });

    test('boardId를 주면 그 보드로 좁힌다', () async {
      await repository.add(
        ownerId: groupOwnerId('grp'),
        task: _task(boardId: 'b1', title: 'on b1'),
      );
      await repository.add(
        ownerId: groupOwnerId('grp'),
        task: _task(boardId: 'b2', title: 'on b2'),
      );

      final loaded = await repository
          .watchGroupTasks(
            groupId: 'grp',
            myRole: GroupRole.admin,
            boardId: 'b1',
          )
          .first;

      expect(loaded.map((t) => t.title), ['on b1']);
    });
  });

  // Task 13.5 — 그룹 태스크 생성·복원. `Task` 모델에 `groupId`·`minRole`
  // 필드가 없어 이 대역은 `groupOwnerId` 태그로만 그룹 소유를 표현한다 —
  // 그 세 필드가 실제로 Firestore 문서에 쓰이는지는
  // task_repository_firebase_test.dart가 본다.
  group('addGroupTask', () {
    test('그룹 쿼리로 읽힌다 — groupOwnerId 태그로 쓰인다', () async {
      await repository.addGroupTask(
        groupId: 'grp',
        minRole: GroupRole.editor,
        task: _task(title: 'group task'),
      );

      final loaded = await repository
          .watchGroupTasks(groupId: 'grp', myRole: GroupRole.admin)
          .first;
      expect(loaded.map((t) => t.title), ['group task']);

      // 개인 쿼리에는 섞이지 않는다.
      expect(_value(await repository.loadAll(ownerId: 'grp')), isEmpty);
    });

    test('Firestore가 id를 새로 발급한다 — 넘긴 id는 버린다', () async {
      final created = _value(
        await repository.addGroupTask(
          groupId: 'grp',
          minRole: GroupRole.viewer,
          task: _task(id: 'ignored'),
        ),
      );

      expect(created.id, isNot('ignored'));
    });
  });

  group('restoreGroupTask', () {
    test('삭제한 그룹 태스크를 같은 id로 되살린다', () async {
      final created = _value(
        await repository.addGroupTask(
          groupId: 'grp',
          minRole: GroupRole.editor,
          task: _task(title: 'restore me'),
        ),
      );

      await repository.delete(created.id);
      expect(
        await repository
            .watchGroupTasks(groupId: 'grp', myRole: GroupRole.admin)
            .first,
        isEmpty,
      );

      await repository.restoreGroupTask(
        groupId: 'grp',
        minRole: GroupRole.editor,
        task: created,
      );
      final restored = await repository
          .watchGroupTasks(groupId: 'grp', myRole: GroupRole.admin)
          .first;
      expect(restored.single, created);
    });
  });

  test('watchByBoard는 변경이 생기면 다시 흘린다', () async {
    final emissions = repository
        .watchByBoard(ownerId: 'o1', boardId: 'b1')
        .map((tasks) => tasks.length);

    final expectation = expectLater(emissions, emitsInOrder([0, 1]));
    // 리스너가 붙을 틈을 준다 — async* 스트림은 listen 이후에 첫 값을 낸다.
    await Future<void>.delayed(Duration.zero);
    await repository.add(ownerId: 'o1', task: _task(boardId: 'b1'));
    await expectation;
  });

  test('failWith가 걸리면 모든 호출이 Error를 돌려준다', () async {
    repository.failWith = Exception('offline');

    expect(await repository.loadAll(ownerId: 'o1'), isA<Error<List<Task>>>());
    expect(
      await repository.add(ownerId: 'o1', task: _task()),
      isA<Error<Task>>(),
    );
    expect(
      await repository.countByBoard(ownerId: 'o1', boardId: 'b1'),
      isA<Error<int>>(),
    );
  });
}
