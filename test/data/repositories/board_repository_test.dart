// [BoardRepository]의 **계약**을 검증한다.
//
// 여기 있는 [InMemoryBoardRepository]는 테스트용 대역이지만, 이 파일은 그
// 대역이 계약을 지키는지를 본다. Firebase 구현이 같은 계약을 지키는지는
// board_repository_firebase_test.dart가 FakeFirebaseFirestore에 물려 따로
// 확인한다 — 둘 중 하나만으로는 부족하다. 대역만 보면 쿼리를 틀려도
// 초록이고, 구현만 보면 뒤이은 ViewModel 테스트가 기댈 대역이 검증되지
// 않는다.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/utils/result.dart';

/// 메모리에 들고 있는 [BoardRepository]. ViewModel 테스트가 쓴다.
///
/// 공개인 이유가 전부다 — Repository 추상화가 생긴 목적이 가짜를 끼울
/// 이음새이고, 그 이음새는 테스트 쪽에서 import할 수 있어야 의미가 있다.
class InMemoryBoardRepository implements BoardRepository {
  /// 소유자별 보드. 테스트가 직접 심을 수 있게 열어 둔다.
  final Map<String, List<Board>> boardsByOwner = {};

  /// 모든 메서드가 이 값을 먼저 보고 실패를 돌려준다. 실패 경로를 타는
  /// ViewModel 테스트가 쓴다.
  Exception? failWith;

  int _nextId = 1;

  final StreamController<void> _changes =
      StreamController<void>.broadcast(sync: true);

  List<Board> _owned(String ownerId) =>
      boardsByOwner.putIfAbsent(ownerId, () => <Board>[]);

  /// 목록이 최신순으로 읽는 것과 맞춘다.
  List<Board> _sorted(Iterable<Board> boards) =>
      boards.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  ({String ownerId, int index})? _locate(String boardId) {
    for (final entry in boardsByOwner.entries) {
      final index = entry.value.indexWhere((board) => board.id == boardId);
      if (index != -1) return (ownerId: entry.key, index: index);
    }
    return null;
  }

  @override
  Stream<List<Board>> watchAll({required String ownerId}) async* {
    yield _sorted(_owned(ownerId));
    yield* _changes.stream.map((_) => _sorted(_owned(ownerId)));
  }

