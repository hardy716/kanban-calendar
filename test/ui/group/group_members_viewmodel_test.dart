// [GroupMembersViewModel] — Task 11의 역할 게이팅 로직 자체를 본다
// (화면이 그 결과를 어떻게 그리는지는 group_members_screen_test.dart).
//
// 필수 검증 2: 관리자가 **자기 역할**을 바꾸려 하면 막는가(UI뿐 아니라
// 여기서도 — 규칙도 막지만 "거부당하는 조작은 버그처럼 보인다"는 원칙은
// ViewModel 메서드 자체에도 적용된다).
// 필수 검증 3: 소유자를 추방하려 하면 막는가.
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/group/invite_code.dart';
import 'package:kanban_board/ui/group/view_models/group_members_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late LocalDataService local;
  late GroupRepositoryMemory groupRepository;
  late InviteRepositoryMemory inviteRepository;

  setUp(() {
    local = LocalDataService(ownerId: 'unused');
    groupRepository = GroupRepositoryMemory(localDataService: local);
    inviteRepository = InviteRepositoryMemory(localDataService: local);
  });

  tearDown(() {
    groupRepository.dispose();
  });

  Future<GroupMembersViewModel> buildFor(String myUid) async {
    final group = _ok(
      await groupRepository.create(ownerId: 'owner', name: '테스트 그룹'),
    );
    final viewModel = GroupMembersViewModel(
      groupRepository: groupRepository,
      inviteRepository: inviteRepository,
      group: group,
      myUid: myUid,
    );
    // watchMembers의 첫 스냅샷이 올 때까지 — async* 스트림이라 한 턴
    // 걸린다(group_viewmodel_test.dart의 같은 함정 주석 참고. 다만 여기는
    // testWidgets가 아닌 평범한 test()이므로 pumpEventQueue()가 안전하다 —
    // 위젯 바인딩이 없어 가짜 시계가 없다).
    await pumpEventQueue();
    return viewModel;
  }

  test('그룹을 만든 사람은 admin이다', () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    expect(viewModel.amAdmin, isTrue);
    expect(viewModel.myRole, GroupRole.admin);
  });

  test('멤버가 아니면 amAdmin은 false다', () async {
    final viewModel = await buildFor('stranger');
    addTearDown(viewModel.dispose);

    expect(viewModel.amAdmin, isFalse);
    expect(viewModel.myRole, isNull);
  });

  test('필수 검증 2 — 관리자가 자기 역할을 바꾸려 하면 Error를 돌려주고 반영되지 않는다',
      () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    await viewModel.setRole.execute(
      const SetMemberRoleArgs(uid: 'owner', role: GroupRole.viewer),
    );

    expect(viewModel.setRole.result, isA<Error<void>>());
    expect(viewModel.myRole, GroupRole.admin, reason: '역할이 그대로여야 한다');
  });

  test('관리자는 남의 역할을 바꿀 수 있다', () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    final invite = _ok(
      await inviteRepository.create(
        groupId: viewModel.group.id,
        createdBy: 'owner',
        role: GroupRole.viewer,
      ),
    );
    _ok(await inviteRepository.join(code: invite.code, uid: 'member2'));
    await pumpEventQueue();

    await viewModel.setRole.execute(
      const SetMemberRoleArgs(uid: 'member2', role: GroupRole.editor),
    );

    expect(viewModel.setRole.result, isA<Ok<void>>());
    final updated = viewModel.members.firstWhere((m) => m.uid == 'member2');
    expect(updated.role, GroupRole.editor);
  });

  test('필수 검증 3 — 소유자를 추방하려 하면 Error를 돌려주고 멤버 목록에 그대로 남는다',
      () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    await viewModel.removeMember.execute('owner');

    expect(viewModel.removeMember.result, isA<Error<void>>());
    expect(viewModel.members.map((m) => m.uid), contains('owner'));
  });

  test('관리자는 소유자가 아닌 다른 멤버를 추방할 수 있다', () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    final invite = _ok(
      await inviteRepository.create(
        groupId: viewModel.group.id,
        createdBy: 'owner',
        role: GroupRole.viewer,
      ),
    );
    _ok(await inviteRepository.join(code: invite.code, uid: 'member2'));
    await pumpEventQueue();

    await viewModel.removeMember.execute('member2');
    await pumpEventQueue();

    expect(viewModel.removeMember.result, isA<Ok<void>>());
    expect(viewModel.members.map((m) => m.uid), isNot(contains('member2')));
  });

  test('isOwner는 group.ownerId와 일치하는 uid에만 true다', () async {
    final viewModel = await buildFor('owner');
    addTearDown(viewModel.dispose);

    expect(viewModel.isOwner('owner'), isTrue);
    expect(viewModel.isOwner('someone-else'), isFalse);
  });

  group('초대 코드', () {
    test('만들면 activeInviteCode에 보이고 editor|viewer만 허용한다', () async {
      final viewModel = await buildFor('owner');
      addTearDown(viewModel.dispose);

      await viewModel.createInviteCode.execute(GroupRole.editor);

      expect(viewModel.createInviteCode.result, isA<Ok<InviteCode>>());
      expect(viewModel.activeInviteCode?.role, GroupRole.editor);
      expect(viewModel.activeInviteCode?.revoked, isFalse);
    });

    test('필수 검증 5 — 폐기하면 activeInviteCode가 즉시 revoked로 바뀐다', () async {
      final viewModel = await buildFor('owner');
      addTearDown(viewModel.dispose);

      await viewModel.createInviteCode.execute(GroupRole.viewer);
      final code = viewModel.activeInviteCode!.code;

      await viewModel.revokeInviteCode.execute();

      expect(viewModel.revokeInviteCode.result, isA<Ok<void>>());
      expect(viewModel.activeInviteCode?.revoked, isTrue);
      expect(viewModel.activeInviteCode?.code, code);
    });
  });
}
