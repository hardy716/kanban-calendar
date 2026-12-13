// [JoinGroupUseCase]는 [InviteRepository.join]을 그대로 돌려준다 — 이
// 파일이 고정하는 것은 "그 위임이 실제로 일어나는가"와 "Ok/Error 둘 다
// 그대로 전달되는가"다. 트랜잭션 자체의 계약(멱등·경쟁 등)은
// `invite_repository_firebase_test.dart`와 `firestore_rules_test/
// rules.test.mjs`가 더 가까이서 검증한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/utils/result.dart';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late InviteRepositoryMemory invites;
  late JoinGroupUseCase useCase;

  setUp(() {
    invites = InviteRepositoryMemory();
    useCase = JoinGroupUseCase(inviteRepository: invites);
  });

  test('유효한 코드로 가입하면 그룹 id를 돌려준다', () async {
    final created = _ok(
      await invites.create(
        groupId: 'g1',
        createdBy: 'u1',
        role: GroupRole.editor,
      ),
    );

    final result = await useCase.call(code: created.code, uid: 'u2');

    expect(result, isA<Ok<String>>());
    expect(_ok(result), 'g1');
  });

  test('없는 코드는 Error를 그대로 전달한다', () async {
    final result = await useCase.call(code: 'NOPE1234', uid: 'u2');

    expect(result, isA<Error<String>>());
    expect((result as Error<String>).error, isA<InviteCodeNotFoundException>());
  });

  test('이미 가입한 사람의 재사용은 멱등하게 성공하고 useCount를 올리지 않는다', () async {
    final created = _ok(
      await invites.create(
        groupId: 'g1',
        createdBy: 'u1',
        role: GroupRole.editor,
        maxUses: 5,
      ),
    );
    await useCase.call(code: created.code, uid: 'u2');

    final second = await useCase.call(code: created.code, uid: 'u2');
    expect(_ok(second), 'g1');

    final after = _ok(await invites.getByCode(created.code));
    expect(after!.useCount, 1);
  });
}
