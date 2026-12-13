import '../shared/retry.dart';
import '../../../utils/app_error.dart';
import '../shared/firebase_app_error.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../services/firestore_service.dart';
import '../../services/model/board_api_model.dart';
import '../../services/model/firestore_value.dart';
import '../../services/model/task_api_model.dart';
import 'task_repository.dart';

/// [TaskRepository]의 Firebase 구현.
///
/// 쿼리를 **어떻게** 쓰는지가 이 클래스의 전부다 — 소유자 필터, 정렬,
/// 배치 크기. 그 세 가지가 Service로 내려가지 않고 여기 남은 이유는
/// 전부 Firestore의 제약이 아니라 이 앱의 규칙이기 때문이다.
///
/// **재시도**: [add]·[addGroupTask]를 뺀 모든 연산을 `withRetry`로 감쌌다.
/// 뺀 이유는 멱등이 아니어서다 — 시도마다 Firestore가 새 문서 id를
/// 발급하므로, 쓰기는 성공했는데 응답만 못 받은 경우 재시도가 태스크를
/// 두 개 만든다.
/// 나머지는 전부 멱등이다: 읽기는 당연하고, `update`·`move`는 같은 값을
/// 다시 쓰며, `delete`는 이미 지워진 문서에 다시 걸어도 같은 결과고,
/// `restore`는 id를 지정한 `set`이다. `deleteByBoard`는 쿼리부터 다시
/// 돌리므로 중간까지 지워진 상태에서 이어서 끝낸다. `advanceOccurrence`는
/// 트랜잭션 안에서 `dueDate`를 다시 확인하므로, 첫 시도가 이미 전진시킨
/// 뒤라면 재시도는 아무것도 쓰지 않고 false를 돌려준다.
class TaskRepositoryFirebase implements TaskRepository {
  TaskRepositoryFirebase({required FirestoreService firestoreService})
      : _firestore = firestoreService;

  static const String _tasksCollection = 'tasks';

  /// WriteBatch 한 번에 담을 수 있는 쓰기 수의 상한. Firestore가 정한 값이다.
  static const int _batchLimit = 500;

  final FirestoreService _firestore;
  final Logger _log = Logger('TaskRepositoryFirebase');

  CollectionReference<Map<String, dynamic>> get _tasksRef =>
      _firestore.collection(_tasksCollection);

  /// 한 보드의 태스크 쿼리. 보드 목록이 최신순으로 읽는다.
  Query<Map<String, dynamic>> _boardQuery(String ownerId, String boardId) =>
      _tasksRef
          .where('ownerId', isEqualTo: ownerId)
          .where('boardId', isEqualTo: boardId)
          .orderBy('createdAt', descending: true);

  /// 소유자의 모든 태스크 쿼리. 달력 뷰가 여러 보드를 가로질러 읽으므로
  /// boardId 필터도, orderBy도 걸지 않는다 — 정렬은 화면이 날짜 기준으로
  /// 다시 한다.
  Query<Map<String, dynamic>> _ownerQuery(String ownerId) =>
      _tasksRef.where('ownerId', isEqualTo: ownerId);

  /// 그룹 태스크 쿼리. `groupId` 동등 + `minRole` whereIn 위에 [boardId]가
  /// 있으면 동등 필터를 하나 더한다. `ownerId` 필터는 걸지 않는다 —
  /// `groupId`가 그 역할을 한다. orderBy도 걸지 않는다 — 그룹 쿼리의
  /// 복합 인덱스(Task 14, `firestore.indexes.json`)가 `(groupId, minRole)`
  /// 와 `(groupId, minRole, boardId)`까지만 정의하고 정렬 필드를 더하지
  /// 않으므로, 날짜 정렬이 필요하면 호출부가 직접 한다(달력 뷰가 소유자
  /// 전체 쿼리에서 이미 그렇게 하는 것과 같다).
  ///
  /// **`minRole` whereIn은 접근 조건이다** — 없으면 문서가 있어도
  /// permission-denied로 거부된다. [GroupRole.allowedMinRoleNames] 하나로
  /// 목록을 만든다.
  Query<Map<String, dynamic>> _groupQuery(
    String groupId,
    GroupRole myRole,
    String? boardId,
  ) {
    var q = _tasksRef
        .where('groupId', isEqualTo: groupId)
        .where('minRole', whereIn: myRole.allowedMinRoleNames);
    if (boardId != null) {
      q = q.where('boardId', isEqualTo: boardId);
    }
    return q;
  }

