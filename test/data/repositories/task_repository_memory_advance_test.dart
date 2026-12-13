// [TaskRepositoryMemory.advanceOccurrence]가 Firebase 구현과 **같은 의미**로
// 동작하는지 본다 — 메모리에는 경쟁이 없지만, 호출부(전진 엔진)가 두 구현
// 어디에 붙어도 똑같이 동작해야 한다. 특히 "기대한 dueDate와 다르면
// 아무것도 쓰지 않는다"는 안전장치가 흉내만 내는 것이 아니라 실제로
// 지켜지는지 확인한다.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/result.dart';

const _owner = 'u1';

/// 번들을 건드리지 않는 빈 시드.
LocalDataService _emptySeed() => LocalDataService(
      ownerId: _owner,
      loadAsset: (key) async => jsonEncode(const <Map<String, dynamic>>[]),
    );

T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

void main() {
  late TaskRepositoryMemory repo;

  setUp(() => repo = TaskRepositoryMemory(localDataService: _emptySeed()));
  tearDown(() => repo.dispose());

  Future<Task> seed({
    required DateTime dueDate,
    required TaskStatus status,
  }) async {
    final created = _ok(await repo.add(
      ownerId: _owner,
      task: Task(
        id: 'ignored',
        title: '쓰레기 버리기',
        status: TaskStatus.backlog,
        boardId: 'b1',
        createdAt: DateTime(2026, 1, 1),
      ),
    ));
    await repo.update(created.copyWith(dueDate: dueDate, status: status));
    return created;
  }

  test('기대한 dueDate와 일치하면 전진한다', () async {
    final task = await seed(dueDate: DateTime(2026, 12, 14), status: TaskStatus.inProgress);

    final result = await repo.advanceOccurrence(
      taskId: task.id,
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isTrue);
    final after = _ok(await repo.loadAll(ownerId: _owner)).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.status, TaskStatus.backlog);
  });

  test('dueDate가 이미 바뀌었으면 전진하지 않는다 — Firebase 구현과 같은 의미', () async {
    final task = await seed(dueDate: DateTime(2026, 12, 16), status: TaskStatus.done);

    final result = await repo.advanceOccurrence(
      taskId: task.id,
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isFalse, reason: '전진하지 않았음을 알려야 한다');
    final after = _ok(await repo.loadAll(ownerId: _owner)).single;
    expect(after.status, TaskStatus.done, reason: '방금 done으로 옮긴 것을 되돌리면 안 된다');
  });

  test('없는 문서는 던지지 않고 false를 돌려준다', () async {
    final result = await repo.advanceOccurrence(
      taskId: 'ghost',
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isFalse);
  });

  test('저장된 값에 시각 성분이 있어도 날짜만 비교한다', () async {
    final task = await seed(
      dueDate: DateTime(2026, 12, 14, 23, 59, 59),
      status: TaskStatus.inProgress,
    );

    final result = await repo.advanceOccurrence(
      taskId: task.id,
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isTrue);
  });
}
