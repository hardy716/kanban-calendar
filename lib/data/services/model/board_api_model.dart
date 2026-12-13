import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/board/board.dart';
import 'firestore_value.dart';
import 'group_api_model.dart';

/// 그룹 소유 문서(`boards`·`tasks`·`taskHistory`)의 `ownerId`에 쓰는 접두사.
///
/// Firebase uid는 콜론을 포함하지 않으므로 `"group:<gid>"`는 어떤 uid와도
/// 같을 수 없다 — 1.1.0 클라이언트가 이 접두사를 쓰는 것과 무관하게,
/// 1.0.0 클라이언트의 `where('ownerId','==',uid)` 쿼리가 그룹 문서를
/// 구조적으로 볼 수 없는 이유가 바로 이 한 줄이다
/// (`test/data/services/model/board_api_model_test.dart`의
/// "group:g1은 어떤 uid와도 같을 수 없다" 테스트가 그 사실 자체를 고정한다).
///
/// **이 파일이 그 문자열을 만드는 유일한 자리다.** boards·tasks·taskHistory
/// 세 Repository가 각자 `'group:' + gid`를 조립하면 한 곳만 오타가 나도
/// 격리가 깨진다 — 그룹 소유 문서를 쓰는 코드는 전부 이 함수를 거쳐야
/// 한다. (지금은 그룹 보드/태스크 생성 코드가 아직 없다 — Task 7·9·12의
/// 몫이다. 그때 이 함수를 그대로 가져다 쓴다.)
String groupOwnerId(String groupId) => 'group:$groupId';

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
    // `firestoreDate`를 거친다 — `as Timestamp?`는 값이 Timestamp가
    // 아니면(깨진 문서) CastError를 던진다. 이 함수는 보드 목록 화면의
    // 스냅샷 스트림이 문서마다 도는 자리에서 불리므로, 깨진 문서 하나가
    // 던지면 보드 목록 전체가 날아간다 — `task_api_model.dart`·
    // `history_api_model.dart`가 이미 같은 이유로 거치는 길이다.
    createdAt: firestoreDate(data['createdAt']) ?? DateTime.now(),
    updatedAt: firestoreDate(data['updatedAt']),
    colorValue: data['colorValue'] as int?,
    // 개인 보드는 키가 아예 없다 — `as String?`이 그대로 null이 된다.
    groupId: data['groupId'] as String?,
    // 키가 없으면(개인 보드) null을 유지한다 — `groupId`가 없는 것과 짝을
    // 맞춰야 "그룹 개념이 없다"가 드러난다. 키는 있는데 값을 모르면(오타로
    // 깨진 그룹 보드) `groupRoleFromName`과 같은 규율로 가장 낮은 권한으로
    // 떨어뜨린다 — null로 떨어뜨리면 groupId는 있는데 minRole만 사라져
    // "그룹 보드인데 역할 개념이 없다"는 더 이상한 상태가 된다. 어느 쪽도
    // 절대 던지지 않는다(`GroupRole.values.byName`은 모르는 이름에
    // ArgumentError를 던지므로 직접 쓰지 않는다).
    minRole: data['minRole'] == null
        ? null
        : groupRoleFromName(data['minRole']),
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
      'groupId': groupId,
      'minRole': minRole?.name,
    };
  }
}
