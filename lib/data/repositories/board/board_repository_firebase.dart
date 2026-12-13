import '../shared/retry.dart';
import '../shared/firebase_app_error.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';
import '../../services/firestore_service.dart';
import '../../services/model/board_api_model.dart';
import 'board_repository.dart';

/// [BoardRepository]의 Firebase 구현.
///
/// 소유자 필터와 정렬이 이 클래스의 전부다. 둘 다 Firestore의 제약이
/// 아니라 이 앱의 규칙이어서 Service로 내려가지 않고 여기 남았다.
///
/// `tasks` 컬렉션은 건드리지 않는다 — 보드를 지울 때 태스크도 지우는
/// 조합은 `TaskRepository.deleteByBoard`를 같이 쓰는 UseCase의 몫이다.
/// **재시도**: `add`를 뺀 모든 연산을 `withRetry`로 감쌌다. 이유는
/// [TaskRepositoryFirebase]와 같다 — `add`만 멱등이 아니다(시도마다 새
/// 문서 id가 발급되어 보드가 둘 생길 수 있다).
class BoardRepositoryFirebase implements BoardRepository {
  BoardRepositoryFirebase({required FirestoreService firestoreService})
      : _firestore = firestoreService;

  static const String _boardsCollection = 'boards';

  /// WriteBatch 한 번에 담을 수 있는 쓰기 수의 상한. Firestore가 정한 값이다.
  static const int _batchLimit = 500;

  final FirestoreService _firestore;
  final Logger _log = Logger('BoardRepositoryFirebase');

  CollectionReference<Map<String, dynamic>> get _boardsRef =>
      _firestore.collection(_boardsCollection);

  /// 소유자의 보드 쿼리. 최신 보드가 위로 오도록 createdAt 내림차순 —
  /// 옛 서비스가 쓰던 정렬 그대로다.
  Query<Map<String, dynamic>> _ownerQuery(String ownerId) => _boardsRef
      .where('ownerId', isEqualTo: ownerId)
      .orderBy('createdAt', descending: true);

  /// 그룹 보드 쿼리. `groupId` 동등 + `minRole` whereIn뿐이다 —
  /// `ownerId` 필터는 걸지 않는다(`groupId`가 그 역할을 한다). orderBy도
  /// 걸지 않는다: `firestore.indexes.json`의 그룹 복합 인덱스(Task 14)는
  /// `(groupId, minRole)`까지만 정의하므로, 정렬을 더하면 그 인덱스로
  /// 감당할 수 없는 쿼리가 된다.
  ///
  /// **`minRole` whereIn은 최적화가 아니라 접근 조건이다** — 없으면
  /// 문서가 있어도 permission-denied로 거부된다(클래스 docstring의
  /// `watchGroupBoards` 참고). [GroupRole.allowedMinRoleNames] 하나로
  /// 목록을 만든다 — 이 레포지토리가 직접 조립하지 않는다.
  Query<Map<String, dynamic>> _groupQuery(String groupId, GroupRole myRole) =>
      _boardsRef
          .where('groupId', isEqualTo: groupId)
          .where('minRole', whereIn: myRole.allowedMinRoleNames);

  List<Board> _toBoards(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(boardFromFirestore).toList();

  @override
  Stream<List<Board>> watchAll({required String ownerId}) =>
      _ownerQuery(ownerId).snapshots().map(_toBoards);

  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) =>
      _groupQuery(groupId, myRole).snapshots().map(_toBoards);

