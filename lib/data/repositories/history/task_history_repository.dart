import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/history/task_history.dart';
import '../../../utils/result.dart';

/// 지나간 반복 회차 기록의 단일 진실.
///
/// **태스크와 달리 범위로만 읽는다.** 태스크는 `watchAll`로 소유자의 전체를
/// 흘려도 되지만(개수가 사용자가 만든 만큼으로 묶인다) 히스토리는 시간이
/// 지나는 것만으로 무한히 쌓인다. 날짜 범위가 없는 조회는 이 인터페이스에
/// 아예 없다.
///
/// 소유자 필터는 전부 여기서 건다 — Firestore 보안 규칙이 컬렉션 쿼리를
/// 필터만 보고 검증하므로, ownerId 동등 필터가 없는 쿼리는 빈 결과가 아니라
/// permission-denied로 거부된다.
///
/// **개인 메서드와 그룹 메서드는 따로 둔다** — `BoardRepository`와 같은
/// 이유다.
abstract class TaskHistoryRepository {
  /// [from]과 [to] 사이(양 끝 포함)의 기록을 실시간으로 흘린다.
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  });

  /// 한 그룹의 [from]과 [to] 사이(양 끝 포함) 기록을 실시간으로 흘린다.
  ///
  /// **`groupId` 동등 + `minRole` whereIn + `occurrenceDate` 범위뿐이다.**
  /// `ownerId` 필터는 걸지 않는다 — `groupId`가 그 역할을 한다. `minRole`
  /// whereIn은 접근 조건이다: 없으면 문서가 있어도 permission-denied로
  /// 거부된다(`BoardRepository.watchGroupBoards` docstring 참고).
  /// [myRole]을 [GroupRole.allowedMinRoleNames]로 바꿔 그 목록을 만든다.
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  });

  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  });

  /// 회차 1건을 기록한다. **멱등이다** — 문서 id가
  /// `{seriesId}_{yyyyMMdd}`로 결정적이라 같은 회차를 두 번 써도 하나다.
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  });

  /// 한 보드의 기록을 모두 지운다. **보드 삭제가 쓴다.**
  ///
  /// 태스크 삭제는 이것을 부르지 않는다 — 시리즈를 지우는 것은 "앞으로 이
  /// 반복을 안 한다"는 뜻이지 과거에 한 일을 부정하는 게 아니다.
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  });

  /// 소유자의 기록을 전부 지운다. **계정 삭제가 쓴다.**
  ///
  /// `deleteByBoard`를 보드마다 도는 것으로 갈음하지 않는다 — 지워진 보드의
  /// 잔재는 그 방식으로 영영 닿지 못하는데, 계정이 사라진 뒤에는 아무도
  /// 그것을 지울 수 없다. `TaskRepository.deleteByOwner`와 같은 이유다.
  Future<Result<void>> deleteByOwner({required String ownerId});
}
