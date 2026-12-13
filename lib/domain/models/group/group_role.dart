/// 그룹 멤버의 역할. `viewer < editor < admin` 순서다.
///
/// **표시 문구를 담지 않는다** — `TaskStatus`(`lib/domain/models/task/
/// task_status.dart`)가 그랬듯, 로케일을 아는 쪽(UI)이 문구를 고른다.
/// 도메인 모델에 'Admin'·'관리자' 같은 영어/한국어 문구가 박히면 다른
/// 언어를 추가할 자리가 없다.
///
/// 저장에는 [Enum.name]을 쓴다(`GroupRole.values.byName`). 값의 **이름**을
/// 바꾸는 것은 Firestore에 이미 저장된 문서(`groups/{gid}/members/{uid}.role`,
/// `boards/{id}.minRole` 등)를 함께 고쳐야 하는 마이그레이션이다.
///
/// 선언 순서가 권한의 오름차순이고(`TaskStatus`가 칸반 열 순서에 선언
/// 순서를 쓰는 것과 같은 자리), [isAtLeast]는 `index` 비교가 아니라 명시적
/// [rank]를 쓴다. 이유는 두 가지다.
///
/// 1. `index`는 선언 순서가 바뀌면 조용히 틀어진다 — 이 파일 안에서는
///    눈에 보이지만, `firestore.rules`의 `roleRank`와의 **일치**는 이
///    파일만 봐서는 알 수 없다.
/// 2. [rank]의 숫자(admin 3 / editor 2 / viewer 1)는 `firestore.rules`의
///    `roleRank`와 **정확히 같다.** 두 숫자가 어긋나면 클라이언트가 보여주는
///    권한과 서버가 실제로 허용하는 권한이 갈린다 — 에디터에게 관리자 전용
///    보드를 보여주거나, 읽을 수 있는 보드를 숨기게 된다.
enum GroupRole {
  viewer,
  editor,
  admin;

  /// `firestore.rules`의 `roleRank`와 같은 숫자다: admin 3 / editor 2 /
  /// viewer 1. 규칙을 고치면 이 숫자도 같이 고쳐야 한다.
  int get rank => switch (this) {
    GroupRole.admin => 3,
    GroupRole.editor => 2,
    GroupRole.viewer => 1,
  };

  /// `this`가 [other]와 같거나 더 높은 권한인가.
  bool isAtLeast(GroupRole other) => rank >= other.rank;

  /// 이 역할로 읽을 수 있는 `minRole` 값의 이름 목록. `where('minRole',
  /// whereIn: ...)` 쿼리에 그대로 쓴다 — viewer → `['viewer']`, editor →
  /// `['viewer','editor']`, admin → 셋 전부. [isAtLeast]와 같은 비교를
  /// 쓰므로 둘이 어긋날 수 없다.
  ///
  /// **모든 그룹 쿼리가 이 함수 하나만 거친다.** 보드·태스크·히스토리
  /// Repository가 각자 이 목록을 조립하면 한 곳만 틀려도 viewer가 admin
  /// 전용 문서를 쿼리로 받아 버린다 — `minRole` 필터는 최적화가 아니라
  /// Firestore 규칙이 요구하는 접근 조건이다(스파이크 참고).
  List<String> get allowedMinRoleNames => [
        for (final role in GroupRole.values)
          if (isAtLeast(role)) role.name,
      ];
}
