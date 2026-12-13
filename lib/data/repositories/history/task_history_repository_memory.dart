import 'dart:async';

import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/history/task_history.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../services/model/board_api_model.dart';
import '../../services/model/history_api_model.dart';
import 'task_history_repository.dart';

/// 메모리에만 사는 [TaskHistoryRepository]. **데모 빌드가 쓴다.**
///
/// 영속하지 않는다 — 새로고침하면 비어 있다. `TaskRepositoryMemory`와 같은
/// 자리이고, 이 구현이 존재할 수 있다는 사실이 추상화가 장식이 아니라는
/// 증거다.
class TaskHistoryRepositoryMemory implements TaskHistoryRepository {
  /// ownerId → (문서 id → 기록). 바깥 맵이 소유자 격리를, 안쪽 맵이
  /// 멱등성을 맡는다.
  final Map<String, Map<String, TaskHistory>> _byOwner = {};
  final _controller = StreamController<void>.broadcast();

  List<TaskHistory> _range(String ownerId, DateTime from, DateTime to) {
    final f = dateOnly(from);
    final t = dateOnly(to);
    return (_byOwner[ownerId]?.values ?? const <TaskHistory>[])
        .where((h) {
          final d = dateOnly(h.occurrenceDate);
          return !d.isBefore(f) && !d.isAfter(t);
        })
        .toList();
  }

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) async* {
    yield _range(ownerId, from, to);
    yield* _controller.stream.map((_) => _range(ownerId, from, to));
  }

  /// `TaskRepositoryMemory.watchGroupTasks`와 같은 수다: 그룹 쓰기 경로가
  /// 데모에 아직 없어 `_byOwner`의 바깥 키에는 `groupOwnerId(groupId)`
  /// 태그만 들어갈 수 있다. 그 태그로 기존 `_range`를 그대로 재사용한다.
  ///
  /// [myRole]은 받기만 하고 거르는 데 쓰지 않는다 — 단일 사용자 데모에는
  /// 역할별로 숨길 범위가 없다.
  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) async* {
    final tag = groupOwnerId(groupId);
    yield _range(tag, from, to);
    yield* _controller.stream.map((_) => _range(tag, from, to));
  }

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) async =>
      Result.ok(_range(ownerId, from, to));

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) async {
    // id를 **여기서** 계산한다. 호출부(전진 엔진)는 빈 id로 넘기므로
    // `history.id`를 그대로 키로 쓰면 모든 회차가 한 칸에 덮어쓰인다 —
    // Firebase 구현이 `historyDocId`로 문서 경로를 정하는 것과 같은 자리고,
    // 두 구현이 같은 식을 써야 호출부가 양쪽에서 같게 동작한다.
    final id = historyDocId(
      seriesId: history.seriesId,
      occurrenceDate: history.occurrenceDate,
    );
    (_byOwner[ownerId] ??= {})[id] = history.copyWith(id: id);
    _controller.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) async {
    _byOwner[ownerId]?.removeWhere((_, h) => h.boardId == boardId);
    _controller.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    _byOwner.remove(ownerId);
    _controller.add(null);
    return const Result.ok(null);
  }

  /// 데모 빌드의 그룹 삭제 경로. `watchGroupHistory`와 같은
  /// `groupOwnerId(groupId)` 태그로 가른다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    _byOwner.remove(groupOwnerId(groupId));
    _controller.add(null);
    return const Result.ok(null);
  }

  /// 데모 빌드에는 아무것도 하지 않는다 — `TaskHistory` 모델에는
  /// `minRole` 필드가 없다(`TaskRepositoryMemory.updateMinRoleByBoard`와
  /// 같은 이유). 단일 사용자 데모에는 숨기고 드러낼 범위가 없다.
  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) async =>
      const Result.ok(null);
}
