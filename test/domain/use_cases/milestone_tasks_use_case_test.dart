import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/use_cases/task/milestone_tasks_use_case.dart';
import 'package:kanban_board/utils/result.dart';

/// 계획서의 `TaskRepositoryMemory()`는 현재 코드와 다르다 — 생성자가
/// `LocalDataService`를 필수로 받는다. 시드를 비워 두면 번들 asset을
/// 건드리지 않는다.
/// `test/domain/use_cases/advance_recurring_tasks_use_case_test.dart`의
/// `_emptyLocalDataService`와 같은 패턴이다.
LocalDataService _emptyLocalDataService() => LocalDataService(
      ownerId: 'u1',
      loadAsset: (key) async => jsonEncode(const <Map<String, dynamic>>[]),
    );

/// Ok면 값을, Error면 테스트를 실패시킨다.
///
/// `(result as Ok<T>).value`로 캐스트하면 Error일 때 CastError가 나서
/// "무엇이 잘못됐는지"가 아니라 "캐스트가 실패했다"만 보인다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

void main() {
  late TaskRepositoryMemory tasks;
  late MilestoneTasksUseCase create;

  setUp(() {
    tasks = TaskRepositoryMemory(localDataService: _emptyLocalDataService());
    create = MilestoneTasksUseCase(taskRepository: tasks);
  });

  test('오프셋마다 태스크를 하나씩 만든다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b1',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [100, 200, 365],
    );

    final created = _ok(await tasks.loadAll(ownerId: 'u1'))
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));

    // 2026-01-01 + N일. 2026년은 평년(365일)이라 +365는 2026년을 다
    // 채우고 2027-01-01로 **넘어간다** — Python의 date(2026,1,1) +
    // timedelta(365)로 대조 확인했다. 계획서 초안은 2026-12-02를
    // 적어 뒀는데, 그 값은 틀렸다(366일째가 아니라 365일째를 반영한
    // 계산 실수로 보인다).
    expect(created.map((t) => t.dueDate), [
      DateTime(2026, 4, 11), // D+100
      DateTime(2026, 7, 20), // D+200
      DateTime(2027, 1, 1), // D+365
    ]);
  });

  test('제목에 D+N을 붙인다 — 어느 회차인지 보여야 한다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b1',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [100],
    );

    expect(_ok(await tasks.loadAll(ownerId: 'u1')).single.title, '기념일 D+100');
  });

  test('만들어진 것은 반복이 아니다 — 단발이다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b1',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [100],
    );

    expect(_ok(await tasks.loadAll(ownerId: 'u1')).single.recurrence, isNull);
  });

  test('중복 오프셋은 한 번만 만든다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b1',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [100, 100],
    );

    expect(_ok(await tasks.loadAll(ownerId: 'u1')).length, 1);
  });

  test('오프셋이 비면 아무것도 만들지 않는다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b1',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [],
    );

    expect(_ok(await tasks.loadAll(ownerId: 'u1')), isEmpty);
  });

  test('보드 id가 그대로 실린다', () async {
    await create(
      ownerId: 'u1',
      boardId: 'b7',
      title: '기념일',
      anchor: DateTime(2026, 1, 1),
      offsets: const [100],
    );

    expect(_ok(await tasks.loadAll(ownerId: 'u1')).single.boardId, 'b7');
  });

  // Task 13.5 — 그룹 보드의 마일스톤. `call`과 분리된 `callGroup`이
  // `TaskRepository.addGroupTask`를 쓰는지, 개인 쿼리에 섞이지 않는지를
  // 본다.
  group('callGroup', () {
    test('오프셋마다 그룹 태스크를 만들고, 개인 쿼리에는 섞이지 않는다',
        () async {
      await create.callGroup(
        groupId: 'g1',
        minRole: GroupRole.editor,
        boardId: 'gb1',
        title: '기념일',
        anchor: DateTime(2026, 1, 1),
        offsets: const [100, 200],
      );

      final group = await tasks
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.admin)
          .first;
      expect(group.map((t) => t.title).toSet(),
          {'기념일 D+100', '기념일 D+200'});

      expect(_ok(await tasks.loadAll(ownerId: 'u1')), isEmpty,
          reason: '개인 쿼리에 그룹 태스크가 섞이면 안 된다');
    });

    test('보드 id가 그대로 실린다', () async {
      await create.callGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        boardId: 'gb7',
        title: '기념일',
        anchor: DateTime(2026, 1, 1),
        offsets: const [100],
      );

      final group = await tasks
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.admin)
          .first;
      expect(group.single.boardId, 'gb7');
    });
  });
}
