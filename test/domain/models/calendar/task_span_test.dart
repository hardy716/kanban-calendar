import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/task_span.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

void main() {
  Task task({DateTime? start, DateTime? due}) => Task(
        id: 't1',
        title: 'title',
        status: TaskStatus.backlog,
        boardId: 'b1',
        startDate: start,
        dueDate: due,
        createdAt: DateTime(2026, 10, 1),
      );

  group('taskSpanOf', () {
    test('시작·마감 둘 다 있으면 그 구간 그대로', () {
      final span = taskSpanOf(task(start: DateTime(2026, 10, 12), due: DateTime(2026, 10, 15)));

      expect(span, isNotNull);
      expect(span!.start, DateTime(2026, 10, 12));
      expect(span.end, DateTime(2026, 10, 15));
      expect(span.openEnded, isFalse);
    });

    test('마감만 있으면 그날 하루짜리', () {
      final span = taskSpanOf(task(due: DateTime(2026, 10, 15)));

      expect(span!.start, DateTime(2026, 10, 15));
      expect(span.end, DateTime(2026, 10, 15));
      expect(span.openEnded, isFalse);
    });

    test('시작만 있으면 그날 하루짜리 + 미래로 열림', () {
      final span = taskSpanOf(task(start: DateTime(2026, 10, 12)));

      expect(span!.start, DateTime(2026, 10, 12));
      expect(span.end, DateTime(2026, 10, 12));
      expect(span.openEnded, isTrue);
    });

    test('둘 다 없으면 null — Unscheduled', () {
      expect(taskSpanOf(task()), isNull);
    });

    test('뒤집힌 구간(마감이 시작보다 앞섬)은 시작일 하루짜리로 눌러 담고, end가 start보다 앞서는 일은 없다', () {
      final span = taskSpanOf(task(start: DateTime(2026, 10, 15), due: DateTime(2026, 10, 10)));

      expect(span!.start, DateTime(2026, 10, 15));
      expect(span.end, DateTime(2026, 10, 15));
      expect(span.end.isBefore(span.start), isFalse);
      expect(span.openEnded, isFalse);
    });
  });
}
