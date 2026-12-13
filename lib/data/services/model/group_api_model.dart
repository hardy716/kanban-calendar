import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import 'firestore_value.dart';

Group groupFromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
    groupFromData(doc.id, doc.data()!);

/// [groupFromFirestore]의 순수 부분. `boardFromData`(`board_api_model.dart`)와
/// 같은 이유로 뺐다 — `DocumentSnapshot`은 외부 패키지의 `@sealed` 클래스라
/// 테스트에서 가짜를 만들 수 없다.
///
/// **절대 던지지 않는다.** 스트림이 문서마다 도는 자리에서 불리므로 깨진
/// 문서 하나가 그룹 목록 전체를 날리면 안 된다. `as String`처럼 가드 없는
/// 캐스트는 쓰지 않고, 전부 `as String?` 가드나 [firestoreDate]를 거친다.
Group groupFromData(String id, Map<String, dynamic> data) {
  return Group(
    id: id,
    name: data['name'] as String? ?? '',
    ownerId: data['ownerId'] as String? ?? '',
    createdAt: firestoreDate(data['createdAt']) ?? DateTime.now(),
    updatedAt: firestoreDate(data['updatedAt']),
  );
}

extension GroupFirestore on Group {
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'ownerId': ownerId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }
}

GroupMember groupMemberFromFirestore(
  DocumentSnapshot<Map<String, dynamic>> doc,
) => groupMemberFromData(doc.id, doc.data()!);

/// [groupMemberFromFirestore]의 순수 부분. 위 [groupFromData]와 같은 이유로
/// 뺐고 같은 "절대 던지지 않는다" 계약을 따른다.
GroupMember groupMemberFromData(String id, Map<String, dynamic> data) {
  return GroupMember(
    // 문서 id가 곧 uid다(`groups/{gid}/members/{uid}`). `uid` 필드는
    // collectionGroup 쿼리를 위한 중복이라 이론상 없을 수 있는데, 그때는
    // 문서 id로 보정한다 — 둘이 다를 이유가 없다.
    uid: data['uid'] as String? ?? id,
    groupId: data['groupId'] as String? ?? '',
    role: groupRoleFromName(data['role']),
    // 없거나 타입이 틀리면 1970년으로 떨어뜨린다. `historyFromData`의
    // `occurrenceDate`와 같은 규율이다 — "지금"으로 숨기면 잘못된 값이
    // 눈에 띄지 않는다.
    joinedAt: firestoreDate(data['joinedAt']) ?? DateTime(1970),
  );
}

/// 문자열을 [GroupRole]로 바꾼다. **모르는 값은 가장 낮은 권한
/// ([GroupRole.viewer])으로 떨어뜨린다.**
///
/// null로 떨어뜨려 "멤버가 아님"으로 보이게 하는 대안도 있었지만 고르지
/// 않았다 — 그러면 분명히 멤버인 사람이 멤버 목록에서 통째로 사라져 버리는
/// 데, 조용한 실종이 과소 권한보다 더 혼란스럽다. 과소 권한은 눈에 보이는
/// 제약(버튼이 없다·편집이 막힌다)이라 "왜 이런지"를 추적할 수 있다.
///
/// `GroupRole.values.byName`을 직접 쓰지 않는 이유가 이것이다 — 그 메서드는
/// 모르는 이름에 `ArgumentError`를 던지는데, 이 함수는 스트림이 문서마다
/// 도는 자리에서 불리므로 절대 던지면 안 된다.
GroupRole groupRoleFromName(Object? value) {
  if (value is! String) return GroupRole.viewer;
  for (final role in GroupRole.values) {
    if (role.name == value) return role;
  }
  return GroupRole.viewer;
}

extension GroupMemberFirestore on GroupMember {
  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'groupId': groupId,
      'role': role.name,
      'joinedAt': Timestamp.fromDate(joinedAt),
    };
  }
}
