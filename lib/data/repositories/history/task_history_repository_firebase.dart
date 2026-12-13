import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/history/task_history.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
import '../../services/firestore_service.dart';
import '../../services/model/history_api_model.dart';
import '../shared/firebase_app_error.dart';
import '../shared/retry.dart';
import 'task_history_repository.dart';

/// [TaskHistoryRepository]의 Firebase 구현.
///
/// **모든 연산이 멱등이라 전부 `withRetry`로 감쌌다.** `TaskRepository.add`가
/// 재시도에서 빠졌던 이유(시도마다 새 문서 id가 발급돼 중복 생성)가 여기엔
/// 없다 — `record`는 `historyDocId`가 정한 id로 `set`하므로 몇 번을 써도
/// 같은 문서다.
class TaskHistoryRepositoryFirebase implements TaskHistoryRepository {
  TaskHistoryRepositoryFirebase({required FirestoreService firestoreService})
      : _firestore = firestoreService;

  static const String _collection = 'taskHistory';

  /// WriteBatch 한 번에 담을 수 있는 쓰기 수의 상한. Firestore가 정한 값이다.
  static const int _batchLimit = 500;

  final FirestoreService _firestore;
  final Logger _log = Logger('TaskHistoryRepositoryFirebase');

  CollectionReference<Map<String, dynamic>> get _ref =>
      _firestore.collection(_collection);

  /// 범위 쿼리. `ownerId` 동등 + `occurrenceDate` 범위이므로 복합 인덱스가
  /// 필요하다 — `firestore.indexes.json` 참고.
  Query<Map<String, dynamic>> _rangeQuery(
    String ownerId,
    DateTime from,
    DateTime to,
  ) =>
      _ref
          .where('ownerId', isEqualTo: ownerId)
          .where('occurrenceDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(dateOnly(from)))
          .where('occurrenceDate',
              isLessThanOrEqualTo: Timestamp.fromDate(dateOnly(to)));

  /// 그룹 범위 쿼리. `groupId` 동등 + `minRole` whereIn + `occurrenceDate`
  /// 범위다. `ownerId` 필터는 걸지 않는다 — `groupId`가 그 역할을 한다.
  ///
  /// **`minRole` whereIn은 접근 조건이다** — 없으면 문서가 있어도
  /// permission-denied로 거부된다. [GroupRole.allowedMinRoleNames] 하나로
  /// 목록을 만든다.
  Query<Map<String, dynamic>> _groupRangeQuery(
    String groupId,
    GroupRole myRole,
    DateTime from,
    DateTime to,
  ) =>
      _ref
          .where('groupId', isEqualTo: groupId)
          .where('minRole', whereIn: myRole.allowedMinRoleNames)
          .where('occurrenceDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(dateOnly(from)))
          .where('occurrenceDate',
              isLessThanOrEqualTo: Timestamp.fromDate(dateOnly(to)));

  List<TaskHistory> _toHistory(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(historyFromFirestore).toList();

  @override
  Stream<List<TaskHistory>> watchRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      _rangeQuery(ownerId, from, to).snapshots().map(_toHistory);

  @override
  Stream<List<TaskHistory>> watchGroupHistory({
    required String groupId,
    required GroupRole myRole,
    required DateTime from,
    required DateTime to,
  }) =>
      _groupRangeQuery(groupId, myRole, from, to).snapshots().map(_toHistory);

  @override
  Future<Result<List<TaskHistory>>> loadRange({
    required String ownerId,
    required DateTime from,
    required DateTime to,
  }) =>
      withRetry(() async {
        try {
          final snapshot = await _rangeQuery(ownerId, from, to).get();
          return Result.ok(_toHistory(snapshot));
        } on Exception catch (e, s) {
          _log.warning('loadRange failed', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> record({
    required String ownerId,
    required TaskHistory history,
  }) =>
      withRetry(() async {
        try {
          final data = history.toFirestore();
          // ownerId는 모델에 없다 — 전송 레이어의 소유권 표시이고, 모든
          // 쿼리의 필터이자 보안 규칙이 읽는 필드다.
          data['ownerId'] = ownerId;
          data['recordedAt'] = FieldValue.serverTimestamp();

          // `add()`가 아니라 지정 id `set()`인 것이 멱등성의 전부다.
          await _ref
              .doc(historyDocId(
                seriesId: history.seriesId,
                occurrenceDate: history.occurrenceDate,
              ))
              .set(data);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('record failed for ${history.seriesId}', e, s);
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
          final snapshot = await _ref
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
          final snapshot =
              await _ref.where('ownerId', isEqualTo: ownerId).get();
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
          // `TaskHistoryRepository.deleteByGroup`의 dartdoc 참고 —
          // `occurrenceDate` 범위 없이, `minRole` whereIn(admin이라
          // 셋 전부)만으로 그룹의 기록을 전부 찾는다. `_groupRangeQuery`를
          // 쓰지 않는 이유는 그게 날짜 범위를 **필수로** 받기 때문이다 —
          // 여기서는 전체를 지운다.
          final snapshot = await _ref
              .where('groupId', isEqualTo: groupId)
              .where('minRole', whereIn: GroupRole.admin.allowedMinRoleNames)
              .get();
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
          // **`ownerId` 동등만으로는 쿼리 자체가 거부된다** — 그룹 읽기 규칙이
          // `minRole`을 보는데 Firestore가 list 쿼리를 필터만 보고 검증하기
          // 때문이다(문서 한 개여도 거부된다). 같은 이유로 `deleteByGroup`도
          // `minRole` whereIn을 건다.
          //
          // 부르는 쪽은 언제나 admin이라 허용 목록은 셋 전부다. 그 목록은
          // `allowedMinRoleNames` 한 곳에서만 만든다.
          final snapshot = await _ref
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

  /// `_deleteInBatches`와 같은 이유로 끊어서 커밋한다.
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
