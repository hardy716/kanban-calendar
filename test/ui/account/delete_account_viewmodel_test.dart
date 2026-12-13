// 계정 탈퇴의 **순서**를 못 박는다.
//
// 이 ViewModel에서 틀리면 되돌릴 수 없는 것이 하나 있다: 계정을 데이터보다
// 먼저 지우는 것. 계정이 사라지는 순간 토큰이 무효가 되고 보안 규칙이 모든
// 문서에 `ownerId == request.auth.uid`를 요구하므로, 남은 보드와 태스크를
// 지울 수 있는 주체가 세상에서 사라진다 — 콘솔로 손수 지우기 전까지 과금
// 대상으로 영원히 남는다. 그래서 "성공했다"가 아니라 **호출 순서**를 본다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart' show groupOwnerId;
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group_member.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

/// Ok면 값을, Error면 테스트를 실패시킨다. `(result as Ok<T>).value`로
/// 캐스트하면 Error일 때 "무엇이 잘못됐는지"가 아니라 CastError만 보인다.
T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('기대한 Ok 대신 Error: $error'),
    };

const _email = 'owner@example.com';
const _password = 'pw-123456';
const _ownerId = 'uid-$_email';

/// 세 대역이 공유하는 호출 기록. 순서가 이 테스트의 전부다.
class _Log {
  final calls = <String>[];
}

class _RecordingAuth extends FakeAuthRepository {
  _RecordingAuth(this.log);

  final _Log log;

  @override
  Future<Result<bool>> reauthenticate({required String password}) {
    log.calls.add('reauthenticate');
    return super.reauthenticate(password: password);
  }

  @override
  Future<Result<void>> deleteAccount() {
    log.calls.add('account');
    return super.deleteAccount();
  }
}

class _RecordingTasks extends InMemoryTaskRepository {
  _RecordingTasks(this.log);

  final _Log log;

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) {
    log.calls.add('tasks');
    return super.deleteByOwner(ownerId: ownerId);
  }
}

class _RecordingBoards extends InMemoryBoardRepository {
  _RecordingBoards(this.log);

  final _Log log;

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) {
    log.calls.add('boards');
    return super.deleteByOwner(ownerId: ownerId);
  }
}

/// [TaskHistoryRepositoryMemory]를 감싸 호출을 [log]에 남기고, [failWith]가
/// 걸리면 실패를 돌려준다. `TaskHistoryRepositoryMemory`에는 `failWith`가
/// 없으므로(InMemoryTaskRepository·InMemoryBoardRepository와 달리) 여기서
/// 직접 그 역할을 한다.
///
/// 전용 '순서' 그룹의 테스트만 쓴다 — 공유 `_Fixture.history`는 일부러
/// 기록하지 않는 plain 인스턴스로 둔다. 그래야 이 파일의 기존 테스트가
/// 보는 `log.calls` 값에 'history' 항목이 끼어들어 깨지지 않는다.
class _RecordingHistory extends TaskHistoryRepositoryMemory {
  _RecordingHistory(this.log);

  final _Log log;
  Exception? failWith;

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    log.calls.add('history');
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    return super.deleteByOwner(ownerId: ownerId);
  }
}

