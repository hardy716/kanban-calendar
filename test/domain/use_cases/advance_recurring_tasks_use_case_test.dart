import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/repositories/task/task_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/advance_recurring_tasks_use_case.dart';
import 'package:kanban_board/utils/result.dart';

/// 계획서의 `TaskRepositoryMemory()`는 현재 코드와 다르다 — 생성자가
/// `LocalDataService`를 필수로 받는다. 시드를 비워 두면 번들 asset을
/// 건드리지 않는다. `test/data/repositories/memory_repositories_test.dart`의
/// `_seed`와 같은 패턴이다.
LocalDataService _emptyLocalDataService() => LocalDataService(
      ownerId: ownerId,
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

const ownerId = 'u1';

Task recurringTask({
  String id = 's1',
  required DateTime dueDate,
  DateTime? startDate,
  TaskStatus status = TaskStatus.backlog,
  Recurrence recurrence = const Recurrence.weekly(weekdays: {1, 3, 5}),
  DateTime? until,
}) =>
    Task(
      id: id,
      title: '쓰레기 버리기',
      status: status,
      boardId: 'b1',
      startDate: startDate,
      dueDate: dueDate,
      createdAt: DateTime(2026, 1, 1),
      recurrence: recurrence,
      recurrenceUntil: until,
    );

void main() {
  late TaskRepositoryMemory tasks;
  late TaskHistoryRepositoryMemory history;
  late AdvanceRecurringTasksUseCase advance;

  setUp(() {
    tasks = TaskRepositoryMemory(localDataService: _emptyLocalDataService());
    history = TaskHistoryRepositoryMemory();
    advance = AdvanceRecurringTasksUseCase(
      taskRepository: tasks,
      historyRepository: history,
    );
  });

  Future<List<Task>> currentTasks() async =>
      _ok(await tasks.loadAll(ownerId: ownerId));

  test('회차 날짜가 오늘이면 전진하지 않는다 — 오늘 할 일이다', () async {
    // 2026-12-16은 수요일. 월수금 반복의 회차 날짜다.
    final task = recurringTask(dueDate: DateTime(2026, 12, 16));
    await tasks.add(ownerId: ownerId, task: task);

    await advance(
      ownerId: ownerId,
      tasks: await currentTasks(),
      today: DateTime(2026, 12, 16),
    );

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.status, TaskStatus.backlog);
  });

  test('회차 날짜가 지났으면 다음 회차로 전진하고 backlog로 리셋한다', () async {
    // 월요일(14일) 회차를 inProgress로 두고 수요일(16일)에 연다.
    final task = recurringTask(
      dueDate: DateTime(2026, 12, 14),
      status: TaskStatus.inProgress,
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(
      ownerId: ownerId,
      tasks: await currentTasks(),
      today: DateTime(2026, 12, 16),
    );

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.status, TaskStatus.backlog,
        reason: '새 회차는 새 인스턴스다 — 이전 진행 상태를 물려받지 않는다');
  });

  test('전진하면서 지나간 회차를 히스토리로 남긴다', () async {
    final task = recurringTask(
      dueDate: DateTime(2026, 12, 14),
      status: TaskStatus.done,
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(
      ownerId: ownerId,
      tasks: await currentTasks(),
      today: DateTime(2026, 12, 16),
    );

    final records = _ok(await history.loadRange(
      ownerId: ownerId,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    ));

    expect(records.length, 1);
    expect(records.single.occurrenceDate, DateTime(2026, 12, 14));
    expect(records.single.done, isTrue);
    expect(records.single.title, '쓰레기 버리기');
    expect(records.single.boardId, 'b1');
  });

  test('여러 회차를 건너뛸 때 2번째 이후는 미이행으로 기록한다', () async {
    // done인 채로 2주 방치. 월(14) → 수(16) → 금(18) → 월(21)
    final task = recurringTask(
      dueDate: DateTime(2026, 12, 14),
      status: TaskStatus.done,
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(
      ownerId: ownerId,
      tasks: await currentTasks(),
      today: DateTime(2026, 12, 21),
    );

    final records = _ok(await history.loadRange(
      ownerId: ownerId,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    ))
      ..sort((a, b) => a.occurrenceDate.compareTo(b.occurrenceDate));

    expect(records.map((h) => h.occurrenceDate), [
      DateTime(2026, 12, 14),
      DateTime(2026, 12, 16),
      DateTime(2026, 12, 18),
    ]);
    // 순서까지 못 박는다 — 멀티셋만 맞고 순서가 틀리면 "어느 회차가
    // 카드 상태를 물려받았는지"가 뒤바뀌어도 이 테스트는 못 잡는다.
    expect(records.map((h) => h.done).toList(), [true, false, false],
        reason: '카드 상태를 물려받는 것은 첫 회차뿐이다 — 나머지는 손댄 적이 없다');

    expect((await currentTasks()).single.dueDate, DateTime(2026, 12, 21));
  });

  test('두 번 돌려도 결과가 같다 — 멱등', () async {
    final task = recurringTask(dueDate: DateTime(2026, 12, 14));
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 16));
    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 16));

    expect((await currentTasks()).single.dueDate, DateTime(2026, 12, 16));
    final records = _ok(await history.loadRange(
      ownerId: ownerId,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    ));
    expect(records.length, 1, reason: '결정적 id라 같은 회차가 두 번 남지 않는다');
  });

  test('startDate는 같은 폭만큼 함께 움직인다 — 하루 차이', () async {
    final task = recurringTask(
      startDate: DateTime(2026, 12, 13),
      dueDate: DateTime(2026, 12, 14),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 16));

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.startDate, DateTime(2026, 12, 15), reason: '하루 전이라는 관계가 유지된다');
  });

  test('startDate는 같은 폭만큼 함께 움직인다 — 5일 차이', () async {
    final task = recurringTask(
      startDate: DateTime(2026, 12, 9),
      dueDate: DateTime(2026, 12, 14),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 16));

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.startDate, DateTime(2026, 12, 11), reason: '5일 전이라는 관계가 유지된다');
  });

  test('startDate는 같은 폭만큼 함께 움직인다 — 같은 날', () async {
    final task = recurringTask(
      startDate: DateTime(2026, 12, 14),
      dueDate: DateTime(2026, 12, 14),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 16));

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16));
    expect(after.startDate, DateTime(2026, 12, 16), reason: '폭이 0이면 같은 날을 유지한다');
  });

  test('recurrenceUntil을 넘으면 전진을 멈추고 반복을 해제한다', () async {
    final task = recurringTask(
      dueDate: DateTime(2026, 12, 14),
      until: DateTime(2026, 12, 17),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 21));

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 12, 16), reason: '종료일 안의 마지막 회차에 머문다');
    expect(after.recurrence, isNull, reason: '더 갈 곳이 없으면 평범한 태스크가 된다');
  });

  test('반복이 아닌 태스크는 건드리지 않는다', () async {
    final task = Task(
      id: 'plain',
      title: 'plain',
      status: TaskStatus.done,
      boardId: 'b1',
      dueDate: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 21));

    final after = (await currentTasks()).single;
    expect(after.dueDate, DateTime(2026, 1, 1));
    expect(after.status, TaskStatus.done);
  });

  test('마감일 없는 반복 태스크는 건드리지 않는다', () async {
    // 전진의 기준이 dueDate이므로 없으면 전진할 수 없다. UI가 막지만
    // 1.0.0이 만든 문서나 손으로 고친 문서가 이 상태일 수 있다.
    final task = recurringTask(dueDate: DateTime(2026, 12, 14))
        .copyWith(dueDate: null);
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 21));

    expect((await currentTasks()).single.dueDate, isNull);
  });

  test('1년을 넘는 구간은 기록하지 않고 날짜만 전진시킨다', () async {
    // 매일 반복을 3년 방치. 1095건을 쓰면 안 된다.
    final task = recurringTask(
      dueDate: DateTime(2024, 1, 1),
      recurrence: const Recurrence.daily(),
    );
    await tasks.add(ownerId: ownerId, task: task);

    await advance(ownerId: ownerId, tasks: await currentTasks(), today: DateTime(2026, 12, 21));

    final records = _ok(await history.loadRange(
      ownerId: ownerId,
      from: DateTime(2020, 1, 1),
      to: DateTime(2030, 1, 1),
    ));

    expect(records.length, lessThanOrEqualTo(366));
    // 실제 관측값을 보고한다 — 2024-01-01부터 2026-12-21까지는 정확히
    // 1086일이고, 상한 366을 넘으므로 캡이 걸려야 한다.
    expect(records.length, 366);
    expect((await currentTasks()).single.dueDate, DateTime(2026, 12, 21));
  });
}
