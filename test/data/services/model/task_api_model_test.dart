import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/task_api_model.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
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

  group('taskFromFirestore — recurrence 하위호환', () {
    // DocumentSnapshot은 `@sealed`라 직접 가짜를 만들 수 없다
    // (board_api_model.dart의 같은 주석 참고) — FakeFirebaseFirestore로
    // 실제 DocumentSnapshot을 받아야 taskFromFirestore를 테스트할 수 있다.
    late FakeFirebaseFirestore fake;

    setUp(() {
      fake = FakeFirebaseFirestore();
    });

    test('recurrence 키가 아예 없는 v1.0.0 문서도 터지지 않고 null로 읽는다', () async {
      // v1.0.0이 쓴 문서 그대로 — recurrence/recurrenceUntil 키가 없다.
      await fake.collection('tasks').doc('t1').set({
        'title': 'Legacy task',
        'description': '',
        'status': 'backlog',
        'boardId': 'b1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });

      final doc = await fake.collection('tasks').doc('t1').get();
      final task = taskFromFirestore(doc);

      expect(task.recurrence, isNull);
      expect(task.recurrenceUntil, isNull);
    });

    test('recurrence가 Map이 아니어도(깨진 문서) 터지지 않고 null로 읽는다', () async {
      await fake.collection('tasks').doc('t2').set({
        'title': 'Corrupt task',
        'description': '',
        'status': 'backlog',
        'boardId': 'b1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'recurrence': 'not-a-map',
      });

      final doc = await fake.collection('tasks').doc('t2').get();

      expect(() => taskFromFirestore(doc), returnsNormally);
      expect(taskFromFirestore(doc).recurrence, isNull);
    });

    test('recurrence가 있으면 읽어 들인다', () async {
      await fake.collection('tasks').doc('t3').set({
        'title': 'Recurring task',
        'description': '',
        'status': 'backlog',
        'boardId': 'b1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'recurrence': {'type': 'daily'},
      });

      final doc = await fake.collection('tasks').doc('t3').get();

      expect(taskFromFirestore(doc).recurrence, const Recurrence.daily());
    });

    test('recurrenceUntil이 Timestamp가 아니어도 던지지 않는다', () async {
      // 날짜 변환을 firestoreDate 한 곳으로 모은 이유다. 이 필드만 막으면
      // dueDate 하나로 똑같이 화면이 죽으므로 거짓 안심이 된다.
      await fake.collection('tasks').doc('t4').set({
        'title': 'Corrupt date',
        'description': '',
        'status': 'backlog',
        'boardId': 'b1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'recurrenceUntil': 'not-a-timestamp',
      });
      final doc = await fake.collection('tasks').doc('t4').get();

      expect(() => taskFromFirestore(doc), returnsNormally);
      expect(taskFromFirestore(doc).recurrenceUntil, isNull);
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
