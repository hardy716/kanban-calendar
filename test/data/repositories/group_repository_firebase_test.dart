// [GroupRepositoryFirebase]가 쿼리를 **어떻게 쓰는지**를 검증한다.
//
// FakeFirebaseFirestore에 직접 물린다 — 공개 메서드를 override한 가짜로는
// collectionGroup이 정말로 groups/*/members를 가로지르는지, create가 그룹과
// admin 멤버 문서를 같은 배치에 담는지를 볼 수 없다.
//
// 검증하지 않는 것: Firestore 보안 규칙. 가짜는 규칙을 모른다 — 특히
// [GroupRepositoryFirebase.create]가 만드는 admin 멤버 문서는, 운영
// 규칙에서는 `inviteGrants`가 막는다(초대 코드 없이는 member create가
// 거부된다 — `firestore_rules_test/rules.test.mjs`의 "코드 없이 멤버
// 문서를 만들지 못한다" 참고). 그 거부는 규칙을 아는 에뮬레이터만 재현할
// 수 있고, 이 가짜는 어떤 쓰기든 그냥 받아준다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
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
  late GroupRepositoryFirebase repository;

  setUp(() {
    fake = FakeFirebaseFirestore();
    repository = GroupRepositoryFirebase(
      firestoreService: FirestoreService(firestore: fake),
    );
  });

  CollectionReference<Map<String, dynamic>> members(String groupId) =>
      fake.collection('groups').doc(groupId).collection('members');

  test('create는 그룹 문서와 admin 멤버 문서를 같은 배치에 쓴다', () async {
    final group = _value(
      await repository.create(ownerId: 'u1', name: '우리 팀'),
    );

    expect(group.id, isNotEmpty);
    expect(group.ownerId, 'u1');

    final groupDoc = await fake.collection('groups').doc(group.id).get();
    expect(groupDoc.exists, isTrue);
    expect(groupDoc.data()!['name'], '우리 팀');

    final memberDoc = await members(group.id).doc('u1').get();
    expect(memberDoc.exists, isTrue);
    expect(memberDoc.data()!['role'], 'admin');
    expect(memberDoc.data()!['uid'], 'u1');
    expect(memberDoc.data()!['groupId'], group.id);
  });

  test('myRole은 방금 만든 admin 멤버를 돌려준다', () async {
    final group = _value(
      await repository.create(ownerId: 'u1', name: '그룹'),
    );

    final role = _value(
      await repository.myRole(groupId: group.id, uid: 'u1'),
    );

    expect(role, GroupRole.admin);
  });

  test('myRole은 멤버가 아니면 null이다', () async {
    final group = _value(
      await repository.create(ownerId: 'u1', name: '그룹'),
    );

    final role = _value(
      await repository.myRole(groupId: group.id, uid: 'u2'),
    );

    expect(role, isNull);
  });

  test('watchMembers는 그 그룹의 멤버만 흘린다', () async {
    final g1 = _value(await repository.create(ownerId: 'u1', name: 'g1'));
    await repository.create(ownerId: 'u2', name: 'g2');

    final memberList = await repository.watchMembers(groupId: g1.id).first;

    expect(memberList.map((m) => m.uid), ['u1']);
  });

  test(
    'watchMyGroups는 collectionGroup으로 내가 속한 그룹만 찾는다',
    () async {
      final mine = _value(
        await repository.create(ownerId: 'u1', name: '내 그룹'),
      );
      await repository.create(ownerId: 'u2', name: '남의 그룹');

      final groups = await repository.watchMyGroups(uid: 'u1').first;

      expect(groups.map((g) => g.id), [mine.id]);
    },
  );

  // Task 13 Part 1 — GroupViewModel.myRole이 별도 조회 없이 이 스트림에서
  // 바로 역할을 찾을 수 있으려면, watchMyGroups가 멤버 문서에서 읽은
  // role을 Group.role로 실어 보내야 한다(Group.role의 dartdoc 참고).
  test('watchMyGroups는 각 그룹에 내 role을 함께 실어 보낸다', () async {
    _value(
      await repository.create(ownerId: 'u1', name: '내 그룹'),
    );

    final groups = await repository.watchMyGroups(uid: 'u1').first;

    expect(groups.single.role, GroupRole.admin);
  });

  test('setRole로 역할이 바뀌면 watchMyGroups가 새 role을 돌려준다', () async {
    final group = _value(
      await repository.create(ownerId: 'u1', name: '내 그룹'),
    );
    await repository.setRole(
      groupId: group.id,
      uid: 'u1',
      role: GroupRole.viewer,
    );

    // setRole이 끝난 **뒤에** 구독을 새로 연다 — collectionGroup 스트림이
    // 변경을 실시간으로 밀어주는지는 FakeFirebaseFirestore의 한계 때문에
    // 여기서 증명할 수 없다(바로 위 기존 주석 참고). 이 테스트가 고정하는
    // 것은 그것과 다르다: watchMyGroups의 한 스냅샷이 멤버 문서의 **지금**
    // role을 그대로 반영한다는 것 — GroupViewModel.myRole이 이 값을 바로
    // 쓸 수 있다는 전제가 여기서 성립한다.
    final groups = await repository.watchMyGroups(uid: 'u1').first;

    expect(groups.single.role, GroupRole.viewer);
  });

  // "변경이 생기면 다시 흘린다"는 `watchAll`류와 달리 여기서는 못 고정한다
  // — FakeFirebaseFirestore의 collectionGroup 스트림은 구독을 시작한
  // **시점에 이미 있던** 하위 컬렉션만 추적한다. 구독 뒤에 새로 생긴
  // `groups/{gid}/members` 경로(= 새 그룹 가입)에 대한 쓰기는 가짜의
  // 스트림에 반영되지 않는다(실제로 돌려보니 0건에서 멈춘다) — 운영
  // Firestore의 collectionGroup 리스너는 이 제약이 없다. 가짜 라이브러리의
  // 한계이지 Repository의 결함이 아니므로, "첫 값이 맞는가"(위 두 테스트)
  // 까지만 고정한다.

  test('rename은 이름을 바꾸고 다른 그룹은 건드리지 않는다', () async {
    final g1 = _value(await repository.create(ownerId: 'u1', name: 'before'));
    final g2 = _value(
      await repository.create(ownerId: 'u1', name: 'untouched'),
    );

    expect(
      await repository.rename(groupId: g1.id, name: 'after'),
      isA<Ok<void>>(),
    );

    final groups = await repository.watchMyGroups(uid: 'u1').first;
    final renamed = groups.firstWhere((g) => g.id == g1.id);
    final other = groups.firstWhere((g) => g.id == g2.id);
    expect(renamed.name, 'after');
    expect(other.name, 'untouched');
  });

  test('delete는 그룹 문서만 지운다 — 멤버 하위 컬렉션은 그대로 둔다', () async {
    final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));

    expect(await repository.delete(group.id), isA<Ok<void>>());

    final groupDoc = await fake.collection('groups').doc(group.id).get();
    expect(groupDoc.exists, isFalse);
    // 연쇄 삭제는 UseCase의 몫이다 — `GroupRepository.delete`의 dartdoc
    // 참고. 멤버 문서가 그대로 남아 있어야 그 계약을 지킨 것이다.
    final memberDoc = await members(group.id).doc('u1').get();
    expect(memberDoc.exists, isTrue);
  });

  test('setRole은 그 멤버의 role만 바꾼다', () async {
    final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));

    expect(
      await repository.setRole(
        groupId: group.id,
        uid: 'u1',
        role: GroupRole.viewer,
      ),
      isA<Ok<void>>(),
    );

    final role = _value(
      await repository.myRole(groupId: group.id, uid: 'u1'),
    );
    expect(role, GroupRole.viewer);
  });

  test('removeMember는 그 멤버 문서를 지운다', () async {
    final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));

    expect(
      await repository.removeMember(groupId: group.id, uid: 'u1'),
      isA<Ok<void>>(),
    );

    final memberList = await repository.watchMembers(groupId: group.id).first;
    expect(memberList, isEmpty);
  });

  test('leave는 removeMember와 같은 문서를 지운다', () async {
    final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));

    expect(
      await repository.leave(groupId: group.id, uid: 'u1'),
      isA<Ok<void>>(),
    );

    final memberDoc = await members(group.id).doc('u1').get();
    expect(memberDoc.exists, isFalse);
  });

  // Task 15 — 계정 탈퇴·그룹 삭제 연쇄가 쓰는 1회성 Future 판들.
  group('loadMyGroups / loadMembers / deleteMembers', () {
    test('loadMyGroups는 watchMyGroups의 첫 값과 같다 — 내가 속한 그룹만, role과 함께',
        () async {
      final mine = _value(await repository.create(ownerId: 'u1', name: '내 그룹'));
      await repository.create(ownerId: 'u2', name: '남의 그룹');

      final groups = _value(await repository.loadMyGroups(uid: 'u1'));

      expect(groups.map((g) => g.id), [mine.id]);
      expect(groups.single.role, GroupRole.admin);
    });

    test('loadMembers는 그 그룹의 멤버만 돌려준다', () async {
      final g1 = _value(await repository.create(ownerId: 'u1', name: 'g1'));
      await repository.create(ownerId: 'u2', name: 'g2');

      final memberList = _value(await repository.loadMembers(groupId: g1.id));

      expect(memberList.map((m) => m.uid), ['u1']);
    });

    test('deleteMembers는 넘긴 uid들의 멤버 문서만 지운다', () async {
      final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));
      // u1(소유자·admin) 외에 두 멤버를 직접 심는다 — create()는 admin
      // 하나만 만든다.
      await members(group.id).doc('u2').set({
        'uid': 'u2',
        'groupId': group.id,
        'role': 'editor',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });
      await members(group.id).doc('u3').set({
        'uid': 'u3',
        'groupId': group.id,
        'role': 'viewer',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });

      expect(
        await repository.deleteMembers(groupId: group.id, uids: ['u2', 'u3']),
        isA<Ok<void>>(),
      );

      final remaining = _value(await repository.loadMembers(groupId: group.id));
      // 소유자(u1)의 멤버 문서는 그대로다 — deleteMembers에 넘기지 않았다.
      expect(remaining.map((m) => m.uid), ['u1']);
    });

    test('deleteMembers는 500개 한도를 넘겨 끊어 커밋한다', () async {
      final group = _value(await repository.create(ownerId: 'u1', name: '그룹'));
      final uids = <String>[];
      for (var i = 0; i < 501; i++) {
        final uid = 'member-$i';
        uids.add(uid);
        await members(group.id).doc(uid).set({
          'uid': uid,
          'groupId': group.id,
          'role': 'viewer',
          'joinedAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        });
      }

      expect(
        await repository.deleteMembers(groupId: group.id, uids: uids),
        isA<Ok<void>>(),
      );

      final remaining = _value(await repository.loadMembers(groupId: group.id));
      // u1(소유자)만 남는다 — 501개는 전부 deleteMembers로 넘긴 목록이다.
      expect(remaining.map((m) => m.uid), ['u1']);
    });
  });
}
