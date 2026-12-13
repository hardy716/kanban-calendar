/// 앱의 라우트 경로와 이름.
///
/// compass_app의 routing/routes.dart와 같은 모양이다 — enum이 아니라 상수다.
/// go_router가 문자열을 받으므로 변환 단계가 사라진다.
///
/// 경로와 이름을 짝으로 둔다. compass_app은 `go`만 써서 경로 하나로 끝나지만
/// 이 앱의 화면들은 `goNamed`로 이동하므로 이름 쪽도 한 벌 필요하다 — 두
/// 값이 같은 자리에 붙어 있어야 라우트를 옮길 때 한쪽만 고치는 일이 없다.
abstract final class Routes {
  static const loginPath = '/';
  static const loginName = 'login';

  static const boardListPath = '/boards';
  static const boardListName = 'boardList';

  /// 보드 하나를 여는 칸반. `:boardId`는 go_router의 경로 파라미터다.
  ///
  /// 이 라우트는 [boardListPath]의 **자식**이다. 그래서 `/boards/b1`로
  /// 가면 go_router가 보드 목록을 아래에 깔고 칸반을 그 위에 얹는다 —
  /// pop할 것이 생기고, 그래야 iOS의 가장자리 스와이프와 안드로이드의
  /// 시스템 뒤로 가기가 동작한다(`test/routing/back_stack_test.dart`).
  /// 형제 최상위였을 때는 `go`가 스택을 갈아끼워 돌아갈 곳이 없었다.
  ///
  /// 자식 라우트의 경로는 상대적이어야 하므로 [kanbanSubPath]를 따로 둔다.
  /// 바깥에서 쓰는 전체 경로는 그대로 [kanbanPath]·[kanbanOf]다.
  static const kanbanSubPath = ':boardId';
  static const kanbanPath = '$boardListPath/$kanbanSubPath';
  static const kanbanName = 'kanban';

  static const calendarPath = '/calendar';
  static const calendarName = 'calendar';

  /// 그룹 멤버·역할·초대 코드 관리 화면(Task 11). `:groupId`는 [kanbanSubPath]와
  /// 같은 이유로 경로 파라미터다.
  ///
  /// [boardListPath]의 자식이 아니라 [calendarPath]처럼 **최상위**다 — 이
  /// 화면은 보드 목록을 아래에 깔아 둘 이유가 없다(칸반처럼 뒤로 가기가
  /// "그 보드가 속한 목록으로 돌아간다"는 의미를 가지지 않는다).
  static const groupMembersSubPath = ':groupId';
  static const groupMembersPath = '/groups/$groupMembersSubPath/members';
  static const groupMembersName = 'groupMembers';

  static const errorPath = '/error';
  static const errorName = 'error';

  /// 보드 id를 박은 칸반 경로.
  ///
  /// 화면들은 이름(`kanbanName` + pathParameters)으로 이동하므로 이 함수가
  /// 필요한 쪽은 경로를 직접 다루는 코드다(예: 리다이렉트 테스트가 보호된
  /// 위치 하나를 가리킬 때). `:boardId`를 손으로 치환하는 코드가 여기
  /// 한 곳에만 있게 한다.
  static String kanbanOf(String boardId) => '$boardListPath/$boardId';

  /// 그룹 id를 박은 멤버 관리 경로. [kanbanOf]와 같은 이유로 존재한다.
  static String groupMembersOf(String groupId) => '/groups/$groupId/members';
}
