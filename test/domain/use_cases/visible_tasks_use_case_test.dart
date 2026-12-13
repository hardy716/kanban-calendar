// [VisibleTasksUseCase]의 필터 조합 규칙을 못 박는다.
//
// 가장 중요한 것은 "빈 필터는 제약 없음"이다. 빈 보드 필터를 "선택된
// 보드가 없음 → 아무것도 안 보임"으로 읽으면 달력이 통째로 빈다. 기존
// Riverpod provider 두 개가 쓰던 의미를 그대로 옮겼다는 증거를 여기 둔다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/filter/board_filter.dart';
import 'package:kanban_board/domain/models/filter/date_range_filter.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';

Task _task({
  required String id,
  String boardId = 'b1',
  DateTime? start,
  DateTime? due,
}) => Task(
      id: id,
      title: 'task $id',
      status: TaskStatus.backlog,
      boardId: boardId,
      startDate: start,
      dueDate: due,
      createdAt: DateTime(2026, 10, 1),
    );

const _useCase = VisibleTasksUseCase();

List<String> _ids(List<Task> tasks) => tasks.map((t) => t.id).toList();

void main() {
  test('날짜 필터만으로 범위 밖 태스크를 뺀다', () {
    final tasks = [
      _task(id: 'in', start: DateTime(2026, 10, 5), due: DateTime(2026, 10, 6)),
      _task(
        id: 'out',
        start: DateTime(2026, 11, 1),
        due: DateTime(2026, 11, 2),
      ),
    ];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: DateRangeFilter(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 31),
      ),
      boardFilter: const BoardFilter(),
    );

    expect(_ids(visible), ['in']);
  });

  test('보드 필터만으로 선택되지 않은 보드의 태스크를 뺀다', () {
    final tasks = [
      _task(id: 'b1-task'),
      _task(id: 'b2-task', boardId: 'b2'),
    ];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: const DateRangeFilter(),
      boardFilter: const BoardFilter(boardIds: {'b1'}),
    );

    expect(_ids(visible), ['b1-task']);
  });

  test('둘 다 걸리면 둘 다 통과해야 살아남는다', () {
    // 날짜만 맞는 것, 보드만 맞는 것, 둘 다 맞는 것 — 셋을 같이 넣어야
    // "둘 중 하나라도 통과하면 됨"(OR)으로 잘못 짜인 구현이 걸린다.
    final tasks = [
      _task(
        id: 'both',
        boardId: 'b1',
        start: DateTime(2026, 10, 5),
        due: DateTime(2026, 10, 6),
      ),
      _task(
        id: 'date-only',
        boardId: 'b2',
        start: DateTime(2026, 10, 5),
        due: DateTime(2026, 10, 6),
      ),
      _task(
        id: 'board-only',
        boardId: 'b1',
        start: DateTime(2026, 11, 5),
        due: DateTime(2026, 11, 6),
      ),
    ];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: DateRangeFilter(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 31),
      ),
      boardFilter: const BoardFilter(boardIds: {'b1'}),
    );

    expect(_ids(visible), ['both']);
  });

  test('빈 보드 필터는 "전체 보드"다 — "보드 없음"이 아니다', () {
    final tasks = [
      _task(id: 'a', boardId: 'b1'),
      _task(id: 'b', boardId: 'b2'),
      _task(id: 'c', boardId: 'b3'),
    ];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: const DateRangeFilter(),
      boardFilter: const BoardFilter(),
    );

    expect(_ids(visible), ['a', 'b', 'c']);
  });

  test('빈 날짜 필터는 날짜 제약이 없다 — 날짜가 아예 없는 태스크도 통과한다', () {
    // 날짜 필터가 활성이면 날짜 없는 태스크는 빠진다(DateRangeFilter의
    // 기존 규칙). 비활성이면 그 규칙이 적용되지 않아야 한다.
    final tasks = [
      _task(id: 'undated'),
      _task(id: 'dated', due: DateTime(2026, 10, 5)),
    ];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: const DateRangeFilter(),
      boardFilter: const BoardFilter(),
    );

    expect(_ids(visible), ['undated', 'dated']);

    // 대조군: 날짜 필터가 켜지면 날짜 없는 태스크는 빠진다.
    final narrowed = _useCase(
      tasks: tasks,
      dateFilter: DateRangeFilter(from: DateTime(2026, 10, 1)),
      boardFilter: const BoardFilter(),
    );

    expect(_ids(narrowed), ['dated']);
  });

  test('입력 순서를 그대로 유지하고 원본 리스트를 바꾸지 않는다', () {
    // 칸반 본문과 필터 바의 개수 표시가 같은 리스트를 봐야 숫자가
    // 어긋나지 않는다 — 정렬을 끼워 넣으면 호출부마다 순서가 달라진다.
    final tasks = [_task(id: 'z'), _task(id: 'a'), _task(id: 'm')];

    final visible = _useCase(
      tasks: tasks,
      dateFilter: const DateRangeFilter(),
      boardFilter: const BoardFilter(),
    );

    expect(_ids(visible), ['z', 'a', 'm']);
    expect(visible, isNot(same(tasks)));
    expect(_ids(tasks), ['z', 'a', 'm']);
  });

  group('기간 스코프 — 날짜 없는 태스크', () {
    final undated = Task(
      id: 'u1',
      title: '날짜 없음',
      status: TaskStatus.backlog,
      boardId: 'b1',
      createdAt: DateTime(2026, 1, 1),
    );

    test('스코프가 켜져 있어도 날짜 없는 태스크는 보인다', () {
      // 스코프는 항상 켜져 있다. 기존 DateRangeFilter.matches는 둘 다 없으면
      // 탈락시키므로, 그대로 쓰면 날짜 없는 할 일이 칸반에서 영영 사라진다 —
      // backlog의 본체가 바로 그것인데.
      final result = const VisibleTasksUseCase()(
        tasks: [undated],
        dateFilter: DateRangeFilter(
          from: DateTime(2026, 12, 1),
          to: DateTime(2026, 12, 31),
        ),
        boardFilter: const BoardFilter(),
        includeUndated: true,
      );

      expect(result, [undated]);
    });

    test('includeUndated가 false면 기존 동작 그대로 숨긴다', () {
      // 명시적 필터("이 기간 일정만 보기")와 상시 스코프는 의미가 다르다.
      // 기존 판정 로직을 바꾸지 않는 이유다.
      final result = const VisibleTasksUseCase()(
        tasks: [undated],
        dateFilter: DateRangeFilter(
          from: DateTime(2026, 12, 1),
          to: DateTime(2026, 12, 31),
        ),
        boardFilter: const BoardFilter(),
        includeUndated: false,
      );

      expect(result, isEmpty);
    });

    test('보드 필터는 날짜 없는 태스크에도 걸린다', () {
      final result = const VisibleTasksUseCase()(
        tasks: [undated],
        dateFilter: const DateRangeFilter(),
        boardFilter: const BoardFilter(boardIds: {'other'}),
        includeUndated: true,
      );

      expect(result, isEmpty, reason: '날짜 예외는 날짜에만 적용된다');
    });
  });
}
