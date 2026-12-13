// [TaskHistoryRepositoryFirebase]가 쿼리를 **어떻게 쓰는지**를 검증한다.
//
// FakeFirebaseFirestore에 직접 물린다 — task_repository_firebase_test.dart와
// 같은 이유다: 보안 규칙을 모르는 가짜라 소유자 필터가 빠져도 permission-denied
// 대신 그냥 더 많은 문서를 준다. 그래서 record가 결정적 id로 쓰는지, ownerId가
// 붙는지, 범위가 양 끝을 포함하는지를 **결과로** 확인한다.
//
// 검증하지 않는 것: 복합 인덱스가 실제로 필요한지. fake_cloud_firestore는
// 인덱스를 강제하지 않으므로, 여기 테스트가 통과해도 그것은 "코드가 올바른
// 모양으로 쿼리를 짠다"는 증거일 뿐 "운영 Firestore에서 그 쿼리가 인덱스 없이
// 돈다"는 증거가 아니다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/utils/result.dart';

/// Ok면 값을, Error면 테스트를 실패시킨다.
///
/// `(result as Ok<T>).value`로 캐스트하면 Error일 때 CastError가 나서
/// "무엇이 잘못됐는지"가 아니라 "캐스트가 실패했다"만 보인다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

void main() {
  late FakeFirebaseFirestore firestore;
  late TaskHistoryRepositoryFirebase repo;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repo = TaskHistoryRepositoryFirebase(
      firestoreService: FirestoreService(firestore: firestore),
    );
  });

  TaskHistory entry({required DateTime date, bool done = false}) => TaskHistory(
        id: 's1_${date.year}${date.month}${date.day}',
        seriesId: 's1',
        boardId: 'b1',
        title: '쓰레기 버리기',
        occurrenceDate: date,
        done: done,
      );

  test('record는 결정적 id로 쓴다 — 두 번 써도 문서가 하나다', () async {
    final e = entry(date: DateTime(2026, 12, 7));
    await repo.record(ownerId: 'u1', history: e);
    await repo.record(ownerId: 'u1', history: e.copyWith(done: true));

    final snap = await firestore.collection('taskHistory').get();
    expect(snap.docs.length, 1);
    expect(snap.docs.single.id, 's1_20261207');
    expect(snap.docs.single.data()['done'], isTrue);
  });

  test('record는 ownerId를 붙인다 — 모델에는 없는 전송 레이어 필드다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));

    final snap = await firestore.collection('taskHistory').get();
    expect(snap.docs.single.data()['ownerId'], 'u1');
  });

  test('record는 recordedAt에 서버 타임스탬프를 쓴다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));

    final snap = await firestore.collection('taskHistory').get();
    // fake_cloud_firestore가 FieldValue.serverTimestamp()를 실제로 어떻게
    // 표현하는지는 구현 세부사항이다. 필드가 존재하고 null이 아님만 확인한다.
    expect(snap.docs.single.data().containsKey('recordedAt'), isTrue);
    expect(snap.docs.single.data()['recordedAt'], isNotNull);
  });

  test('loadRange는 범위 밖을 제외한다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 11, 30)));
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 1);
    expect(_ok(result).single.occurrenceDate, DateTime(2026, 12, 7));
  });

  test('loadRange는 from과 to 양 끝을 포함한다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 1)));
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 31)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 2, reason: '양 끝 모두 범위 안이다');
  });

  test('시각 성분이 있는 occurrenceDate도 그날로 찾힌다', () async {
    // 저장 시 dateOnly로 정규화하지만, 읽기는 다른 클라이언트가 쓴
    // 시각 성분 있는 값도 견뎌야 한다 — Repository를 거치지 않고 직접 써 본다.
    await firestore.collection('taskHistory').doc('s1_20261207').set({
      'seriesId': 's1',
      'boardId': 'b1',
      'title': 't',
      'occurrenceDate': Timestamp.fromDate(DateTime(2026, 12, 7, 15, 30)),
      'done': false,
      'ownerId': 'u1',
    });

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 1,
        reason: '시각 성분이 있어도 날짜 범위 안이면 찾혀야 한다');
  });

  test('deleteByOwner는 남의 기록을 건드리지 않는다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));
    await repo.record(ownerId: 'u2', history: entry(date: DateTime(2026, 12, 7)));

    await repo.deleteByOwner(ownerId: 'u1');

    final snap = await firestore.collection('taskHistory').get();
    expect(snap.docs.length, 1);
    expect(snap.docs.single.data()['ownerId'], 'u2');
  });

  test('deleteByBoard는 남의 기록을 건드리지 않는다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));
    await repo.record(ownerId: 'u2', history: entry(date: DateTime(2026, 12, 7)));

    await repo.deleteByBoard(ownerId: 'u1', boardId: 'b1');

    final snap = await firestore.collection('taskHistory').get();
    expect(snap.docs.length, 1);
    expect(snap.docs.single.data()['ownerId'], 'u2');
  });

  test('deleteByBoard는 같은 소유자의 다른 보드 기록을 지우지 않는다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));
    await repo.record(
      ownerId: 'u1',
      history: entry(date: DateTime(2026, 12, 8)).copyWith(boardId: 'b2'),
    );

    await repo.deleteByBoard(ownerId: 'u1', boardId: 'b1');

    final snap = await firestore.collection('taskHistory').get();
    expect(snap.docs.length, 1);
    expect(snap.docs.single.data()['boardId'], 'b2');
  });

  // Plan 03 Task 12 — 보드 공개범위 일괄 수정의 절반(히스토리 쪽).
  // `task_repository_firebase_test.dart`의 같은 이름 테스트와 같은 이유로
  // 501개를 심는다 — 한 배치에 전부 담는 구현이면 FakeFirebaseFirestore가
  // 커밋을 통째로 거부해 아무 문서도 바뀌지 않는다.
  /// 그룹 히스토리 문서를 **원시로** 심는다.
  ///
  /// `repo.record()`로는 만들 수 없다 — `TaskHistory.toFirestore()`에
  /// `groupId`·`minRole`이 없기 때문이다. 그리고 1.1.0에서는 그 둘을 쓰는
  /// 쓰기 경로가 아예 없다: 전진 패스가 `loadAll(ownerId:)`로 개인 태스크만
  /// 보므로 그룹 보드의 반복 태스크는 전진하지 않고, 따라서 그룹 히스토리가
  /// 생기지 않는다. 반복 작업과 그룹은 1.1.0에서 맞물리지 않는다 —
  /// 알려진 한계다.
  ///
  /// 그래도 `updateMinRoleByBoard`를 올바르게 두는 이유는, 그룹 반복이
  /// 들어오는 순간 공개범위 변경이 히스토리를 빠뜨리면 그게 곧 권한
  /// 누수이기 때문이다. 지금은 앞을 내다본 코드고, 이 헬퍼가 그 앞날의
  /// 문서 모양을 흉내 낸다.
  Future<void> seedGroupHistoryRaw({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
    required String seriesId,
    required DateTime occurrenceDate,
  }) async {
    await firestore.collection('taskHistory').add({
      'ownerId': groupOwnerId(groupId),
      'groupId': groupId,
      'minRole': minRole.name,
      'seriesId': seriesId,
      'boardId': boardId,
      'title': 'group history',
      'occurrenceDate': Timestamp.fromDate(occurrenceDate),
      'done': false,
    });
  }

  test('updateMinRoleByBoard는 그 보드의 기록 전부를 바꾸고, 다른 보드는 건드리지 않는다',
      () async {
    await seedGroupHistoryRaw(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.viewer,
      seriesId: 's1',
      occurrenceDate: DateTime(2026, 12, 7),
    );
    await seedGroupHistoryRaw(
      groupId: 'g1',
      boardId: 'b2',
      minRole: GroupRole.viewer,
      seriesId: 's2',
      occurrenceDate: DateTime(2026, 12, 8),
    );

    final result = await repo.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final snap = await firestore.collection('taskHistory').get();
    final b1 = snap.docs.singleWhere((d) => d.data()['boardId'] == 'b1');
    final b2 = snap.docs.singleWhere((d) => d.data()['boardId'] == 'b2');
    expect(b1.data()['minRole'], 'admin');
    expect(b2.data()['minRole'], 'viewer', reason: '다른 보드는 건드리면 안 된다');
  });

  test('updateMinRoleByBoard는 개인 히스토리를 건드리지 않는다 — 같은 boardId라도',
      () async {
    await repo.record(
      ownerId: 'personal-o1',
      history: entry(date: DateTime(2026, 12, 7)).copyWith(boardId: 'b1'),
    );

    final result = await repo.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final doc = (await firestore.collection('taskHistory').get()).docs.single;
    expect(doc.data()['minRole'], isNull,
        reason: '개인 히스토리는 group:g1 태그가 없으므로 손대면 안 된다');
    expect(doc.data()['ownerId'], 'personal-o1');
  });

  test('updateMinRoleByBoard는 500개 한도를 넘는 보드도 전부 바꾼다', () async {
    for (var i = 0; i < 501; i++) {
      await seedGroupHistoryRaw(
        groupId: 'g1',
        boardId: 'b1',
        minRole: GroupRole.viewer,
        seriesId: 'series-$i',
        occurrenceDate: DateTime(2026, 12, 7),
      );
    }

    final result = await repo.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final snap = await firestore.collection('taskHistory').get();
    final changed =
        snap.docs.where((d) => d.data()['minRole'] == 'admin').length;
    expect(changed, 501, reason: '501개 전부 바뀌어야 한다 — 500개 경계를 넘겼다');
  });

  // Plan 03 Task 7 — 그룹 범위 쿼리. 파일 머리말 참고: FakeFirebaseFirestore는
  // 규칙도 복합 인덱스도 모른다 — 여기서 보는 것은 쿼리 모양뿐이다.
  group('watchGroupHistory', () {
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      required DateTime occurrenceDate,
      String title = 'group history',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'seriesId': 's1',
        'boardId': 'gb1',
        'title': title,
        'occurrenceDate': Timestamp.fromDate(occurrenceDate),
        'done': false,
      };
      final ref = await firestore.collection('taskHistory').add(data);
      return ref.id;
    }

    test('필수 검증 3 — 그룹 쿼리 결과에 개인 기록이 섞이지 않는다', () async {
      await repo.record(
        ownerId: 'u1',
        history: entry(date: DateTime(2026, 12, 7)).copyWith(title: 'personal'),
      );
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2026, 12, 7),
        title: 'group',
      );

      final loaded = await repo
          .watchGroupHistory(
            groupId: 'g1',
            myRole: GroupRole.admin,
            from: DateTime(2026, 12, 1),
            to: DateTime(2026, 12, 31),
          )
          .first;

      expect(loaded.map((h) => h.title), ['group']);
    });

    test('필수 검증 4 — 개인 쿼리 결과에 그룹 기록이 섞이지 않는다', () async {
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2026, 12, 7),
        title: 'group',
      );
      await repo.record(
        ownerId: 'u1',
        history: entry(date: DateTime(2026, 12, 7)).copyWith(title: 'personal'),
      );

      final loaded = await repo.loadRange(
        ownerId: 'u1',
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      );

      expect(_ok(loaded).map((h) => h.title), ['personal']);
    });

    test('viewer는 minRole이 editor인 기록을 받지 못한다', () async {
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2026, 12, 7),
        title: 'v',
      );
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.editor,
        occurrenceDate: DateTime(2026, 12, 7),
        title: 'e',
      );

      final asViewer = await repo
          .watchGroupHistory(
            groupId: 'g1',
            myRole: GroupRole.viewer,
            from: DateTime(2026, 12, 1),
            to: DateTime(2026, 12, 31),
          )
          .first;
      expect(asViewer.map((h) => h.title).toSet(), {'v'});

      final asEditor = await repo
          .watchGroupHistory(
            groupId: 'g1',
            myRole: GroupRole.editor,
            from: DateTime(2026, 12, 1),
            to: DateTime(2026, 12, 31),
          )
          .first;
      expect(asEditor.map((h) => h.title).toSet(), {'v', 'e'});
    });

    test('범위 밖은 제외한다', () async {
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2026, 11, 30),
        title: 'out',
      );
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2026, 12, 7),
        title: 'in',
      );

      final loaded = await repo
          .watchGroupHistory(
            groupId: 'g1',
            myRole: GroupRole.admin,
            from: DateTime(2026, 12, 1),
            to: DateTime(2026, 12, 31),
          )
          .first;

      expect(loaded.map((h) => h.title), ['in']);
    });
  });

  // Task 15 — 그룹 삭제 연쇄가 쓰는 `deleteByGroup`. `watchGroupHistory`
  // 블록의 경고가 그대로 적용된다(FakeFirebaseFirestore는 규칙을 모른다).
  group('deleteByGroup', () {
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      DateTime? occurrenceDate,
      String title = 'group history',
      String seriesId = 's1',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'seriesId': seriesId,
        'boardId': 'gb1',
        'title': title,
        'occurrenceDate':
            Timestamp.fromDate(occurrenceDate ?? DateTime(2026, 12, 7)),
        'done': false,
      };
      final ref = await firestore.collection('taskHistory').add(data);
      return ref.id;
    }

    test('그룹의 기록을 날짜·공개범위와 무관하게 전부 지운다', () async {
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        occurrenceDate: DateTime(2020, 1, 1),
        title: 'old',
      );
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.admin,
        occurrenceDate: DateTime(2030, 1, 1),
        title: 'future',
      );

      expect(await repo.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining =
          await firestore.collection('taskHistory').where('groupId', isEqualTo: 'g1').get();
      expect(remaining.docs, isEmpty);
    });

    test('다른 그룹과 개인 기록은 건드리지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'mine');
      await seedGroup(groupId: 'g2', minRole: GroupRole.viewer, title: 'other');
      await repo.record(
        ownerId: 'u1',
        history: entry(date: DateTime(2026, 12, 7)).copyWith(title: 'personal'),
      );

      expect(await repo.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await firestore.collection('taskHistory').get();
      expect(
        remaining.docs.map((doc) => doc.data()['title']).toSet(),
        {'other', 'personal'},
      );
    });

    test('500개 한도를 넘겨 끊어 커밋한다', () async {
      for (var i = 0; i < 501; i++) {
        await seedGroup(
          groupId: 'g1',
          minRole: GroupRole.viewer,
          seriesId: 's$i',
          title: 'h$i',
        );
      }
      await seedGroup(groupId: 'g2', minRole: GroupRole.viewer, title: 'keep');

      expect(await repo.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await firestore.collection('taskHistory').get();
      expect(remaining.docs.map((doc) => doc.data()['title']), ['keep']);
    });
  });
}
