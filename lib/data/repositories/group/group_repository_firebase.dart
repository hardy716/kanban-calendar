import '../shared/retry.dart';
import '../shared/firebase_app_error.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';
import '../../services/firestore_service.dart';
import '../../services/model/group_api_model.dart';
import 'group_repository.dart';

/// [GroupRepository]의 Firebase 구현.
///
/// `groups/{gid}`와 그 하위 컬렉션 `groups/{gid}/members/{uid}`를 함께
/// 다룬다 — 두 컬렉션의 짝이 "그룹 하나"라는 단위를 이루므로 Repository를
/// 쪼개지 않았다(`task_history_repository_firebase.dart`가 `tasks`를 모르는
/// 것과 달리, 여기서는 멤버가 그룹 없이 존재할 수 없다).
///
/// **재시도**: 읽기·`rename`·`setRole`·`removeMember`·`leave`·`delete`는
/// 전부 멱등이라 `withRetry`로 감쌌다 — 같은 값을 다시 쓰거나, 이미 없는
/// 문서를 다시 지우거나, 이미 나간 멤버를 다시 지우는 것은 몇 번을 해도
/// 결과가 같다. [create]만 뺐다 — `TaskRepositoryFirebase.add`와 같은
/// 이유로, 매 시도마다 Firestore가 새 그룹 id를 발급해 재시도가 그룹을
/// 두 개 만든다.
///
/// **[create]는 그룹 문서와 admin 멤버 문서를 한 배치(`WriteBatch`)에
/// 담는다.** 두 문서가 같은 커밋에서 함께 성립하거나 함께 실패해야
/// 한다 — 그룹만 생기고 만든 사람에게 멤버 문서가 없으면 아무도 그
/// 그룹을 관리할 수 없다.
///
/// **이 배치가 `firestore.rules`의 멤버 `create` 규칙을 통과하는 것은
/// `getAfter`/`existsAfter` 덕분이다.** 멤버 `create`는 기본적으로
/// `inviteGrants`(초대 코드 검증)를 요구하는데, 초대장은 admin을 줄 수
/// 없다(Task 4가 editor·viewer로 제한한다). 그래서 규칙에는
/// `isGroupOwnerAfter(gid, uid) && role == 'admin'`이라는 별도 경로가
/// 있다 — **배치가 끝난 뒤의** 상태로 "이 uid가 이 그룹의 소유자인가"를
/// 본다. 일반 `get()`/`exists()`(배치 **이전** 상태)를 썼다면 이 배치 안에서
/// 그룹 문서는 멤버 쓰기가 평가되는 시점에 아직 존재하지 않아 소유자
/// 본인의 부트스트랩도 거부당한다 — 실제로 그렇게 구성해 에뮬레이터로
/// 재현했다. 그 경로는 생성 당시의 `ownerId`로만 열리고(`ownerUnchanged()`가
/// 그 뒤로 고정한다) 결과도 "자기 문서를 admin으로" 하나로만 좁혀 있어,
/// 다른 사람에게 admin을 주는 길로는 쓰이지 않는다.
///
/// 이 설명 없이 규칙의 `getAfter`만 보면 왜 배치 **이후** 시점을 보는지
/// 알 수 없다 — `firestore.rules`의 `isGroupOwnerAfter` 주석과 이 문단이
/// 서로를 가리킨다.
class GroupRepositoryFirebase implements GroupRepository {
  GroupRepositoryFirebase({required FirestoreService firestoreService})
      : _firestore = firestoreService;

  static const String _groupsCollection = 'groups';
  static const String _membersSubcollection = 'members';

  /// WriteBatch 한 번에 담을 수 있는 쓰기 수의 상한. Firestore가 정한 값이다.
  /// [deleteMembers]만 쓴다 — 나머지 쓰기는 문서 하나씩이라 상한을 넘길
  /// 일이 없다.
  static const int _batchLimit = 500;

  final FirestoreService _firestore;
  final Logger _log = Logger('GroupRepositoryFirebase');

