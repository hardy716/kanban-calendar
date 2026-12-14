/// 보드 목록이 지금 무엇을 보고 있는가.
///
/// 예전에는 전역 선택이 `String? selectedGroupId` 하나였고 `null`이 곧
/// My였다. "전체"가 생기면서 값 하나로 세 가지를 표현할 수 없게 됐다 —
/// `null`에 "My"와 "전체" 두 뜻을 겹치면 호출부가 그 둘을 구별할 방법이
/// 없다. 그래서 세 경우를 타입으로 가른다.
///
/// `sealed`라 `switch`에 `default`가 없어도 컴파일이 모든 경우를 다뤘음을
/// 보장한다 — 스코프가 하나 더 생기는 날 빠뜨린 자리가 전부 컴파일 오류로
/// 드러난다.
///
/// **값 동등성을 손으로 구현한다.** `freezed`를 쓰지 않은 이유는 이
/// 타입이 생성 코드를 쓸 만큼 크지 않고(필드가 많아야 하나), 저장 문자열
/// 변환이 함께 있어야 읽기 좋기 때문이다. 동등성이 필요한 이유는
/// `GroupViewModel`·`BoardListViewModel`이 "스코프가 **정말** 바뀌었을
/// 때만" 구독을 다시 열기 때문이다 — 참조 동등성이면 같은 스코프에도
/// 매번 스트림을 끊었다 이어 화면이 깜빡인다.
sealed class BoardScope {
  const BoardScope();

  /// 그룹 하나를 보고 있을 때만 그 id. 전체·My는 null이다.
  ///
  /// `GroupViewModel.selectedGroupId`가 이 값을 그대로 돌려준다 — 덕분에
  /// "그룹 하나를 보고 있을 때만 의미가 있는" 기존 호출부(멤버 관리 버튼,
  /// 공개범위 변경 등)는 한 줄도 바뀌지 않는다.
  String? get groupId => null;

  /// 기기에 저장할 문자열. [boardScopeFromStorage]가 되읽는다.
  String toStorage();
}

/// 내 보드와 내가 속한 **모든** 그룹의 보드를 함께 본다.
class AllScope extends BoardScope {
  const AllScope();

  @override
  String toStorage() => 'all';

  @override
  bool operator ==(Object other) => other is AllScope;

  @override
  int get hashCode => 'all'.hashCode;

  @override
  String toString() => 'AllScope()';
}

/// 내 개인 보드만 본다.
class MyScope extends BoardScope {
  const MyScope();

  @override
  String toStorage() => 'my';

  @override
  bool operator ==(Object other) => other is MyScope;

  @override
  int get hashCode => 'my'.hashCode;

  @override
  String toString() => 'MyScope()';
}

/// 그룹 하나만 본다.
class GroupScope extends BoardScope {
  const GroupScope(this.id);

  final String id;

  @override
  String? get groupId => id;

  @override
  String toStorage() => 'group:$id';

  @override
  bool operator ==(Object other) => other is GroupScope && other.id == id;

  @override
  int get hashCode => Object.hash('group', id);

  @override
  String toString() => 'GroupScope($id)';
}

const String _groupPrefix = 'group:';

/// 저장값을 되읽는다.
///
/// **모르는 값은 [MyScope]로 떨어뜨린다.** 기기에 남은 문자열 하나가
/// 깨졌다고 앱이 뜨지 않으면 안 된다. My가 안전한 기본값인 이유는 그것이
/// 그 사람 **자신의** 데이터이기 때문이다 — 남의 그룹 데이터를 잘못
/// 보여줄 위험이 없다(`GroupViewModel.scope`가 모르는 그룹을 My로
/// 떨어뜨리는 것과 같은 규율).
BoardScope boardScopeFromStorage(String? raw) {
  if (raw == null) return const MyScope();
  if (raw == 'all') return const AllScope();
  if (raw == 'my') return const MyScope();
  if (raw.startsWith(_groupPrefix)) {
    final id = raw.substring(_groupPrefix.length);
    // 'group:' 뒤가 비면 가리킬 그룹이 없다 — 그룹 스코프로 만들지 않는다.
    if (id.isNotEmpty) return GroupScope(id);
  }
  return const MyScope();
}
