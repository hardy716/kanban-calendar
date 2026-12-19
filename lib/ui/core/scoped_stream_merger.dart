import 'dart:async';

import '../../domain/models/group/board_scope.dart';
import '../../domain/models/group/group.dart';
import '../../domain/models/group/group_role.dart';

/// 지금 스코프가 요구하는 **출처들**을 열고 닫고, 출처별 최신 스냅샷을
/// 하나로 합친다.
///
/// **왜 이런 것이 필요한가.** Firestore는 "개인 OR 그룹"을 한 쿼리로 할 수
/// 없다. 규칙이 그룹 쿼리에 `groupId`·`minRole` 필터를 **요구**하기
/// 때문이다 — 규칙이 읽는 필드는 쿼리가 반드시 제약해야 한다
/// (`firestore.rules`의 `isGroupDoc` 주석). 그래서 전체(All) 스코프는
/// 개인 1개 + 그룹당 1개를 열어 클라이언트에서 합쳐야 하고, 그 일이
/// 보드 목록·달력 태스크·달력 히스토리·달력 보드 네 곳에서 똑같이
/// 필요했다. 네 번째로 베껴 쓰기 전에 한 곳으로 모았다.
///
/// **출처별 스냅샷을 따로 들고 있는 것이 핵심이다.** 한 스트림이 흐를 때
/// 그 목록으로 전체를 덮으면 다른 출처의 항목이 사라진다 — 그룹 보드가
/// 하나 추가됐을 뿐인데 개인 보드가 화면에서 없어지는 식이다.
///
/// **없는 것만 열고 남는 것만 닫는다.** 전부 끊었다 다시 여는 쪽이 코드는
/// 짧지만, 그룹 목록은 `watchMyGroups` 스냅샷마다 흐르므로 그룹이 하나 늘
/// 때마다 모든 스트림이 다시 열려 화면이 깜빡이고 읽기 비용이 두 배가
/// 된다.
class ScopedStreamMerger<T> {
  ScopedStreamMerger({
    required Stream<List<T>> Function() personal,
    required Stream<List<T>> Function(String groupId, GroupRole role) group,
    required void Function() onChanged,
    void Function(String sourceKey, Object error, StackTrace stackTrace)?
        onError,
    int Function(T a, T b)? compare,
  })  : _personal = personal,
        _group = group,
        _onChanged = onChanged,
        _onError = onError,
        _compare = compare;

  /// 개인 출처의 스트림을 만든다. **부를 때마다 새로 만든다** — 같은
  /// 스트림을 돌려줘도 되지만, 달력 히스토리처럼 호출 시점의 기간을
  /// 인자로 넣는 구현이 있어서 호출 자체가 의미를 갖는다.
  final Stream<List<T>> Function() _personal;

  /// 그룹 출처의 스트림을 만든다. [_personal]과 같은 이유로 호출 시점에
  /// 평가된다.
  final Stream<List<T>> Function(String groupId, GroupRole role) _group;

  /// 합친 목록이 바뀔 때마다 불린다. ViewModel의 `notifyListeners`다.
  final void Function() _onChanged;

  /// 출처 하나가 오류로 끝났다. 어느 출처인지 함께 넘긴다 — 전체
  /// 스코프에서는 구독이 여럿이라 "어느 그룹이 거부당했는가"가 로그에
  /// 남아야 추적이 된다.
  ///
  /// **주지 않으면 오류를 삼킨다.** 그래도 잡히지 않은 비동기 오류로
  /// 터지지는 않게 한다 — 스트림 하나가 실패했다고 화면 전체가 죽는 것은
  /// 과한 반응이고, 호출부가 마지막 목록을 유지하는 쪽이 낫다
  /// (`BoardListViewModel._onStreamError`의 계약).
  final void Function(String sourceKey, Object error, StackTrace stackTrace)?
      _onError;

  /// 합친 뒤의 정렬. null이면 출처 순서대로 이어 붙인다.
  final int Function(T a, T b)? _compare;

  final Map<String, StreamSubscription<List<T>>> _subscriptions = {};
  final Map<String, List<T>> _itemsBySource = {};

  /// 각 그룹 출처가 **어떤 역할로** 열렸는가. 역할이 바뀌면 그 쿼리의
  /// `minRole` whereIn 인자가 달라지므로 다시 열어야 한다 — 키만 보면
  /// "이미 열려 있다"고 판단해 강등·승격이 반영되지 않는다. 개인 출처는
  /// null을 담는다.
  final Map<String, GroupRole?> _roleByKey = {};

  List<T> _items = const [];

  /// 개인 보드 출처의 키. 그룹 키는 [_groupPrefix] + 그룹 id라 이것과
  /// 충돌하지 않는다.
  static const String _myKey = 'my';
  static const String _groupPrefix = 'group:';

  /// 합쳐진 목록. 출처가 하나도 없으면 빈 목록이다.
  List<T> get items => _items;

  /// 지금 열려 있는 출처 수. 테스트와 디버깅용이다.
  int get sourceCount => _subscriptions.length;

