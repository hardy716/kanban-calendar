// GroupViewModel — 앱 전역 "지금 보고 있는 그룹"의 계약을 검증한다.
//
// 본뜬 자리는 PeriodScopeViewModel이지만(test/ui/period_scope_viewmodel_test.dart,
// lib/ui/settings/view_models/period_scope_viewmodel.dart), 이 ViewModel은
// 계정에 묶인 데이터를 보므로 한 가지가 다르다 — AuthRepository를 직접
// 듣는다(lib/ui/group/view_models/group_viewmodel.dart의 머리말 참고). 그래서
// 로그인 전/후·계정 전환 시나리오도 여기서 함께 본다.
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart' show FakeAuthRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

/// `Result`에는 `asOkOrNull` 같은 접근자가 없다 — switch로 꺼낸다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('expected Ok but got Error($error)'),
    };

void main() {
  late GroupRepositoryMemory groupRepository;
  late FakeAuthRepository authRepository;
  late InMemorySettingsRepository settings;

  setUp(() {
    groupRepository = GroupRepositoryMemory();
    authRepository = FakeAuthRepository();
    settings = InMemorySettingsRepository();
  });

  tearDown(() {
    groupRepository.dispose();
  });

  GroupViewModel build() => GroupViewModel(
        groupRepository: groupRepository,
        settingsRepository: settings,
        authRepository: authRepository,
      );

  /// 계정 하나를 즉석에서 만들고 로그인한다. 비밀번호는 아무 의미가 없다 —
  /// 이 파일의 관심사는 uid가 바뀔 때 [GroupViewModel]이 어떻게 반응하는가다.
  Future<void> signIn(String email) async {
    authRepository.seedAccount(email: email, password: 'pw-$email');
    final result =
        await authRepository.signIn(email: email, password: 'pw-$email');
    if (result case Error(:final error)) {
      fail('signIn($email) failed: $error');
    }
  }

  test('로그인 전에는 로딩이 끝난 My다 — 구독할 uid가 없다', () async {
    final viewModel = build();
    addTearDown(viewModel.dispose);

    await pumpEventQueue();

    expect(viewModel.isLoading, isFalse,
        reason: '영원히 로딩으로 걸려 있으면 드롭다운이 스피너만 보인다');
    expect(viewModel.myGroups, isEmpty);
    expect(viewModel.selectedGroupId, isNull);
  });

  test('로그인하면 그 uid로 그룹 구독이 시작된다', () async {
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await signIn('a@test.com');
    // 로그인 직후 한 번 더 펌프한다 — `watchMyGroups`의 `async*` 구현이
    // 내부 변경 스트림을 실제로 구독하기까지 미세하게 한 턴이 걸린다.
    // 그 전에 그룹을 만들면 변경 이벤트를 놓치고 첫 스냅샷(빈 목록)에
    // 영원히 머문다 — `GroupRepositoryMemory`(인메모리 대역)에서만 있는
    // 특성이고, Firestore 스트림은 `listen` 즉시 살아 있어 이 창이 없다.
    await pumpEventQueue();
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    await pumpEventQueue();

    expect(viewModel.myGroups.map((g) => g.id), [group.id]);
  });

  test('필수 검증 1 — 저장된 그룹이 내 목록에 없으면 My로 조용히 폴백한다', () async {
    await signIn('a@test.com');
    settings = InMemorySettingsRepository(selectedGroupId: 'ghost-group');

    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.myGroups, isEmpty);
    // 폴백은 오류가 아니다 — selectedGroupId가 조용히 null일 뿐, 던지거나
    // 로그 이상의 무언가를 요구하지 않는다(이 expect 자체가 "안 던진다"는
    // 증거다).
    expect(viewModel.selectedGroupId, isNull);
  });

  test('필수 검증 2 — 그룹 목록이 로딩 중인 동안은 저장된 후보가 있어도 My만 보인다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    settings = InMemorySettingsRepository(selectedGroupId: group.id);

    final viewModel = build();
    addTearDown(viewModel.dispose);

    // pumpEventQueue 전 — watchMyGroups의 첫 스냅샷이 아직 안 왔다.
    // 이 창에서 group.id가 조금이라도 비치면 Task 8 필수 검증 2 위반이다.
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.selectedGroupId, isNull,
        reason: '로딩 중에는 후보가 있어도 My만 보여야 한다');

    await pumpEventQueue();

    // 로딩이 끝나면 그제서야 저장된 후보로 복원된다.
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.selectedGroupId, group.id);
  });

  test('필수 검증 3 — 보고 있던 그룹에서 빠지면(추방·탈퇴) 그 순간 My로 떨어진다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));

    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectGroup(group.id);
    expect(viewModel.selectedGroupId, group.id);

    // 멤버 문서가 사라지는 경로는 추방(removeMember)이든 탈퇴(leave)든
    // 저장소 동작이 같다 — GroupRepository의 dartdoc 참고.
    await groupRepository.leave(groupId: group.id, uid: uid);
    await pumpEventQueue();

    expect(viewModel.myGroups, isEmpty,
        reason: '스트림이 실제로 그 그룹을 뺐다는 증거다 — 공허한 통과를 막는다');
    expect(viewModel.selectedGroupId, isNull);
    expect(viewModel.myRole, isNull);
  });

  test('선택한 그룹은 기기에 저장되고, My를 고르면 그 저장값이 지워진다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectGroup(group.id);
    expect(settings.selectedGroupId, group.id);

    await viewModel.selectGroup(null);
    expect(settings.selectedGroupId, isNull);
  });

  test('선택된 그룹에서 내 역할을 읽고, My로 돌아가면 역할도 비운다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectGroup(group.id);
    await pumpEventQueue();
    expect(viewModel.myRole, GroupRole.admin,
        reason: '그룹을 만든 사람은 즉시 admin 멤버가 된다');

    await viewModel.selectGroup(null);
    await pumpEventQueue();
    expect(viewModel.myRole, isNull, reason: 'My에는 역할 개념이 없다');
  });

  test('계정을 전환하면 이전 계정의 그룹이 한 번도 비치지 않는다', () async {
    await signIn('a@test.com');
    final uidA = authRepository.userId!;
    final groupA =
        _ok(await groupRepository.create(ownerId: uidA, name: 'A의 그룹'));

    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectGroup(groupA.id);
    expect(viewModel.selectedGroupId, groupA.id);

    await authRepository.signOut();
    await pumpEventQueue();
    // 로그아웃 상태는 "로딩 중"이 아니라 확정된 My다.
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.myGroups, isEmpty);
    expect(viewModel.selectedGroupId, isNull);

    await signIn('b@test.com');
    await pumpEventQueue();

    // B 계정은 A의 그룹을 전혀 모른다 — 다른 계정의 그룹이 한 프레임도
    // 비치면 안 된다는 요구를 로그인 세션 전체로 넓힌 것이다.
    expect(viewModel.myGroups, isEmpty);
    expect(viewModel.selectedGroupId, isNull);
  });

  test('dispose는 그룹 스트림 구독과 AuthRepository 리스너를 모두 끊는다', () async {
    final viewModel = build();
    await pumpEventQueue();

    viewModel.dispose();

    // dispose 뒤에 로그인해도 반응하면 안 된다 — 반응한다면
    // AuthRepository 리스너가 안 떼졌다는 뜻이고, dispose된
    // ChangeNotifier의 notifyListeners가 단정을 깬다. 그 예외가 터지지
    // 않고 정상 완료되는 것 자체가 증거다.
    await expectLater(signIn('c@test.com'), completes);
  });
}
