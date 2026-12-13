import 'dart:async';

import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';
import '../../services/local/local_data_service.dart';
import 'group_repository.dart';

/// 메모리에만 사는 [GroupRepository]. **데모 빌드가 쓴다.**
///
/// `BoardRepositoryMemory`·`TaskHistoryRepositoryMemory`와 같은 자리다 —
/// 영속하지 않는다(새로고침하면 비어 있다). 이 클래스가 존재할 수 있다는
/// 사실이 `GroupRepository`를 추상 타입으로 둔 이유를 증명한다.
///
/// 데모 빌드는 그룹 보드를 함께 보여주지 않는다(그룹 보드 렌더링은 이
/// 계획의 뒤쪽 Task). 그래서 초기 시드 데이터가 없다 — `LocalDataService`가
/// 번들 JSON에서 보드·태스크를 읽어 오는 것과 달리, 그룹은 빈 상태로
/// 시작해 화면에서 만든 것만 보인다.
///
/// **도메인 객체를 그대로 저장한다** — `BoardRepositoryMemory`·
/// `TaskHistoryRepositoryMemory`와 같은 선택이다. 메모리 구현이 전송
/// 형태(Map)로 왕복할 이유가 없다: 저장소가 바뀐 적도, 바뀔 계획도 없다.
///
/// **상태는 [LocalDataService]에 산다 — 이 클래스가 직접 들고 있지
/// 않는다.** `InviteRepositoryMemory.join()`이 실제 멤버 문서를 만들려면
/// 그 상태를 읽고 쓸 수 있어야 하는데, 두 Repository는 서로를 import할 수
/// 없다(`LocalDataService`의 클래스 dartdoc 참고). [localDataService]를
/// 넘기지 않으면 이 인스턴스 전용의 새 [LocalDataService]를 만든다 — 대부분의
/// 테스트(`GroupRepositoryMemory()`)가 그 기본값에 기대어 서로 격리된
/// 상태로 돈다. **데모 배선**(`config/dependencies.dart`)만 명시적으로
/// `InviteRepositoryMemory`와 같은 인스턴스를 나눠 가져 공유를 일으킨다.
class GroupRepositoryMemory implements GroupRepository {
  GroupRepositoryMemory({LocalDataService? localDataService})
      : _local =
            localDataService ?? LocalDataService(ownerId: _unusedOwnerId);

  /// 그룹 상태는 uid별 소유자 필터가 없으므로 [LocalDataService.ownerId]를
  /// 쓰지 않는다 — 이 기본값은 그 필드를 채우기 위한 자리 채움일 뿐이다.
  static const String _unusedOwnerId = 'group-repository-memory-unused-owner';

  final LocalDataService _local;

  Map<String, Group> get _groups => _local.groupsById;
  Map<String, Map<String, GroupMember>> get _membersByGroup =>
      _local.groupMembersByGroupId;

  List<Group> _myGroups(String uid) =>
      _groups.keys
          .where((id) => _membersByGroup[id]?.containsKey(uid) ?? false)
          // 멤버 문서는 있는데 그룹 문서가 없는 경우를 건너뛴다 — 예를
          // 들어 InviteRepositoryMemory가 (이 그룹을 만든 적 없는) 테스트
          // 전용 groupId로 멤버를 만들었을 수 있다. Firestore 구현은 그런
          // 멤버 문서를 `doc.exists`로 걸러내므로(`GroupRepositoryFirebase.
          // watchMyGroups`) 여기서도 같게 맞춘다 — `_groups[id]!`로 바로
          // 단정하면 그 경우 예외가 터진다.
          .where((id) => _groups.containsKey(id))
          // 내 역할을 함께 싣는다(`Group.role`의 dartdoc 참고) — Firebase
          // 구현과 같은 계약이다. `_membersByGroup[id]![uid]!`는 위의
          // `where`가 이미 "uid가 이 그룹의 멤버"임을 확인했으므로 안전하다.
          .map((id) => _groups[id]!.copyWith(role: _membersByGroup[id]![uid]!.role))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<GroupMember> _members(String groupId) =>
      _membersByGroup[groupId]?.values.toList() ?? const <GroupMember>[];

