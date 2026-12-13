import 'package:logging/logging.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/group/group_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/auth/auth_outcome.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/use_cases/group/delete_group_with_content_use_case.dart';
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
/// 2. 내가 속한 그룹을 분류한다 — 내가 **소유한** 그룹에 다른 멤버가
///    남아 있으면 **여기서 멈춘다**(아래 "그룹을 소유하고 있으면" 단락).
/// 3. 내가 소유했고(이제는 확인됐듯 혼자뿐인) 그룹은 통째로 지운다.
///    내가 멤버일 뿐인 그룹은 나간다(내 멤버 문서만).
/// 4. 히스토리를 지운다.
/// 5. 태스크를 지운다.
/// 6. 보드를 지운다.
/// 7. 계정과 사용자 문서를 지운다.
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
/// 있는 상태는 사용자가 다시 눌러 이어갈 수 있다(2~6단계는 멱등이다 —
/// 그룹 삭제·탈퇴도 같은 id를 다시 지우거나 이미 나간 멤버 문서를 다시
/// 지우는 것이라 몇 번을 다시 돌아도 같은 결과다).
/// 반대로 계정만 사라지고 데이터가 남은 상태는 누구도 손댈 수 없다.
///
/// **그룹을 소유하고 있으면(Task 15의 판단).** 다른 멤버가 남아 있는
/// 그룹을 소유한 채 탈퇴하면 두 나쁜 선택지뿐이다 — 그룹을 지워 남의
/// 보드를 함께 없애거나, 소유권을 자동으로 넘겨 받는 사람이 동의한
/// 적 없는 책임을 지운다. 그래서 **막는다**: 그런 그룹이 하나라도
/// 있으면 `outcome`이 [BlockedByGroupOwnership]이 되고, **이 호출은
/// 아무것도 지우지 않는다**(개인 데이터도, 다른 소유 그룹도) — `WrongPassword`
/// 와 같은 전부-아니면-전무 경계다. 내가 소유한 그룹 중 **혼자뿐인** 것은
/// 막을 이유가 없다 — 그래서 그 그룹들은 막힌 그룹이 하나도 없을 때만
/// (2단계가 전부 끝난 뒤) 3단계에서 지운다. [BlockedByGroupOwnership]과
/// 함께 전달하는 그룹 이름은 "그룹 관리 화면에서 다른 멤버를 전부
/// 내보내면 혼자가 되어 이 막힘이 풀린다"는 사실을 사용자가 알 수
/// 있게 하려는 것이다 — 이 앱에는 소유권 이전 기능도 그룹 삭제 버튼도
/// 아직 없으므로([BlockedByGroupOwnership]의 dartdoc 참고), 그것이 실제로
/// 쓸 수 있는 유일한 경로다.
class DeleteAccountViewModel {
  DeleteAccountViewModel({
    required AuthRepository authRepository,
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
    required GroupRepository groupRepository,
    required DeleteGroupWithContentUseCase deleteGroupWithContentUseCase,
  })  : _auth = authRepository,
        _boards = boardRepository,
        _tasks = taskRepository,
        _history = historyRepository,
        _groups = groupRepository,
        _deleteGroupWithContent = deleteGroupWithContentUseCase {
    deleteAccount = Command1(_deleteAccount);
  }

  final AuthRepository _auth;
  final BoardRepository _boards;
  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final GroupRepository _groups;
  final DeleteGroupWithContentUseCase _deleteGroupWithContent;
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

    final groupsHandled = await _handleMyGroups(ownerId);
    switch (groupsHandled) {
      case Error<bool>(:final error):
        _log.warning('group handling failed, keeping account: $error');
        return Result.error(error);
      case Ok<bool>(value: false):
        // 막혔다 — outcome은 _handleMyGroups가 이미 채웠다. 아무것도
        // 지우지 않았다.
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

  /// 내가 속한 그룹을 소유/멤버로 가르고, 클래스 머리말의 판단대로
  /// 처리한다. 돌려주는 `bool`은 "나머지 탈퇴를 계속해도 되는가"다 —
  /// `false`면 [_outcome]에 [BlockedByGroupOwnership]을 채워 뒀고, 호출부는
  /// 거기서 멈춰야 한다.
  ///
  /// **검사를 먼저 전부 끝내고, 그 뒤에만 지운다.** 그룹 A는 혼자뿐이라
  /// 지우는 중에 그룹 B가 다른 멤버 때문에 막혔다는 것을 알게 되면,
  /// 이미 지운 A를 되돌릴 수 없다 — "막히면 아무것도 지우지 않는다"는
  /// 약속이 깨진다. 그래서 먼저 전부 분류·확인하고, 막는 것이 하나도
  /// 없을 때만 지우기 시작한다.
  Future<Result<bool>> _handleMyGroups(String ownerId) async {
    final myGroupsLoaded = await _groups.loadMyGroups(uid: ownerId);
    final List<Group> myGroups;
    switch (myGroupsLoaded) {
      case Error(:final error):
        _log.warning('loadMyGroups failed: $error');
        return Result.error(error);
      case Ok(:final value):
        myGroups = value;
    }

    final owned = <Group>[];
    final memberOnly = <Group>[];
    for (final group in myGroups) {
      if (group.ownerId == ownerId) {
        owned.add(group);
      } else {
        memberOnly.add(group);
      }
    }

    // 소유한 그룹마다 멤버 수를 먼저 **전부** 확인한다 — 하나라도 다른
    // 멤버가 있으면 지우기 시작하기 전에 막아야 한다(이 메서드의
    // 머리말 참고).
    final blockingNames = <String>[];
    for (final group in owned) {
      final membersLoaded = await _groups.loadMembers(groupId: group.id);
      switch (membersLoaded) {
        case Error(:final error):
          _log.warning(
            'loadMembers failed for ${group.id}, keeping account: $error',
          );
          return Result.error(error);
        case Ok(:final value):
          if (value.length > 1) blockingNames.add(group.name);
      }
    }

    if (blockingNames.isNotEmpty) {
      _outcome = BlockedByGroupOwnership(List.unmodifiable(blockingNames));
      return const Result.ok(false);
    }

    // 막는 그룹이 없다 — 소유한 그룹은(확인됐듯 전부 혼자뿐이다) 통째로
    // 지우고, 멤버일 뿐인 그룹은 나간다.
    for (final group in owned) {
      final deleted = await _deleteGroupWithContent(
        groupId: group.id,
        ownerId: ownerId,
      );
      if (deleted case Error(:final error)) {
        _log.warning(
          'owned group ${group.id} deletion failed, keeping account: $error',
        );
        return Result.error(error);
      }
    }

    for (final group in memberOnly) {
      final left = await _groups.leave(groupId: group.id, uid: ownerId);
      if (left case Error(:final error)) {
        _log.warning(
          'leaving group ${group.id} failed, keeping account: $error',
        );
        return Result.error(error);
      }
    }

    return const Result.ok(true);
  }

  /// [deleteAccount]가 들고 있는 리스너를 끊는다.
  ///
  /// [LogoutViewModel]과 같은 이유다 — 라우터가 `refresh()`될 때마다 라우트
  /// builder가 다시 돌아 ViewModel이 새로 만들어진다.
  void dispose() {
    deleteAccount.dispose();
  }
}
