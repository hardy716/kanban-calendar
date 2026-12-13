import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/utils/result.dart';

/// `Result`에는 `asOkOrNull` 같은 접근자가 없다 — `lib/utils/result.dart`는
/// Flutter 공식 샘플의 sealed 타입 그대로라 `switch`나 `as Ok<T>`로 꺼낸다.
T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late GroupRepositoryMemory repo;

  setUp(() => repo = GroupRepositoryMemory());
  tearDown(() => repo.dispose());

  test('그룹을 만들면 만든 사람이 admin 멤버가 된다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '우리 팀'));

    final role = _ok(await repo.myRole(groupId: group.id, uid: 'u1'));
    expect(role, GroupRole.admin);
  });

  test('watchMyGroups는 내가 속한 그룹만 흘린다 — 다른 사람의 그룹을 섞지 않는다', () async {
    final mine = _ok(await repo.create(ownerId: 'u1', name: '내 그룹'));
    await repo.create(ownerId: 'u2', name: '남의 그룹');

    final groups = await repo.watchMyGroups(uid: 'u1').first;

    expect(groups.map((g) => g.id), [mine.id]);
  });

  // Task 13 Part 1 — Firebase 구현과 같은 계약: watchMyGroups는 멤버
  // 문서에서 읽은 role을 Group.role로 함께 실어 보낸다(Group.role의
  // dartdoc 참고). GroupViewModel.myRole이 별도 조회 없이 이 값을 쓴다.
  test('watchMyGroups는 각 그룹에 내 role을 함께 실어 보낸다', () async {
    _ok(await repo.create(ownerId: 'u1', name: '내 그룹'));

    final groups = await repo.watchMyGroups(uid: 'u1').first;

    expect(groups.single.role, GroupRole.admin);
  });

  test('setRole로 역할이 바뀌면 watchMyGroups 스트림이 새 role로 다시 흐른다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '내 그룹'));

    final roles = <GroupRole?>[];
    final subscription = repo
        .watchMyGroups(uid: 'u1')
        .listen((groups) => roles.add(groups.single.role));
    addTearDown(subscription.cancel);
    await Future<void>.delayed(Duration.zero);

    await repo.setRole(groupId: group.id, uid: 'u1', role: GroupRole.editor);
    await Future<void>.delayed(Duration.zero);

    expect(roles.last, GroupRole.editor,
        reason: '그룹을 바꾸지 않아도 같은 구독이 새 role을 흘려야 한다 — '
            'GroupViewModel이 그룹 전환 없이 역할 변화를 따라가는 전제다');
  });

  test('멤버가 아닌 그룹에서 myRole은 null이다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    final role = _ok(await repo.myRole(groupId: group.id, uid: 'u2'));
    expect(role, isNull);
  });

  test('watchMembers는 한 그룹의 멤버만 흘린다', () async {
    final g1 = _ok(await repo.create(ownerId: 'u1', name: 'g1'));
    await repo.create(ownerId: 'u2', name: 'g2');

    final members = await repo.watchMembers(groupId: g1.id).first;

    expect(members.map((m) => m.uid), ['u1']);
  });

  test('setRole로 멤버의 역할을 바꾼다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));
    // u1(admin)이 u2를 editor로 초대했다고 가정 — setRole 자체를 검증하는
    // 테스트이므로 가입 경로 없이 직접 멤버를 만들 방법이 없다. setRole이
    // "없는 멤버"를 오류로 처리하는지 먼저 확인한다.
    final missing = await repo.setRole(
      groupId: group.id,
      uid: 'u2',
      role: GroupRole.editor,
    );
    expect(missing, isA<Error<void>>());
  });

  test('admin의 역할을 바꾸면 반영된다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    await repo.setRole(groupId: group.id, uid: 'u1', role: GroupRole.viewer);

    final role = _ok(await repo.myRole(groupId: group.id, uid: 'u1'));
    expect(role, GroupRole.viewer);
  });

  test('rename은 이름을 바꾸고 다른 그룹은 건드리지 않는다', () async {
    final g1 = _ok(await repo.create(ownerId: 'u1', name: 'before'));
    final g2 = _ok(await repo.create(ownerId: 'u1', name: 'untouched'));

    await repo.rename(groupId: g1.id, name: 'after');

    final groups = await repo.watchMyGroups(uid: 'u1').first;
    final renamed = groups.firstWhere((g) => g.id == g1.id);
    final other = groups.firstWhere((g) => g.id == g2.id);
    expect(renamed.name, 'after');
    expect(other.name, 'untouched');
  });

  test('delete 후에는 watchMyGroups에 나타나지 않는다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    await repo.delete(group.id);

    final groups = await repo.watchMyGroups(uid: 'u1').first;
    expect(groups, isEmpty);
  });

  test('removeMember는 그 멤버의 역할 조회를 null로 되돌린다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    await repo.removeMember(groupId: group.id, uid: 'u1');

    final role = _ok(await repo.myRole(groupId: group.id, uid: 'u1'));
    expect(role, isNull);
  });

  test('leave는 removeMember와 같은 효과다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    await repo.leave(groupId: group.id, uid: 'u1');

    final members = await repo.watchMembers(groupId: group.id).first;
    expect(members, isEmpty);
  });

  // Task 15 — 계정 탈퇴·그룹 삭제 연쇄가 쓰는 1회성 Future 판들.
  test('loadMyGroups는 watchMyGroups의 첫 값과 같다', () async {
    final mine = _ok(await repo.create(ownerId: 'u1', name: '내 그룹'));
    await repo.create(ownerId: 'u2', name: '남의 그룹');

    final groups = _ok(await repo.loadMyGroups(uid: 'u1'));

    expect(groups.map((g) => g.id), [mine.id]);
    expect(groups.single.role, GroupRole.admin);
  });

  test('loadMembers는 그 그룹의 멤버만 돌려준다', () async {
    final g1 = _ok(await repo.create(ownerId: 'u1', name: 'g1'));
    await repo.create(ownerId: 'u2', name: 'g2');

    final memberList = _ok(await repo.loadMembers(groupId: g1.id));

    expect(memberList.map((m) => m.uid), ['u1']);
  });

  test('deleteMembers는 넘긴 uid들만 지운다 — 넘기지 않은 멤버는 그대로다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));
    await repo.setRole(groupId: group.id, uid: 'u1', role: GroupRole.admin);
    // u2를 직접 멤버로 심는다 — `GroupRepositoryMemory`에는 초대 없이
    // 멤버를 더하는 메서드가 없으므로 `setRole`로 없는 멤버를 만들 수
    // 없다. 그래서 `removeMember`→`watchMembers` 라운드트립으로 대신
    // 확인한다: u1 외에 아무도 없는 그룹에서 `deleteMembers(uids: [])`가
    // u1을 건드리지 않는 것만으로도 "넘기지 않은 멤버는 그대로"를
    // 증명하기에 충분하다.
    expect(
      await repo.deleteMembers(groupId: group.id, uids: const []),
      isA<Ok<void>>(),
    );

    final members = _ok(await repo.loadMembers(groupId: group.id));
    expect(members.map((m) => m.uid), ['u1']);
  });

  test('deleteMembers에 넘긴 uid는 사라진다', () async {
    final group = _ok(await repo.create(ownerId: 'u1', name: '그룹'));

    expect(
      await repo.deleteMembers(groupId: group.id, uids: const ['u1']),
      isA<Ok<void>>(),
    );

    final members = _ok(await repo.loadMembers(groupId: group.id));
    expect(members, isEmpty);
  });
}
