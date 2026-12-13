import 'package:logging/logging.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/app_error.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// 계정 탈퇴의 ViewModel.
///
/// **왜 UseCase가 아닌가.** Repository 셋을 걸치는 동작이니 공식 가이드대로면
/// `domain/use_cases/`에 `DeleteAccountUseCase`가 있어야 하고, 이 레포에도
/// 같은 모양의 `DeleteBoardWithTasksUseCase`가 이미 있다. 그런데 이 동작은
/// [AuthRepository]를 알아야 하고, 그 추상 클래스는 `ChangeNotifier`를
/// 상속한다 — 즉 `package:flutter/foundation.dart`에 묶여 있다. `domain/`은
/// Flutter를 전이적으로도 몰라야 한다는 것이 이 레포의 아키텍처 규칙이고
/// (`test/architecture/dependency_rule_test.dart`), 그 규칙을 깨느니
/// 순서 지식을 ViewModel에 두는 쪽을 골랐다. [AuthRepository]가
/// `ChangeNotifier`인 데는 이유가 있다(라우터의 `refreshListenable`), 그걸
/// 되돌리는 쪽이 훨씬 비싸다.
///
/// **순서가 이 클래스의 전부다.**
///
/// 1. 비밀번호를 다시 확인한다. 틀리면 아무것도 지우지 않고 돌아간다.
/// 2. 히스토리를 지운다.
/// 3. 태스크를 지운다.
/// 4. 보드를 지운다.
/// 5. 계정과 사용자 문서를 지운다.
///
/// 계정을 먼저 지우면 토큰이 무효가 되고, 보안 규칙이 모든 문서에
/// `ownerId == request.auth.uid`를 요구하므로 **그 데이터를 지울 수 있는
/// 주체가 세상에서 사라진다.** 읽을 수도 지울 수도 없는 문서가 과금 대상으로
/// 영원히 남는다. `DeleteBoardWithTasksUseCase`가 히스토리와 태스크를 먼저
/// 지우는 것과 같은 이유이고, 여기서는 되돌릴 길이 아예 없어서 더 세다.
///
/// 히스토리를 태스크·보드보다도 앞에 두는 이유는 하나 더 있다: 보드가
/// 먼저 사라지면 지워진 보드 id는 어느 화면도 다시 입에 담지 않으므로,
/// 그 뒤에 히스토리 삭제가 실패하면 남은 기록은 누구도 다시 가리킬 수
/// 없는 고아가 된다. `TaskRepository.deleteByOwner`의 주석과 같은 함정이다.
///
/// 중간에 실패하면 **계정을 남긴다.** 데이터가 일부 지워진 채로 계정이 살아
/// 있는 상태는 사용자가 다시 눌러 이어갈 수 있다(2·3·4단계는 멱등이다).
/// 반대로 계정만 사라지고 데이터가 남은 상태는 누구도 손댈 수 없다.
class DeleteAccountViewModel {
  DeleteAccountViewModel({
    required AuthRepository authRepository,
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
  })  : _auth = authRepository,
        _boards = boardRepository,
        _tasks = taskRepository,
        _history = historyRepository {
    deleteAccount = Command1(_deleteAccount);
  }

  final AuthRepository _auth;
  final BoardRepository _boards;
  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final _log = Logger('DeleteAccountViewModel');

  /// 인자는 확인용 비밀번호다. 성공하면 [outcome]으로 답이 나온다.
  late final Command1<void, String> deleteAccount;

  DeleteAccountOutcome? _outcome;

  /// 마지막 [deleteAccount]가 받은 답. 아직 시도하지 않았거나 그 시도가
  /// 실패(네트워크·권한)로 끝났으면 null이다.
  ///
  /// `deleteAccount.completed`와 다른 사실이다 — 비밀번호가 틀려도 그 호출은
  /// 성공이므로 completed가 된다. 화면은 이 값을 봐야 한다.
  /// [LoginViewModel.verified]가 같은 함정을 막는 것과 같은 모양이다.
  DeleteAccountOutcome? get outcome => _outcome;

  Future<Result<void>> _deleteAccount(String password) async {
    // 앞선 답을 먼저 버린다. 이번 시도의 결과만 화면에 남아야 한다.
    _outcome = null;

    // uid는 **지우기 전에** 잡아 둔다. 4단계가 끝나면 `userId`는 null이 되고,
    // 중간에 다시 읽으면 빈 소유자로 쿼리를 날리게 된다.
    final ownerId = _auth.userId;
    if (ownerId == null) return const Result.error(Unauthenticated());

    final reauthenticated = await _auth.reauthenticate(password: password);
    switch (reauthenticated) {
      case Error<bool>(:final error):
        return Result.error(error);
      case Ok<bool>(value: false):
        // 틀린 비밀번호는 실패가 아니라 답이다. 아무것도 지우지 않았다.
        _outcome = const WrongPassword();
        return const Result.ok(null);
      case Ok<bool>():
        break;
    }

    final historyDeleted = await _history.deleteByOwner(ownerId: ownerId);
    if (historyDeleted case Error<void>(:final error)) {
      _log.warning('history deletion failed, keeping account: $error');
      return Result.error(error);
    }

    final tasksDeleted = await _tasks.deleteByOwner(ownerId: ownerId);
    if (tasksDeleted case Error<void>(:final error)) {
      _log.warning('task deletion failed, keeping account: $error');
      return Result.error(error);
    }

    final boardsDeleted = await _boards.deleteByOwner(ownerId: ownerId);
    if (boardsDeleted case Error<void>(:final error)) {
      _log.warning('board deletion failed, keeping account: $error');
      return Result.error(error);
    }

    final accountDeleted = await _auth.deleteAccount();
    if (accountDeleted case Error<void>(:final error)) {
      _log.warning('account deletion failed after data was removed: $error');
      return Result.error(error);
    }

    _outcome = const AccountDeleted();
    return const Result.ok(null);
  }

  /// [deleteAccount]가 들고 있는 리스너를 끊는다.
  ///
  /// [LogoutViewModel]과 같은 이유다 — 라우터가 `refresh()`될 때마다 라우트
  /// builder가 다시 돌아 ViewModel이 새로 만들어진다.
  void dispose() {
    deleteAccount.dispose();
  }
}
