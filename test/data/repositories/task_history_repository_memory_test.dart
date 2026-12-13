import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart' show groupOwnerId;
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/utils/result.dart';

TaskHistory entry({
  String seriesId = 's1',
  String boardId = 'b1',
  required DateTime date,
  bool done = false,
}) =>
    TaskHistory(
      id: '${seriesId}_x',
      seriesId: seriesId,
      boardId: boardId,
      title: 't',
      occurrenceDate: date,
      done: done,
    );

/// `Result`에는 `asOkOrNull` 같은 접근자가 없다 — `lib/utils/result.dart`는
/// Flutter 공식 샘플의 sealed 타입 그대로라 `switch`나 `as Ok<T>`로 꺼낸다.
/// 계획서의 테스트 코드가 가정한 접근자 이름이 실제 파일과 달라, 레포의
/// 다른 테스트들(`memory_repositories_test.dart`)과 같은 헬퍼로 맞춘다.
List<TaskHistory> _ok(Result<List<TaskHistory>> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('expected Ok but got Error($error)'),
    };

void main() {
  late TaskHistoryRepositoryMemory repo;

  setUp(() => repo = TaskHistoryRepositoryMemory());

  test('기록한 것을 범위로 읽는다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 1);
  });

  test('범위 밖은 읽히지 않는다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 11, 7)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result), isEmpty);
  });

  test('같은 회차를 두 번 기록해도 하나다 — 멱등', () async {
    final e = entry(date: DateTime(2026, 12, 7));
    await repo.record(ownerId: 'u1', history: e);
    await repo.record(ownerId: 'u1', history: e.copyWith(done: true));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 1);
    expect(_ok(result).single.done, isTrue, reason: '나중 값이 이긴다');
  });

  test('빈 id로 넘겨도 결정적 id가 붙는다 — 전진 엔진이 그렇게 부른다', () async {
    await repo.record(
      ownerId: 'u1',
      history: entry(date: DateTime(2026, 12, 7)).copyWith(id: ''),
    );

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).single.id, 's1_20261207');
  });

  test('빈 id로 같은 회차를 두 번 넘겨도 하나다', () async {
    final e = entry(date: DateTime(2026, 12, 7)).copyWith(id: '');
    await repo.record(ownerId: 'u1', history: e);
    await repo.record(ownerId: 'u1', history: e);

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 1);
  });

  test('다른 소유자의 기록은 보이지 않는다', () async {
    await repo.record(ownerId: 'u2', history: entry(date: DateTime(2026, 12, 7)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result), isEmpty);
  });

  test('보드 삭제는 그 보드의 기록을 지운다', () async {
    await repo.record(ownerId: 'u1', history: entry(boardId: 'b1', date: DateTime(2026, 12, 7)));
    await repo.record(ownerId: 'u1', history: entry(seriesId: 's2', boardId: 'b2', date: DateTime(2026, 12, 8)));

    await repo.deleteByBoard(ownerId: 'u1', boardId: 'b1');

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).single.boardId, 'b2');
  });

  test('계정 탈퇴는 전부 지운다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 7)));
    await repo.deleteByOwner(ownerId: 'u1');

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result), isEmpty);
  });

  test('범위의 양 끝은 포함한다', () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 1)));
    await repo.record(ownerId: 'u1', history: entry(seriesId: 's2', date: DateTime(2026, 12, 31)));

    final result = await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );

    expect(_ok(result).length, 2);
  });

  // Task 12 — `TaskHistory` 모델에는 `minRole` 필드가 없어(전송 레이어
  // 전용) 데모 구현은 아무것도 바꾸지 못한다. 그래도 호출 자체는
  // 성공해야 한다 — 실패를 돌려주면 데모 빌드에서 보드 공개범위를 바꿀
  // 때마다 오류 스낵바가 뜬다.
  test('updateMinRoleByBoard는 아무것도 바꾸지 않고 성공한다 — 데모에는 minRole 개념이 없다',
      () async {
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 1)));

    final result = await repo.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
  });

  // Task 15 — 그룹 삭제 연쇄가 쓰는 `deleteByGroup`. `watchGroupHistory`와
  // 같은 `groupOwnerId(groupId)` 태그로 가른다.
  test('deleteByGroup은 그 그룹의 기록만 지운다 — 개인·다른 그룹 기록은 그대로다',
      () async {
    final tag = groupOwnerId('g1');
    await repo.record(ownerId: tag, history: entry(date: DateTime(2026, 12, 1)));
    await repo.record(
      ownerId: groupOwnerId('g2'),
      history: entry(date: DateTime(2026, 12, 2)),
    );
    await repo.record(ownerId: 'u1', history: entry(date: DateTime(2026, 12, 3)));

    expect(await repo.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

    final mine = _ok(await repo.loadRange(
      ownerId: tag,
      from: DateTime(2026, 1, 1),
      to: DateTime(2026, 12, 31),
    ));
    expect(mine, isEmpty);

    final otherGroup = _ok(await repo.loadRange(
      ownerId: groupOwnerId('g2'),
      from: DateTime(2026, 1, 1),
      to: DateTime(2026, 12, 31),
    ));
    expect(otherGroup, isNotEmpty);

    final personal = _ok(await repo.loadRange(
      ownerId: 'u1',
      from: DateTime(2026, 1, 1),
      to: DateTime(2026, 12, 31),
    ));
    expect(personal, isNotEmpty);
  });
}
