import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../utils/result.dart';

/// 태스크 데이터의 단일 진실.
///
/// 소유자 필터는 전부 여기서 건다 — Firestore 보안 규칙이 컬렉션 쿼리를
/// 필터만 보고 검증하므로, ownerId 동등 필터가 없는 쿼리는 빈 결과가
/// 아니라 permission-denied로 거부된다.
///
/// **개인 메서드와 그룹 메서드는 따로 둔다** — `BoardRepository`와 같은
/// 이유다. [watchGroupTasks]가 별도 메서드인 이유를 그 클래스 docstring이
/// 설명한다.
abstract class TaskRepository {
  /// 한 보드의 태스크를 실시간으로 흘린다.
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  });

  /// 소유자의 모든 보드에 걸친 태스크를 실시간으로 흘린다.
  Stream<List<Task>> watchAll({required String ownerId});

  /// 한 그룹의 태스크를 실시간으로 흘린다. [boardId]를 주면 그 보드로
  /// 좁힌다 — null이면 그룹 전체(여러 보드에 걸친) 태스크다.
  ///
  /// **`groupId` 동등 + `minRole` whereIn뿐이다.** `ownerId` 필터는 걸지
  /// 않는다 — `groupId`가 그 역할을 한다. `minRole` whereIn은 접근 조건이지
  /// 최적화가 아니다: 그 필터가 없는 그룹 쿼리는 문서가 있어도
  /// permission-denied로 거부된다(`BoardRepository.watchGroupBoards`
  /// docstring 참고). [myRole]을 [GroupRole.allowedMinRoleNames]로 바꿔
  /// 그 목록을 만든다 — 구현마다 다시 조립하지 않는다.
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  });

  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  });

  Future<Result<List<Task>>> loadAll({required String ownerId});

  Future<Result<Task>> add({required String ownerId, required Task task});

  /// 그룹 태스크를 만든다. [add]와 달리 `ownerId`·`groupId`·`minRole`
  /// 셋을 함께 쓴다 — [BoardRepository.addGroupBoard]와 같은 이유로
  /// `"group:"` 접두사 조립은 이 메서드의 구현(data/repositories) 안에서
  /// `groupOwnerId(groupId)`로 한다. 호출부(ui/·domain/)가 직접 조립하면
  /// 그 레이어가 `groupOwnerId`를 가진 data/services/를 import해야 하는데,
  /// 그건 아키텍처 규칙이 막는다.
  ///
  /// **[minRole]은 호출부가 보드에서 복사한 값이어야 한다.** 태스크마다
  /// 다른 공개범위를 UI가 고르게 하지 않는다 — 계획서 13.5의 계약이다.
  /// 규칙이 생성 시 보드를 한 번 조회해 이 값과 보드의 `minRole`이 같은지
  /// 강제하므로, 어긋나면 조용히 쓰이는 게 아니라 거부당한다.
  Future<Result<Task>> addGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  });

  Future<Result<void>> update(Task task);

  Future<Result<void>> delete(String taskId);

  /// 삭제한 태스크를 같은 id로 되살린다. Undo가 쓴다.
  Future<Result<void>> restore({required String ownerId, required Task task});

  /// 그룹 태스크를 되살린다. [restore]와 [add]/[addGroupTask]가 갈리는
  /// 것과 같은 이유 — 그룹 보드에서 지운 태스크를 Undo로 되살릴 때도
  /// `ownerId`·`groupId`·`minRole`을 다시 함께 써야 한다. [minRole]은
  /// 역시 보드에서 복사한 값이다.
  Future<Result<void>> restoreGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  });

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

  /// 한 그룹의 태스크를 전부 지운다. `DeleteGroupWithContentUseCase`가
  /// 쓴다(보드·멤버·그룹 문서보다 먼저 — 그 클래스의 머리말 참고).
  ///
  /// **`ownerId == groupOwnerId(groupId)` 동등만으로는 쿼리가 거부된다** —
  /// `BoardRepository.deleteByGroup`의 dartdoc과 같은 이유다. 구현은
  /// [GroupRole.admin]의 `allowedMinRoleNames`(셋 전부)를 `minRole`
  /// whereIn으로 걸어 공개범위와 무관하게 그룹의 태스크를 전부 찾는다 —
  /// 이 메서드를 부르는 쪽은 항상 그룹 소유자(=admin)라는 전제다.
  Future<Result<void>> deleteByGroup({required String groupId});

  /// 한 보드의 태스크 전부의 `minRole`을 [minRole]로 바꾼다.
  /// `SetBoardVisibilityUseCase`가 보드 공개범위를 바꿀 때 쓴다.
  ///
  /// **`ownerId`가 아니라 [groupId]를 받는다.** 이 메서드의 호출부
  /// (`SetBoardVisibilityUseCase`)는 domain/ 레이어라 `"group:"` 접두사를
  /// 조립하는 `groupOwnerId`(data/services/model)를 import할 수 없다 —
  /// `domain/은 data/services/를 모른다`는 아키텍처 규칙(`dependency_rule_
  /// test.dart`) 때문이다. 그래서 조립은 이 메서드의 구현(data/repositories,
  /// 이미 `groupOwnerId`를 import할 수 있는 레이어) 안에서 한다.
  ///
  /// **보드의 `minRole`을 바꾸고 이 메서드를 부르지 않으면 권한 누수다** —
  /// `minRole`은 보드에서 태스크로 비정규화된 값이라(계획서 "데이터 모양"),
  /// 보드만 바뀌면 태스크는 옛 공개범위로 계속 읽힌다. `deleteByBoard`와
  /// 같은 500개 배치 분할이 필요하다(태스크 수가 그만큼일 수 있다).
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  });
}
