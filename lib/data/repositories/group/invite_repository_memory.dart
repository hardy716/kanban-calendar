import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../../utils/result.dart';
import 'invite_repository.dart';

/// 메모리에만 사는 [InviteRepository]. **데모 빌드가 쓴다.**
///
/// `GroupRepositoryMemory`와 같은 자리다 — 영속하지 않는다.
///
/// **[join]이 실제 멤버 문서를 만들지 않는다.** `GroupRepositoryMemory`의
/// 멤버 맵은 그 클래스의 private 상태라 여기서 손댈 수 없다 — 손대려면
/// 그 클래스를 import해야 하는데, 그러면 두 Repository가 서로를 알게 되어
/// `test/architecture/dependency_rule_test.dart`의 "Repository들은 서로를
/// 모른다"를 어긴다. 그래서 이 구현은 "이미 가입했는가"를 **자기 안의
/// 기록**([_joinedBy])으로만 판정한다 — `InviteRepositoryFirebase`처럼
/// 실제 `groups/{gid}/members/{uid}` 문서와 연동되지는 않는다.
///
/// 지금은 이 간극이 눈에 띄지 않는다 — 데모 빌드는 아직 그룹 보드를
/// 보여주지 않는다(`GroupRepositoryMemory`의 dartdoc 참고). 코드로
/// 참여하는 화면(Task 10, 이 계획 밖)을 데모에 연결할 때는 이 한계를
/// 다시 봐야 한다.
class InviteRepositoryMemory implements InviteRepository {
  final Map<String, InviteCode> _codes = {};

  /// code -> 그 코드로 가입한 uid 집합. [join]의 멱등성 판정에만 쓰인다.
  final Map<String, Set<String>> _joinedBy = {};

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

    // 멱등: 이미 이 코드로 들어온 uid면 성공시키되 useCount는 또 올리지
    // 않는다.
    if (_joinedBy[code]?.contains(uid) ?? false) {
      return Result.ok(invite.groupId);
    }

    final now = DateTime.now();
    if (invite.revoked ||
        invite.useCount >= invite.maxUses ||
        !invite.expiresAt.isAfter(now)) {
      return Result.error(const InviteCodeInvalidException());
    }

    _codes[code] = invite.copyWith(useCount: invite.useCount + 1);
    (_joinedBy[code] ??= {}).add(uid);
    return Result.ok(invite.groupId);
  }
}
