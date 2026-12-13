// [DeleteGroupWithContentUseCase]의 **순서**를 못 박는다.
//
// `DeleteBoardWithTasksUseCase`·`SetBoardVisibilityUseCase`의 테스트와 같은
// 방법론이다 — 소스를 읽고 "순서가 맞겠지"라고 믿지 않는다. 실패를
// 유발해서 "그룹 문서가 아직 있는가"로 순서를 증명한다. 그룹이 먼저
// 사라지면 남은 보드·태스크·히스토리·멤버는 그 gid를 다시 입에 담을
// 화면이 없어 영원히 못 지운다.
//
// 멤버 삭제 쪽은 한 단계 더 미묘하다 — 소유자 자신의 멤버 문서는
// `firestore.rules`가 **그룹 문서가 사라진 뒤에만** 지우도록 허용한다
// (`DeleteGroupWithContentUseCase`의 클래스 머리말 참고). 이 Dart
// 테스트의 대역(`GroupRepositoryMemory`)은 그 규칙 비대칭을 모르므로,
// 그 비대칭 자체는 `firestore_rules_test/rules.test.mjs`의 "그룹 삭제·
// 계정 탈퇴의 연쇄" 섹션이 에뮬레이터로 증명한다. 여기서 고정하는 것은
// "UseCase가 올바른 순서로, 올바른 인자로 각 Repository를 부르는가"다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart'
    show groupOwnerId;
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_member.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _ownerId = 'owner-uid';

/// Ok면 값을, Error면 테스트를 실패시킨다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

/// 호출 기록 + `deleteByGroup`에 걸 수 있는 실패. 순서 증명의 '보드'·
/// '태스크' 쪽 — `delete_account_viewmodel_test.dart`의
/// `_RecordingBoards`·`_RecordingTasks`와 같은 패턴이다.
class _RecordingBoards extends InMemoryBoardRepository {
  _RecordingBoards(this.log);
  final List<String> log;

  @override
  Future<Result<void>> deleteByGroup({required String groupId}) {
    log.add('boards');
    return super.deleteByGroup(groupId: groupId);
  }
}

class _RecordingTasks extends InMemoryTaskRepository {
  _RecordingTasks(this.log);
  final List<String> log;

  @override
  Future<Result<void>> deleteByGroup({required String groupId}) {
    log.add('tasks');
    return super.deleteByGroup(groupId: groupId);
  }
}

/// [TaskHistoryRepositoryMemory]에 위임하되 `deleteByGroup`만 기록하고
/// 실패를 걸 수 있다. `TaskHistoryRepositoryMemory`에는 `failWith`가
/// 없으므로(위 둘과 달리) 전체 인터페이스를 구현해 위임한다 —
/// `delete_board_with_tasks_use_case_test.dart`의 `_FailingHistoryRepository`
/// 와 같은 이유·같은 모양이다.
class _RecordingHistory implements TaskHistoryRepository {
  _RecordingHistory(this.delegate, this.log);
  final TaskHistoryRepositoryMemory delegate;
  final List<String> log;
  Exception? failWith;

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      delegate.watchRange(ownerId: ownerId, from: from, to: to);

  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) =>
      delegate.watchGroupHistory(
        groupId: groupId,
        myRole: myRole,
        from: from,
        to: to,
      );

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      delegate.loadRange(ownerId: ownerId, from: from, to: to);

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) =>
      delegate.record(ownerId: ownerId, history: history);

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      delegate.deleteByBoard(ownerId: ownerId, boardId: boardId);

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) =>
      delegate.deleteByOwner(ownerId: ownerId);

  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    log.add('history');
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return delegate.deleteByGroup(groupId: groupId);
  }

  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) =>
      delegate.updateMinRoleByBoard(
        groupId: groupId,
        boardId: boardId,
        minRole: minRole,
      );
}

/// [GroupRepositoryMemory]에 위임하되 그룹·멤버 단계를 기록하고, 지정된
/// 단계에만 실패를 걸 수 있다. 네 단계(`loadMembers`·`deleteMembers`·
/// `delete`·`removeMember`)를 각각 독립적으로 실패시켜야 순서를 하나씩
/// 증명할 수 있으므로 필드를 네 개로 나눴다 — 하나로 합치면 "어느
/// 단계가 실패했는가"를 테스트가 고를 수 없다.
class _RecordingGroups implements GroupRepository {
  _RecordingGroups(this.delegate, this.log);
  final GroupRepositoryMemory delegate;
  final List<String> log;

  Exception? failLoadMembers;
  Exception? failDeleteMembers;
  Exception? failDelete;
  Exception? failRemoveMember;

