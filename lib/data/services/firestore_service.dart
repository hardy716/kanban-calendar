import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore SDK를 감싼다.
///
/// 공식 가이드의 Service다 — 상태를 갖지 않고, 도메인을 모르며,
/// 컬렉션 참조와 배치만 돌려준다. 소유자 필터·정렬·배치 크기 같은
/// 규칙은 전부 Repository의 몫이다.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> collection(String name) =>
      _firestore.collection(name);

  /// 하위 컬렉션을 경로와 무관하게 가로질러 읽는다. 예: `groups/*/members`
  /// 전부를 "내가 속한 그룹 찾기"처럼 한 번에 훑을 때 — `collection()`은
  /// 특정 그룹의 멤버 하나만 가리킬 수 있어서 이 쿼리를 표현하지 못한다.
  Query<Map<String, dynamic>> collectionGroup(String name) =>
      _firestore.collectionGroup(name);

  WriteBatch batch() => _firestore.batch();

  /// SDK의 트랜잭션을 그대로 위임한다. 정책을 담지 않는다 —
  /// `batch()`와 같은 자리다.
  Future<T> runTransaction<T>(Future<T> Function(Transaction) handler) =>
      _firestore.runTransaction(handler);
}
