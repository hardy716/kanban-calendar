import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';

/// 보드 데이터의 단일 진실.
///
/// 보드 삭제와 태스크 삭제를 **묶지 않는다** — 두 Repository는 서로를
/// 몰라야 한다는 것이 공식 가이드의 명시 규칙이다. 그 조합은 UseCase가 한다.
///
/// 소유자 필터도 전부 구현의 몫이다 — Firestore 보안 규칙이 컬렉션 쿼리를
/// 필터만 보고 검증하므로, ownerId 동등 필터가 없는 쿼리는 빈 결과가
/// 아니라 permission-denied로 거부된다.
///
/// **개인 메서드와 그룹 메서드는 따로 둔다.** `watchAll`에 `groupId?`를
/// 섞어 "지금 개인인지 그룹인지"를 인자 하나로 가르는 설계는 호출부마다
/// 그 판단을 떠넘기고, 판단이 한 번 틀리면 조용히 남의 그룹 데이터를
/// 긁는다. [watchGroupBoards]가 별도 메서드인 이유다.
abstract class BoardRepository {
  Stream<List<Board>> watchAll({required String ownerId});

  /// 한 그룹의 보드를 실시간으로 흘린다.
  ///
  /// **`groupId` 동등 필터만 건다 — `ownerId` 필터는 걸지 않는다.**
  /// `groupId`가 이미 그 역할을 하고, 그룹 소유 문서의 `ownerId`는
  /// `"group:<gid>"`라는 전송 레이어 표시일 뿐이라 쿼리 조건으로 쓸
  /// 이유가 없다.
  ///
  /// **`minRole` 필터는 접근 조건이지 최적화가 아니다.** 에뮬레이터
  /// 스파이크로 확인된 사실이다 — `minRole` 필터가 없는 그룹 쿼리는
  /// 문서가 하나여도 거부된다(Firestore가 쿼리를 필터만 보고 검증하는데,
  /// 그 필터로는 `minRole`이 없는 기형 문서가 섞일 가능성을 배제하지
  /// 못하기 때문이다). [myRole]을 [GroupRole.allowedMinRoleNames]로
  /// 바꿔 그 필터를 만든다 — 구현이 각자 "이 역할이면 어떤 minRole까지
  /// 보이는가"를 다시 조립하면 한 곳만 틀려도 viewer가 admin 전용
  /// 보드를 받는다.
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  });

  Future<Result<List<Board>>> loadAll({required String ownerId});

  Future<Result<Board>> add({required String ownerId, required String name});

  /// 그룹 보드를 만든다. **관리자만** 부를 수 있어야 한다 —
  /// `firestore.rules`가 이미 그렇게 막고, 호출부(ViewModel)가 UI에서도
  /// 같은 문턱을 걸어야 거부당하는 조작이 버그처럼 보이지 않는다.
  ///
  /// `ownerId`를 받지 않는다 — [groupId]만 받고, `"group:<gid>"` 조립은
  /// 구현(이 인터페이스의 data/repositories 구현체) 안에서
  /// `groupOwnerId(groupId)`로 한다. 호출부(ui/·domain/)가 직접 조립하게
  /// 하면 그 레이어가 `board_api_model.dart`(data/services)를 import해야
  /// 하는데, `ui/`·`domain/`은 `data/services/`를 몰라야 한다는 아키텍처
  /// 규칙(`dependency_rule_test.dart`)을 어긴다.
  Future<Result<Board>> addGroupBoard({
    required String groupId,
    required String name,
    required GroupRole minRole,
  });

  /// 이름만 바꾼다. 색은 [changeColor]가 따로 받는다 — 한 메서드가 둘을
  /// 같이 받으면 이름만 바꾸려다 색 인자를 빠뜨려 색이 지워지는 길이
  /// 생기고, 메서드를 쪼개면 그 버그가 구조적으로 불가능해진다.
  Future<Result<void>> rename({
    required String boardId,
    required String name,
  });

  /// 보드 색을 바꾼다. [colorValue]가 null이면 색을 지워 해시 폴백으로
  /// 되돌린다.
  ///
  /// `Color`가 아니라 ARGB `int?`를 받는다. 저장 표현이 int이고
  /// [Board.colorValue]도 int?여서 변환이 한 번도 끼지 않는다 —
  /// `Color`를 받으면 `toARGB32()`로 좁히는 손실 변환이 Repository 안에
  /// 숨고, 데이터 레이어가 `dart:ui`에 의존하게 된다. 이미 UI(색 선택
  /// 다이얼로그)가 `toARGB32()`를 호출해 int를 넘기므로 호출부도 그대로다.
  Future<Result<void>> changeColor({
    required String boardId,
    required int? colorValue,
  });

  Future<Result<void>> delete(String boardId);

  /// 보드의 공개범위(`minRole`)만 바꾼다. 이름·색은 건드리지 않는다 —
  /// [rename]·[changeColor]가 필드별로 쪼개져 있는 것과 같은 이유다.
  ///
  /// **`SetBoardVisibilityUseCase`가 가장 마지막에 부른다.** 그 UseCase의
  /// 머리말이 설명하는 순서(태스크·히스토리를 먼저, 보드를 나중에)가
  /// 지켜지려면 이 메서드가 그 순서의 "나중" 쪽 단일 쓰기여야 한다 — 이
  /// 메서드 자신이 다른 Repository를 부르면 그 보장이 깨진다.
  Future<Result<void>> changeMinRole({
    required String boardId,
    required GroupRole minRole,
  });

  /// 소유자의 보드를 모두 지운다. 계정 삭제가 쓴다.
  ///
  /// 태스크까지 지우지는 **않는다** — 두 Repository는 서로를 모른다. 순서를
  /// 정하는 자리는 호출부다(`DeleteAccountViewModel` 머리말 참고).
  Future<Result<void>> deleteByOwner({required String ownerId});

  /// 한 그룹의 보드를 전부 지운다. `DeleteGroupWithContentUseCase`가 쓴다
  /// (히스토리·태스크 다음, 멤버·그룹 문서보다 먼저 — 그 클래스의 머리말
  /// 참고).
  ///
  /// **`groupId`를 받지만 쿼리는 `ownerId == groupOwnerId(groupId)`로
  /// 걸지 않는다.** [watchGroupBoards]와 같은 이유로 `minRole` whereIn이
  /// 접근 조건이다 — 그 필터 없이 `ownerId` 동등만으로 쿼리하면 문서가
  /// 있어도 permission-denied로 거부된다(Firestore는 쿼리를 필터만 보고
  /// 검증하는데, `ownerId`가 고정돼도 `groupId`·`minRole`은 필터로
  /// 묶이지 않으므로 규칙의 `hasRole(resource.data.groupId,
  /// resource.data.minRole)`을 증명할 수 없다). [GroupRole.admin]으로
  /// `allowedMinRoleNames`(셋 전부)를 걸어 그 조건을 만족시킨다 — 이
  /// 메서드를 부르는 쪽은 항상 그룹 소유자(=admin)라는 전제다.
  Future<Result<void>> deleteByGroup({required String groupId});
}