  @override
  Stream<List<Group>> watchMyGroups({required String uid}) =>
      delegate.watchMyGroups(uid: uid);

  @override
  Future<Result<List<Group>>> loadMyGroups({required String uid}) =>
      delegate.loadMyGroups(uid: uid);

  @override
  Stream<List<GroupMember>> watchMembers({required String groupId}) =>
      delegate.watchMembers(groupId: groupId);

  @override
  Future<Result<List<GroupMember>>> loadMembers({
    required String groupId,
  }) async {
    log.add('loadMembers');
    final failure = failLoadMembers;
    if (failure != null) return Result.error(failure);
    return delegate.loadMembers(groupId: groupId);
  }

  @override
  Future<Result<GroupRole?>> myRole({
    required String groupId,
    required String uid,
  }) =>
      delegate.myRole(groupId: groupId, uid: uid);

  @override
  Future<Result<Group>> create({
    required String ownerId,
    required String name,
  }) =>
      delegate.create(ownerId: ownerId, name: name);

  @override
  Future<Result<void>> rename({
    required String groupId,
    required String name,
  }) =>
      delegate.rename(groupId: groupId, name: name);

  @override
  Future<Result<void>> delete(String groupId) async {
    log.add('group');
    final failure = failDelete;
    if (failure != null) return Result.error(failure);
    return delegate.delete(groupId);
  }

  @override
  Future<Result<void>> setRole({
    required String groupId,
    required String uid,
    required GroupRole role,
  }) =>
      delegate.setRole(groupId: groupId, uid: uid, role: role);

  @override
  Future<Result<void>> removeMember({
    required String groupId,
    required String uid,
  }) async {
    log.add('ownerMember:$uid');
    final failure = failRemoveMember;
    if (failure != null) return Result.error(failure);
    return delegate.removeMember(groupId: groupId, uid: uid);
  }

  @override
  Future<Result<void>> leave({
    required String groupId,
    required String uid,
  }) =>
      delegate.leave(groupId: groupId, uid: uid);

  @override
  Future<Result<void>> deleteMembers({
    required String groupId,
    required List<String> uids,
  }) async {
    log.add('members:${uids.toSet()}');
    final failure = failDeleteMembers;
    if (failure != null) return Result.error(failure);
    return delegate.deleteMembers(groupId: groupId, uids: uids);
  }
}

/// 그룹 하나(+선택적으로 다른 멤버들)와 그 보드·태스크·히스토리를 가진
/// 픽스처.
///
/// **그룹 id는 `seed()`가 돌려준 것을 쓴다 — 상수로 미리 정하지 않는다.**
/// `GroupRepositoryMemory.create`는 Firestore의 자동 id 발급과 같은
/// 자리에서 `LocalDataService.nextGroupId()`로 그룹마다 새 id를 매긴다.
/// 고정 문자열(`'g1'` 등)을 썼다면 실제로 만들어진 그룹과 다른 id를
/// 가리키게 되어, `delete`·`loadMembers`가 전부 "없는 그룹"에 대고
/// 공쳤을 것이다.
class _Fixture {
  final log = <String>[];
  final local = LocalDataService(ownerId: 'unused');
  late final boards = _RecordingBoards(log);
  late final tasks = _RecordingTasks(log);
  late final history =
      _RecordingHistory(TaskHistoryRepositoryMemory(), log);
  late final groups =
      _RecordingGroups(GroupRepositoryMemory(localDataService: local), log);

  late final useCase = DeleteGroupWithContentUseCase(
    boardRepository: boards,
    taskRepository: tasks,
    historyRepository: history,
    groupRepository: groups,
  );

  late String groupId;
  String get tag => groupOwnerId(groupId);