  @override
  Future<Result<List<Board>>> loadAll({required String ownerId}) =>
      withRetry(() async {
        try {
          final snapshot = await _ownerQuery(ownerId).get();
          return Result.ok(_toBoards(snapshot));
        } on Exception catch (e, s) {
          _log.warning('loadAll failed', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<Board>> add({
    required String ownerId,
    required String name,
  }) async {
    try {
      // createdAt은 serverTimestamp가 아니라 기기 시계다. 목록이
      // orderBy('createdAt')로 읽으므로 값이 즉시 있어야 하고,
      // serverTimestamp는 서버 왕복 전까지 null이라 방금 만든 보드가
      // 정렬에서 사라진다.
      final board = Board(
        id: '',
        name: name,
        ownerId: ownerId,
        createdAt: DateTime.now(),
      );

      final docRef = await _boardsRef.add(board.toFirestore());
      // Firestore가 발급한 id를 돌려준다 — 호출부가 방금 만든 보드를
      // 가리켜야 하므로 빈 id로는 안 된다.
      return Result.ok(board.copyWith(id: docRef.id));
    } on Exception catch (e, s) {
      _log.warning('add failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<Board>> addGroupBoard({
    required String groupId,
    required String name,
    required GroupRole minRole,
  }) async {
    try {
      // `add()`와 같은 이유로 createdAt은 기기 시계다(목록이 즉시 정렬돼야
      // 한다). `groupOwnerId`가 "group:" 접두사를 조립하는 유일한 자리다.
      final board = Board(
        id: '',
        name: name,
        ownerId: groupOwnerId(groupId),
        createdAt: DateTime.now(),
        groupId: groupId,
        minRole: minRole,
      );

      final docRef = await _boardsRef.add(board.toFirestore());
      return Result.ok(board.copyWith(id: docRef.id));
    } on Exception catch (e, s) {
      _log.warning('addGroupBoard failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<void>> rename({
    required String boardId,
    required String name,
  }) =>
      withRetry(() async {
        try {
          // 이름 필드만 쓴다. `update()`는 넘긴 필드만 바꾸므로 색은 그대로다.
          //
          // 없는 id면 `update`가 not-found로 던진다 — 따로 존재 확인을 하지
          // 않는 이유다(읽기 한 번을 아끼고, 확인과 쓰기 사이의 틈도 없앤다).
          await _boardsRef.doc(boardId).update({
            'name': name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('rename failed for $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> changeColor({
    required String boardId,
    required int? colorValue,
  }) =>
      withRetry(() async {
        try {
          // null을 그대로 쓴다. 필드를 지우는(FieldValue.delete) 게 아니라
          // null로 두는 이유는 읽기 쪽과 맞추기 위해서다 — boardFromData가
          // `data['colorValue'] as int?`로 읽으므로 "없는 키"와 "null"이
          // 똑같이 null이 되고, 색을 고른 적 없는 보드와 색을 지운 보드가
          // 해시 폴백에서 구분되지 않는다.
          await _boardsRef.doc(boardId).update({
            'colorValue': colorValue,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('changeColor failed for $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> changeMinRole({
    required String boardId,
    required GroupRole minRole,
  }) =>
      withRetry(() async {
        try {
          // minRole 필드만 쓴다 — `rename`·`changeColor`와 같은 이유로
          // 다른 필드를 건드리지 않는다.
          await _boardsRef.doc(boardId).update({
            'minRole': minRole.name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('changeMinRole failed for $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> delete(String boardId) =>
      withRetry(() async {
        try {
          await _boardsRef.doc(boardId).delete();
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('delete failed for $boardId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) =>
      withRetry(() async {
        try {
          // `_ownerQuery`가 아니라 평범한 동등 필터다 — 지우는 순서는 의미가
          // 없는데 orderBy를 함께 걸면 복합 인덱스를 요구하게 된다.
          final snapshot =
              await _boardsRef.where('ownerId', isEqualTo: ownerId).get();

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
          // `BoardRepository.deleteByGroup`의 dartdoc 참고 — `ownerId` 동등
          // 만으로는 쿼리 자체가 거부된다. `_groupQuery`를 admin으로 불러
          // minRole whereIn(셋 전부)을 걸고, 그래서 공개범위와 무관하게
          // 그룹의 보드를 전부 찾는다.
          final snapshot = await _groupQuery(groupId, GroupRole.admin).get();
          await _deleteInBatches(snapshot.docs);
          return const Result.ok(null);
        } on Exception catch (e, s) {
          _log.warning('deleteByGroup failed for group $groupId', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });

  /// WriteBatch는 쓰기 500개까지만 받는다. 상한을 넘겨 담으면 커밋 자체가
  /// 거부당해 **아무것도** 지워지지 않으므로 끊어서 커밋한다.
  /// `TaskRepositoryFirebase._deleteInBatches`와 같은 패턴이다.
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
}
