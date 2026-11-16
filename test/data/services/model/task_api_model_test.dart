import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/task_api_model.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

void main() {
  Task build({
    DateTime? startDate,
    DateTime? dueDate,
    TaskStatus status = TaskStatus.backlog,
  }) =>
      Task(
        id: 't1',
        title: 'Write spec',
        status: status,
        boardId: 'b1',
        startDate: startDate,
        dueDate: dueDate,
        createdAt: DateTime(2026, 10, 1),
      );

  group('Task.toFirestore', () {
    test('날짜가 있으면 Timestamp로 직렬화한다', () {
      final map = build(
        startDate: DateTime(2026, 10, 1),
        dueDate: DateTime(2026, 10, 15),
      ).toFirestore();

      expect(map['startDate'], Timestamp.fromDate(DateTime(2026, 10, 1)));
      expect(map['dueDate'], Timestamp.fromDate(DateTime(2026, 10, 15)));
    });

    test('날짜가 없으면 키를 유지하고 null을 보낸다', () {
      // update()에 null이 전달되어야 날짜 삭제가 Firestore에 반영된다.
      final map = build().toFirestore();

      expect(map.containsKey('startDate'), isTrue);
      expect(map.containsKey('dueDate'), isTrue);
      expect(map['startDate'], isNull);
      expect(map['dueDate'], isNull);
    });
  });

  group('Task.isOverdueOn', () {
    final today = DateTime(2026, 10, 15);

    test('마감일이 없으면 false', () {
      final task = build();

      expect(task.isOverdueOn(today), isFalse);
    });

    test('status가 done이면 마감일이 지났어도 false', () {
      final task = build(
        dueDate: DateTime(2026, 10, 14),
        status: TaskStatus.done,
      );

      expect(task.isOverdueOn(today), isFalse);
    });

    test('마감일이 어제면 true', () {
      final task = build(dueDate: DateTime(2026, 10, 14));

      expect(task.isOverdueOn(today), isTrue);
    });

    test('마감일이 오늘이면 false (하루가 남았다)', () {
      final task = build(dueDate: DateTime(2026, 10, 15));

      expect(task.isOverdueOn(today), isFalse);
    });

    test('마감일이 내일이면 false', () {
      final task = build(dueDate: DateTime(2026, 10, 16));

      expect(task.isOverdueOn(today), isFalse);
    });

    test('마감일이 오늘인데 시각이 섞여 있어도(09:00) false', () {
      // 정규화되지 않은 Firestore 값을 모사.
      final task = build(dueDate: DateTime(2026, 10, 15, 9));

      expect(task.isOverdueOn(today), isFalse);
    });

    test('마감일이 어제인데 시각이 섞여 있어도(23:59) true', () {
      // 정규화되지 않은 Firestore 값을 모사.
      final task = build(dueDate: DateTime(2026, 10, 14, 23, 59));

      expect(task.isOverdueOn(today), isTrue);
    });
  });
}
