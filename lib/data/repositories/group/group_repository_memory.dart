import 'dart:async';

import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';
import '../../services/model/group_api_model.dart';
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
/// **도메인 객체가 아니라 `group_api_model.dart`의 전송 형태(Map)로
/// 저장한다.** 다른 메모리 Repository(`BoardRepositoryMemory` 등)와 다른
/// 선택인데, 이유가 있다 — 이 계획은 보안 규칙이 아직 없다는 이유로
/// `GroupRepositoryFirebase`를 의도적으로 미루는데, 그러면
/// `group_api_model.dart`의 `groupFromData`·`toFirestore` 등을 부르는 lib/
/// 코드가 하나도 없어 `dependency_rule_test.dart`의 도달성 검사(모든
/// lib/ 파일이 진입점에서 닿아야 한다)에 걸린다. 여기서 실제로 왕복시키면
/// 그 매핑 코드가 데모 빌드에서 정말로 돌아가면서 도달성도 채워지고,
/// Firebase 구현이 나중에 들어왔을 때 두 구현이 **완전히 같은** 매핑
/// 함수를 공유한다는 것도 보장된다.
class GroupRepositoryMemory implements GroupRepository {
  /// 그룹 id → 전송 형태 문서.
  final Map<String, Map<String, dynamic>> _groups = {};

  /// 그룹 id → (uid → 전송 형태 멤버 문서). 바깥 맵이 그룹별 격리를, 안쪽
  /// 맵이 "멤버당 문서 하나"(uid가 문서 id)를 맡는다.
  final Map<String, Map<String, Map<String, dynamic>>> _membersByGroup = {};

  /// 쓰기가 일어날 때마다 흘려 두 watch 스트림을 다시 내보낸다.
  /// `BoardRepositoryMemory`의 `_changes`와 같은 자리다.
  final StreamController<void> _changes = StreamController<void>.broadcast(
    sync: true,
  );

  int _nextId = 1;

  Group _groupOf(String id) => groupFromData(id, _groups[id]!);

  GroupMember _memberOf(String groupId, String uid) =>
      groupMemberFromData(uid, _membersByGroup[groupId]![uid]!);

  List<Group> _myGroups(String uid) =>
      _groups.keys
          .where((id) => _membersByGroup[id]?.containsKey(uid) ?? false)
          .map(_groupOf)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<GroupMember> _members(String groupId) =>
      (_membersByGroup[groupId]?.keys.toList() ?? const <String>[])
          .map((uid) => _memberOf(groupId, uid))
          .toList();

  @override
  Stream<List<Group>> watchMyGroups({required String uid}) async* {
    yield _myGroups(uid);
    yield* _changes.stream.map((_) => _myGroups(uid));
  }

  @override
  Stream<List<GroupMember>> watchMembers({required String groupId}) async* {
    yield _members(groupId);
    yield* _changes.stream.map((_) => _members(groupId));
  }

  @override
  Future<Result<GroupRole?>> myRole({
    required String groupId,
    required String uid,
  }) async {
    final data = _membersByGroup[groupId]?[uid];
    if (data == null) return const Result.ok(null);
    return Result.ok(groupMemberFromData(uid, data).role);
  }

  @override
  Future<Result<Group>> create({
    required String ownerId,
    required String name,
  }) async {
    // Firestore가 id를 발급하는 것과 같은 자리다 — `BoardRepositoryMemory.add`
    // 참고.
    final id = 'mem-group-${_nextId++}';
    final group = Group(
      id: id,
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
    );
    _groups[id] = group.toFirestore();

    // 만든 사람이 즉시 admin 멤버가 된다 — 그래야 그 자리에서 멤버·초대
    // 코드를 관리할 수 있다.
    final admin = GroupMember(
      uid: ownerId,
      groupId: id,
      role: GroupRole.admin,
      joinedAt: DateTime.now(),
    );
    (_membersByGroup[id] ??= {})[ownerId] = admin.toFirestore();

    _changes.add(null);
    return Result.ok(_groupOf(id));
  }

  @override
  Future<Result<void>> rename({
    required String groupId,
    required String name,
  }) async {
    if (_groups[groupId] == null) {
      return Result.error(Exception('no group $groupId'));
    }
    final renamed = _groupOf(
      groupId,
    ).copyWith(name: name, updatedAt: DateTime.now());
    _groups[groupId] = renamed.toFirestore();
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String groupId) async {
    // 보드·태스크·히스토리는 건드리지 않는다 — Repository는 서로를 모른다.
    // 연쇄 삭제는 UseCase의 몫이다(`GroupRepository`의 dartdoc 참고).
    _groups.remove(groupId);
    _membersByGroup.remove(groupId);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> setRole({
    required String groupId,
    required String uid,
    required GroupRole role,
  }) async {
    final members = _membersByGroup[groupId];
    if (members == null || members[uid] == null) {
      return Result.error(Exception('no member $uid in group $groupId'));
    }
    final updated = _memberOf(groupId, uid).copyWith(role: role);
    members[uid] = updated.toFirestore();
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> removeMember({
    required String groupId,
    required String uid,
  }) async {
    _membersByGroup[groupId]?.remove(uid);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> leave({
    required String groupId,
    required String uid,
  }) async {
    _membersByGroup[groupId]?.remove(uid);
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}
