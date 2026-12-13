import 'dart:math';

import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../../utils/result.dart';

/// 초대 코드의 알파벳. 혼동되는 문자 네 개(`O`·`0`·`I`·`1`)를 뺀
/// 대문자+숫자다.
///
/// 코드는 사람이 **소리 내 읽고, 화면 캡처로 보고, 손으로 입력한다** —
/// 그 세 경로 전부에서 `O`와 `0`, `I`와 `1`은 구별되지 않는다. 8자인
/// 이유는 `docs/superpowers/plans/2026-12-13-03-groups.md` Task 4의
/// 계약이다.
const String _inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// 초대 코드 길이.
const int inviteCodeLength = 8;

/// **`Random.secure()`를 쓴다.** 추측 가능한 코드는 그룹에 들어가는
/// 열쇠다 — 의사난수(`Random()`, 시드가 예측 가능한)로는 안 된다.
final Random _secureRandom = Random.secure();

/// 초대 코드를 하나 생성한다.
///
/// [InviteRepository]의 두 구현(`InviteRepositoryMemory`·
/// `InviteRepositoryFirebase`)이 이 함수 하나를 공유한다 — 코드를 만드는
/// 자리를 하나로 묶어야 알파벳이나 난수원이 한쪽에서만 바뀌는 사고를
/// 막는다.
String generateInviteCode() => String.fromCharCodes(
  Iterable.generate(
    inviteCodeLength,
    (_) => _inviteCodeAlphabet.codeUnitAt(
      _secureRandom.nextInt(_inviteCodeAlphabet.length),
    ),
  ),
);

/// 코드 자체가 존재하지 않는다.
class InviteCodeNotFoundException implements Exception {
  const InviteCodeNotFoundException();

  @override
  String toString() => 'InviteCodeNotFoundException: 존재하지 않는 초대 코드';
}

/// 코드는 있지만 쓸 수 없다 — 폐기·만료·사용 횟수 초과 중 하나.
///
/// **일부러 셋을 구분하지 않는다.** Task 10(UI, 이 계획 밖)의 계약은
/// "만료됨"과 "없는 코드"를 구분하지 않는 쪽을 택한다 — 구분하면 코드의
/// 존재 여부 자체가 새어 나간다. 그 결정을 이 레이어까지 끌어올려 둔다:
/// Repository가 세 원인을 각각 다른 타입으로 돌려주면 그 위 어느 계층이든
/// 실수로 구분해 보여줄 길이 열린다.
class InviteCodeInvalidException implements Exception {
  const InviteCodeInvalidException();

  @override
  String toString() => 'InviteCodeInvalidException: 유효하지 않은 초대 코드';
}

/// 초대 코드의 단일 진실.
abstract class InviteRepository {
  /// 그룹 관리자가 초대 코드를 만든다.
  ///
  /// [role]은 editor|viewer만 — 초대로 admin을 줄 수 없다는 계약은
  /// `firestore.rules`의 `inviteCodes` create 규칙이 강제한다. 여기서
  /// 다시 검증하지 않는 이유는 `GroupRepository.create`의 dartdoc과 같은
  /// 원칙이다: 서버가 유일한 진실이어야 클라이언트 중복 검증이 둘을
  /// 어긋나게 할 일이 없다.
  Future<Result<InviteCode>> create({
    required String groupId,
    required String createdBy,
    required GroupRole role,
    Duration validFor = const Duration(days: 7),
    int maxUses = 1,
  });

  /// 코드 1건을 읽는다. 없으면 `Ok(null)`이다 — 없는 코드는 오류가 아니라
  /// 정상적인 조회 결과다.
  Future<Result<InviteCode?>> getByCode(String code);

  /// 관리자가 코드를 폐기한다. `revoked`만 바뀐다 —
  /// `firestore.rules`의 `inviteCodes` update 규칙이 관리자에게 그 필드
  /// 하나만 허용한다(`diff(...).affectedKeys().hasOnly(['revoked'])`).
  Future<Result<void>> revoke(String code);

  /// 코드로 그룹에 가입한다. **트랜잭션**이다: 코드를 다시 확인하고,
  /// 멤버 문서를 만들고, `useCount`를 올린다.
  ///
  /// 이미 멤버라면 멱등하게 성공하고 `useCount`는 올리지 않는다 — 두 번
  /// 눌렀다고 오류를 보이는 것은 혼란스럽고, 멤버 문서 id가 uid라 중복이
  /// 생기지도 않는다.
  ///
  /// 성공하면 가입한 그룹의 id를 돌려준다.
  Future<Result<String>> join({required String code, required String uid});
}