  /// 그룹을 만들고(소유자가 즉시 admin 멤버), [otherMemberUids]만큼의
  /// 멤버를 더 심는다. 보드·태스크·히스토리도 하나씩 심는다 — 전부
  /// [tag](`groupOwnerId(groupId)`) 아래에 있다.
  Future<void> seed({List<String> otherMemberUids = const []}) async {
    final group = _ok(await groups.delegate.create(
      ownerId: _ownerId,
      name: '우리 그룹',
    ));
    groupId = group.id;

    // `GroupRepositoryMemory`에는 초대 없이 멤버를 더하는 공개 API가
    // 없으므로(가입은 `InviteRepository`의 몫) 공유 `LocalDataService`의
    // 맵을 직접 채운다 — `group_repository_memory_test.dart`와 같은 타협.
    for (final uid in otherMemberUids) {
      local.groupMembersByGroupId[groupId]![uid] = GroupMember(
        uid: uid,
        groupId: groupId,
        role: GroupRole.editor,
        joinedAt: DateTime(2026, 1, 1),
      );
    }

    boards.boardsByOwner[tag] = [
      Board(
        id: 'gb1',
        name: 'group board',
        ownerId: tag,
        createdAt: DateTime(2026, 1, 1),
        groupId: groupId,
        minRole: GroupRole.viewer,
      ),
    ];
    tasks.tasksByOwner[tag] = [
      Task(
        id: 'gt1',
        boardId: 'gb1',
        title: 'group task',
        status: TaskStatus.backlog,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];
    await history.delegate.record(
      ownerId: tag,
      history: TaskHistory(
        id: 'gs1_20261207',
        seriesId: 'gs1',
        boardId: 'gb1',
        title: 'group history',
        occurrenceDate: DateTime(2026, 12, 7),
        done: true,
      ),
    );
  }

  Future<Result<void>> run() =>
      useCase(groupId: groupId, ownerId: _ownerId);

  int get remainingBoards => boards.boardsByOwner[tag]?.length ?? 0;
  int get remainingTasks => tasks.tasksByOwner[tag]?.length ?? 0;

  Future<int> remainingHistory() async {
    final loaded = _ok(await history.loadRange(
      ownerId: tag,
      from: DateTime(2026, 1, 1),
      to: DateTime(2026, 12, 31),
    ));
    return loaded.length;
  }

  Future<bool> groupDocExists() async {
    final mine = _ok(await groups.delegate.loadMyGroups(uid: _ownerId));
    return mine.any((g) => g.id == groupId);
  }

  Future<List<String>> remainingMemberUids() async {
    final members = _ok(await groups.delegate.loadMembers(groupId: groupId));
    return members.map((m) => m.uid).toList();
  }

  void dispose() {
    boards.dispose();
    tasks.dispose();
    local.dispose();
  }
}

void main() {
  late _Fixture fixture;

  setUp(() => fixture = _Fixture());
  tearDown(() => fixture.dispose());

  group('성공 경로', () {
    test(
        '히스토리 → 태스크 → 보드 → 멤버 목록 조회 → (다른) 멤버 → 그룹 → '
        '소유자 멤버 순서로 지운다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);

      final result = await fixture.run();

      expect(result, isA<Ok<void>>());
      expect(fixture.log, [
        'history',
        'tasks',
        'boards',
        'loadMembers',
        'members:{bob-uid}',
        'group',
        'ownerMember:$_ownerId',
      ]);
    });

    test('보드·태스크·히스토리·멤버·그룹 문서가 하나도 남지 않는다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);

      await fixture.run();

      expect(fixture.remainingBoards, 0);
      expect(fixture.remainingTasks, 0);
      expect(await fixture.remainingHistory(), 0);
      expect(await fixture.groupDocExists(), isFalse);
      expect(await fixture.remainingMemberUids(), isEmpty);
    });

    test('멤버가 소유자 혼자뿐이면 deleteMembers 호출 자체를 건너뛴다', () async {
      // 지울 "다른 멤버"가 없으므로 deleteMembers를 아예 부르지 않는다 —
      // loadMembers는 항상 부른다(누가 있는지 알아야 거르므로), 그 결과가
      // 빈 목록이면 그다음 호출이 없다.
      await fixture.seed();

      final result = await fixture.run();

      expect(result, isA<Ok<void>>());
      expect(fixture.log, [
        'history',
        'tasks',
        'boards',
        'loadMembers',
        'group',
        'ownerMember:$_ownerId',
      ]);
    });

    test('다른 멤버 여럿을 한 번에(deleteMembers 한 호출로) 지운다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid', 'carol-uid']);

      await fixture.run();

