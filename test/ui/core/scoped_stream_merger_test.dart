// 스코프가 요구하는 출처들을 열고 닫고, 출처별 최신 스냅샷을 합친다.
//
// 보드 목록이 손으로 들고 있던 로직을 뽑아낸 것이다. 달력이 태스크·
// 히스토리·보드 세 가지에 같은 일을 또 해야 해서, 네 번째로 베껴 쓰기
// 전에 한 곳으로 모았다.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/ui/core/scoped_stream_merger.dart';

Group _g(String id) => Group(
      id: id,
      name: id,
      ownerId: 'u1',
      createdAt: DateTime(2026, 1, 1),
      role: GroupRole.editor,
    );

void main() {
  late Map<String, StreamController<List<int>>> controllers;
  late int personalOpens;
  late int groupOpens;
  late int notifications;
  late ScopedStreamMerger<int> merger;

  StreamController<List<int>> controllerFor(String key) =>
      controllers.putIfAbsent(
        key,
        () => StreamController<List<int>>.broadcast(),
      );

  setUp(() {
    controllers = {};
    personalOpens = 0;
    groupOpens = 0;
    notifications = 0;
    merger = ScopedStreamMerger<int>(
      personal: () {
        personalOpens++;
        return controllerFor('my').stream;
      },
      group: (groupId, role) {
        groupOpens++;
        return controllerFor('group:$groupId').stream;
      },
      onChanged: () => notifications++,
      // 내림차순. 합친 뒤 정렬이 실제로 도는지 보려면 입력 순서와 다른
      // 순서를 기대해야 한다.
      compare: (a, b) => b.compareTo(a),
    );
  });

  tearDown(() {
    merger.dispose();
    for (final c in controllers.values) {
      c.close();
    }
  });

  test('My는 개인 출처 하나만 연다', () {
    merger.sync(const MyScope(), const [], null);

    expect(personalOpens, 1);
    expect(groupOpens, 0);
  });

  test('전체는 개인 하나 + 그룹마다 하나를 연다', () {
    merger.sync(const AllScope(), [_g('g1'), _g('g2')], null);

    expect(personalOpens, 1);
    expect(groupOpens, 2);
  });

  test('그룹 스코프는 개인 출처를 열지 않는다', () {
    merger.sync(const GroupScope('g1'), [_g('g1')], GroupRole.editor);

    expect(personalOpens, 0);
    expect(groupOpens, 1);
  });

  test('출처별 최신 스냅샷을 합쳐 compare 순으로 준다', () async {
    merger.sync(const AllScope(), [_g('g1')], null);

    controllerFor('my').add([1, 5]);
    controllerFor('group:g1').add([3]);
    await pumpEventQueue();

    expect(merger.items, [5, 3, 1]);
  });

  test('한 출처만 갱신돼도 나머지는 남는다', () async {
    merger.sync(const AllScope(), [_g('g1')], null);
    controllerFor('my').add([1]);
    controllerFor('group:g1').add([3]);
    await pumpEventQueue();

    controllerFor('group:g1').add([3, 4]);
    await pumpEventQueue();

    expect(merger.items, [4, 3, 1],
        reason: '마지막에 흐른 스트림으로 전체를 덮으면 다른 출처가 사라진다');
  });

  test('스냅샷이 올 때마다 알린다', () async {
    merger.sync(const AllScope(), [_g('g1')], null);
    final before = notifications;

    controllerFor('my').add([1]);
    await pumpEventQueue();

    expect(notifications, greaterThan(before));
  });

  test('그룹이 늘면 그 그룹만 추가로 연다', () {
    merger.sync(const AllScope(), [_g('g1')], null);
    final before = groupOpens;

    merger.sync(const AllScope(), [_g('g1'), _g('g2')], null);

    expect(groupOpens, before + 1);
    expect(personalOpens, 1, reason: '개인 구독은 다시 열지 않는다');
  });

  test('스코프를 좁히면 남는 출처를 닫고 그 데이터도 버린다', () async {
    merger.sync(const AllScope(), [_g('g1')], null);
    controllerFor('my').add([1]);
    controllerFor('group:g1').add([3]);
    await pumpEventQueue();

    merger.sync(const MyScope(), [_g('g1')], null);
    await pumpEventQueue();

    expect(controllerFor('group:g1').hasListener, isFalse);
    expect(merger.items, [1]);
  });

  test('그룹 스코프는 역할을 모르면 아무것도 열지 않는다', () {
    merger.sync(const GroupScope('g1'), [_g('g1')], null);

    expect(groupOpens, 0,
        reason: 'minRole 필터 없는 그룹 쿼리는 문서 수와 무관하게 거부된다');
  });

  test('역할이 바뀌면 그 그룹 출처를 다시 연다', () {
    merger.sync(const GroupScope('g1'), [_g('g1')], GroupRole.viewer);
    final before = groupOpens;

    merger.sync(const GroupScope('g1'), [_g('g1')], GroupRole.admin);

    expect(groupOpens, before + 1,
        reason: '역할은 쿼리의 minRole whereIn 인자다 — 바뀌면 다시 열어야 '
            '강등·승격이 반영된다');
  });

  test('reopenAll은 열려 있던 출처를 모두 다시 연다', () {
    merger.sync(const AllScope(), [_g('g1')], null);
    expect(personalOpens, 1);
    expect(groupOpens, 1);

    merger.reopenAll(const AllScope(), [_g('g1')], null);

    expect(personalOpens, 2);
    expect(groupOpens, 2,
        reason: '달력의 기간이 바뀌면 쿼리 인자가 달라져 다시 열어야 한다');
  });

  test('출처 하나가 실패하면 그 키와 함께 알리고, 나머지는 계속 흐른다',
      () async {
    final failures = <String>[];
    final m = ScopedStreamMerger<int>(
      personal: () => controllerFor('my').stream,
      group: (groupId, role) => controllerFor('group:$groupId').stream,
      onChanged: () {},
      onError: (key, _, __) => failures.add(key),
    );
    addTearDown(m.dispose);
    m.sync(const AllScope(), [_g('g1')], null);

    controllerFor('group:g1').addError(Exception('denied'));
    controllerFor('my').add([7]);
    await pumpEventQueue();

    expect(failures, ['group:g1'],
        reason: '전체에서는 구독이 여럿이라 어느 출처가 거부당했는지가 '
            '로그에 남아야 추적이 된다');
    expect(m.items, [7], reason: '한 출처가 죽어도 나머지는 계속 흐른다');
  });

  test('onError를 주지 않아도 잡히지 않은 비동기 오류로 터지지 않는다',
      () async {
    merger.sync(const AllScope(), [_g('g1')], null);

    controllerFor('group:g1').addError(Exception('denied'));
    await pumpEventQueue();

    // 여기까지 왔다는 것 자체가 단정이다 — 삼키지 않으면 테스트 러너가
    // 잡히지 않은 오류로 이 테스트를 실패시킨다.
    expect(merger.items, isEmpty);
  });

  test('dispose는 모든 출처를 닫는다', () {
    merger.sync(const AllScope(), [_g('g1')], null);

    merger.dispose();

    expect(controllerFor('my').hasListener, isFalse);
    expect(controllerFor('group:g1').hasListener, isFalse);
  });
}
