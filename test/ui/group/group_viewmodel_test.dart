// GroupViewModel — 앱 전역 "지금 보고 있는 그룹"의 계약을 검증한다.
//
// 본뜬 자리는 PeriodScopeViewModel이지만(test/ui/period_scope_viewmodel_test.dart,
// lib/ui/settings/view_models/period_scope_viewmodel.dart), 이 ViewModel은
// 계정에 묶인 데이터를 보므로 한 가지가 다르다 — AuthRepository를 직접
// 듣는다(lib/ui/group/view_models/group_viewmodel.dart의 머리말 참고). 그래서
// 로그인 전/후·계정 전환 시나리오도 여기서 함께 본다.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart' show FakeAuthRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

/// `watchMyGroups` 호출 횟수와 그 스트림의 리스너 존재 여부를 테스트가
/// 직접 쥐는 대역.
///
/// **호출 횟수를 센다** — "그룹을 여러 번 바꿔도 구독이 늘지 않는다"는
/// Task 13 Part 1의 필수 검증은 notifyListeners 관찰로는 증명할 수 없다.
/// `watchMyGroups`를 몇 번 불렀는지, 그 자체를 봐야 한다.
///
/// **`controller.hasListener`로 dispose를 본다** — `_ControlledTaskRepository`
/// (`kanban_viewmodel_test.dart`)·`_ControlledBoardRepository`
/// (`board_list_viewmodel_test.dart`)와 같은 자리다. `ChangeNotifier`가
/// 아니라 평범한 `Stream`이라 리스너 수를 셀 수는 없지만, `hasListener`가
/// 같은 질문("구독자가 아직 남아 있는가")에 같은 방식으로 답한다.
class _ControlledGroupRepository extends GroupRepositoryMemory {
  int watchMyGroupsCallCount = 0;
  final StreamController<List<Group>> controller =
      StreamController<List<Group>>.broadcast();