  CollectionReference<Map<String, dynamic>> get _groupsRef =>
      _firestore.collection(_groupsCollection);

  CollectionReference<Map<String, dynamic>> _membersRef(String groupId) =>
      _groupsRef.doc(groupId).collection(_membersSubcollection);

  /// `groups/*/members`를 경로와 무관하게 가로지르는 쿼리. "내가 속한
  /// 그룹"은 그룹마다 하나씩 도는 것이 아니라 이 쿼리 하나로 찾는다 —
  /// `request.resource.data.uid == request.auth.uid`만 보는 와일드카드
  /// 규칙(`match /{path=**}/members/{uid}`)이 바로 이 모양의 쿼리를 위해
  /// 있다.
  Query<Map<String, dynamic>> get _allMembers =>
      _firestore.collectionGroup(_membersSubcollection);

  List<GroupMember> _toMembers(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(groupMemberFromFirestore).toList();

  @override
  Stream<List<Group>> watchMyGroups({required String uid}) {
    // collectionGroup 쿼리는 멤버십 문서만 준다 — 그룹 이름 등은 따로
    // 읽어야 한다. 각 groupId를 **단건** get()으로 읽는 것이 핵심이다:
    // `groups/{gid}` 읽기 규칙은 경로 하나(`membershipPath(gid)`)만 보므로
    // 단건 읽기 N번은 스파이크가 측정한 "쿼리 하나 안에서 서로 다른 경로가
    // 쌓이는" 예산과 무관하다 — 그 예산은 **하나의 list 쿼리** 안에서만
    // 적용된다.
    //
    // **멤버 문서에서 읽은 role을 버리지 않고 결과에 함께 실어 보낸다**
    // (`Group.role`의 dartdoc 참고). 이 쿼리는 `where('uid', isEqualTo: uid)`로
    // 이미 "내 멤버 문서"만 보고 있으므로, 각 문서의 `role`이 곧 그
    // 그룹에서의 내 역할이다 — role이 바뀌면 그 문서 자체가 다시 쓰여
    // 이 스트림이 다시 흐르므로, 선택된 그룹을 바꾸지 않아도 역할
    // 변경이 그 자리에서 전달된다.
    return _allMembers
        .where('uid', isEqualTo: uid)
        .snapshots()
        .asyncMap((snapshot) => _groupsFromMemberDocs(snapshot.docs));
  }

  /// [watchMyGroups]의 asyncMap 본문과 [loadMyGroups]가 함께 쓰는 조회.
  /// 멤버 문서 묶음에서 groupId별 role을 뽑고, 각 그룹 문서를 단건으로
  /// 읽어 합친다 — 위 [watchMyGroups]의 주석이 그 이유를 설명한다.
  Future<List<Group>> _groupsFromMemberDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> memberDocs,
  ) async {
    final roleByGroupId = <String, GroupRole>{};
    for (final doc in memberDocs) {
      final member = groupMemberFromFirestore(doc);
      if (member.groupId.isNotEmpty) {
        roleByGroupId[member.groupId] = member.role;
      }
    }
    final groupIds = roleByGroupId.keys.toList();
    if (groupIds.isEmpty) return const <Group>[];

    final docs = await Future.wait(
      groupIds.map((id) => _groupsRef.doc(id).get()),
    );
    final groups =
        docs
            .where((doc) => doc.exists)
            .map(groupFromFirestore)
            .map((group) => group.copyWith(role: roleByGroupId[group.id]))
            .toList();
    groups.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return groups;
  }

