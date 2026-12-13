import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/group/group_repository.dart';
import '../../../data/repositories/history/task_history_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../utils/result.dart';

/// 그룹과 그 안의 모든 것을 지운다.
///
/// **이 UseCase가 없으면 Task 3 규칙 주석이 거짓말이 된다.** 거기서
/// 그룹 삭제를 소유자로 제한한 근거가 "그룹을 지우면 그 안의 보드·태스크·
/// 히스토리가 전부 닿지 못하게 된다"인데, 그것을 실제로 지우는 코드가
/// 없으면 삭제할 때마다 영영 닿지 못하는 문서가 쌓인다. Firestore는
/// 하위 컬렉션을 연쇄 삭제하지 않고, 그룹 문서가 사라진 뒤에는 어느
/// 화면도 그 gid를 다시 입에 담지 않는다.
///
/// **순서: 히스토리 → 태스크 → 보드 → (소유자를 뺀) 멤버 → 그룹 문서 →
/// 소유자 자신의 멤버 문서.** 앞의 넷은 `DeleteBoardWithTasksUseCase`·
/// `SetBoardVisibilityUseCase`와 같은 근거다 — 되돌릴 수 있는 쪽(아직
/// 안 지워진 데이터)을 남기고, 실패하면 거기서 멈춰 사용자가 다시
/// 시도할 수 있게 한다. 그룹 문서를 보드·태스크·히스토리보다 먼저
/// 지우면 규칙의 `hasRole`이 멤버 문서를 찾지 못해(`isGroupDoc`·`hasRole`은
/// 멤버십이 아니라 그룹 문서의 존재와 무관하지만, 생성 시 보드를 조회하는
/// 검사 등 그룹의 존재를 전제하는 경로가 있다) 나머지 삭제가 거부될 수
/// 있다 — 자기 발등을 찍는 순서다.
///
/// **마지막 두 단계가 거꾸로인 이유 — 읽지 말고 실패시켜서 찾은 것이다.**
/// `firestore.rules`의 멤버 삭제 규칙은 이렇다:
/// ```
/// allow delete: if verified()
///               && (request.auth.uid == uid || hasRole(gid, 'admin'))
///               && !isGroupOwner(gid, uid);
/// ```
/// `isGroupOwner(gid, uid)`는 **그룹 문서를 `get()`으로 본다.** 그룹
/// 문서가 아직 있고 그 `ownerId`가 `uid`와 같으면 `isGroupOwner`는
/// 참이고, `!isGroupOwner`는 거짓이 되어 **소유자 자신의 멤버 문서
/// 삭제는 그룹 문서가 남아 있는 동안 항상 거부된다** — 호출자가 admin
/// 이어도, 본인이어도 소용없다. 반대로 **그룹 문서가 이미 지워진
/// 뒤에는** `exists(...)`가 거짓이 되어 `isGroupOwner`가 거짓, `!isGroupOwner`가
/// 참이 되므로 그제서야 허용된다. 에뮬레이터로 두 순서를 직접 돌려
/// 확인했다(`DeleteGroupWithContentUseCase`의 테스트와 `rules.test.mjs`의
/// "그룹 삭제·계정 탈퇴의 연쇄" 참고) — 코드를 읽기만 해서는 이 비대칭이
/// 보이지 않는다.
///
/// 그래서 "멤버 → 그룹, 마지막"이라는 계획서의 문장은 **소유자가 아닌
/// 멤버**에 한정해서만 맞다. 소유자 자신의 멤버 문서는 그룹 문서보다
/// **나중에** 지워야 하고, 그 반대 순서는 규칙이 원천적으로 막는다.
/// 두 커밋을 배치 하나로 묶어도 소용없다 — `get()`은 배치 **이전** 상태를
/// 보므로(`isGroupOwnerAfter`가 생성 쪽에만 따로 있는 이유와 같다),
/// 같은 배치 안에 그룹 삭제와 소유자의 멤버 삭제를 함께 담아도 멤버
/// 삭제 쪽은 여전히 "그룹 문서가 아직 있다"는 상태로 평가돼 거부된다.
///
/// **그룹 문서 삭제와 소유자의 멤버 문서 삭제 사이에는 작지만 메워지지
/// 않는 틈이 있다.** 그룹 문서가 사라진 **직후**, 소유자의 멤버 문서를
/// 지우는 마지막 쓰기가 실패하면(네트워크 등) 그 문서 하나가 고아로
/// 남는다 — 그룹 문서가 없으니 `watchMyGroups`의 `doc.exists` 필터가
/// 걸러내 화면에는 다시 나타나지 않지만, `groups/{gid}/members/{uid}`
/// 경로 자체는 남는다. 규칙을 고치지 않고는(이 Task의 제약) 두 쓰기를
/// 하나의 원자적 단위로 묶을 방법이 없다 — 알고 있는 한계이고, [removeMember]
/// 쪽은 멱등이라 재시도로 좁혀지지만 완전히 없애지는 못한다.
class DeleteGroupWithContentUseCase {
  DeleteGroupWithContentUseCase({
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required TaskHistoryRepository historyRepository,
    required GroupRepository groupRepository,
  })  : _boards = boardRepository,
        _tasks = taskRepository,
        _history = historyRepository,
        _groups = groupRepository;

