import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/board/board.dart';

Board boardFromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
  return boardFromData(doc.id, doc.data()!);
}

/// [boardFromFirestore]의 순수 부분. `DocumentSnapshot`은 외부 패키지의
/// `@sealed` 클래스라 테스트에서 가짜를 만들 수 없다(구현하면
/// `subtype_of_sealed_class` 경고가 떠 `flutter analyze` 0 issues를 깬다) —
/// 그래서 파싱 로직을 평범한 `Map`을 받는 함수로 빼서 직접 테스트한다.
///
/// `colorValue`는 nullable cast(`as int?`)로 읽는다 — 기존 운영 Firestore의
/// 모든 보드 문서에는 이 키가 아예 없다. `as int`로 바꾸면 그 문서 전부가
/// 읽기 실패로 터진다.
Board boardFromData(String id, Map<String, dynamic> data) {
  return Board(
    id: id,
    name: data['name'] as String,
    ownerId: data['ownerId'] as String,
    createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    colorValue: data['colorValue'] as int?,
  );
}

extension BoardFirestore on Board {
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'ownerId': ownerId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'colorValue': colorValue,
    };
  }
}
