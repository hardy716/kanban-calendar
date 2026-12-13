import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../utils/result.dart';

/// 태스크 데이터의 단일 진실.
///
/// 소유자 필터는 전부 여기서 건다 — Firestore 보안 규칙이 컬렉션 쿼리를
/// 필터만 보고 검증하므로, ownerId 동등 필터가 없는 쿼리는 빈 결과가
/// 아니라 permission-denied로 거부된다.
abstract class TaskRepository {
  /// 한 보드의 태스크를 실시간으로 흘린다.
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  });

  /// 소유자의 모든 보드에 걸친 태스크를 실시간으로 흘린다.
  Stream<List<Task>> watchAll({required String ownerId});

  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  });

  Future<Result<List<Task>>> loadAll({required String ownerId});

  Future<Result<Task>> add({required String ownerId, required Task task});

  Future<Result<void>> update(Task task);

  Future<Result<void>> delete(String taskId);

  /// 삭제한 태스크를 같은 id로 되살린다. Undo가 쓴다.
  Future<Result<void>> restore({required String ownerId, required Task task});

  Future<Result<void>> move({
    required String taskId,
    required TaskStatus status,
  });

  /// 반복 회차를 한 칸 전진시킨다. **트랜잭션이다.**
  ///
  /// [expectedDueDate]와 현재 문서의 `dueDate`가 다르면 아무것도 쓰지 않고
  /// `false`를 돌려준다. 그 경우는 다른 기기가 이미 전진시켰거나, 사용자가
  /// 방금 날짜를 고쳤다는 뜻이다 — 덮어쓰면 A기기에서 막 `done`으로 옮긴
  /// 것을 B기기의 뒤처진 패스가 `backlog`로 되돌린다.
  ///
  /// `update`로 갈음할 수 없는 유일한 연산이다. 나머지 쓰기는 사용자의
  /// 명시적 행위라 마지막 쓰기가 이기는 것이 옳지만, 이것은 **배경 작업**이라
  /// 사용자의 행위를 이겨서는 안 된다.
  Future<Result<bool>> advanceOccurrence({
    required String taskId,
    required DateTime expectedDueDate,
    required DateTime nextDueDate,
    required DateTime? nextStartDate,
    required bool clearRecurrence,
  });

  /// 한 보드의 태스크 수. 삭제 확인창이 쓴다.
  ///
  /// 실패를 0으로 위장하지 않는다 — 과거에 permission-denied를 삼켜 0을
  /// 반환하는 바람에 확인창이 "0개가 함께 삭제됩니다"라고 거짓말했다.
  Future<Result<int>> countByBoard({
    required String ownerId,
    required String boardId,
  });

  /// 한 보드의 태스크를 모두 지운다. 보드 삭제가 쓴다.
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  });

  /// 소유자의 태스크를 보드와 상관없이 모두 지운다. 계정 삭제가 쓴다.
  ///
  /// [deleteByBoard]를 보드마다 돌리는 것으로 갈음하지 않는다 — 보드에
  /// 속하지 않게 된 태스크(지워진 보드의 잔재)가 있으면 그 방식은 영영
  /// 닿지 못하는데, 계정이 사라진 뒤에는 아무도 그것을 지울 수 없다.
  Future<Result<void>> deleteByOwner({required String ownerId});
}
