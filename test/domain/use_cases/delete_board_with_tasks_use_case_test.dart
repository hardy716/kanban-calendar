// [DeleteBoardWithTasksUseCase]의 **순서**를 못 박는다.
//
// 이 UseCase에서 진짜 위험한 것은 "지워지는지"가 아니라 "어느 것을 먼저
// 지우는지"다. 보드를 먼저 지우면 그 보드의 태스크는 어떤 화면에서도
// 닿을 수 없는 고아가 되고, 보드 id로 다시 찾을 길이 없어 영원히 남는다.
// 그래서 실패 경로(태스크 삭제 실패 → 보드 생존)를 성공 경로와 같은
// 무게로 검증한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _ownerId = 'o1';

/// Ok면 값을, Error면 테스트를 실패시킨다.
///
/// `(result as Ok<T>).value`로 캐스트하면 Error일 때 CastError가 나서
/// "무엇이 잘못됐는지"가 아니라 "캐스트가 실패했다"만 보인다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

/// [TaskHistoryRepositoryMemory]에 위임하되, [failWith]가 걸리면
/// [deleteByBoard]만 실패를 돌려준다.
///
/// "히스토리를 먼저 지운다"는 순서를 **증명**하려면(소스를 읽고 믿는 게
/// 아니라) 히스토리 삭제 자체를 실패시켜야 한다. 다른 메서드는 그대로
/// 위임해야 테스트가 `loadRange`로 남은 상태를 확인할 수 있다.
class _FailingHistoryRepository implements TaskHistoryRepository {
  _FailingHistoryRepository(this._delegate);

  final TaskHistoryRepositoryMemory _delegate;
  Exception? failWith;

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      _delegate.watchRange(ownerId: ownerId, from: from, to: to);

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      _delegate.loadRange(ownerId: ownerId, from: from, to: to);

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) =>
      _delegate.record(ownerId: ownerId, history: history);

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return _delegate.deleteByBoard(ownerId: ownerId, boardId: boardId);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) =>
      _delegate.deleteByOwner(ownerId: ownerId);

  /// 이 테스트의 관심사(삭제 순서)와 무관하다 — 그대로 위임한다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) =>
      _delegate.deleteByGroup(groupId: groupId);

  /// 이 테스트의 관심사(삭제 순서)와 무관하다 — 그대로 위임한다.
  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) =>
      _delegate.watchGroupHistory(
        groupId: groupId,
        myRole: myRole,
        from: from,
        to: to,
      );

  /// 이 테스트의 관심사(삭제 순서)와 무관하다 — 그대로 위임한다.
  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) =>
      _delegate.updateMinRoleByBoard(
        groupId: groupId,
        boardId: boardId,
        minRole: minRole,
      );
}

Board _board(String id) => Board(
      id: id,
      name: 'board $id',
      ownerId: _ownerId,
      createdAt: DateTime(2026, 10, 1),
    );

Task _task({required String id, required String boardId}) => Task(
      id: id,
      title: 'task $id',
      status: TaskStatus.backlog,
      boardId: boardId,
      createdAt: DateTime(2026, 10, 1),
    );

TaskHistory _history({
  required String seriesId,
  required String boardId,
  required DateTime date,
  bool done = false,
}) =>
    TaskHistory(
      id: '${seriesId}_x',
      seriesId: seriesId,
      boardId: boardId,
      title: 't',
      occurrenceDate: date,
      done: done,
    );

