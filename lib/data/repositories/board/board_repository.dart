import '../../../domain/models/board/board.dart';
import '../../../utils/result.dart';

/// 보드 데이터의 단일 진실.
///
/// 보드 삭제와 태스크 삭제를 **묶지 않는다** — 두 Repository는 서로를
/// 몰라야 한다는 것이 공식 가이드의 명시 규칙이다. 그 조합은 UseCase가 한다.
///
/// 소유자 필터도 전부 구현의 몫이다 — Firestore 보안 규칙이 컬렉션 쿼리를
/// 필터만 보고 검증하므로, ownerId 동등 필터가 없는 쿼리는 빈 결과가
/// 아니라 permission-denied로 거부된다.
abstract class BoardRepository {
  Stream<List<Board>> watchAll({required String ownerId});

  Future<Result<List<Board>>> loadAll({required String ownerId});

  Future<Result<Board>> add({required String ownerId, required String name});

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

  /// 소유자의 보드를 모두 지운다. 계정 삭제가 쓴다.
  ///
  /// 태스크까지 지우지는 **않는다** — 두 Repository는 서로를 모른다. 순서를
  /// 정하는 자리는 호출부다(`DeleteAccountViewModel` 머리말 참고).
  Future<Result<void>> deleteByOwner({required String ownerId});
}
