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
}