void main() {
  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;
  late TaskHistoryRepositoryMemory history;
  late DeleteBoardWithTasksUseCase useCase;

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
    history = TaskHistoryRepositoryMemory();
    useCase = DeleteBoardWithTasksUseCase(
      boardRepository: boards,
      taskRepository: tasks,
      historyRepository: history,
    );

    boards.boardsByOwner[_ownerId] = [_board('b1'), _board('b2')];
    tasks.tasksByOwner[_ownerId] = [
      _task(id: 't1', boardId: 'b1'),
      _task(id: 't2', boardId: 'b1'),
      _task(id: 't3', boardId: 'b2'),
    ];
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
  });

  test('보드와 그 보드의 태스크를 함께 지운다', () async {
    final result = await useCase(ownerId: _ownerId, boardId: 'b1');

    expect(result, isA<Ok<void>>());
    expect(
      boards.boardsByOwner[_ownerId]!.map((b) => b.id),
      ['b2'],
    );
    expect(
      tasks.tasksByOwner[_ownerId]!.map((t) => t.id),
      ['t3'],
    );
  });

  test('다른 보드의 태스크는 건드리지 않는다', () async {
    await useCase(ownerId: _ownerId, boardId: 'b1');

    expect(
      tasks.tasksByOwner[_ownerId]!.where((t) => t.boardId == 'b2'),
      hasLength(1),
    );
  });

  test('태스크 삭제가 실패하면 보드를 남긴다', () async {
    // 순서를 뒤집으면(보드 먼저) 이 테스트가 깨진다 — 보드는 사라지고
    // 태스크 둘은 어디서도 닿을 수 없는 고아로 남는다.
    final failure = Exception('task deletion failed');
    tasks.failWith = failure;

    final result = await useCase(ownerId: _ownerId, boardId: 'b1');

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, same(failure));
    expect(
      boards.boardsByOwner[_ownerId]!.map((b) => b.id),
      ['b1', 'b2'],
      reason: '태스크를 못 지웠으면 보드도 남아 있어야 한다',
    );
    expect(tasks.tasksByOwner[_ownerId], hasLength(3));
  });

  test('보드 삭제가 실패하면 그 실패를 그대로 돌려준다', () async {
    // 태스크는 이미 지워진 상태가 된다 — 되돌리지 않는다. 이 방향의
    // 불일치는 "빈 보드가 남는다"로, 고아 태스크와 달리 사용자가 보고
    // 다시 지울 수 있다.
    final failure = Exception('board deletion failed');
    boards.failWith = failure;

    final result = await useCase(ownerId: _ownerId, boardId: 'b1');

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, same(failure));
    expect(
      tasks.tasksByOwner[_ownerId]!.map((t) => t.id),
      ['t3'],
    );
  });

  group('히스토리', () {
    test('보드를 지우면 그 보드의 히스토리도 지운다', () async {
      // 스펙 §5.2 — 보드 삭제는 "이 프로젝트를 통째로 치운다"는 의사표시다.
      // 태스크(시리즈) 삭제는 다르다: 과거에 한 일을 부정하는 게 아니므로
      // 히스토리를 남긴다 — 아래 '태스크 하나만 지워도' 테스트가 그 쪽을
      // 고정한다.
      await history.record(
        ownerId: _ownerId,
        history: _history(
          seriesId: 's1',
          boardId: 'b1',
          date: DateTime(2026, 12, 7),
          done: true,
        ),
      );

      final result = await useCase(ownerId: _ownerId, boardId: 'b1');

      expect(result, isA<Ok<void>>());
      final remaining = _ok(await history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remaining, isEmpty);
    });

    test('다른 보드의 히스토리는 건드리지 않는다', () async {
      // `deleteByBoard`는 ownerId와 boardId를 둘 다 받는다 — boardId만
      // 보고 ownerId를 무시하는 버그는 단일 소유자 테스트로는 드러나지
      // 않으므로, 이 테스트는 같은 소유자 안에서 다른 보드를 확인한다.
      await history.record(
        ownerId: _ownerId,
        history: _history(seriesId: 's1', boardId: 'b1', date: DateTime(2026, 12, 7)),
      );
      await history.record(
        ownerId: _ownerId,
        history: _history(seriesId: 's2', boardId: 'b2', date: DateTime(2026, 12, 8)),
      );

      await useCase(ownerId: _ownerId, boardId: 'b1');

      final remaining = _ok(await history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remaining, hasLength(1));
      expect(remaining.single.boardId, 'b2');
    });

    test('다른 소유자의 같은 보드 id 히스토리는 건드리지 않는다', () async {
      // `deleteByBoard`는 owner+board 둘 다로 필터한다. ownerId를 무시하는
      // 버그는 "다른 보드" 테스트만으로는 보이지 않는다 — boardId가 같은
      // 'b1'이라도 소유자가 다르면 전혀 다른 문서다.
      const otherOwnerId = 'o2';
      await history.record(
        ownerId: _ownerId,
        history: _history(seriesId: 's1', boardId: 'b1', date: DateTime(2026, 12, 7)),
      );
      await history.record(
        ownerId: otherOwnerId,
        history: _history(seriesId: 's9', boardId: 'b1', date: DateTime(2026, 12, 9)),
      );

      await useCase(ownerId: _ownerId, boardId: 'b1');

      final ownerRemaining = _ok(await history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(ownerRemaining, isEmpty);

      final otherOwnerRemaining = _ok(await history.loadRange(
        ownerId: otherOwnerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(otherOwnerRemaining, hasLength(1));
    });

    test('히스토리 삭제가 실패하면 보드와 태스크를 그대로 남긴다', () async {
      // 소스를 읽고 "히스토리가 먼저다"라고 믿는 게 아니라, 히스토리
      // 삭제 자체를 실패시켜서 보드·태스크가 **정말로** 아직 있는지
      // 확인한다. 순서가 뒤집혀 있으면(보드/태스크 먼저) 이 지점에서
      // 이미 지워져 있을 것이다.
      final failingHistory = _FailingHistoryRepository(history)
        ..failWith = Exception('history deletion failed');
      final useCaseWithFailingHistory = DeleteBoardWithTasksUseCase(
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: failingHistory,
      );

      final result =
          await useCaseWithFailingHistory(ownerId: _ownerId, boardId: 'b1');

      expect(result, isA<Error<void>>());
      expect(
        boards.boardsByOwner[_ownerId]!.map((b) => b.id),
        ['b1', 'b2'],
        reason: '히스토리를 못 지웠으면 보드도 아직 있어야 한다',
      );
      expect(
        tasks.tasksByOwner[_ownerId]!.map((t) => t.id),
        ['t1', 't2', 't3'],
        reason: '히스토리를 못 지웠으면 태스크도 아직 있어야 한다',
      );
    });

    test('태스크 하나만 지워도(시리즈) 히스토리는 남는다', () async {
      // 이 UseCase가 아니라 TaskRepository.delete — 칸반 화면에서 카드
      // 하나를 지우는 실제 경로(KanbanViewModel._deleteTask)와 같다. 그
      // 경로는 TaskHistoryRepository를 아예 모른다: "앞으로 이 반복을
      // 안 한다"는 뜻이지 과거에 한 일을 부정하는 게 아니기 때문이다.
      // 보드 삭제의 '지운다'와 다른, 바로 그 불일치를 고정하는 테스트다.
      await history.record(
        ownerId: _ownerId,
        history: _history(seriesId: 't1', boardId: 'b1', date: DateTime(2026, 12, 7)),
      );

      final deleted = await tasks.delete('t1');
      expect(deleted, isA<Ok<void>>());

      final remaining = _ok(await history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remaining, hasLength(1));
    });
  });
}
