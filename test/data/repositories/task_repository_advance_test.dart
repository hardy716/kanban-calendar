// [TaskRepositoryFirebase.advanceOccurrence]의 **동시성 대책**을 검증한다.
//
// 가장 중요한 성질: dueDate가 기대한 값과 다르면 아무것도 쓰지 않는다.
// 이것이 배경 전진 패스가 사용자의 행위(다른 기기에서 방금 done으로 옮긴
// 것)를 덮어쓰지 않게 하는 유일한 안전장치다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/result.dart';

/// Ok면 값을, Error면 테스트를 실패시킨다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

void main() {
  late FakeFirebaseFirestore firestore;
  late TaskRepositoryFirebase repo;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repo = TaskRepositoryFirebase(
      firestoreService: FirestoreService(firestore: firestore),
    );
  });

  Future<void> seedTask({
    required DateTime dueDate,
    required String status,
  }) =>
      firestore.collection('tasks').doc('s1').set({
        'ownerId': 'u1',
        'title': '쓰레기 버리기',
        'description': '',
        'status': status,
        'boardId': 'b1',
        'dueDate': dueDate,
        'createdAt': DateTime(2026, 1, 1),
      });

  test('기대한 dueDate와 일치하면 전진한다', () async {
    await seedTask(dueDate: DateTime(2026, 12, 14), status: 'inProgress');

    final result = await repo.advanceOccurrence(
      taskId: 's1',
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isTrue);
    final data = (await firestore.collection('tasks').doc('s1').get()).data()!;
    expect((data['dueDate'] as Timestamp).toDate(), DateTime(2026, 12, 16));
    expect(data['status'], TaskStatus.backlog.name);
  });

  test('dueDate가 이미 바뀌었으면 전진하지 않는다 — 다른 기기가 먼저 했다', () async {
    await seedTask(dueDate: DateTime(2026, 12, 16), status: 'done');

    final result = await repo.advanceOccurrence(
      taskId: 's1',
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isFalse, reason: '전진하지 않았음을 알려야 한다');
    final data = (await firestore.collection('tasks').doc('s1').get()).data()!;
    expect(data['status'], 'done', reason: '방금 done으로 옮긴 것을 되돌리면 안 된다');
  });

  test('clearRecurrence면 반복을 해제한다', () async {
    await seedTask(dueDate: DateTime(2026, 12, 14), status: 'backlog');

    await repo.advanceOccurrence(
      taskId: 's1',
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: true,
    );

    final data = (await firestore.collection('tasks').doc('s1').get()).data()!;
    expect(data['recurrence'], isNull);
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
    // Firestore에서 읽은 값이 자정으로 정규화돼 있다는 보장은 없다 —
    // 다이얼로그를 거친 값만 그렇다. 같은 날이면 시각이 달라도 일치해야
    // 한다.
    await seedTask(
      dueDate: DateTime(2026, 12, 14, 23, 59, 59),
      status: 'inProgress',
    );

    final result = await repo.advanceOccurrence(
      taskId: 's1',
      // 자정으로 정규화된 값으로 기대치를 넘긴다 — 엔진이 항상 그렇게
      // 넘기기 때문이다(dateOnly(due)).
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: null,
      clearRecurrence: false,
    );

    expect(_ok(result), isTrue,
        reason: '시각 성분 때문에 == 비교가 실패하면 안 된다 — isSameDate를 써야 한다');
  });

  test('nextStartDate가 있으면 자정으로 정규화해서 쓴다', () async {
    await seedTask(dueDate: DateTime(2026, 12, 14), status: 'backlog');

    await repo.advanceOccurrence(
      taskId: 's1',
      expectedDueDate: DateTime(2026, 12, 14),
      nextDueDate: DateTime(2026, 12, 16),
      nextStartDate: DateTime(2026, 12, 15),
      clearRecurrence: false,
    );

    final data = (await firestore.collection('tasks').doc('s1').get()).data()!;
    expect((data['startDate'] as Timestamp).toDate(), DateTime(2026, 12, 15));
  });
}
