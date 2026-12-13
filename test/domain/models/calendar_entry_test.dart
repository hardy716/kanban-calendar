import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

void main() {
  final task = Task(
    id: 't1',
    title: '할 일',
    status: TaskStatus.backlog,
    boardId: 'b1',
    startDate: DateTime(2026, 12, 14),
    dueDate: DateTime(2026, 12, 16),
    createdAt: DateTime(2026, 1, 1),
  );

  test('카드 항목은 태스크의 기간을 그대로 쓴다', () {
    final entry = CalendarEntry.card(task);
    expect(entry.start, DateTime(2026, 12, 14));
    expect(entry.end, DateTime(2026, 12, 16));
    expect(entry.title, '할 일');
    expect(entry.boardId, 'b1');
    expect(entry.isInteractive, isTrue);
  });

  test('히스토리 항목은 하루짜리이고 읽기 전용이다', () {
    final entry = CalendarEntry.history(TaskHistory(
      id: 's1_20261207',
      seriesId: 's1',
      boardId: 'b1',
      title: '쓰레기 버리기',
      occurrenceDate: DateTime(2026, 12, 7),
      done: true,
    ));

    expect(entry.start, DateTime(2026, 12, 7));
    expect(entry.end, DateTime(2026, 12, 7));
    expect(entry.isInteractive, isFalse);
  });

  test('고스트 항목은 하루짜리이고 읽기 전용이다', () {
    final entry = CalendarEntry.ghost(
      seriesId: 's1',
      boardId: 'b1',
      title: '쓰레기 버리기',
      date: DateTime(2026, 12, 23),
    );

    expect(entry.start, DateTime(2026, 12, 23));
    expect(entry.end, DateTime(2026, 12, 23));
    expect(entry.isInteractive, isFalse);
  });

  test('카드 날짜의 시각 성분도 버린다 — 세 갈래가 같은 모양이어야 한다', () {
    // Firestore에서 읽은 날짜는 자정으로 정규화돼 있다는 보장이 없다.
    // 카드만 정규화를 건너뛰면 소비자마다 각자 dateOnly를 다시 부르게 되고,
    // 실제로 YearDensityUseCase와 달력의 겹침 규칙이 그러고 있었다.
    final entry = CalendarEntry.card(task.copyWith(
      startDate: DateTime(2026, 12, 14, 9, 30),
      dueDate: DateTime(2026, 12, 16, 23, 59),
    ));

    expect(entry.start, DateTime(2026, 12, 14));
    expect(entry.end, DateTime(2026, 12, 16));
  });

  test('날짜가 하나뿐인 카드도 정규화된다', () {
    final entry = CalendarEntry.card(
      task.copyWith(startDate: null, dueDate: DateTime(2026, 12, 16, 17, 5)),
    );

    expect(entry.start, DateTime(2026, 12, 16));
    expect(entry.end, DateTime(2026, 12, 16));
  });

  test('레인 배치 키는 종류를 섞지 않는다', () {
    // 같은 시리즈의 카드와 고스트가 같은 키를 가지면 레인 배치가
    // 둘을 한 막대로 이어 붙인다.
    final card = CalendarEntry.card(task.copyWith(id: 's1'));
    final ghost = CalendarEntry.ghost(
      seriesId: 's1', boardId: 'b1', title: 't', date: DateTime(2026, 12, 23),
    );
    expect(card.layoutKey, isNot(ghost.layoutKey));
  });
}
