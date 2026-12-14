// 보드 목록이 지금 무엇을 보고 있는가 — 전체/My/그룹.
//
// 예전에는 `String? selectedGroupId` 하나였고 null이 곧 My였다. "전체"가
// 생기면서 값 하나로 세 가지를 표현할 수 없게 됐다 — null에 "My"와 "전체"
// 두 뜻을 겹치면 호출부가 그것을 구별할 방법이 없다.
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';

void main() {
  test('groupId는 그룹 스코프일 때만 값을 준다', () {
    expect(const AllScope().groupId, isNull);
    expect(const MyScope().groupId, isNull);
    expect(const GroupScope('g1').groupId, 'g1');
  });

  test('같은 값이면 같다 — ViewModel이 "정말 바뀌었을 때만" 다시 구독하는 데 쓴다', () {
    expect(const GroupScope('g1'), const GroupScope('g1'));
    expect(const AllScope(), const AllScope());
    expect(const MyScope(), const MyScope());
    expect(const AllScope() == const MyScope(), isFalse);
    expect(const GroupScope('g1') == const GroupScope('g2'), isFalse);
  });

  test('해시도 값으로 같다 — Map/Set 키로 쓸 수 있어야 한다', () {
    expect(const GroupScope('g1').hashCode, const GroupScope('g1').hashCode);
    // 집합 리터럴에 같은 값을 직접 적으면 `equal_elements_in_set` 린트가
    // 먼저 잡는다 — 여기서 보려는 것은 **런타임**의 중복 제거이므로
    // 리스트를 거쳐 만든다.
    expect(<BoardScope>[AllScope(), AllScope()].toSet().length, 1);
    expect(<BoardScope>[GroupScope('g1'), GroupScope('g1')].toSet().length, 1);
    expect(<BoardScope>[MyScope(), AllScope()].toSet().length, 2);
  });

  test('기기에 저장할 문자열로 오가며 값을 잃지 않는다', () {
    for (final scope in <BoardScope>[
      AllScope(),
      MyScope(),
      GroupScope('g1'),
    ]) {
      expect(boardScopeFromStorage(scope.toStorage()), scope,
          reason: '$scope 가 왕복에서 바뀌었다');
    }
  });

  test('모르는 값은 My로 떨어뜨린다 — 저장값이 깨져도 앱은 떠야 한다', () {
    expect(boardScopeFromStorage(null), const MyScope());
    expect(boardScopeFromStorage(''), const MyScope());
    expect(boardScopeFromStorage('무엇인가'), const MyScope());
    // 'group:' 뒤가 비면 가리킬 그룹이 없다 — 그룹 스코프로 만들지 않는다.
    expect(boardScopeFromStorage('group:'), const MyScope());
  });
}