  /// `board.groupId`·`board.minRole` 필드로 직접 거른다 — `boardsByOwner`의
  /// 키(ownerId)와 무관하다. 이 대역은 `BoardRepositoryFirebase`의 쿼리
  /// 모양이 아니라 **계약**(그룹 문서만, 역할에 맞는 것만)을 보여주면
  /// 되므로, 테스트가 `Board(groupId: ..., minRole: ...)`를 직접 만들어
  /// 넣을 수 있다 — 데모 메모리 구현과 달리 `add()`를 거칠 필요가 없다.
  List<Board> _sortedGroup(String groupId, GroupRole myRole) {
    final allowed = myRole.allowedMinRoleNames;
    final matches = boardsByOwner.values.expand((boards) => boards).where(
          (board) =>
              board.groupId == groupId && allowed.contains(board.minRole?.name),
        );
    return _sorted(matches);
  }

  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) async* {
    yield _sortedGroup(groupId, myRole);
    yield* _changes.stream.map((_) => _sortedGroup(groupId, myRole));
  }

  @override
  Future<Result<List<Board>>> loadAll({required String ownerId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return Result.ok(_sorted(_owned(ownerId)));
  }

  @override
  Future<Result<Board>> add({
    required String ownerId,
    required String name,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    // Firestore가 id를 발급하는 것과 같다.
    final created = Board(
      id: 'mem-${_nextId++}',
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
    );
    _owned(ownerId).add(created);
    _changes.add(null);
    return Result.ok(created);
  }

  /// Task 12 — 그룹 보드 생성. `add`와 같은 모양, `groupId`·`minRole`만
  /// 더 채운다. ownerId는 받지 않는다 — `groupOwnerId`로 이 대역이 직접
  /// 조립한다(실제 Repository 구현과 같은 계약, `BoardRepository.
  /// addGroupBoard`의 dartdoc 참고).
  @override
  Future<Result<Board>> addGroupBoard({
    required String groupId,
    required String name,
    required GroupRole minRole,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final ownerId = groupOwnerId(groupId);
    final created = Board(
      id: 'mem-${_nextId++}',
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
      groupId: groupId,
      minRole: minRole,
    );
    _owned(ownerId).add(created);
    _changes.add(null);
    return Result.ok(created);
  }

  @override
  Future<Result<void>> rename({
    required String boardId,
    required String name,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(boardId);
    if (at == null) return Result.error(Exception('no board $boardId'));

    final boards = boardsByOwner[at.ownerId]!;
    boards[at.index] = boards[at.index].copyWith(name: name);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> changeColor({
    required String boardId,
    required int? colorValue,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(boardId);
    if (at == null) return Result.error(Exception('no board $boardId'));

    final boards = boardsByOwner[at.ownerId]!;
    // null이면 지운다 — copyWith에 null을 명시해 "안 넘김"과 구분한다.
    boards[at.index] = boards[at.index].copyWith(colorValue: colorValue);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// Task 12 — 보드 공개범위 변경. `changeColor`와 같은 모양.
  @override
  Future<Result<void>> changeMinRole({
    required String boardId,
    required GroupRole minRole,
  }) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(boardId);
    if (at == null) return Result.error(Exception('no board $boardId'));

    final boards = boardsByOwner[at.ownerId]!;
    boards[at.index] = boards[at.index].copyWith(minRole: minRole);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String boardId) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    final at = _locate(boardId);
    if (at == null) return Result.error(Exception('no board $boardId'));

    boardsByOwner[at.ownerId]!.removeAt(at.index);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    boardsByOwner.remove(ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// `deleteByOwner`와 같은 모양 — `groupOwnerId(groupId)` 태그로 좁혔다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    final failure = failWith;
    if (failure != null) return Result.error(failure);

    boardsByOwner.remove(groupOwnerId(groupId));
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}

/// 성공만 꺼낸다. 실패면 테스트를 실패시킨다.
T _value<T>(Result<T> result) {
  switch (result) {
    case Ok(:final value):
      return value;
    case Error(:final error):
      fail('expected Ok but got Error($error)');
  }
}

void main() {
  late InMemoryBoardRepository repository;

  setUp(() => repository = InMemoryBoardRepository());
  tearDown(() => repository.dispose());

  test('add는 비어 있지 않은 id를 가진 보드를 돌려준다', () async {
    final created = _value(await repository.add(ownerId: 'o1', name: 'Work'));

    expect(created.id, isNotEmpty);
    expect(created.name, 'Work');
    expect(created.ownerId, 'o1');

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(loaded.single.id, created.id);
  });

  test('add는 매번 다른 id를 발급한다', () async {
    final first = _value(await repository.add(ownerId: 'o1', name: 'A'));
    final second = _value(await repository.add(ownerId: 'o1', name: 'B'));

    expect(first.id, isNot(second.id));
  });

  test('rename은 이름만 바꾸고 나머지는 그대로 둔다', () async {
    final created = _value(await repository.add(ownerId: 'o1', name: 'before'));
    await repository.changeColor(boardId: created.id, colorValue: 0xFF0969DA);

    expect(
      await repository.rename(boardId: created.id, name: 'after'),
      isA<Ok<void>>(),
    );

    final renamed = _value(await repository.loadAll(ownerId: 'o1')).single;
    expect(renamed.name, 'after');
    // 이름 말고는 아무것도 달라지지 않았다 — 색도 그대로다.
    expect(
      renamed,
      created.copyWith(name: 'after', colorValue: 0xFF0969DA),
    );
  });

  test('없는 id로 rename하면 실패한다', () async {
    expect(
      await repository.rename(boardId: 'ghost', name: 'nope'),
      isA<Error<void>>(),
    );
  });

  test('없는 id로 changeColor하면 실패한다', () async {
    expect(
      await repository.changeColor(boardId: 'ghost', colorValue: 0xFF000000),
      isA<Error<void>>(),
    );
  });

  test('changeColor는 ARGB 값을 담고, null이면 지워 해시 폴백으로 돌아간다',
      () async {
    // 색을 고른 적 없는 보드. 비교 대상이다.
    final never = _value(await repository.add(ownerId: 'o1', name: 'never'));
    final picked = _value(await repository.add(ownerId: 'o1', name: 'picked'));

    expect(
      await repository.changeColor(
        boardId: picked.id,
        colorValue: 0xFF8250DF,
      ),
      isA<Ok<void>>(),
    );

    Board byName(List<Board> boards, String name) =>
        boards.firstWhere((board) => board.name == name);

    var loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(byName(loaded, 'picked').colorValue, 0xFF8250DF);

    expect(
      await repository.changeColor(boardId: picked.id, colorValue: null),
      isA<Ok<void>>(),
    );

    loaded = _value(await repository.loadAll(ownerId: 'o1'));
    // 지운 보드는 색을 고른 적 없는 보드와 **구분되지 않아야** 한다.
    // 둘 다 null이어야 해시 폴백이 같은 경로를 탄다.
    expect(byName(loaded, 'picked').colorValue, isNull);
    expect(byName(loaded, 'never').colorValue, isNull);
    expect(
      byName(loaded, 'picked').colorValue,
      byName(loaded, 'never').colorValue,
    );
    // 색을 한 번도 안 건드린 보드와 완전히 같은 모양으로 돌아왔다.
    expect(byName(loaded, 'picked'), picked);
    expect(byName(loaded, 'never'), never);
  });

  test('다른 소유자의 보드는 돌려주지 않는다', () async {
    await repository.add(ownerId: 'o1', name: 'mine');
    await repository.add(ownerId: 'o2', name: 'not mine');

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(loaded.map((board) => board.name), ['mine']);
    expect(_value(await repository.loadAll(ownerId: 'o3')), isEmpty);
  });

  // Plan 03 Task 7 — 그룹 범위 쿼리. "개인 메서드와 그룹 메서드는 따로
  // 둔다"의 계약 쪽을 이 대역으로 확인한다. 실제 쿼리 모양(`groupId`
  // 동등 + `minRole` whereIn)은 FakeFirebaseFirestore를 쓰는
  // board_repository_firebase_test.dart가 보고, 규칙으로 실제 거부되는지는
  // firestore_rules_test가 본다 — 이 파일은 그 셋 중 "계약"만 본다.
  group('watchGroupBoards', () {
    // 그룹 보드의 ownerId는 production과 같은 모양("group:<gid>")으로
    // 둔다 — `boardsByOwner`의 키가 실제 ownerId 필터와 어긋나면(예: 그룹
    // 보드를 'o1' 버킷에 넣으면) "개인 쿼리에 그룹 보드가 섞이지 않는다"는
    // 검증이 버킷 배치만으로 거짓 통과한다.
    String tag(String groupId) => 'group:$groupId';

    Board groupBoard({
      required String id,
      required String groupId,
      required GroupRole minRole,
    }) =>
        Board(
          id: id,
          name: id,
          ownerId: tag(groupId),
          createdAt: DateTime(2026, 1, 1),
          groupId: groupId,
          minRole: minRole,
        );

    test('필수 검증 3 — 그룹 쿼리 결과에 개인 보드가 섞이지 않는다', () async {
      await repository.add(ownerId: 'o1', name: 'personal');
      repository.boardsByOwner[tag('grp')] = [
        groupBoard(id: 'g1', groupId: 'grp', minRole: GroupRole.viewer),
      ];

      final loaded = await repository
          .watchGroupBoards(groupId: 'grp', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((b) => b.id), ['g1']);
    });

    test('필수 검증 4 — 개인 쿼리 결과에 그룹 보드가 섞이지 않는다', () async {
      repository.boardsByOwner[tag('grp')] = [
        groupBoard(id: 'g1', groupId: 'grp', minRole: GroupRole.viewer),
      ];
      final personalAdded =
          _value(await repository.add(ownerId: 'o1', name: 'personal'));

      final personal = _value(await repository.loadAll(ownerId: 'o1'));

      expect(personal.map((b) => b.id), [personalAdded.id]);
      expect(personal.every((b) => b.groupId == null), isTrue);
    });

    test('viewer는 editor 전용 보드를 받지 못한다', () async {
      repository.boardsByOwner[tag('grp')] = [
        groupBoard(id: 'gv', groupId: 'grp', minRole: GroupRole.viewer),
        groupBoard(id: 'ge', groupId: 'grp', minRole: GroupRole.editor),
        groupBoard(id: 'ga', groupId: 'grp', minRole: GroupRole.admin),
      ];

      final asViewer = await repository
          .watchGroupBoards(groupId: 'grp', myRole: GroupRole.viewer)
          .first;
      expect(asViewer.map((b) => b.id).toSet(), {'gv'});

      final asEditor = await repository
          .watchGroupBoards(groupId: 'grp', myRole: GroupRole.editor)
          .first;
      expect(asEditor.map((b) => b.id).toSet(), {'gv', 'ge'});

      final asAdmin = await repository
          .watchGroupBoards(groupId: 'grp', myRole: GroupRole.admin)
          .first;
      expect(asAdmin.map((b) => b.id).toSet(), {'gv', 'ge', 'ga'});
    });

    test('다른 그룹의 보드는 섞이지 않는다', () async {
      repository.boardsByOwner[tag('grp')] = [
        groupBoard(id: 'mine', groupId: 'grp', minRole: GroupRole.viewer),
      ];
      repository.boardsByOwner[tag('other-grp')] = [
        groupBoard(
          id: 'other',
          groupId: 'other-grp',
          minRole: GroupRole.viewer,
        ),
      ];

      final loaded = await repository
          .watchGroupBoards(groupId: 'grp', myRole: GroupRole.admin)
          .first;
      expect(loaded.map((b) => b.id), ['mine']);
    });
  });

  test('delete는 그 보드만 지운다', () async {
    final keep = _value(await repository.add(ownerId: 'o1', name: 'keep'));
    final drop = _value(await repository.add(ownerId: 'o1', name: 'drop'));

    expect(await repository.delete(drop.id), isA<Ok<void>>());

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));
    expect(loaded.map((board) => board.id), [keep.id]);
  });

  test('없는 id로 delete하면 실패한다', () async {
    expect(await repository.delete('ghost'), isA<Error<void>>());
  });

  test('watchAll은 변경이 생기면 다시 흘린다', () async {
    final emissions =
        repository.watchAll(ownerId: 'o1').map((boards) => boards.length);

    final expectation = expectLater(emissions, emitsInOrder([0, 1]));
    // 리스너가 붙을 틈을 준다 — async* 스트림은 listen 이후에 첫 값을 낸다.
    await Future<void>.delayed(Duration.zero);
    await repository.add(ownerId: 'o1', name: 'first');
    await expectation;
  });

  test('failWith가 걸리면 모든 호출이 Error를 돌려준다', () async {
    final created = _value(await repository.add(ownerId: 'o1', name: 'Work'));
    repository.failWith = Exception('offline');

    expect(await repository.loadAll(ownerId: 'o1'), isA<Error<List<Board>>>());
    expect(await repository.add(ownerId: 'o1', name: 'x'), isA<Error<Board>>());
    expect(
      await repository.rename(boardId: created.id, name: 'x'),
      isA<Error<void>>(),
    );
    expect(
      await repository.changeColor(boardId: created.id, colorValue: 1),
      isA<Error<void>>(),
    );
    expect(await repository.delete(created.id), isA<Error<void>>());
  });
}
