import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/group/invite_code.dart';
import 'firestore_value.dart';
import 'group_api_model.dart' show groupRoleFromName;

InviteCode inviteCodeFromFirestore(
  DocumentSnapshot<Map<String, dynamic>> doc,
) => inviteCodeFromData(doc.id, doc.data()!);

/// [inviteCodeFromFirestore]의 순수 부분. `groupFromData`(`group_api_model.dart`)
/// 와 같은 이유로 뺐다 — `DocumentSnapshot`은 외부 패키지의 `@sealed`
/// 클래스라 테스트에서 가짜를 만들 수 없다.
///
/// **절대 던지지 않는다.** 다른 이유다: 초대장은 그룹에 들어가는 열쇠라,
/// 깨지거나 애매한 문서는 "쓸 수 있는 쪽"이 아니라 **"쓸 수 없는 쪽"**으로
/// 떨어뜨린다. 그래서 다른 `*_api_model.dart`들과 기본값의 방향이 다르다:
/// `revoked`가 없으면 `false`가 아니라 `true`이고, `expiresAt`이 없거나
/// 타입이 틀리면 1970년(이미 만료)으로 떨어진다. `maxUses`가 없으면 0이라
/// `useCount < maxUses`가 항상 거짓이 되어 쓸 수 없다.
InviteCode inviteCodeFromData(String id, Map<String, dynamic> data) {
  return InviteCode(
    code: data['code'] as String? ?? id,
    groupId: data['groupId'] as String? ?? '',
    role: groupRoleFromName(data['role']),
    createdBy: data['createdBy'] as String? ?? '',
    expiresAt: firestoreDate(data['expiresAt']) ?? DateTime(1970),
    maxUses: (data['maxUses'] as num?)?.toInt() ?? 0,
    useCount: (data['useCount'] as num?)?.toInt() ?? 0,
    revoked: data['revoked'] as bool? ?? true,
  );
}

extension InviteCodeFirestore on InviteCode {
  /// `code`는 쓰지 않는다 — 문서 id가 이미 코드이고, 이 계획의 데이터 모양
  /// 표(`docs/superpowers/plans/2026-12-13-03-groups.md`)에도 없다.
  Map<String, dynamic> toFirestore() {
    return {
      'groupId': groupId,
      'role': role.name,
      'createdBy': createdBy,
      'expiresAt': Timestamp.fromDate(expiresAt),
      'maxUses': maxUses,
      'useCount': useCount,
      'revoked': revoked,
    };
  }
}
