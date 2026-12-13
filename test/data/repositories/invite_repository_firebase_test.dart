// [InviteRepositoryFirebase]가 쓰는 쿼리·트랜잭션의 **모양**을 검증한다.
//
// FakeFirebaseFirestore에 직접 물린다 — `group_repository_firebase_test.dart`와
// 같은 이유로, 공개 메서드를 override한 가짜로는 join()이 정말로
// groups/*/members에 멤버 문서를 쓰는지, inviteCodes의 useCount를 같은
// 트랜잭션 안에서 올리는지를 볼 수 없다.
//
// 검증하지 않는 것: Firestore 보안 규칙. 가짜는 규칙을 모른다 — 권한
// 상승 차단(`hasOnly`)이나 관리자 전용 create/delete는
// `firestore_rules_test/rules.test.mjs`가 에뮬레이터로 검증한다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/utils/result.dart';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

Exception _error<T>(Result<T> result) => switch (result) {
  Ok(:final value) => fail('expected Error but got Ok($value)'),
  Error(:final error) => error,
};

void main() {
  late FakeFirebaseFirestore fake;
  late InviteRepositoryFirebase repository;

  setUp(() {
    fake = FakeFirebaseFirestore();
    repository = InviteRepositoryFirebase(
      firestoreService: FirestoreService(firestore: fake),
    );
  });

  DocumentReference<Map<String, dynamic>> memberRef(
    String groupId,
    String uid,
  ) => fake.collection('groups').doc(groupId).collection('members').doc(uid);

  test('create는 inviteCodes에 문서를 쓰고 코드를 문서 id로 쓴다', () async {
    final invite = _ok(
      await repository.create(
        groupId: 'g1',
        createdBy: 'u1',
        role: GroupRole.editor,
      ),
    );

    final doc = await fake.collection('inviteCodes').doc(invite.code).get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['groupId'], 'g1');
    expect(doc.data()!['role'], 'editor');
    expect(doc.data()!['useCount'], 0);
    expect(doc.data()!['revoked'], isFalse);
    // 문서 id가 이미 코드다 — 필드로 중복 저장하지 않는다.
    expect(doc.data()!.containsKey('code'), isFalse);
  });

  test('getByCode는 방금 만든 코드를 돌려준다', () async {
    final created = _ok(
      await repository.create(
        groupId: 'g1',
        createdBy: 'u1',
        role: GroupRole.viewer,
      ),
    );

    final found = _ok(await repository.getByCode(created.code));
    expect(found, created);
  });

  test('getByCode는 없는 코드에 null을 돌려준다', () async {
    final found = _ok(await repository.getByCode('NOPE1234'));
    expect(found, isNull);
  });

  test('revoke는 revoked 필드만 바꾼다', () async {
    final created = _ok(
      await repository.create(
        groupId: 'g1',
        createdBy: 'u1',
        role: GroupRole.editor,
      ),
    );

    expect(await repository.revoke(created.code), isA<Ok<void>>());

    final doc = await fake.collection('inviteCodes').doc(created.code).get();
    expect(doc.data()!['revoked'], isTrue);
    expect(doc.data()!['role'], 'editor');
  });

  group('join', () {
    test('유효한 코드로 가입하면 멤버 문서가 생기고 useCount가 1 오른다', () async {
      final created = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );

      final groupId = _ok(await repository.join(code: created.code, uid: 'u2'));
      expect(groupId, 'g1');

      final member = await memberRef('g1', 'u2').get();
      expect(member.exists, isTrue);
      expect(member.data()!['role'], 'editor');
      expect(member.data()!['groupId'], 'g1');
      expect(member.data()!['uid'], 'u2');
      // 'code' 필드는 클래스 dartdoc 참고 — 규칙이 request.resource.data.code로
      // 찾아야 해서 쓰기 본문에 포함된다. 영구히 남는다.
      expect(member.data()!['code'], created.code);

      final inviteDoc = await fake
          .collection('inviteCodes')
          .doc(created.code)
          .get();
      expect(inviteDoc.data()!['useCount'], 1);
    });

    test('없는 코드로는 가입하지 못하고 멤버 문서도 생기지 않는다', () async {
      final error = _error(await repository.join(code: 'NOPE1234', uid: 'u2'));
      expect(error, isA<InviteCodeNotFoundException>());

      final member = await memberRef('g1', 'u2').get();
      expect(member.exists, isFalse);
    });

    test('폐기된 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );
      await repository.revoke(created.code);

      final error = _error(
        await repository.join(code: created.code, uid: 'u2'),
      );
      expect(error, isA<InviteCodeInvalidException>());

      final member = await memberRef('g1', 'u2').get();
      expect(member.exists, isFalse);
    });

    test('maxUses를 채운 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          maxUses: 1,
        ),
      );
      _ok(await repository.join(code: created.code, uid: 'u2'));

      final error = _error(
        await repository.join(code: created.code, uid: 'u3'),
      );
      expect(error, isA<InviteCodeInvalidException>());

      final second = await memberRef('g1', 'u3').get();
      expect(second.exists, isFalse);
    });

    test('만료된 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          validFor: const Duration(seconds: -1),
        ),
      );

      final error = _error(
        await repository.join(code: created.code, uid: 'u2'),
      );
      expect(error, isA<InviteCodeInvalidException>());
    });

    // 필수 검증 5: 이미 멤버인 사람의 재사용 — 성공하고 useCount는 그대로다.
    test('이미 멤버인 사람이 같은 코드를 또 쓰면 멱등하게 성공하고 useCount는 그대로다', () async {
      final created = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          maxUses: 5,
        ),
      );
      _ok(await repository.join(code: created.code, uid: 'u2'));

      final secondJoin = _ok(
        await repository.join(code: created.code, uid: 'u2'),
      );
      expect(secondJoin, 'g1');

      final inviteDoc = await fake
          .collection('inviteCodes')
          .doc(created.code)
          .get();
      expect(
        inviteDoc.data()!['useCount'],
        1,
        reason: '재사용은 useCount를 올리지 않는다',
      );
    });

    test('다른 보드·그룹의 멤버 문서를 건드리지 않는다', () async {
      final g1 = _ok(
        await repository.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );
      final g2 = _ok(
        await repository.create(
          groupId: 'g2',
          createdBy: 'u1',
          role: GroupRole.viewer,
        ),
      );

      _ok(await repository.join(code: g1.code, uid: 'u2'));
      _ok(await repository.join(code: g2.code, uid: 'u3'));

      expect((await memberRef('g1', 'u2').get()).exists, isTrue);
      expect((await memberRef('g1', 'u3').get()).exists, isFalse);
      expect((await memberRef('g2', 'u3').get()).exists, isTrue);
      expect((await memberRef('g2', 'u2').get()).exists, isFalse);
    });
  });
}