  @override
  Stream<List<Group>> watchMyGroups({required String uid}) {
    watchMyGroupsCallCount++;
    return controller.stream;
  }
}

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
    settings = InMemorySettingsRepository(selectedBoardScope: const GroupScope('ghost-group'));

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
    settings = InMemorySettingsRepository(selectedBoardScope: GroupScope(group.id));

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

    await viewModel.selectScope(GroupScope(group.id));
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

  test('고른 스코프는 기기에 저장된다 — My도 명시적인 값이다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectScope(GroupScope(group.id));
    expect(settings.selectedBoardScope, GroupScope(group.id));

    // My도 이제 **명시적으로 저장된다.** 예전에는 "저장값을 지운다"가
    // My였는데, 전체가 생기면서 그 자리가 "고른 적 없음" 하나만 뜻하게
    // 됐다(`SettingsRepository.selectedBoardScope`의 dartdoc).
    await viewModel.selectScope(const MyScope());
    expect(settings.selectedBoardScope, const MyScope());
  });

  test('선택된 그룹에서 내 역할을 읽고, My로 돌아가면 역할도 비운다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final group = _ok(await groupRepository.create(ownerId: uid, name: '우리 팀'));
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectScope(GroupScope(group.id));
    await pumpEventQueue();
    expect(viewModel.myRole, GroupRole.admin,
        reason: '그룹을 만든 사람은 즉시 admin 멤버가 된다');

    await viewModel.selectScope(const MyScope());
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

    await viewModel.selectScope(GroupScope(groupA.id));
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

  // ─────────────────────────────────────────────────────────────────
  // Task 13 Part 1 — myRole이 더는 별도 조회가 아니라 스트림에서 직접
  // 유도된다는 것을 "시나리오로" 고정한다. 단위 테스트(getter 호출)가
  // 아니라 실제로 그룹을 선택해 둔 채로 스트림이 같은 그룹을 다른
  // role로 다시 흘리는 상황을 재현한다 — 이것이 강등된 admin이 admin
  // 버튼을 계속 보는 버그의 정확한 재현 조건이다.
  // ─────────────────────────────────────────────────────────────────

  test('필수 검증(Part 1)-1 — 그룹을 바꾸지 않아도 강등이 즉시 반영된다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);

    repo.controller.add([
      Group(
        id: 'g1',
        name: '우리 팀',
        ownerId: uid,
        createdAt: DateTime(2026, 12, 1),
        role: GroupRole.admin,
      ),
    ]);
    await pumpEventQueue();

    await viewModel.selectScope(GroupScope('g1'));
    expect(viewModel.myRole, GroupRole.admin);

    // **그룹을 바꾸지 않은 채로** 같은 멤버 문서가 강등된 상황을
    // 재현한다 — 같은 groupId, role만 editor로 바뀐 스냅샷.
    repo.controller.add([
      Group(
        id: 'g1',
        name: '우리 팀',
        ownerId: uid,
        createdAt: DateTime(2026, 12, 1),
        role: GroupRole.editor,
      ),
    ]);
    await pumpEventQueue();

    expect(viewModel.myRole, GroupRole.editor,
        reason: 'selectGroup을 다시 부르지 않아도 역할이 갱신돼야 한다 — '
            '그래야 admin 전용 UI가 그 자리에서 사라진다');
    expect(viewModel.selectedGroupId, 'g1',
        reason: '역할만 바뀌었을 뿐 그룹 선택 자체는 그대로다');
  });

  test('필수 검증(Part 1)-2 — 승격도 같은 방식으로 즉시 반영된다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);

    Group group(GroupRole role) => Group(
          id: 'g1',
          name: '우리 팀',
          ownerId: uid,
          createdAt: DateTime(2026, 12, 1),
          role: role,
        );

    repo.controller.add([group(GroupRole.editor)]);
    await pumpEventQueue();
    await viewModel.selectScope(GroupScope('g1'));
    expect(viewModel.myRole, GroupRole.editor);

    repo.controller.add([group(GroupRole.admin)]);
    await pumpEventQueue();

    expect(viewModel.myRole, GroupRole.admin,
        reason: '승격도 그룹 전환 없이 그 자리에서 반영돼야 한다');
  });

  test('필수 검증(Part 1)-3 — 그룹을 여러 번 바꿔도 watchMyGroups 구독은 '
      '한 번만 연다', () async {
    await signIn('a@test.com');
    final uid = authRepository.userId!;
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);

    repo.controller.add([
      Group(id: 'g1', name: 'G1', ownerId: uid, createdAt: DateTime(2026, 1, 1), role: GroupRole.admin),
      Group(id: 'g2', name: 'G2', ownerId: uid, createdAt: DateTime(2026, 1, 2), role: GroupRole.viewer),
    ]);
    await pumpEventQueue();

    // 로그인 시점에 이미 한 번 열렸다 — 그룹을 몇 번을 오가도 늘지 않아야
    // 한다는 것이 이 테스트의 핵심이라, 전환 전의 값을 먼저 확인해 둔다.
    expect(repo.watchMyGroupsCallCount, 1);

    await viewModel.selectScope(GroupScope('g1'));
    await viewModel.selectScope(GroupScope('g2'));
    await viewModel.selectScope(const MyScope());
    await viewModel.selectScope(GroupScope('g1'));
    await pumpEventQueue();

    expect(repo.watchMyGroupsCallCount, 1,
        reason: '그룹 전환은 selectedGroupId만 바꿀 뿐, 그룹마다 새 '
            'watchMyGroups 구독을 열지 않는다 — 리스너 수가 그룹 수에 '
            '비례해 느는 누수 유형을 이 값이 바로 잡아낸다');
  });

  test('필수 검증(Part 1)-4 — dispose는 그룹 스트림 구독을 실제로 끊는다'
      '(유발 실패로 증명됨)', () async {
    await signIn('a@test.com');
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    await pumpEventQueue();

    expect(repo.controller.hasListener, isTrue,
        reason: '구독이 걸려 있어야 다음 단정이 "원래 없었다"는 공허한 통과가 '
            '아니다');

    viewModel.dispose();

    // dispose에서 `_groupsSubscription?.cancel()`을 지우고 이 단정을
    // 돌리면 실제로 레드가 뜨는 것을 확인했다(유발 실패) — 그 뒤 원복했다.
    expect(repo.controller.hasListener, isFalse,
        reason: 'dispose가 구독을 끊지 않으면 떠난 화면의 리스너가 계속 '
            '살아남는다 — 이 Task가 두 번 잡았던 누수와 같은 모양이다');
  });

  // 목록 스트림의 실패가 조용했던 버그.
  //
  // 2026-12-14에 실제로 물렸다. 규칙을 막 배포한 직후라 `members`
  // 컬렉션그룹 인덱스가 아직 빌드 중이었고, `watchMyGroups`가 그것 때문에
  // 실패했다. 그런데 `_onStreamError`가 경고 로그만 찍어서 — `_loaded`가
  // false로 굳고, 그 결과 `selectedGroupId`는 계약상 영원히 null이었다.
  // 방금 만든 그룹을 `selectGroup`으로 골라도 아무 일도 일어나지 않았고,
  // 화면에는 오류 표시가 하나도 없었다. 사용자는 그룹이 만들어졌는지조차
  // 알 수 없었다.
  test('목록 스트림이 실패하면 로딩이 끝나고 실패가 드러난다', () async {
    await signIn('a@test.com');
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    expect(viewModel.isLoading, isTrue, reason: '첫 스냅샷 전에는 로딩이다');
    expect(viewModel.loadFailed, isFalse);

    repo.controller.addError(Exception('index not ready'));
    await pumpEventQueue();

    expect(viewModel.loadFailed, isTrue,
        reason: '실패를 상태로 올리지 않으면 화면이 그것을 알 길이 없다');
    expect(viewModel.isLoading, isFalse,
        reason: '"로딩 중"으로 굳으면 selectedGroupId가 영원히 null이 되어 '
            '방금 만든 그룹을 고를 수조차 없다 — 이것이 원래 버그였다');
    expect(viewModel.selectedGroupId, isNull,
        reason: '목록을 모르는 채로 기기에 남은 후보를 믿어서는 안 된다');
  });

  // 전체(All) 스코프.
  //
  // 전역 선택이 `String?` 하나이던 동안에는 null이 곧 My였다. 전체가
  // 생기면서 값 하나로 세 가지를 표현할 수 없게 되어 `BoardScope`로
  // 올렸다 — 자세한 이유는 그 타입의 머리말.
  test('전체를 고르면 scope가 전체가 되고 selectedGroupId는 null로 남는다',
      () async {
    await signIn('a@test.com');
    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    await viewModel.selectScope(const AllScope());

    expect(viewModel.scope, const AllScope());
    expect(viewModel.selectedGroupId, isNull,
        reason: '전체는 "그룹 하나를 보고 있다"가 아니다 — 멤버 관리 버튼처럼 '
            '그룹 전용 UI가 전체에서 켜지면 안 된다');
  });

  test('고른 scope는 기기에 저장되고 다음 실행에서 되살아난다', () async {
    await signIn('a@test.com');
    final first = build();
    await pumpEventQueue();
    await first.selectScope(const AllScope());
    first.dispose();

    final second = build();
    addTearDown(second.dispose);
    await pumpEventQueue();

    expect(second.scope, const AllScope());
  });

  // 전체는 "내 그룹 목록"과 무관하다 — 목록이 비어 있어도 내 보드를
  // 보여주면 되므로, 로딩이 끝나기를 기다릴 이유가 없다. 그룹 후보만
  // 로딩을 기다린다(필수 검증 2).
  test('전체는 로딩 중에도 그대로 쓴다 — 그룹 후보와 달리 목록에 기대지 않는다',
      () async {
    await signIn('a@test.com');
    await settings.setSelectedBoardScope(const AllScope());

    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);
    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    // 비공허성 — 정말로 아직 로딩 중이다.
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.scope, const AllScope());
  });

  test('목록에 없는 그룹이 저장돼 있으면 My로 떨어진다', () async {
    await signIn('a@test.com');
    await settings.setSelectedBoardScope(const GroupScope('없는그룹'));

    final viewModel = build();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    expect(viewModel.scope, const MyScope(),
        reason: '추방·탈퇴로 사라진 그룹은 조용히 My로 떨어진다(필수 검증 1)');
  });

  test('retry()는 구독을 다시 열고, 성공하면 실패 표시가 사라진다', () async {
    await signIn('a@test.com');
    final repo = _ControlledGroupRepository();
    addTearDown(repo.controller.close);

    final viewModel = GroupViewModel(
      groupRepository: repo,
      settingsRepository: settings,
      authRepository: authRepository,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    final callsBefore = repo.watchMyGroupsCallCount;
    repo.controller.addError(Exception('index not ready'));
    await pumpEventQueue();
    expect(viewModel.loadFailed, isTrue);

    viewModel.retry();
    await pumpEventQueue();

    // Firestore 스냅샷 스트림은 오류로 **종료**된다 — 다시 구독하지 않으면
    // 앱을 재시작하는 것 말고 복구할 길이 없다. 그래서 retry가 상태만
    // 비우는 것이 아니라 정말로 `watchMyGroups`를 다시 부르는지 본다.
    expect(repo.watchMyGroupsCallCount, callsBefore + 1,
        reason: 'retry가 구독을 다시 열지 않으면 영원히 복구되지 않는다');
    expect(viewModel.loadFailed, isFalse, reason: '다시 시도하는 동안은 '
        '실패 표시를 내린다 — 실패가 반복되면 다시 선다');

    repo.controller.add([
      Group(
        id: 'g1',
        name: '우리 팀',
        ownerId: 'a@test.com',
        createdAt: DateTime(2026, 12, 1),
        role: GroupRole.admin,
      ),
    ]);
    await pumpEventQueue();

    expect(viewModel.loadFailed, isFalse);
    expect(viewModel.myGroups.map((g) => g.id), ['g1']);
  });
}
