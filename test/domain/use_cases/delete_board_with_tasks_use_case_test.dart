// [DeleteBoardWithTasksUseCase]의 **순서**를 못 박는다.
//
// 이 UseCase에서 진짜 위험한 것은 "지워지는지"가 아니라 "어느 것을 먼저
// 지우는지"다. 보드를 먼저 지우면 그 보드의 태스크는 어떤 화면에서도
// 닿을 수 없는 고아가 되고, 보드 id로 다시 찾을 길이 없어 영원히 남는다.
// 그래서 실패 경로(태스크 삭제 실패 → 보드 생존)를 성공 경로와 같은
// 무게로 검증한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _ownerId = 'o1';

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

void main() {
  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;
  late DeleteBoardWithTasksUseCase useCase;

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
    useCase = DeleteBoardWithTasksUseCase(
      boardRepository: boards,
      taskRepository: tasks,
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
}
