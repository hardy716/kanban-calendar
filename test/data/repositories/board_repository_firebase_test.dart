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
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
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

  // Plan 03 Task 12 — 그룹 보드 생성·공개범위 변경.
  group('addGroupBoard / changeMinRole', () {
    test('addGroupBoard는 ownerId·groupId·minRole을 전부 심는다', () async {
      final created = _value(await repository.addGroupBoard(
        groupId: 'g1',
        name: 'group board',
        minRole: GroupRole.viewer,
      ));

      expect(created.id, isNotEmpty);
      final doc = (await boards().doc(created.id).get()).data()!;
      // 심은 ownerId가 groupOwnerId와 글자 그대로 같다 —
      // `board_repository_firebase_test.dart`의 다른 라운드트립 테스트와
      // 같은 이유로, 이 문자열을 다시 조립하지 않았는지 확인한다.
      expect(doc['ownerId'], 'group:g1');
      expect(doc['groupId'], 'g1');
      expect(doc['minRole'], 'viewer');
    });

    test('changeMinRole은 minRole만 바꾸고 이름·색은 그대로 둔다', () async {
      final created = _value(await repository.addGroupBoard(
        groupId: 'g1',
        name: 'group board',
        minRole: GroupRole.viewer,
      ));

      expect(
        await repository.changeMinRole(
          boardId: created.id,
          minRole: GroupRole.admin,
        ),
        isA<Ok<void>>(),
      );

      final doc = (await boards().doc(created.id).get()).data()!;
      expect(doc['minRole'], 'admin');
      expect(doc['name'], 'group board');
    });

    test('없는 id로 changeMinRole하면 실패한다', () async {
      expect(
        await repository.changeMinRole(
          boardId: 'ghost',
          minRole: GroupRole.admin,
        ),
        isA<Error<void>>(),
      );
    });
  });

  // Plan 03 Task 7 — 그룹 범위 쿼리.
  //
  // FakeFirebaseFirestore는 보안 규칙을 모른다 — 여기서 통과한다고 해서
  // `minRole` 필터를 뺀 쿼리가 실제 Firestore에서도 통과한다는 뜻이 아니다.
  // 그 거부는 firestore_rules_test(에뮬레이터)만 증명할 수 있다. 이 블록이
  // 보는 것은 "코드가 어떤 모양의 쿼리를 짜는가"(groupId 동등 + minRole
  // whereIn, ownerId 필터 없음)뿐이다.
  //
  // 복합 인덱스도 마찬가지다 — fake_cloud_firestore는 인덱스를 강제하지
  // 않으므로, 아래가 통과해도 그것은 "운영 Firestore에서 인덱스 없이
  // 돈다"는 증거가 아니다. 인덱스는 Task 14가 담당하고 어느 테스트도
  // 검증하지 않는다.
  group('watchGroupBoards', () {
    /// 레포지토리를 거치지 않고 그룹 보드를 심는다. production이 쓰는
    /// `groupOwnerId`로 ownerId를 만든다 — 이 과정 자체가 Task 7이 닫는
    /// 라운드트립의 절반이다(`groupOwnerId`로 쓴 문서가 그 함수가 만든
    /// 태그로 그대로 다시 읽히는지).
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      String name = 'group board',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'name': name,
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      };
      final ref = await boards().add(data);
      return ref.id;
    }

    test('필수 검증 3 — 그룹 쿼리 결과에 개인 보드가 섞이지 않는다', () async {
      await seed(ownerId: 'o1', name: 'personal');
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'group');

      final loaded = await repository
          .watchGroupBoards(groupId: 'g1', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((b) => b.name), ['group']);
    });

    test('필수 검증 4 — 개인 쿼리 결과에 그룹 보드가 섞이지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'group');
      await seed(ownerId: 'o1', name: 'personal');

      final loaded = _value(await repository.loadAll(ownerId: 'o1'));

      expect(loaded.map((b) => b.name), ['personal']);
    });

    test('groupOwnerId 라운드트립 — 심은 ownerId가 groupOwnerId와 글자 그대로 같다', () async {
      final id = await seedGroup(groupId: 'g1', minRole: GroupRole.viewer);

      final doc = await boards().doc(id).get();
      expect(doc.data()!['ownerId'], groupOwnerId('g1'));
      expect(doc.data()!['ownerId'], 'group:g1');
    });

    test('viewer는 viewer 보드만, editor는 viewer·editor를, admin은 전부 받는다',
        () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'v');
      await seedGroup(groupId: 'g1', minRole: GroupRole.editor, name: 'e');
      await seedGroup(groupId: 'g1', minRole: GroupRole.admin, name: 'a');

      final asViewer = await repository
          .watchGroupBoards(groupId: 'g1', myRole: GroupRole.viewer)
          .first;
      expect(asViewer.map((b) => b.name).toSet(), {'v'});

      final asEditor = await repository
          .watchGroupBoards(groupId: 'g1', myRole: GroupRole.editor)
          .first;
      expect(asEditor.map((b) => b.name).toSet(), {'v', 'e'});

      final asAdmin = await repository
          .watchGroupBoards(groupId: 'g1', myRole: GroupRole.admin)
          .first;
      expect(asAdmin.map((b) => b.name).toSet(), {'v', 'e', 'a'});
    });

    test('다른 그룹의 보드는 섞이지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'mine');
      await seedGroup(
        groupId: 'g2',
        minRole: GroupRole.viewer,
        name: 'other group',
      );

      final loaded = await repository
          .watchGroupBoards(groupId: 'g1', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((b) => b.name), ['mine']);
    });
  });

  // Task 15 — 그룹 삭제 연쇄가 쓰는 `deleteByGroup`.
  //
  // `watchGroupBoards`와 같은 경고가 적용된다: FakeFirebaseFirestore는
  // 규칙을 모르므로, 여기서 통과한다고 해서 이 쿼리 모양(`groupId` 동등 +
  // `minRole` whereIn)이 실제 Firestore 규칙을 통과한다는 뜻은 아니다 —
  // 그 증명은 `firestore_rules_test`(에뮬레이터)의 몫이다. 이 블록이 보는
  // 것은 "admin 범위(minRole 셋 전부)로 그 그룹의 보드를 전부 찾아
  // 지우는가"와 "그 범위를 넘지 않는가"뿐이다.
  group('deleteByGroup', () {
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      String name = 'group board',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'name': name,
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      };
      return (await boards().add(data)).id;
    }

    test('그룹의 보드를 공개범위와 무관하게 전부 지운다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'v');
      await seedGroup(groupId: 'g1', minRole: GroupRole.editor, name: 'e');
      await seedGroup(groupId: 'g1', minRole: GroupRole.admin, name: 'a');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await boards()
          .where('groupId', isEqualTo: 'g1')
          .get();
      expect(remaining.docs, isEmpty);
    });

    test('다른 그룹과 개인 보드는 건드리지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'mine');
      await seedGroup(
        groupId: 'g2',
        minRole: GroupRole.viewer,
        name: 'other group',
      );
      await seed(ownerId: 'o1', name: 'personal');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await boards().get();
      expect(
        remaining.docs.map((doc) => doc.data()['name']).toSet(),
        {'other group', 'personal'},
      );
    });

    test('500개 한도를 넘겨 끊어 커밋한다', () async {
      // `deleteByOwner`의 같은 테스트와 같은 수(501) — 한 배치(500)를
      // 하나 넘겨 분할이 실제로 도는지 본다.
      for (var i = 0; i < 501; i++) {
        await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, name: 'b$i');
      }
      await seedGroup(groupId: 'g2', minRole: GroupRole.viewer, name: 'keep');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await boards().get();
      expect(remaining.docs.map((doc) => doc.data()['name']), ['keep']);
    });
  });
}