  final BoardRepository _boards;
  final TaskRepository _tasks;
  final TaskHistoryRepository _history;
  final GroupRepository _groups;
  final _log = Logger('DeleteGroupWithContentUseCase');

  /// [ownerId]가 필요한 이유: 멤버 문서를 지우는 순서가 소유자와 그 외
  /// 멤버 사이에서 갈린다(클래스 머리말 참고). `GroupRepository`에는
  /// "id로 그룹 1건 읽기"가 없으므로(`GroupRepository`의 머리말, 그리고
  /// `routing/router.dart`의 `_findGroup`이 같은 제약을 우회하는 자리)
  /// 호출부가 이미 들고 있는 `Group.ownerId`를 그대로 넘긴다.
  Future<Result<void>> call({
    required String groupId,
    required String ownerId,
  }) async {
    final historyDeleted = await _history.deleteByGroup(groupId: groupId);
    switch (historyDeleted) {
      case Error<void>():
        _log.warning(
          'history deletion failed, keeping group: ${historyDeleted.error}',
        );
        return Result.error(historyDeleted.error);
      case Ok<void>():
        break;
    }

    final tasksDeleted = await _tasks.deleteByGroup(groupId: groupId);
    switch (tasksDeleted) {
      case Error<void>():
        _log.warning(
          'task deletion failed, keeping group: ${tasksDeleted.error}',
        );
        return Result.error(tasksDeleted.error);
      case Ok<void>():
        break;
    }

    final boardsDeleted = await _boards.deleteByGroup(groupId: groupId);
    switch (boardsDeleted) {
      case Error<void>():
        _log.warning(
          'board deletion failed, keeping group: ${boardsDeleted.error}',
        );
        return Result.error(boardsDeleted.error);
      case Ok<void>():
        break;
    }

    // 소유자를 뺀 멤버부터 지운다 — 소유자의 멤버 문서를 이 목록에 섞으면
    // `GroupRepository.deleteMembers`의 dartdoc대로 배치 전체가 거부된다.
    final membersLoaded = await _groups.loadMembers(groupId: groupId);
    switch (membersLoaded) {
      case Error():
        _log.warning(
          'member listing failed, keeping group: ${membersLoaded.error}',
        );
        return Result.error(membersLoaded.error);
      case Ok(:final value):
        final otherUids = [
          for (final member in value)
            if (member.uid != ownerId) member.uid,
        ];
        if (otherUids.isNotEmpty) {
          final membersDeleted = await _groups.deleteMembers(
            groupId: groupId,
            uids: otherUids,
          );
          switch (membersDeleted) {
            case Error<void>():
              _log.warning(
                'member deletion failed, keeping group: '
                '${membersDeleted.error}',
              );
              return Result.error(membersDeleted.error);
            case Ok<void>():
              break;
          }
        }
    }

    // 그룹 문서. 소유자의 멤버 문서보다 **먼저** 지운다 — 클래스 머리말의
    // 규칙 비대칭이 그 순서를 강제한다.
    final groupDeleted = await _groups.delete(groupId);
    switch (groupDeleted) {
      case Error<void>():
        _log.warning(
          'group deletion failed, keeping owner membership: '
          '${groupDeleted.error}',
        );
        return Result.error(groupDeleted.error);
      case Ok<void>():
        break;
    }

    // 소유자 자신의 멤버 문서는 그룹 문서가 사라진 **뒤에야** 지울 수
    // 있다. 여기서 실패하면 클래스 머리말이 적은 작은 틈이 남는다 —
    // 그룹은 이미 지워졌고 화면에는 다시 나타나지 않지만, 이 문서 하나는
    // 고아로 남을 수 있다. `removeMember`는 멱등이라(`GroupRepositoryFirebase`
    // 의 재시도 주석 참고) 재시도가 그 틈을 좁히지만 완전히 없애지는
    // 못한다.
    return _groups.removeMember(groupId: groupId, uid: ownerId);
  }
}
