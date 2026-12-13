import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../../utils/result.dart';
import '../../services/local/local_data_service.dart';
import 'invite_repository.dart';

/// 메모리에만 사는 [InviteRepository]. **데모 빌드가 쓴다.**
///
/// `GroupRepositoryMemory`와 같은 자리다 — 영속하지 않는다.
///
/// **[join]이 실제 멤버 문서를 만든다.** `GroupRepositoryMemory`의 멤버
/// 맵은 그 클래스의 private 상태였지만, 이제 둘 다 [LocalDataService]가
/// 들고 있는 상태를 가리킨다 — 그 클래스를 import하지 않고도(두 Repository가
/// 서로를 알면 `test/architecture/dependency_rule_test.dart`의 "Repository
/// 구현체를 아는 파일은 `config/dependencies.dart` 하나" 규칙을 어긴다)
/// 같은 멤버십을 본다. [localDataService]를 넘기지 않으면 이 인스턴스
/// 전용의 새 [LocalDataService]를 만든다 — 그러면 `GroupRepositoryMemory`와
/// 상태가 섞이지 않는다(대부분의 단위 테스트가 그 경우다). **데모
/// 배선**만 명시적으로 같은 인스턴스를 나눠 가져, 코드로 참여하면 그
/// 그룹이 드롭다운에 실제로 나타난다.
class InviteRepositoryMemory implements InviteRepository {
  InviteRepositoryMemory({LocalDataService? localDataService})
      : _local =
            localDataService ?? LocalDataService(ownerId: _unusedOwnerId);

  /// [GroupRepositoryMemory._unusedOwnerId]와 같은 이유의 자리 채움 —
  /// 초대 코드 상태는 uid별 소유자 필터를 쓰지 않는다.
  static const String _unusedOwnerId = 'invite-repository-memory-unused-owner';

  final LocalDataService _local;

  final Map<String, InviteCode> _codes = {};

  @override
  Future<Result<InviteCode>> create({
    required String groupId,
    required String createdBy,
    required GroupRole role,
    Duration validFor = const Duration(days: 7),
    int maxUses = 1,
  }) async {
    // 충돌은 사실상 없지만(29^8 조합), 코드는 Firestore가 아니라 우리가
    // 직접 고르므로 겹치면 기존 코드를 덮어쓸 수 있다 — `generateInviteCode`가
    // 이미 쓰인 코드를 돌려줬는지는 확인해야 한다.
    String code;
    do {
      code = generateInviteCode();
    } while (_codes.containsKey(code));

    final invite = InviteCode(
      code: code,
      groupId: groupId,
      role: role,
      createdBy: createdBy,
      expiresAt: DateTime.now().add(validFor),
      maxUses: maxUses,
      useCount: 0,
      revoked: false,
    );
    _codes[code] = invite;
    return Result.ok(invite);
  }

  @override
  Future<Result<InviteCode?>> getByCode(String code) async =>
      Result.ok(_codes[code]);

  @override
  Future<Result<void>> revoke(String code) async {
    final invite = _codes[code];
    if (invite == null) {
      return Result.error(const InviteCodeNotFoundException());
    }
    _codes[code] = invite.copyWith(revoked: true);
    return const Result.ok(null);
  }

  @override
  Future<Result<String>> join({
    required String code,
    required String uid,
  }) async {
    final invite = _codes[code];
    if (invite == null) {
      return Result.error(const InviteCodeNotFoundException());
    }

    // 멱등: 이미 **이 그룹의** 멤버면(어느 코드로 들어왔든) 성공시키되
    // useCount는 또 올리지 않는다 — `InviteRepositoryFirebase.join`의
    // `memberSnap.exists` 분기와 같은 기준이다. 코드별로 가입 이력을 따로
    // 추적하던 옛 구현(`_joinedBy`)은 같은 그룹에 다른 코드로 이미 들어와
    // 있는 사람을 멤버가 아닌 것으로 오판했다 — 이 기준이 더 정확하다.
    final members = _local.groupMembersByGroupId[invite.groupId];
    if (members?.containsKey(uid) ?? false) {
      return Result.ok(invite.groupId);
    }

    final now = DateTime.now();
    if (invite.revoked ||
        invite.useCount >= invite.maxUses ||
        !invite.expiresAt.isAfter(now)) {
      return Result.error(const InviteCodeInvalidException());
    }

    _codes[code] = invite.copyWith(useCount: invite.useCount + 1);
    // 실제 멤버 문서를 만든다 — `GroupRepositoryMemory`가 같은
    // [LocalDataService]를 공유하고 있다면(데모 배선) 이 한 줄이 바로
    // 그 Repository의 `watchMyGroups`/`watchMembers`에도 비친다.
    (_local.groupMembersByGroupId[invite.groupId] ??= {})[uid] = GroupMember(
      uid: uid,
      groupId: invite.groupId,
      role: invite.role,
      joinedAt: now,
    );
    _local.groupChanges.add(null);
    return Result.ok(invite.groupId);
  }
}
