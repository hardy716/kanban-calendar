// [SetBoardVisibilityUseCase]의 **순서**를 못 박는다.
//
// `DeleteBoardWithTasksUseCase`와 같은 이유로 중요한 것은 "바뀌는지"가
// 아니라 "어느 것을 먼저 바꾸는지"다. 보드를 먼저 바꾸면 "보드는 admin
// 전용인데 태스크·히스토리는 여전히 전원 공개"인 상태가 저장된 채 남는다
// — 그래서 실패 경로(태스크·히스토리 갱신 실패 → 보드는 옛 값)를 성공
// 경로와 같은 무게로 검증한다. `DeleteBoardWithTasksUseCase`의 테스트가
// 삭제 실패를 유발해 순서를 증명한 것과 같은 방법이다 — 소스를 읽고
// 믿지 않는다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _gid = 'g1';
final _ownerId = groupOwnerId(_gid);

/// [TaskHistoryRepositoryMemory]에 위임하되, [failWith]가 걸리면
/// [updateMinRoleByBoard]만 실패를 돌려준다 — "히스토리를 태스크 다음,
/// 보드보다 먼저 바꾼다"는 순서를 증명하려면 히스토리 갱신 자체를
/// 실패시켜야 한다(`delete_board_with_tasks_use_case_test.dart`의
/// `_FailingHistoryRepository`와 같은 이유).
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
  }) =>
      _delegate.deleteByBoard(ownerId: ownerId, boardId: boardId);

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) =>
      _delegate.deleteByOwner(ownerId: ownerId);

  /// 이 테스트의 관심사(공개범위 변경 순서)와 무관하다 — 그대로 위임한다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) =>
      _delegate.deleteByGroup(groupId: groupId);

  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return _delegate.updateMinRoleByBoard(
      groupId: groupId,
      boardId: boardId,
      minRole: minRole,
    );
  }
}

Board _groupBoard(String id, {GroupRole minRole = GroupRole.viewer}) => Board(
      id: id,
      name: 'board $id',
      ownerId: _ownerId,
      createdAt: DateTime(2026, 10, 1),
      groupId: _gid,
      minRole: minRole,
    );

void main() {
  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;
  late _FailingHistoryRepository history;
  late SetBoardVisibilityUseCase useCase;

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
    history = _FailingHistoryRepository(TaskHistoryRepositoryMemory());
    useCase = SetBoardVisibilityUseCase(
      boardRepository: boards,
      taskRepository: tasks,
      historyRepository: history,
    );

    boards.boardsByOwner[_ownerId] = [
      _groupBoard('b1', minRole: GroupRole.viewer),
      _groupBoard('b2', minRole: GroupRole.viewer),
    ];
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
  });

  test('태스크·히스토리를 거쳐 보드의 minRole을 바꾼다', () async {
    final result = await useCase(
      groupId: _gid,
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final updated = boards.boardsByOwner[_ownerId]!
        .firstWhere((b) => b.id == 'b1');
    expect(updated.minRole, GroupRole.admin);

    expect(tasks.minRoleUpdateCalls, [
      (groupId: _gid, boardId: 'b1', minRole: GroupRole.admin),
    ]);
  });

  test('다른 보드는 건드리지 않는다', () async {
    await useCase(groupId: _gid, boardId: 'b1', minRole: GroupRole.admin);

    final other =
        boards.boardsByOwner[_ownerId]!.firstWhere((b) => b.id == 'b2');
    expect(other.minRole, GroupRole.viewer, reason: 'b2는 건드리면 안 된다');
    expect(
      tasks.minRoleUpdateCalls.where((c) => c.boardId == 'b2'),
      isEmpty,
    );
  });

  test('다른 그룹은 건드리지 않는다', () async {
    const otherGid = 'g2';
    final otherOwnerId = groupOwnerId(otherGid);
    boards.boardsByOwner[otherOwnerId] = [
      Board(
        id: 'ob1',
        name: 'other group board',
        ownerId: otherOwnerId,
        createdAt: DateTime(2026, 10, 1),
        groupId: otherGid,
        minRole: GroupRole.viewer,
      ),
    ];

    await useCase(groupId: _gid, boardId: 'b1', minRole: GroupRole.admin);

    final otherBoard =
        boards.boardsByOwner[otherOwnerId]!.single;
    expect(otherBoard.minRole, GroupRole.viewer);
    expect(
      tasks.minRoleUpdateCalls.where((c) => c.groupId == otherGid),
      isEmpty,
    );
  });

  // 순서의 핵심 — 태스크 갱신이 실패하면 보드는 **옛 값 그대로**다.
  // 순서를 뒤집으면(보드 먼저) 이 테스트가 깨진다: 보드는 이미 admin
  // 전용인데 태스크는 여전히 전원 공개인 상태가 저장된 채 남는다.
  test('태스크 갱신이 실패하면 보드는 옛 값 그대로다', () async {
    final failure = Exception('task minRole update failed');
    tasks.failWith = failure;

    final result = await useCase(
      groupId: _gid,
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, same(failure));

    final board =
        boards.boardsByOwner[_ownerId]!.firstWhere((b) => b.id == 'b1');
    expect(
      board.minRole,
      GroupRole.viewer,
      reason: '태스크를 못 바꿨으면 보드도 옛 값 그대로여야 한다 — '
          '안 그러면 "보드는 admin 전용인데 태스크는 여전히 공개"인 '
          '권한 누수가 저장된다',
    );
  });

  // 히스토리가 실패해도 같은 방향 — 보드는 바뀌지 않는다. 이 테스트는
  // 태스크 갱신이 **성공한 뒤** 히스토리가 실패하는 경로를 본다(순서가
  // 태스크→히스토리→보드이므로, 이 실패가 보드까지 번지지 않는지가
  // 관심사다).
  test('히스토리 갱신이 실패하면 태스크는 이미 바뀌었어도 보드는 옛 값 그대로다',
      () async {
    final failure = Exception('history minRole update failed');
    history.failWith = failure;

    final result = await useCase(
      groupId: _gid,
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, same(failure));

    // 태스크는 이미 바뀐 상태로 남는다 — 되돌리지 않는다. 이 불일치는
    // 안전한 방향이다(태스크가 이미 더 좁혀졌다).
    expect(tasks.minRoleUpdateCalls, [
      (groupId: _gid, boardId: 'b1', minRole: GroupRole.admin),
    ]);

    final board =
        boards.boardsByOwner[_ownerId]!.firstWhere((b) => b.id == 'b1');
    expect(board.minRole, GroupRole.viewer);
  });

  test('보드 갱신이 실패하면 그 실패를 그대로 돌려준다', () async {
    final failure = Exception('board update failed');
    boards.failWith = failure;

    final result = await useCase(
      groupId: _gid,
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, same(failure));
    // 태스크·히스토리 갱신은 이미 끝난 상태다 — UseCase가 그 결과를
    // 되돌리지 않는다(되돌릴 방법도 없다. 보드 실패만 보고한다).
    expect(tasks.minRoleUpdateCalls, isNotEmpty);
  });
}
