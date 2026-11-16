// [BoardRepositoryFirebase]가 쿼리를 **어떻게 쓰는지**를 검증한다.
//
// FakeFirebaseFirestore에 직접 물린다 — 공개 메서드를 override한 가짜로는
// 소유자 필터가 걸렸는지, 정렬이 맞는지, update가 색 필드를 건드리지
// 않는지를 전혀 볼 수 없다.
//
// 검증하지 않는 것: Firestore 보안 규칙. 가짜는 규칙을 모르므로 필터가
// 빠졌을 때 실제 서버처럼 permission-denied를 주지 않고 그냥 더 많은
// 문서를 준다. 그래서 소유자 두 명을 심어, 필터가 실제로 거르는지를
// **결과로** 확인한다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/board/board_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/utils/result.dart';

/// 성공만 꺼낸다. 실패면 테스트를 실패시킨다.
T _value<T>(Result<T> result) {
  switch (result) {
    case Ok(:final value):
      return value;
    case Error(:final error):
      fail('expected Ok but got Error($error)');
  }
}

void main() {
  late FakeFirebaseFirestore fake;
  late BoardRepositoryFirebase repository;

  setUp(() {
    fake = FakeFirebaseFirestore();
    repository = BoardRepositoryFirebase(
      firestoreService: FirestoreService(firestore: fake),
    );
  });

  CollectionReference<Map<String, dynamic>> boards() =>
      fake.collection('boards');

  /// 레포지토리를 거치지 않고 문서를 심는다 — 읽기 경로를 검증하려면
  /// 쓰기 경로와 독립적으로 상태를 만들어야 한다.
  ///
  /// [colorValue]를 넘기지 않으면 키 자체를 쓰지 않는다. 운영 Firestore의
  /// 옛 보드 문서가 그 모양이다.
  Future<String> seed({
    required String ownerId,
    String name = 'seeded',
    DateTime? createdAt,
    int? colorValue,
    bool withColorKey = false,
  }) async {
    final data = <String, dynamic>{
      'ownerId': ownerId,
      'name': name,
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime(2026, 1, 1)),
    };
    if (colorValue != null || withColorKey) {
      data['colorValue'] = colorValue;
    }
    final ref = await boards().add(data);
    return ref.id;
  }

  test('loadAll은 그 소유자의 보드만 돌려준다', () async {
    await seed(ownerId: 'o1', name: 'mine');
    await seed(ownerId: 'o1', name: 'also mine');
    await seed(ownerId: 'o2', name: 'other owner');

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));

    expect(loaded.map((board) => board.name).toSet(), {'mine', 'also mine'});
    // 교차 케이스가 빠졌다는 것을 이름으로 못 박는다.
    expect(loaded.map((board) => board.name), isNot(contains('other owner')));
    expect(loaded.every((board) => board.ownerId == 'o1'), isTrue);
  });

  test('loadAll은 createdAt 내림차순으로 돌려준다', () async {
    await seed(ownerId: 'o1', name: 'older', createdAt: DateTime(2026, 1, 1));
    await seed(ownerId: 'o1', name: 'newer', createdAt: DateTime(2026, 2, 1));

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));

    expect(loaded.map((board) => board.name), ['newer', 'older']);
  });

  test('add는 ownerId를 담은 문서를 쓰고 발급된 id를 돌려준다', () async {
    final created = _value(await repository.add(ownerId: 'o1', name: 'Work'));

    expect(created.id, isNotEmpty);

    final doc = await boards().doc(created.id).get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['name'], 'Work');
    // 소유자 필터가 걸릴 수 있도록 ownerId를 같이 쓴다.
    expect(doc.data()!['ownerId'], 'o1');
    expect(doc.data()!['createdAt'], isA<Timestamp>());

    // 방금 만든 보드가 자기 소유자의 목록에서 바로 읽힌다.
    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(loaded.single.id, created.id);
  });

  test('rename은 이름을 바꾸고 colorValue는 그대로 둔다', () async {
    final id = await seed(
      ownerId: 'o1',
      name: 'before',
      colorValue: 0xFF0969DA,
    );

    expect(
      await repository.rename(boardId: id, name: 'after'),
      isA<Ok<void>>(),
    );

    final doc = await boards().doc(id).get();
    expect(doc.data()!['name'], 'after');
    // update()는 넘긴 필드만 쓴다 — 색이 살아 있어야 한다.
    expect(doc.data()!['colorValue'], 0xFF0969DA);
    expect(doc.data()!['updatedAt'], isNotNull);
  });

  test('없는 id로 rename하면 Error를 돌려준다', () async {
    // Firestore의 `update`는 없는 문서에 not-found로 던진다. 가짜도 그렇다.
    expect(
      await repository.rename(boardId: 'ghost', name: 'nope'),
      isA<Error<void>>(),
    );
  });

  test('changeColor는 ARGB int를 쓰고, null이면 색을 지운다', () async {
    final id = await seed(ownerId: 'o1', name: 'picked');

    expect(
      await repository.changeColor(boardId: id, colorValue: 0xFF8250DF),
      isA<Ok<void>>(),
    );
    expect((await boards().doc(id).get()).data()!['colorValue'], 0xFF8250DF);

    expect(
      await repository.changeColor(boardId: id, colorValue: null),
      isA<Ok<void>>(),
    );

    // board_api_model은 `data['colorValue'] as int?`로 읽는다 — 키가 없는
    // 것과 null인 것이 똑같이 null이 된다. 어느 쪽이든 폴백 경로다.
    final cleared = (await boards().doc(id).get()).data()!;
    expect(cleared['colorValue'], isNull);
  });

  test('색을 지운 보드는 색을 고른 적 없는 보드와 구분되지 않는다', () async {
    // 키가 아예 없는 옛 문서.
    await seed(ownerId: 'o1', name: 'never');
    final picked = await seed(ownerId: 'o1', name: 'picked');

    await repository.changeColor(boardId: picked, colorValue: 0xFFCF222E);
    await repository.changeColor(boardId: picked, colorValue: null);

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    final never = loaded.firstWhere((board) => board.name == 'never');
    final reverted = loaded.firstWhere((board) => board.name == 'picked');

    // 해시 폴백은 colorValue == null만 보고 판단한다. 두 보드가 그 지점에서
    // 같아야 "색을 지웠다"가 "색을 고른 적 없다"와 같은 뜻이 된다.
    expect(never.colorValue, isNull);
    expect(reverted.colorValue, isNull);
    expect(reverted.colorValue, never.colorValue);
  });

  test('delete는 그 보드만 지운다', () async {
    final drop = await seed(ownerId: 'o1', name: 'drop');
    await seed(ownerId: 'o1', name: 'keep');
    await seed(ownerId: 'o2', name: 'other owner');

    expect(await repository.delete(drop), isA<Ok<void>>());

    expect((await boards().doc(drop).get()).exists, isFalse);
    final all = await boards().get();
    expect(
      all.docs.map((doc) => doc.data()['name']).toSet(),
      {'keep', 'other owner'},
    );
  });

  test('deleteByOwner는 그 소유자의 보드만 전부 지운다', () async {
    await seed(ownerId: 'o1', name: 'one');
    await seed(ownerId: 'o1', name: 'two');
    await seed(ownerId: 'o2', name: 'other owner');

    expect(await repository.deleteByOwner(ownerId: 'o1'), isA<Ok<void>>());

    final all = await boards().get();
    expect(all.docs.map((doc) => doc.data()['name']), ['other owner']);
  });

  test('deleteByOwner는 500개 한도를 넘겨 끊어 커밋한다', () async {
    // FakeFirebaseFirestore는 한 배치에 500개를 넘기면 실제로 거부하므로,
    // 한 배치에 전부 담는 구현이면 아무것도 지워지지 않는다.
    for (var i = 0; i < 501; i++) {
      await seed(ownerId: 'o1', name: 'b$i');
    }
    await seed(ownerId: 'o2', name: 'other owner');

    expect(await repository.deleteByOwner(ownerId: 'o1'), isA<Ok<void>>());

    final all = await boards().get();
    expect(all.docs.map((doc) => doc.data()['name']), ['other owner']);
  });

  test('watchAll은 변경이 생기면 다시 흘린다', () async {
    final emissions = repository
        .watchAll(ownerId: 'o1')
        .map((boards) => boards.map((board) => board.name).toList());

    final expectation = expectLater(
      emissions,
      emitsInOrder([
        <String>[],
        ['first'],
      ]),
    );

    await Future<void>.delayed(Duration.zero);
    await repository.add(ownerId: 'o1', name: 'first');
    await expectation;
  });

  test('watchAll은 다른 소유자의 보드를 흘리지 않는다', () async {
    await seed(ownerId: 'o2', name: 'not mine');
    await seed(ownerId: 'o1', name: 'mine');

    final first = await repository.watchAll(ownerId: 'o1').first;

    expect(first.map((board) => board.name), ['mine']);
  });
}
