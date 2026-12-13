import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/result.dart';

/// 보드와 그 보드의 태스크·히스토리를 함께 지운다.
///
/// UseCase인 이유는 Repository 여럿의 데이터를 합치기 때문이다 — 공식
/// 가이드가 UseCase를 두라는 첫 번째 조건이다. BoardRepository가
/// TaskRepository를 직접 부르면 "Repositories should never be aware of
/// each other"를 어긴다.
class DeleteBoardWithTasksUseCase {
  DeleteBoardWithTasksUseCase({
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
  })  : _boards = boardRepository,
        _tasks = taskRepository,
        _history = historyRepository;

  final BoardRepository _boards;
  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final _log = Logger('DeleteBoardWithTasksUseCase');

  /// 히스토리를 **가장 먼저** 지운다. 보드나 태스크가 먼저 사라지면
  /// 그 뒤에 히스토리 삭제가 실패해도 이 보드를 가리킬 수 있는 문서가
  /// 하나도 남지 않아 그 기록에는 영영 닿지 못한다 — 어떤 화면도 사라진
  /// 보드 id를 다시 입에 담지 않는다. `TaskRepository.deleteByOwner`의
  /// 주석과 같은 함정이다. 히스토리를 먼저 지우면 실패해도 보드와 태스크가
  /// 그대로 남아 사용자가 다시 시도할 수 있다.
  ///
  /// 그다음 태스크를 지운다. 그게 실패하면 보드는 남긴다 — 순서를
  /// 뒤집으면 읽을 수 없는 고아 태스크가 영원히 남는다.
  Future<Result<void>> call({
    required String ownerId,
    required String boardId,
  }) async {
    final historyDeleted = await _history.deleteByBoard(
      ownerId: ownerId,
      boardId: boardId,
    );
    switch (historyDeleted) {
      case Error<void>():
        _log.warning(
          'history deletion failed, keeping board: ${historyDeleted.error}',
        );
        return Result.error(historyDeleted.error);
      case Ok<void>():
        break;
    }

    final deleted = await _tasks.deleteByBoard(
      ownerId: ownerId,
      boardId: boardId,
    );
    switch (deleted) {
      case Error<void>():
        _log.warning('task deletion failed, keeping board: ${deleted.error}');
        return Result.error(deleted.error);
      case Ok<void>():
        return _boards.delete(boardId);
    }
  }
}
