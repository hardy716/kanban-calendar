import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/result.dart';

/// 보드와 그 보드의 태스크를 함께 지운다.
///
/// UseCase인 이유는 Repository 둘의 데이터를 합치기 때문이다 — 공식
/// 가이드가 UseCase를 두라는 첫 번째 조건이다. BoardRepository가
/// TaskRepository를 직접 부르면 "Repositories should never be aware of
/// each other"를 어긴다.
class DeleteBoardWithTasksUseCase {
  DeleteBoardWithTasksUseCase({
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
  })  : _boards = boardRepository,
        _tasks = taskRepository;

  final BoardRepository _boards;
  final TaskRepository _tasks;
  final _log = Logger('DeleteBoardWithTasksUseCase');

  /// 태스크를 **먼저** 지운다. 그게 실패하면 보드는 남긴다 —
  /// 순서를 뒤집으면 읽을 수 없는 고아 태스크가 영원히 남는다.
  Future<Result<void>> call({
    required String ownerId,
    required String boardId,
  }) async {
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