  /// 스코프에 맞게 구독 집합을 맞춘다 — 없는 것만 열고 남는 것만 닫는다.
  ///
  /// [myGroups]는 전체(All) 스코프에서 "내가 속한 그룹들"이고, [myRole]은
  /// 그룹 하나를 보고 있을 때 그 그룹에서의 내 역할이다.
  void sync(BoardScope scope, List<Group> myGroups, GroupRole? myRole) =>
      _apply(_wanted(scope, myGroups, myRole), reopen: false);

  /// 열려 있던 출처를 **전부 다시 연다.**
  ///
  /// [sync]는 키만 보므로 "같은 출처인데 쿼리 인자가 달라졌다"를 알아채지
  /// 못한다. 달력 히스토리가 그렇다 — 기간(`from`/`to`)이 쿼리에 들어가는데
  /// 출처 키는 그대로다. 기간이 바뀌는 자리에서 이것을 부른다.
  void reopenAll(BoardScope scope, List<Group> myGroups, GroupRole? myRole) =>
      _apply(_wanted(scope, myGroups, myRole), reopen: true);

  /// 지금 스코프가 필요로 하는 출처들 — 키와 그 키의 역할.
  ///
  /// **역할을 모르는 그룹은 뺀다.** `minRole` 필터 없는 그룹 쿼리는 문서
  /// 수와 무관하게 permission-denied다(규칙 스파이크 참고) — 역할이 오면
  /// 호출부가 다시 불러주므로 그때 열린다.
  Map<String, GroupRole?> _wanted(
    BoardScope scope,
    List<Group> myGroups,
    GroupRole? myRole,
  ) {
    switch (scope) {
      case MyScope():
        return {_myKey: null};
      case GroupScope(:final id):
        return myRole == null ? {} : {'$_groupPrefix$id': myRole};
      case AllScope():
        return {
          _myKey: null,
          for (final group in myGroups)
            if (group.role != null) '$_groupPrefix${group.id}': group.role,
        };
    }
  }

  /// **데이터가 실제로 달라졌을 때만 알린다.**
  ///
  /// 구독을 *여는* 것만으로는 합친 목록이 바뀌지 않는다 — 첫 스냅샷이
  /// 와야 바뀌고, 그때는 [_onItems]가 알린다. 여기서도 알리면 스코프가
  /// 바뀔 때마다 알림이 두 번 나가고, "변경 한 번에 알림 한 번"을 세는
  /// 테스트가 깨진다(달력의 모드 전환이 바로 그 자리였다).
  ///
  /// 반대로 출처가 **사라질** 때는 그 자리에서 알려야 한다 — 그룹에서
  /// 빠졌는데 그 그룹의 항목이 화면에 한 프레임이라도 남으면 안 된다.
  void _apply(Map<String, GroupRole?> wanted, {required bool reopen}) {
    var dataChanged = false;

    // 남는 것부터 닫는다. 닫고 열어야 같은 키를 다시 여는 경우(역할 변경,
    // [reopenAll])에 리스너가 겹치지 않는다.
    for (final key in _subscriptions.keys.toList()) {
      final keep = !reopen &&
          wanted.containsKey(key) &&
          _roleByKey[key] == wanted[key];
      if (keep) continue;
      _subscriptions.remove(key)?.cancel();
      _roleByKey.remove(key);
      // 다시 열 출처의 스냅샷은 남겨 둔다 — 새 스냅샷이 올 때까지 화면이
      // 비는 것을 막는다. 정말로 사라지는 출처만 버린다.
      if (!wanted.containsKey(key)) {
        _itemsBySource.remove(key);
        dataChanged = true;
      }
    }

    for (final entry in wanted.entries) {
      if (_subscriptions.containsKey(entry.key)) continue;
      _roleByKey[entry.key] = entry.value;
      _subscriptions[entry.key] = _streamFor(entry.key, entry.value).listen(
        (items) => _onItems(entry.key, items),
        onError: (Object error, StackTrace stackTrace) =>
            _onError?.call(entry.key, error, stackTrace),
      );
    }

    if (dataChanged) _recombine();
  }

  Stream<List<T>> _streamFor(String key, GroupRole? role) {
    if (key == _myKey) return _personal();
    return _group(key.substring(_groupPrefix.length), role!);
  }

  void _onItems(String key, List<T> items) {
    _itemsBySource[key] = items;
    _recombine();
  }

  /// 출처별 최신 스냅샷을 하나로 합친다.
  ///
  /// **정렬은 여기서 한 번만 한다.** 각 스트림은 이미 정렬돼 있지만, 서로
  /// 다른 출처를 이어 붙이면 그 순서가 깨진다.
  void _recombine() {
    final merged = <T>[
      for (final items in _itemsBySource.values) ...items,
    ];
    final compare = _compare;
    if (compare != null) merged.sort(compare);
    _items = merged;
    _onChanged();
  }

  /// 모든 구독을 끊는다. 하나라도 남으면 떠난 화면의 리스너가 계속 돈다.
  void dispose() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _itemsBySource.clear();
    _roleByKey.clear();
  }
}
