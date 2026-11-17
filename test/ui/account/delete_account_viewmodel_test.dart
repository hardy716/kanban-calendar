// 계정 탈퇴의 **순서**를 못 박는다.
//
// 이 ViewModel에서 틀리면 되돌릴 수 없는 것이 하나 있다: 계정을 데이터보다
// 먼저 지우는 것. 계정이 사라지는 순간 토큰이 무효가 되고 보안 규칙이 모든
// 문서에 `ownerId == request.auth.uid`를 요구하므로, 남은 보드와 태스크를
// 지울 수 있는 주체가 세상에서 사라진다 — 콘솔로 손수 지우기 전까지 과금
// 대상으로 영원히 남는다. 그래서 "성공했다"가 아니라 **호출 순서**를 본다.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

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

  Future<DeleteAccountViewModel> signedIn() async {
    await auth.signIn(email: _email, password: _password);
    expect(auth.userId, _ownerId, reason: '대역이 로그인되지 않았다');

    final viewModel = DeleteAccountViewModel(
      authRepository: auth,
      boardRepository: boards,
      taskRepository: tasks,
    );
    addTearDown(viewModel.dispose);
    addTearDown(boards.dispose);
    addTearDown(tasks.dispose);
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
    );
    addTearDown(viewModel.dispose);
    addTearDown(fixture.boards.dispose);
    addTearDown(fixture.tasks.dispose);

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
    );
    addTearDown(fixture.boards.dispose);
    addTearDown(fixture.tasks.dispose);

    viewModel.dispose();

    await expectLater(
      viewModel.deleteAccount.execute(_password),
      throwsA(isA<FlutterError>()),
    );
  });
}