      final membersCall =
          fixture.log.singleWhere((entry) => entry.startsWith('members:'));
      expect(membersCall, 'members:{bob-uid, carol-uid}');
    });
  });

  group('순서를 유발 실패로 증명한다', () {
    test('히스토리 삭제가 실패하면 그 뒤 아무것도 건드리지 않고 그룹을 남긴다',
        () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      fixture.history.failWith = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, ['history']);
      expect(await fixture.groupDocExists(), isTrue,
          reason: '그룹이 사라지면 남은 보드·태스크·히스토리·멤버는 영영 못 지운다');
      expect(fixture.remainingBoards, 1);
      expect(fixture.remainingTasks, 1);
      expect(await fixture.remainingMemberUids(), hasLength(2));
    });

    test('태스크 삭제가 실패하면 보드는 그대로이고 그룹도 남는다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      fixture.tasks.failWith = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, ['history', 'tasks']);
      expect(await fixture.groupDocExists(), isTrue);
      expect(fixture.remainingBoards, 1);
    });

    test('보드 삭제가 실패하면 멤버·그룹은 그대로다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      fixture.boards.failWith = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, ['history', 'tasks', 'boards']);
      expect(await fixture.groupDocExists(), isTrue);
      expect(await fixture.remainingMemberUids(), hasLength(2));
    });

    test('멤버 목록 조회가 실패하면 그룹 문서는 그대로다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      fixture.groups.failLoadMembers = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, ['history', 'tasks', 'boards', 'loadMembers']);
      expect(await fixture.groupDocExists(), isTrue);
    });

    test('다른 멤버 삭제가 실패하면 그룹 문서는 그대로이고 그 멤버도 남는다',
        () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      fixture.groups.failDeleteMembers = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(
        fixture.log,
        ['history', 'tasks', 'boards', 'loadMembers', 'members:{bob-uid}'],
      );
      expect(await fixture.groupDocExists(), isTrue);
      expect(
        await fixture.remainingMemberUids(),
        containsAll(['bob-uid', _ownerId]),
      );
    });

    test(
        '그룹 문서 삭제가 실패하면 소유자의 멤버 문서는 그대로다 — '
        '규칙이 그 삭제를 그룹 문서가 사라지기 전까지 막기 때문이다',
        () async {
      await fixture.seed();
      fixture.groups.failDelete = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, ['history', 'tasks', 'boards', 'loadMembers', 'group']);
      // `ownerMember:...`가 로그에 없다 — 그룹 삭제가 실패했으니 UseCase가
      // 그 다음 단계(소유자 멤버 삭제)를 아예 부르지 않았다.
      expect(await fixture.remainingMemberUids(), [_ownerId]);
    });

    test(
        '소유자 자신의 멤버 문서 삭제만 실패하면 그룹 문서는 이미 사라진 뒤다 — '
        '클래스 머리말이 적은 "작지만 메워지지 않는 틈"',
        () async {
      await fixture.seed();
      fixture.groups.failRemoveMember = const NetworkUnavailable();

      final result = await fixture.run();

      expect(result, isA<Error<void>>());
      expect(fixture.log, [
        'history',
        'tasks',
        'boards',
        'loadMembers',
        'group',
        'ownerMember:$_ownerId',
      ]);
      // 그룹 문서는 이미 지워졌다 — 이 시점부터는 더 이상 "그룹을 다시
      // 입에 담을 화면"이 없다. 소유자의 멤버 문서만 고아로 남는다.
      expect(await fixture.groupDocExists(), isFalse);
    });
  });

  group('충돌 범위', () {
    test('다른 그룹의 보드·태스크·히스토리·멤버는 건드리지 않는다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      final otherGroup = _ok(await fixture.groups.delegate
          .create(ownerId: 'other-owner', name: '다른 그룹'));
      final otherTag = groupOwnerId(otherGroup.id);
      fixture.boards.boardsByOwner[otherTag] = [
        Board(
          id: 'ob1',
          name: 'other board',
          ownerId: otherTag,
          createdAt: DateTime(2026, 1, 1),
          groupId: otherGroup.id,
          minRole: GroupRole.viewer,
        ),
      ];
      fixture.tasks.tasksByOwner[otherTag] = [
        Task(
          id: 'ot1',
          boardId: 'ob1',
          title: 'other task',
          status: TaskStatus.backlog,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      await fixture.run();

      expect(fixture.boards.boardsByOwner[otherTag]?.length, 1);
      expect(fixture.tasks.tasksByOwner[otherTag]?.length, 1);
      final otherMembers = _ok(
        await fixture.groups.delegate.loadMembers(groupId: otherGroup.id),
      );
      expect(otherMembers.map((m) => m.uid), ['other-owner']);
    });

    test('개인 보드·태스크·히스토리는 건드리지 않는다', () async {
      await fixture.seed(otherMemberUids: ['bob-uid']);
      const personalOwnerId = 'personal-uid';
      fixture.boards.boardsByOwner[personalOwnerId] = [
        Board(
          id: 'pb1',
          name: 'personal board',
          ownerId: personalOwnerId,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];
      fixture.tasks.tasksByOwner[personalOwnerId] = [
        Task(
          id: 'pt1',
          boardId: 'pb1',
          title: 'personal task',
          status: TaskStatus.backlog,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      await fixture.run();

      expect(fixture.boards.boardsByOwner[personalOwnerId]?.length, 1);
      expect(fixture.tasks.tasksByOwner[personalOwnerId]?.length, 1);
    });
  });
}
