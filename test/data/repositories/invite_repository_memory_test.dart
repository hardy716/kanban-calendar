import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/utils/result.dart';

/// `Result`에는 `asOkOrNull` 같은 접근자가 없다 — `switch`나 `as Ok<T>`로
/// 꺼낸다(`group_repository_memory_test.dart`와 같은 규율).
T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

Exception _error<T>(Result<T> result) => switch (result) {
  Ok(:final value) => fail('expected Error but got Ok($value)'),
  Error(:final error) => error,
};

void main() {
  late InviteRepositoryMemory repo;

  setUp(() => repo = InviteRepositoryMemory());

  test('create는 유효한 초대 코드를 만든다', () async {
    final invite = _ok(
      await repo.create(groupId: 'g1', createdBy: 'u1', role: GroupRole.editor),
    );

    expect(invite.groupId, 'g1');
    expect(invite.createdBy, 'u1');
    expect(invite.role, GroupRole.editor);
    expect(invite.useCount, 0);
    expect(invite.revoked, isFalse);
    expect(invite.code.length, inviteCodeLength);
  });

  test('getByCode는 방금 만든 코드를 돌려준다', () async {
    final created = _ok(
      await repo.create(groupId: 'g1', createdBy: 'u1', role: GroupRole.viewer),
    );

    final found = _ok(await repo.getByCode(created.code));
    expect(found, created);
  });

  test('getByCode는 없는 코드에 null을 돌려준다 — 오류가 아니다', () async {
    final found = _ok(await repo.getByCode('NOPE'));
    expect(found, isNull);
  });

  test('revoke는 revoked를 true로 바꾼다', () async {
    final created = _ok(
      await repo.create(groupId: 'g1', createdBy: 'u1', role: GroupRole.editor),
    );

    expect(await repo.revoke(created.code), isA<Ok<void>>());

    final found = _ok(await repo.getByCode(created.code));
    expect(found!.revoked, isTrue);
  });

  test('revoke는 없는 코드에 오류를 돌려준다', () async {
    final result = await repo.revoke('NOPE');
    expect(result, isA<Error<void>>());
  });

  group('join', () {
    test('유효한 코드로 가입하면 그 그룹 id를 돌려주고 useCount가 1 오른다', () async {
      final created = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );

      final groupId = _ok(await repo.join(code: created.code, uid: 'u2'));
      expect(groupId, 'g1');

      final after = _ok(await repo.getByCode(created.code));
      expect(after!.useCount, 1);
    });

    test('없는 코드로는 가입하지 못한다', () async {
      final error = _error(await repo.join(code: 'NOPE', uid: 'u2'));
      expect(error, isA<InviteCodeNotFoundException>());
    });

    test('폐기된 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );
      await repo.revoke(created.code);

      final error = _error(await repo.join(code: created.code, uid: 'u2'));
      expect(error, isA<InviteCodeInvalidException>());
    });

    test('maxUses를 채운 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          maxUses: 1,
        ),
      );
      _ok(await repo.join(code: created.code, uid: 'u2'));

      final error = _error(await repo.join(code: created.code, uid: 'u3'));
      expect(error, isA<InviteCodeInvalidException>());
    });

    test('만료된 코드로는 가입하지 못한다', () async {
      final created = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          validFor: const Duration(seconds: -1),
        ),
      );

      final error = _error(await repo.join(code: created.code, uid: 'u2'));
      expect(error, isA<InviteCodeInvalidException>());
    });

    // 필수 검증: 이미 가입한 사람의 재사용 — 성공하고 useCount는 그대로다.
    test('이미 가입한 사람이 같은 코드를 또 쓰면 멱등하게 성공하고 useCount는 그대로다', () async {
      final created = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
          maxUses: 5,
        ),
      );
      _ok(await repo.join(code: created.code, uid: 'u2'));

      final secondJoin = _ok(await repo.join(code: created.code, uid: 'u2'));
      expect(secondJoin, 'g1');

      final after = _ok(await repo.getByCode(created.code));
      expect(after!.useCount, 1, reason: '재사용은 useCount를 올리지 않는다');
    });

    test('다른 그룹의 코드는 섞이지 않는다', () async {
      final g1 = _ok(
        await repo.create(
          groupId: 'g1',
          createdBy: 'u1',
          role: GroupRole.editor,
        ),
      );
      final g2 = _ok(
        await repo.create(
          groupId: 'g2',
          createdBy: 'u1',
          role: GroupRole.viewer,
        ),
      );

      expect(_ok(await repo.join(code: g1.code, uid: 'u2')), 'g1');
      expect(_ok(await repo.join(code: g2.code, uid: 'u3')), 'g2');
    });
  });
}