  @override
  Stream<List<Group>> watchMyGroups({required String uid}) async* {
    yield _myGroups(uid);
    yield* _local.groupChanges.stream.map((_) => _myGroups(uid));
  }

  @override
  Future<Result<List<Group>>> loadMyGroups({required String uid}) async =>
      Result.ok(_myGroups(uid));

  @override
  Stream<List<GroupMember>> watchMembers({required String groupId}) async* {
    yield _members(groupId);
    yield* _local.groupChanges.stream.map((_) => _members(groupId));
  }

  @override
  Future<Result<List<GroupMember>>> loadMembers({
    required String groupId,
  }) async =>
      Result.ok(_members(groupId));

  @override
  Future<Result<GroupRole?>> myRole({
    required String groupId,
    required String uid,
  }) async {
    final member = _membersByGroup[groupId]?[uid];
    return Result.ok(member?.role);
  }

  @override
  Future<Result<Group>> create({
    required String ownerId,
    required String name,
  }) async {
    // Firestore가 id를 발급하는 것과 같은 자리다 — `BoardRepositoryMemory.add`
    // 참고. 카운터는 [LocalDataService]가 들고 있다 — 공유 인스턴스를 쓰는
    // 경우에도(지금은 이 Repository만 그룹 id를 발급하므로 아직 충돌할
    // 일은 없지만) id 발급 자리를 하나로 묶어 둔다.
    final id = _local.nextGroupId();
    final group = Group(
      id: id,
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
    );
    _groups[id] = group;

    // 만든 사람이 즉시 admin 멤버가 된다 — 그래야 그 자리에서 멤버·초대
    // 코드를 관리할 수 있다.
    final admin = GroupMember(
      uid: ownerId,
      groupId: id,
      role: GroupRole.admin,
      joinedAt: DateTime.now(),
    );
    (_membersByGroup[id] ??= {})[ownerId] = admin;

    _local.groupChanges.add(null);
    return Result.ok(group);
  }

  @override
  Future<Result<void>> rename({
    required String groupId,
    required String name,
  }) async {
    final group = _groups[groupId];
    if (group == null) {
      return Result.error(Exception('no group $groupId'));
    }
    _groups[groupId] = group.copyWith(name: name, updatedAt: DateTime.now());
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String groupId) async {
    // 보드·태스크·히스토리는 건드리지 않는다 — Repository는 서로를 모른다.
    // 연쇄 삭제는 UseCase의 몫이다(`GroupRepository`의 dartdoc 참고).
    _groups.remove(groupId);
    _membersByGroup.remove(groupId);
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> setRole({
    required String groupId,
    required String uid,
    required GroupRole role,
  }) async {
    final members = _membersByGroup[groupId];
    final member = members?[uid];
    if (members == null || member == null) {
      return Result.error(Exception('no member $uid in group $groupId'));
    }
    members[uid] = member.copyWith(role: role);
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> removeMember({
    required String groupId,
    required String uid,
  }) async {
    _membersByGroup[groupId]?.remove(uid);
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> leave({
    required String groupId,
    required String uid,
  }) async {
    _membersByGroup[groupId]?.remove(uid);
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteMembers({
    required String groupId,
    required List<String> uids,
  }) async {
    final members = _membersByGroup[groupId];
    if (members != null) {
      for (final uid in uids) {
        members.remove(uid);
      }
    }
    _local.groupChanges.add(null);
    return const Result.ok(null);
  }

  /// [_local]이 이 인스턴스 전용 기본값일 때만 실질적으로 끊는다 — 공유
  /// 인스턴스라면 `StreamController.close()`가 멱등이라 두 번 불러도
  /// 안전하다(`LocalDataService.dispose`의 dartdoc 참고).
  void dispose() => _local.dispose();
}