  @override
  Future<Result<List<Group>>> loadMyGroups({required String uid}) =>
      withRetry(() async {
        try {
          final snapshot = await _allMembers.where('uid', isEqualTo: uid).get();
          return Result.ok(await _groupsFromMemberDocs(snapshot.docs));
        } on Exception catch (e, s) {
          _log.warning('loadMyGroups failed for $uid', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Stream<List<GroupMember>> watchMembers({required String groupId}) =>
      _membersRef(groupId).snapshots().map(_toMembers);

  @override
  Future<Result<List<GroupMember>>> loadMembers({required String groupId}) =>
      withRetry(() async {
        try {
          final snapshot = await _membersRef(groupId).get();
          return Result.ok(_toMembers(snapshot));
        } on Exception catch (e, s) {
          _log.warning('loadMembers failed for $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<GroupRole?>> myRole({
    required String groupId,
    required String uid,
  }) =>
      withRetry(() async {
        try {
          final doc = await _membersRef(groupId).doc(uid).get();
          if (!doc.exists) return const Result.ok(null);
          return Result.ok(groupMemberFromFirestore(doc).role);
        } on Exception catch (e, s) {
          _log.warning('myRole failed for $groupId/$uid', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<Group>> create({
    required String ownerId,
    required String name,
  }) async {
    try {
      // 자동 id를 미리 받는다 — 그룹 문서와 admin 멤버 문서가 같은 id를
      // 가리켜야 하고, 둘을 한 배치에 담으려면 커밋 전에 id가 있어야 한다.
      final ref = _groupsRef.doc();
      final now = DateTime.now();
      final group = Group(
        id: ref.id,
        name: name,
        ownerId: ownerId,
        createdAt: now,
      );
      final admin = GroupMember(
        uid: ownerId,
        groupId: ref.id,
        role: GroupRole.admin,
        joinedAt: now,
      );

      final batch = _firestore.batch();
      batch.set(ref, group.toFirestore());
      batch.set(_membersRef(ref.id).doc(ownerId), admin.toFirestore());
      await batch.commit();

      return Result.ok(group);
    } on Exception catch (e, s) {
      _log.warning('create failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<void>> rename({
    required String groupId,
    required String name,
  }) =>
      withRetry(() async {
        try {
          await _groupsRef.doc(groupId).update({
            'name': name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('rename failed for $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> delete(String groupId) =>
      withRetry(() async {
        try {
          // 하위 컬렉션(members)은 지우지 않는다 — `GroupRepository.delete`의
          // 계약 그대로, 보드·태스크·히스토리처럼 연쇄 삭제는 UseCase의 몫
          // (Task 15)이다.
          await _groupsRef.doc(groupId).delete();
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('delete failed for $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> setRole({
    required String groupId,
    required String uid,
    required GroupRole role,
  }) =>
      withRetry(() async {
        try {
          await _membersRef(groupId).doc(uid).update({'role': role.name});
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('setRole failed for $groupId/$uid', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> removeMember({
    required String groupId,
    required String uid,
  }) =>
      withRetry(() async {
        try {
          await _membersRef(groupId).doc(uid).delete();
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('removeMember failed for $groupId/$uid', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> leave({
    required String groupId,
    required String uid,
  }) =>
      // 저장소 동작은 removeMember와 같다 — 이름을 가른 이유는 호출부의
      // 의도(추방 대 자진 탈퇴)를 코드에서 구별하기 위해서다
      // (`GroupRepository.leave`의 dartdoc 참고).
      removeMember(groupId: groupId, uid: uid);

  @override
  Future<Result<void>> deleteMembers({
    required String groupId,
    required List<String> uids,
  }) =>
      withRetry(() async {
        try {
          // `GroupRepository.deleteMembers`의 dartdoc 참고 — 소유자의
          // uid를 섞지 않는 것은 호출부의 책임이다. 섞이면 이 배치
          // 전체가 거부된다.
          //
          // WriteBatch는 쓰기 500개까지만 받는다. 상한을 넘겨 담으면
          // 커밋 자체가 거부당해 **아무것도** 지워지지 않으므로 끊어서
          // 커밋한다(`TaskRepositoryFirebase._deleteInBatches`와 같은
          // 패턴).
          for (var i = 0; i < uids.length; i += _batchLimit) {
            final batch = _firestore.batch();
            for (final uid in uids.skip(i).take(_batchLimit)) {
              batch.delete(_membersRef(groupId).doc(uid));
            }
            await batch.commit();
          }
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('deleteMembers failed for group $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });
}
