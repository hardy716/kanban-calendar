import 'package:logging/logging.dart';

import '../../../data/repositories/group/invite_repository.dart';
import '../../../utils/result.dart';

/// 초대 코드로 그룹에 가입한다.
///
/// `DeleteBoardWithTasksUseCase`(UseCase를 두는 첫 번째 조건: Repository
/// 여럿의 데이터를 합친다)와 달리, 여기서는 [InviteRepository] **하나만**
/// 받는다. 코드 재확인 → 멤버 문서 생성 → `useCount` 증가는 하나의
/// Firestore 트랜잭션으로 묶여야 하는데, 멤버십 생성이 `GroupRepository`의
/// 공개 계약(`create`·`rename`·`delete`·`setRole`·`removeMember`·`leave`)에
/// 없다 — 애초에 초대 코드 검증과 분리할 수 없는 쓰기라 `InviteRepository.join`
/// 쪽에 통째로 넣었다(그 이유는 `InviteRepositoryFirebase`의 dartdoc
/// 참고). 그래서 이 UseCase가 두 Repository를 걸칠 일이 없다 — 걸칠
/// 것을 만들면 오히려 트랜잭션의 원자성을 UseCase가 보장할 수 없는 두
/// 조각으로 쪼개는 셈이 된다.
///
/// 그럼에도 UseCase로 둔 이유: 화면(Task 10, 이 계획 밖)이 바라보는
/// 도메인 진입점을 `InviteRepository`라는 전송 상세가 아니라 "그룹에
/// 가입한다"는 동작으로 이름 붙이고, 실패를 로그로 남기는 자리를
/// 하나로 둔다.
class JoinGroupUseCase {
  JoinGroupUseCase({required InviteRepository inviteRepository})
    : _invites = inviteRepository;

  final InviteRepository _invites;
  final Logger _log = Logger('JoinGroupUseCase');

  Future<Result<String>> call({
    required String code,
    required String uid,
  }) async {
    final result = await _invites.join(code: code, uid: uid);
    switch (result) {
      case Error<String>():
        _log.info('join failed for code $code: ${result.error}');
      case Ok<String>():
        break;
    }
    return result;
  }
}
