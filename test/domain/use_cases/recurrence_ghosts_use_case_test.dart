import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';

Task recurring({
  required DateTime dueDate,
  Recurrence recurrence = const Recurrence.weekly(weekdays: {1, 3, 5}),
  DateTime? until,
}) =>
    Task(
      id: 's1',
      title: '쓰레기 버리기',
      status: TaskStatus.backlog,
      boardId: 'b1',
      dueDate: dueDate,
      createdAt: DateTime(2026, 1, 1),
      recurrence: recurrence,
      recurrenceUntil: until,
    );

void main() {
  const ghosts = RecurrenceGhostsUseCase();

  List<DateTime> datesOf(List<CalendarEntry> entries) =>
      entries.map((e) => e.start!).toList()..sort();

  test('카드 날짜 이후의 회차만 펼친다 — 카드 자신은 고스트가 아니다', () {
    final result = ghosts(
      tasks: [recurring(dueDate: DateTime(2026, 12, 16))],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 22),
    );

    expect(datesOf(result), [
      DateTime(2026, 12, 18),
      DateTime(2026, 12, 21),
    ]);
  });

  test('범위 밖은 펼치지 않는다', () {
    final result = ghosts(
      tasks: [recurring(dueDate: DateTime(2026, 12, 16))],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 17),
    );

    expect(result, isEmpty, reason: '다음 회차 18일이 범위 밖이다');
  });

  test('카드 날짜가 범위보다 뒤여도 펼친다 — 범위가 미래로 넘어간 경우', () {
    final result = ghosts(
      tasks: [recurring(dueDate: DateTime(2026, 12, 16))],
      from: DateTime(2027, 1, 1),
      to: DateTime(2027, 1, 7),
    );

    // 월수금: 1/1(금), 1/4(월), 1/6(수)
    expect(datesOf(result), [
      DateTime(2027, 1, 1),
      DateTime(2027, 1, 4),
      DateTime(2027, 1, 6),
    ]);
  });

  test('recurrenceUntil을 넘어서는 펼치지 않는다', () {
    final result = ghosts(
      tasks: [recurring(
        dueDate: DateTime(2026, 12, 16),
        until: DateTime(2026, 12, 19),
      )],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(datesOf(result), [DateTime(2026, 12, 18)]);
  });

  test('반복이 아닌 태스크는 고스트를 만들지 않는다', () {
    final plain = Task(
      id: 'p1',
      title: 'plain',
      status: TaskStatus.backlog,
      boardId: 'b1',
      dueDate: DateTime(2026, 12, 16),
      createdAt: DateTime(2026, 1, 1),
    );

    expect(
      ghosts(tasks: [plain], from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 31)),
      isEmpty,
    );
  });

  test('마감일 없는 반복 태스크는 고스트를 만들지 않는다', () {
    final noDue = recurring(dueDate: DateTime(2026, 12, 16)).copyWith(dueDate: null);

    expect(
      ghosts(tasks: [noDue], from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 31)),
      isEmpty,
    );
  });

  test('제목과 보드를 카드에서 가져온다', () {
    final result = ghosts(
      tasks: [recurring(dueDate: DateTime(2026, 12, 16))],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 19),
    );

    expect(result.single.title, '쓰레기 버리기');
    expect(result.single.boardId, 'b1');
    expect(result.single.isInteractive, isFalse);
  });

  test('매일 반복 1년 범위도 한 해를 넘기지 않는다', () {
    final result = ghosts(
      tasks: [recurring(dueDate: DateTime(2026, 1, 1), recurrence: const Recurrence.daily())],
      from: DateTime(2026, 1, 1),
      to: DateTime(2026, 12, 31),
    );

    // 1/2 ~ 12/31 = 364일
    expect(result.length, 364);
  });
}
