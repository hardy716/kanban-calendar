import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';

/// 그룹과 멤버십의 단일 진실.
///
/// 보드·태스크·히스토리 Repository와 달리 소유자 필터를 메서드 시그니처에
/// 두지 않는다(`watchAll({required String ownerId})` 같은 모양이 아니다) —
/// "내가 속한 그룹"과 "한 그룹의 멤버"는 서로 다른 조회축이라 하나의
/// `ownerId` 파라미터로 묶이지 않는다. 대신 [watchMyGroups]는 `uid`로,
/// [watchMembers]는 `groupId`로 각각 범위를 정한다.
abstract class GroupRepository {
  /// 내가 속한 그룹을 실시간으로 흘린다. 소유자든 멤버든 상관없다 — 그룹에
  /// 멤버 문서가 있으면 "내 그룹"이다.
  Stream<List<Group>> watchMyGroups({required String uid});

  /// 한 그룹의 멤버 전체를 실시간으로 흘린다.
  Stream<List<GroupMember>> watchMembers({required String groupId});

  /// 한 그룹에서 내 역할 1건. 멤버가 아니면 `Ok(null)`이다 — 멤버가 아닌
  /// 것은 오류가 아니라 정상적인 조회 결과다.
  Future<Result<GroupRole?>> myRole({
    required String groupId,
    required String uid,
  });

  /// 그룹을 만든다. 만든 사람이 즉시 admin 멤버가 된다 — 그래야 그 자리에서
  /// 멤버·초대 코드를 관리할 수 있다.
  Future<Result<Group>> create({required String ownerId, required String name});

  Future<Result<void>> rename({required String groupId, required String name});

  /// 그룹 자체를 지운다. 그 안의 보드·태스크·히스토리·멤버 문서는 지우지
  /// **않는다** — `BoardRepository.delete`가 태스크를 지우지 않는 것과 같은
  /// 이유로, 여러 컬렉션에 걸친 연쇄는 UseCase의 몫이다.
  Future<Result<void>> delete(String groupId);

  /// 멤버의 역할을 바꾼다. 멤버가 아니면 오류다.
  Future<Result<void>> setRole({
    required String groupId,
    required String uid,
    required GroupRole role,
  });

  /// 관리자가 멤버를 추방한다.
  Future<Result<void>> removeMember({
    required String groupId,
    required String uid,
  });

  /// 본인이 그룹을 나간다. [removeMember]와 저장소 동작은 같다 — 둘 다 그
  /// 멤버 문서 하나를 지운다. 이름을 가른 이유는 호출부의 의도(추방 대
  /// 자진 탈퇴)를 코드에서 구별하기 위해서다.
  Future<Result<void>> leave({required String groupId, required String uid});
}