  List<Task> _toTasks(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(taskFromFirestore).toList();

  @override
  Stream<List<Task>> watchByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      _boardQuery(ownerId, boardId).snapshots().map(_toTasks);

  @override
  Stream<List<Task>> watchAll({required String ownerId}) =>
      _ownerQuery(ownerId).snapshots().map(_toTasks);

  @override
  Stream<List<Task>> watchGroupTasks({
    required String groupId,
    required GroupRole myRole,
    String? boardId,
  }) =>
      _groupQuery(groupId, myRole, boardId).snapshots().map(_toTasks);

  @override
  Future<Result<List<Task>>> loadByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      withRetry(() async {
        try {
          final snapshot = await _boardQuery(ownerId, boardId).get();
          return Result.ok(_toTasks(snapshot));
        } on Exception catch (e, s) {
          _log.warning('loadByBoard failed for board $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<List<Task>>> loadAll({required String ownerId}) =>
      withRetry(() async {
        try {
          final snapshot = await _ownerQuery(ownerId).get();
          return Result.ok(_toTasks(snapshot));
        } on Exception catch (e, s) {
          _log.warning('loadAll failed', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  /// 유일하게 재시도하지 않는 연산이다 — 클래스 주석 참고.
  Future<Result<Task>> add({
    required String ownerId,
    required Task task,
  }) async {
    try {
      final data = task.toFirestore();
      // ownerId는 모델에 없다 — 전송 레이어의 소유권 표시이고, 모든 쿼리의
      // 필터이자 보안 규칙이 읽는 필드다.
      data['ownerId'] = ownerId;

      final docRef = await _tasksRef.add(data);
      // Firestore가 발급한 id를 돌려준다. 호출부가 방금 만든 태스크를
      // 가리켜야 하므로(예: Undo) 넘긴 임시 id로는 안 된다.
      return Result.ok(task.copyWith(id: docRef.id));
    } on Exception catch (e, s) {
      _log.warning('add failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  /// [add]와 같은 이유로 재시도하지 않는다 — `.add()`가 시도마다 새 id를
  /// 발급하므로, 응답만 못 받은 성공을 재시도하면 그룹 태스크가 두 개
  /// 생긴다.
  Future<Result<Task>> addGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  }) async {
    try {
      final data = task.toFirestore();
      // 셋을 함께 쓴다 — `groupOwnerId`가 "group:" 접두사를 조립하는
      // 유일한 자리다. 규칙의 생성 검사(`groupOwnerTagValid`·
      // `get(boards/...).data.minRole == minRole`)가 이 세 필드로
      // 정합성을 확인한다.
      data['ownerId'] = groupOwnerId(groupId);
      data['groupId'] = groupId;
      data['minRole'] = minRole.name;

      final docRef = await _tasksRef.add(data);
      return Result.ok(task.copyWith(id: docRef.id));
    } on Exception catch (e, s) {
      _log.warning('addGroupTask failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<void>> update(Task task) =>
      withRetry(() async {
        try {
          final data = task.toFirestore();
          // 수정 시각은 기기 시계가 아니라 서버가 적는다.
          data['updatedAt'] = FieldValue.serverTimestamp();

          await _tasksRef.doc(task.id).update(data);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('update failed for ${task.id}', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> delete(String taskId) =>
      withRetry(() async {
        try {
          await _tasksRef.doc(taskId).delete();
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('delete failed for $taskId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> restore({
    required String ownerId,
    required Task task,
  }) =>
      withRetry(() async {
        try {
          final data = task.toFirestore();
          data['ownerId'] = ownerId;

          // `add()`가 아니라 `doc(task.id).set()`인 것이 이 메서드의 전부다 —
          // add는 새 id를 발급하므로 되돌리기가 아니라 다른 태스크가 하나
          // 생긴다. `toFirestore()`가 createdAt을 명시적으로 쓰고 보드 목록이
          // orderBy('createdAt')로 읽으므로, 원래 자리로 돌아온다.
          await _tasksRef.doc(task.id).set(data);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('restore failed for ${task.id}', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  /// [restore]와 같은 이유로 멱등이라 재시도한다 — id 지정 `set()`이라
  /// 몇 번을 다시 써도 결과가 같다.
  Future<Result<void>> restoreGroupTask({
    required String groupId,
    required GroupRole minRole,
    required Task task,
  }) =>
      withRetry(() async {
        try {
          final data = task.toFirestore();
          data['ownerId'] = groupOwnerId(groupId);
          data['groupId'] = groupId;
          data['minRole'] = minRole.name;

          await _tasksRef.doc(task.id).set(data);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('restoreGroupTask failed for ${task.id}', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> move({
    required String taskId,
    required TaskStatus status,
  }) =>
      withRetry(() async {
        try {
          // 상태 필드만 쓴다. 태스크 전체를 덮어쓰면 드래그 도중 다른 기기가
          // 바꾼 제목·마감일이 되돌아간다.
          //
          // 없는 id면 `update`가 not-found로 던진다 — 따로 존재 확인을 하지
          // 않는 이유다(읽기 한 번을 아끼고, 확인과 쓰기 사이의 틈도 없앤다).
          await _tasksRef.doc(taskId).update({
            'status': status.name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('move failed for $taskId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<bool>> advanceOccurrence({
    required String taskId,
    required DateTime expectedDueDate,
    required DateTime nextDueDate,
    required DateTime? nextStartDate,
    required bool clearRecurrence,
  }) =>
      withRetry(() async {
        try {
          final advanced = await _firestore.runTransaction((tx) async {
            final ref = _tasksRef.doc(taskId);
            final snapshot = await tx.get(ref);
            if (!snapshot.exists) return false;

            // `firestoreDate`를 쓴다 — 계획서의 `as Timestamp?`는 값이
            // Timestamp가 아니면(테스트가 넘기는 날 DateTime 포함) 던진다.
            // 날짜 단위로만 비교한다: Firestore에서 읽은 값은 자정으로
            // 정규화돼 있다는 보장이 없다(다이얼로그를 거친 값만 그렇다).
            final current = firestoreDate(snapshot.data()?['dueDate']);
            if (current == null || !isSameDate(current, expectedDueDate)) {
              return false;
            }

            tx.update(ref, {
              'dueDate': Timestamp.fromDate(dateOnly(nextDueDate)),
              'startDate': nextStartDate != null
                  ? Timestamp.fromDate(dateOnly(nextStartDate))
                  : null,
              'status': TaskStatus.backlog.name,
              if (clearRecurrence) 'recurrence': null,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            return true;
          });

          return Result.ok(advanced);
        } on Exception catch (e, s) {
          _log.warning('advanceOccurrence failed for $taskId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<int>> countByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      withRetry(() async {
        try {
          final snapshot = await _tasksRef
              .where('ownerId', isEqualTo: ownerId)
              .where('boardId', isEqualTo: boardId)
              .count()
              .get();

          final count = snapshot.count;
          // 집계가 수를 주지 않았으면 그것은 "0개"가 아니라 "모른다"다.
          if (count == null) {
            _log.warning('count aggregate returned no count for board $boardId');
            return Result.error(
              Unexpected(
                Exception('count aggregate returned no count'),
                StackTrace.current,
              ),
            );
          }
          return Result.ok(count);
        } on Exception catch (e, s) {
          _log.warning('countByBoard failed for board $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> deleteByBoard({
    required String ownerId,
    required String boardId,
  }) =>
      withRetry(() async {
        try {
          // orderBy를 걸지 않는다 — 지우는 순서는 의미가 없고, 정렬을 요구하면
          // 복합 인덱스가 필요해진다.
          final snapshot = await _tasksRef
              .where('ownerId', isEqualTo: ownerId)
              .where('boardId', isEqualTo: boardId)
              .get();

          await _deleteInBatches(snapshot.docs);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('deleteByBoard failed for board $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) =>
      withRetry(() async {
        try {
          // `_ownerQuery`는 orderBy를 걸지 않는다 — 지우는 순서는 의미가
          // 없고, 정렬을 요구하면 복합 인덱스가 필요해진다.
          final snapshot = await _ownerQuery(ownerId).get();
          await _deleteInBatches(snapshot.docs);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('deleteByOwner failed for owner $ownerId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> deleteByGroup({required String groupId}) =>
      withRetry(() async {
        try {
          // `TaskRepository.deleteByGroup`의 dartdoc 참고 — `_groupQuery`를
          // admin으로 불러 minRole whereIn(셋 전부)을 걸고, 그래서
          // 공개범위와 무관하게 그룹의 태스크를 전부 찾는다. boardId는
          // 걸지 않는다 — 보드 전체를 가로질러 지운다.
          final snapshot =
              await _groupQuery(groupId, GroupRole.admin, null).get();
          await _deleteInBatches(snapshot.docs);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('deleteByGroup failed for group $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  /// WriteBatch는 쓰기 500개까지만 받는다. 상한을 넘겨 담으면 커밋 자체가
  /// 거부당해 **아무것도** 지워지지 않으므로 끊어서 커밋한다.
  Future<void> _deleteInBatches(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    for (var i = 0; i < docs.length; i += _batchLimit) {
      final batch = _firestore.batch();
      for (final doc in docs.skip(i).take(_batchLimit)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  @override
  Future<Result<void>> updateMinRoleByBoard({
    required String groupId,
    required String boardId,
    required GroupRole minRole,
  }) =>
      withRetry(() async {
        try {
          // orderBy를 걸지 않는다 — `deleteByBoard`와 같은 이유(쓰는 순서는
          // 의미가 없고, 걸면 복합 인덱스를 요구한다).
          //
          // **`ownerId` 동등만으로는 쿼리 자체가 거부된다.** 그룹 읽기 규칙은
          // `minRole`을 보는데, Firestore는 list 쿼리를 필터만 보고
          // "거부될 수 있는 문서가 섞일 여지가 없는가"로 검증하므로
          // `minRole` 필터가 없으면 그 필드가 없는 기형 문서의 가능성을
          // 배제하지 못한다. 문서 수와 무관하게, 한 개여도 거부된다.
          // 에뮬레이터로 확인했고 규칙 테스트가 그 사실을 고정한다.
          //
          // 부르는 쪽은 언제나 admin이다 — 규칙도 UI도 `minRole` 변경을
          // admin에게만 연다. 그래서 허용 목록이 셋 전부이고, 그 목록은
          // `allowedMinRoleNames` 한 곳에서만 만든다(손으로 쓴 두 번째
          // 사본이 viewer에게 관리자 전용 보드를 보여주는 경로가 된다).
          final snapshot = await _tasksRef
              .where('groupId', isEqualTo: groupId)
              .where('minRole', whereIn: GroupRole.admin.allowedMinRoleNames)
              .where('boardId', isEqualTo: boardId)
              .get();

          await _updateMinRoleInBatches(snapshot.docs, minRole);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning(
            'updateMinRoleByBoard failed for board $boardId',
            e,
            s,
          );
          return Result.error(firebaseAppError(e, s));
        }
      });

  /// `_deleteInBatches`와 같은 이유로 끊어서 커밋한다 — WriteBatch 500개
  /// 상한을 넘기면 커밋 자체가 거부돼 **아무 문서도** 바뀌지 않는다.
  Future<void> _updateMinRoleInBatches(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    GroupRole minRole,
  ) async {
    for (var i = 0; i < docs.length; i += _batchLimit) {
      final batch = _firestore.batch();
      for (final doc in docs.skip(i).take(_batchLimit)) {
        batch.update(doc.reference, {'minRole': minRole.name});
      }
      await batch.commit();
    }
  }
}
