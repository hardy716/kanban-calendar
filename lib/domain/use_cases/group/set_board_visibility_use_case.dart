import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/result.dart';
import '../../models/group/group_role.dart';

/// 그룹 보드의 공개범위(`minRole`)를 바꾸고, 그 보드의 태스크·히스토리
/// 전부를 같은 값으로 맞춘다.
///
/// **이 계획에서 가장 위험한 쓰기다.** `minRole`은 보드에서 태스크·
/// 히스토리로 비정규화된 값이다(계획서 "데이터 모양" — 그룹 쿼리가 경로
/// 하나만 쓰게 만들려고 일부러 그렇게 했다). 보드만 바꾸고 이 UseCase를
/// 거치지 않으면, 바뀌기 전 공개범위로 만들어진 과거 태스크·히스토리가
/// 계속 옛 권한으로 읽힌다 — editor 전용이던 기록이 보드를 admin
/// 전용으로 좁힌 뒤에도 editor에게 계속 보이는 **권한 누수**다.
///
/// **순서: 태스크·히스토리를 먼저, 보드를 가장 마지막에.**
/// `DeleteBoardWithTasksUseCase`가 히스토리→태스크→보드 순으로 지우는
/// 것과 같은 근거다 — 중간에 실패해도 되돌릴 수 있는 쪽(아직 바뀌지 않은
/// 보드)이 남아야 사용자가 다시 시도할 수 있다. 보드를 먼저 바꾸면
/// "보드는 admin 전용인데 태스크는 전원 공개"인 상태가 **그대로 저장된
/// 채** 남고, 그 상태를 알려주는 어떤 신호도 UI에 없다. 태스크·히스토리를
/// 먼저 바꾸면 실패해도 방향은 "일부 문서가 이미 더 좁아졌다"(안전한
/// 쪽)이고, 보드는 옛 값 그대로라 재시도가 멱등하게 나머지를 마저
/// 좁힌다.
///
/// 태스크와 히스토리 사이의 순서는 서로에게 안전과 무관하다 — 어느
/// 쪽이 먼저든 "보드보다 먼저"이기만 하면 된다. 계획서가 적은 순서
/// (태스크·히스토리)를 그대로 따른다.
///
/// 이 호출은 **admin으로 실행된다**는 전제가 있다 — `firestore.rules`는
/// 태스크·히스토리의 `minRole`을 바꾸는 쓰기를 admin에게만 허용한다
/// (editor가 낮추면 자기보다 권한이 낮은 사람에게 접근을 내주는 누수가
/// 되기 때문이다). 그 규칙을 넓히지 않는다 — 이 UseCase는 호출부
/// (ViewModel)가 이미 admin임을 UI로 확인한 뒤에만 부른다는 가정 위에
/// 선다.
class SetBoardVisibilityUseCase {
  SetBoardVisibilityUseCase({
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
  })  : _boards = boardRepository,
        _tasks = taskRepository,
        _history = historyRepository;

  final BoardRepository _boards;
  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final _log = Logger('SetBoardVisibilityUseCase');

  Future<Result<void>> call({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async {
    // `groupId`를 그대로 넘긴다 — `"group:"` 접두사 조립은
    // `TaskRepository.updateMinRoleByBoard`의 dartdoc이 설명하는 이유로
    // Repository 구현(data/repositories) 안에서 한다. 이 UseCase는
    // domain/ 레이어라 그 접두사를 만드는 `groupOwnerId`(data/services)를
    // import할 수 없다 — 할 수 있다면 아키텍처 규칙이 깨진다.
    final tasksUpdated = await _tasks.updateMinRoleByBoard(
      groupId: groupId,
      boardId: boardId,
      minRole: minRole,
    );
    switch (tasksUpdated) {
      case Error<void>():
        _log.warning(
          'task minRole update failed, keeping board unchanged: '
          '${tasksUpdated.error}',
        );
        return Result.error(tasksUpdated.error);
      case Ok<void>():
        break;
    }

    final historyUpdated = await _history.updateMinRoleByBoard(
      groupId: groupId,
      boardId: boardId,
      minRole: minRole,
    );
    switch (historyUpdated) {
      case Error<void>():
        _log.warning(
          'history minRole update failed, keeping board unchanged: '
          '${historyUpdated.error}',
        );
        return Result.error(historyUpdated.error);
      case Ok<void>():
        break;
    }

    // 보드는 **가장 마지막에** 바뀐다 — 클래스 머리말의 순서 근거.
    return _boards.changeMinRole(boardId: boardId, minRole: minRole);
  }
}