/// 보드 하나와 태스크 하나를 가진, 로그인된 사용자 한 명.
class _Fixture {
  _Fixture() {
    auth.seedAccount(email: _email, password: _password);
    boards.boardsByOwner[_ownerId] = [
      Board(
        id: 'b1',
        name: 'work',
        ownerId: _ownerId,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];
    tasks.tasksByOwner[_ownerId] = [
      Task(
        id: 't1',
        boardId: 'b1',
        title: 'something',
        status: TaskStatus.backlog,
        createdAt: DateTime(2026, 1, 1),
      ),
    ];
  }

  final log = _Log();
  late final auth = _RecordingAuth(log);
  late final boards = _RecordingBoards(log);
  late final tasks = _RecordingTasks(log);

  // **기록하지 않는** plain 인스턴스다. 이 파일의 기존 '순서' 단언들은
  // 'history'가 없던 시절의 `log.calls` 값을 그대로 지킨다 — 순서 자체는
  // 아래 전용 그룹(`_RecordingHistory`로 기록)이 검증한다.
  late final history = TaskHistoryRepositoryMemory();

  // 그룹 쪽 상태(Task 15). 이 파일의 기존 '순서' 테스트는 그룹을 하나도
  // 심지 않는다 — `_handleMyGroups`가 빈 목록을 보고 그대로 통과하므로
  // `log.calls`에 아무것도 보태지 않는다. 그룹 동작 자체는 아래
  // "그룹을 소유·멤버로 두고 탈퇴" 전용 그룹에서 직접 심어 검증한다.
  final local = LocalDataService(ownerId: 'unused-group-local');
  late final groups = GroupRepositoryMemory(localDataService: local);
  late final deleteGroupWithContentUseCase = DeleteGroupWithContentUseCase(
    boardRepository: boards,
    taskRepository: tasks,
    historyRepository: history,
    groupRepository: groups,
  );

  Future<DeleteAccountViewModel> signedIn() async {
    await auth.signIn(email: _email, password: _password);
    expect(auth.userId, _ownerId, reason: '대역이 로그인되지 않았다');

    final viewModel = DeleteAccountViewModel(
      authRepository: auth,
      boardRepository: boards,
      taskRepository: tasks,
      historyRepository: history,
      groupRepository: groups,
      deleteGroupWithContentUseCase: deleteGroupWithContentUseCase,
    );
    addTearDown(viewModel.dispose);
    addTearDown(boards.dispose);
    addTearDown(tasks.dispose);
    addTearDown(local.dispose);
    return viewModel;
  }

  /// 남아 있는 데이터. 전부 지워졌으면 둘 다 비어 있다.
  int get remainingBoards => boards.boardsByOwner[_ownerId]?.length ?? 0;
  int get remainingTasks => tasks.tasksByOwner[_ownerId]?.length ?? 0;
}

void main() {
  group('성공 경로', () {
    test('재인증 → 태스크 → 보드 → 계정 순서로 지운다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      await viewModel.deleteAccount.execute(_password);

      // 이 한 줄이 이 파일의 이유다. 'account'가 'tasks'·'boards'보다
      // 앞서면 남은 문서를 지울 수 있는 주체가 사라진다.
      expect(fixture.log.calls, ['reauthenticate', 'tasks', 'boards', 'account']);
    });

    test('데이터와 계정이 모두 사라지고 outcome이 AccountDeleted다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.outcome, isA<AccountDeleted>());
      expect(viewModel.deleteAccount.error, isFalse);
      expect(fixture.remainingTasks, 0);
      expect(fixture.remainingBoards, 0);
      expect(fixture.auth.isAuthenticated, isFalse);
    });
  });

  group('비밀번호가 틀리면', () {
    test('아무것도 지우지 않고 WrongPassword로 답한다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      await viewModel.deleteAccount.execute('not-the-password');

      expect(viewModel.outcome, isA<WrongPassword>());
      // 재인증에서 멈춘다. 삭제는 한 번도 불리지 않았다.
      expect(fixture.log.calls, ['reauthenticate']);
      expect(fixture.remainingTasks, 1);
      expect(fixture.remainingBoards, 1);
      expect(fixture.auth.isAuthenticated, isTrue);
    });

    test('그건 실패가 아니라 답이다 — 명령은 completed다', () async {
      // 틀린 비밀번호를 error로 뭉개면 화면이 오타와 네트워크 장애에 같은
      // 문구를 쓰게 된다. 로그인의 InvalidCredentials와 같은 경계다.
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      await viewModel.deleteAccount.execute('not-the-password');

      expect(viewModel.deleteAccount.completed, isTrue);
      expect(viewModel.deleteAccount.error, isFalse);
    });
  });

  group('중간에 실패하면 계정을 남긴다', () {
    test('태스크 삭제가 실패하면 보드도 계정도 건드리지 않는다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      fixture.tasks.failWith = const NetworkUnavailable();

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.deleteAccount.error, isTrue);
      expect(viewModel.outcome, isNull);
      expect(fixture.log.calls, ['reauthenticate', 'tasks']);
      expect(fixture.auth.deleteAccountCalls, 0);
      expect(fixture.auth.isAuthenticated, isTrue,
          reason: '데이터가 남았는데 계정이 사라지면 아무도 그것을 지울 수 없다');
    });

    test('보드 삭제가 실패해도 계정을 남긴다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      fixture.boards.failWith = const NetworkUnavailable();

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.deleteAccount.error, isTrue);
      expect(viewModel.outcome, isNull);
      expect(fixture.log.calls, ['reauthenticate', 'tasks', 'boards']);
      expect(fixture.auth.deleteAccountCalls, 0);
      expect(fixture.auth.isAuthenticated, isTrue);
    });

    test('재인증 자체가 실패하면(네트워크) 아무것도 지우지 않는다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      fixture.auth.nextFailure = const NetworkUnavailable();

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.deleteAccount.error, isTrue);
      expect(viewModel.outcome, isNull);
      expect(fixture.log.calls, ['reauthenticate']);
      expect(fixture.remainingTasks, 1);
      expect(fixture.remainingBoards, 1);
    });
  });

  test('세션이 없으면 Unauthenticated로 돌려준다', () async {
    final fixture = _Fixture();
    // 로그인하지 않는다.
    final viewModel = DeleteAccountViewModel(
      authRepository: fixture.auth,
      boardRepository: fixture.boards,
      taskRepository: fixture.tasks,
      historyRepository: fixture.history,
      groupRepository: fixture.groups,
      deleteGroupWithContentUseCase: fixture.deleteGroupWithContentUseCase,
    );
    addTearDown(viewModel.dispose);
    addTearDown(fixture.boards.dispose);
    addTearDown(fixture.tasks.dispose);
    addTearDown(fixture.local.dispose);

    await viewModel.deleteAccount.execute(_password);

    expect(viewModel.deleteAccount.error, isTrue);
    expect(
      (viewModel.deleteAccount.result! as Error<void>).error,
      isA<Unauthenticated>(),
    );
    expect(fixture.log.calls, isEmpty);
  });

  test('앞선 답은 새 시도가 시작될 때 버려진다', () async {
    // 틀린 비밀번호 뒤에 맞는 비밀번호를 치면 WrongPassword가 남아 있으면
    // 안 된다 — 화면은 이번 시도의 결과를 보고 있다고 믿는다.
    final fixture = _Fixture();
    final viewModel = await fixture.signedIn();

    await viewModel.deleteAccount.execute('wrong');
    expect(viewModel.outcome, isA<WrongPassword>());

    await viewModel.deleteAccount.execute(_password);
    expect(viewModel.outcome, isA<AccountDeleted>());
  });

  test('dispose가 Command까지 끊는다', () async {
    // 라우터가 refresh하면 ViewModel이 새로 들어온다. 옛 것을 끊지 않으면
    // Command가 화면 수명을 넘겨 쌓인다. LogoutViewModel과 같은 검사다.
    final fixture = _Fixture();
    final viewModel = DeleteAccountViewModel(
      authRepository: fixture.auth,
      boardRepository: fixture.boards,
      taskRepository: fixture.tasks,
      historyRepository: fixture.history,
      groupRepository: fixture.groups,
      deleteGroupWithContentUseCase: fixture.deleteGroupWithContentUseCase,
    );
    addTearDown(fixture.boards.dispose);
    addTearDown(fixture.tasks.dispose);
    addTearDown(fixture.local.dispose);

    viewModel.dispose();

    await expectLater(
      viewModel.deleteAccount.execute(_password),
      throwsA(isA<StateError>()),
    );
  });

  group('히스토리', () {
    test('계정 탈퇴는 히스토리도 지운다', () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      await fixture.history.record(
        ownerId: _ownerId,
        history: TaskHistory(
          id: 's1_20261207',
          seriesId: 's1',
          boardId: 'b1',
          title: 't',
          occurrenceDate: DateTime(2026, 12, 7),
          done: true,
        ),
      );

      await viewModel.deleteAccount.execute(_password);

      final remaining = _ok(await fixture.history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remaining, isEmpty);
    });

    test('보드가 먼저 사라진 뒤 남은 고아 히스토리도 지운다', () async {
      // `deleteByOwner`가 존재하는 이유 그 자체다 — `deleteByBoard`를
      // 보드마다 도는 것으로 갈음하면, 이미 지워진 보드의 잔재는 어떤
      // boardId로도 다시 찾을 수 없다. boardId가 가리키는 보드가 이미
      // 없는 기록을 심어서 그 경로가 실제로 지워지는지 본다.
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      await fixture.history.record(
        ownerId: _ownerId,
        history: TaskHistory(
          id: 's9_20261207',
          seriesId: 's9',
          boardId: 'board-that-no-longer-exists',
          title: 't',
          occurrenceDate: DateTime(2026, 12, 7),
          done: true,
        ),
      );

      await viewModel.deleteAccount.execute(_password);

      final remaining = _ok(await fixture.history.loadRange(
        ownerId: _ownerId,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remaining, isEmpty);
    });

    test('재인증 → 히스토리 → 태스크 → 보드 → 계정 순서로 지운다', () async {
      // `_Fixture.history`는 의도적으로 기록하지 않는다(위 주석 참고) —
      // 이 테스트만 `_RecordingHistory`로 바꿔 끼워서 순서를 직접 본다.
      final fixture = _Fixture();
      final recordingHistory = _RecordingHistory(fixture.log);
      final viewModel = DeleteAccountViewModel(
        authRepository: fixture.auth,
        boardRepository: fixture.boards,
        taskRepository: fixture.tasks,
        historyRepository: recordingHistory,
        groupRepository: fixture.groups,
        deleteGroupWithContentUseCase: fixture.deleteGroupWithContentUseCase,
      );
      await fixture.auth.signIn(email: _email, password: _password);
      addTearDown(viewModel.dispose);
      addTearDown(fixture.boards.dispose);
      addTearDown(fixture.tasks.dispose);
      addTearDown(fixture.local.dispose);

      await viewModel.deleteAccount.execute(_password);

      expect(fixture.log.calls,
          ['reauthenticate', 'history', 'tasks', 'boards', 'account']);
    });

    test('히스토리 삭제가 실패하면 그 뒤 아무것도 지우지 않고 계정을 남긴다',
        () async {
      final fixture = _Fixture();
      final recordingHistory = _RecordingHistory(fixture.log)
        ..failWith = const NetworkUnavailable();
      final viewModel = DeleteAccountViewModel(
        authRepository: fixture.auth,
        boardRepository: fixture.boards,
        taskRepository: fixture.tasks,
        historyRepository: recordingHistory,
        groupRepository: fixture.groups,
        deleteGroupWithContentUseCase: fixture.deleteGroupWithContentUseCase,
      );
      await fixture.auth.signIn(email: _email, password: _password);
      addTearDown(viewModel.dispose);
      addTearDown(fixture.boards.dispose);
      addTearDown(fixture.tasks.dispose);
      addTearDown(fixture.local.dispose);

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.deleteAccount.error, isTrue);
      expect(viewModel.outcome, isNull);
      expect(fixture.log.calls, ['reauthenticate', 'history']);
      expect(fixture.auth.deleteAccountCalls, 0);
      expect(fixture.auth.isAuthenticated, isTrue,
          reason: '데이터가 남았는데 계정이 사라지면 아무도 그것을 지울 수 없다');
      expect(fixture.remainingTasks, 1);
      expect(fixture.remainingBoards, 1);
    });
  });

  // Task 15 — 그룹을 소유·멤버로 두고 탈퇴할 때의 세 갈래(필수 검증
  // 5·6·7). `DeleteGroupWithContentUseCase` 자체의 삭제 **순서**는
  // 전용 파일(`delete_group_with_content_use_case_test.dart`)이 유발
  // 실패로 증명한다 — 여기서는 `DeleteAccountViewModel`이 그 세 갈래를
  // 올바르게 골라 부르는지만 본다.
  group('그룹을 소유·멤버로 두고 탈퇴', () {
    test('다른 멤버가 남아 있는 그룹을 소유하고 있으면 막고, 아무것도 지우지 않는다',
        () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      final group = _ok(
        await fixture.groups.create(ownerId: _ownerId, name: 'Shared Team'),
      );
      // 다른 멤버 하나. `GroupRepositoryMemory`에는 초대 없이 멤버를
      // 더하는 공개 API가 없으므로(가입은 `InviteRepository`의 몫) 공유
      // `LocalDataService`의 맵을 직접 채운다.
      fixture.local.groupMembersByGroupId[group.id]!['bob-uid'] = GroupMember(
        uid: 'bob-uid',
        groupId: group.id,
        role: GroupRole.editor,
        joinedAt: DateTime(2026, 1, 1),
      );
      // 그 그룹의 보드 하나 — 막혔다면 이것도 그대로여야 한다.
      final groupTag = groupOwnerId(group.id);
      fixture.boards.boardsByOwner[groupTag] = [
        Board(
          id: 'gb1',
          name: 'group board',
          ownerId: groupTag,
          createdAt: DateTime(2026, 1, 1),
          groupId: group.id,
          minRole: GroupRole.viewer,
        ),
      ];

      await viewModel.deleteAccount.execute(_password);

      expect(
        viewModel.outcome,
        isA<BlockedByGroupOwnership>().having(
          (o) => o.groupNames,
          'groupNames',
          ['Shared Team'],
        ),
      );
      expect(fixture.auth.deleteAccountCalls, 0);
      expect(fixture.auth.isAuthenticated, isTrue);
      // 개인 데이터도, 그룹 데이터도 하나도 건드리지 않았다.
      expect(fixture.remainingTasks, 1);
      expect(fixture.remainingBoards, 1);
      expect(fixture.boards.boardsByOwner[groupTag]?.length, 1);
      final stillMyGroups =
          _ok(await fixture.groups.loadMyGroups(uid: _ownerId));
      expect(stillMyGroups.map((g) => g.id), [group.id]);
    });

    test('소유한 그룹에 나 혼자뿐이면 계정 탈퇴가 그룹까지(보드·멤버 포함) 지운다',
        () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();

      final group = _ok(
        await fixture.groups.create(ownerId: _ownerId, name: 'Solo Team'),
      );
      final groupTag = groupOwnerId(group.id);
      fixture.boards.boardsByOwner[groupTag] = [
        Board(
          id: 'gb2',
          name: 'group board',
          ownerId: groupTag,
          createdAt: DateTime(2026, 1, 1),
          groupId: group.id,
          minRole: GroupRole.viewer,
        ),
      ];
      fixture.tasks.tasksByOwner[groupTag] = [
        Task(
          id: 'gt1',
          boardId: 'gb2',
          title: 'group task',
          status: TaskStatus.backlog,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];
      await fixture.history.record(
        ownerId: groupTag,
        history: TaskHistory(
          id: 'gs1_20261207',
          seriesId: 'gs1',
          boardId: 'gb2',
          title: 'group history',
          occurrenceDate: DateTime(2026, 12, 7),
          done: true,
        ),
      );

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.outcome, isA<AccountDeleted>());
      // 그룹의 보드·태스크·히스토리·멤버·그룹 문서 전부 사라졌다.
      expect(fixture.boards.boardsByOwner[groupTag] ?? const [], isEmpty);
      expect(fixture.tasks.tasksByOwner[groupTag] ?? const [], isEmpty);
      final remainingGroupHistory = _ok(await fixture.history.loadRange(
        ownerId: groupTag,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      ));
      expect(remainingGroupHistory, isEmpty);
      expect(fixture.local.groupsById.containsKey(group.id), isFalse);
      expect(
        fixture.local.groupMembersByGroupId[group.id] ?? const {},
        isEmpty,
      );
      // 개인 데이터도 평소대로 사라졌다.
      expect(fixture.remainingTasks, 0);
      expect(fixture.remainingBoards, 0);
    });

    test('멤버일 뿐인 그룹에서는 내 멤버 문서만 사라지고 그룹·보드는 그대로다',
        () async {
      final fixture = _Fixture();
      final viewModel = await fixture.signedIn();
      const otherOwnerId = 'uid-other-owner@example.com';

      final group = _ok(
        await fixture.groups
            .create(ownerId: otherOwnerId, name: 'Others Team'),
      );
      // 나를 그 그룹의 editor 멤버로 직접 심는다 — 위 테스트와 같은 이유로
      // `LocalDataService`를 직접 채운다.
      fixture.local.groupMembersByGroupId[group.id]![_ownerId] = GroupMember(
        uid: _ownerId,
        groupId: group.id,
        role: GroupRole.editor,
        joinedAt: DateTime(2026, 1, 1),
      );
      final groupTag = groupOwnerId(group.id);
      fixture.boards.boardsByOwner[groupTag] = [
        Board(
          id: 'gb3',
          name: 'others board',
          ownerId: groupTag,
          createdAt: DateTime(2026, 1, 1),
          groupId: group.id,
          minRole: GroupRole.viewer,
        ),
      ];

      await viewModel.deleteAccount.execute(_password);

      expect(viewModel.outcome, isA<AccountDeleted>());
      // 그룹과 그 보드는 그대로다 — 소유자가 아니므로 내가 지울 권리가
      // 없다.
      expect(fixture.local.groupsById.containsKey(group.id), isTrue);
      expect(fixture.boards.boardsByOwner[groupTag]?.length, 1);
      // 소유자(otherOwnerId)의 멤버 문서는 남고, 내 멤버 문서만 사라졌다.
      final remainingMembers =
          fixture.local.groupMembersByGroupId[group.id] ?? const {};
      expect(remainingMembers.containsKey(_ownerId), isFalse);
      expect(remainingMembers.containsKey(otherOwnerId), isTrue);
    });
  });
}
