import 'package:freezed_annotation/freezed_annotation.dart';

import 'group_role.dart';

part 'invite_code.freezed.dart';

/// 초대장 1건 — `inviteCodes/{code}` 문서 하나.
///
/// 문서 id가 이미 코드이므로 [code]를 필드로도 들고 있는 것은
/// [GroupMember.uid]와 같은 중복이다. 거기서는 `collectionGroup` 쿼리가
/// 이유였지만 여기서는 다르다 — 초대 코드는 **쿼리하지 않는다**
/// (`firestore.rules`가 `allow list: if false`로 전면 금지한다). 그래도
/// 필드로 들고 있는 이유는, 모델 하나만 보고도 코드를 알 수 있어야 화면·
/// `InviteRepository`가 Firestore 문서 id를 별도로 끌고 다니지 않아도
/// 되기 때문이다.
///
/// [role]은 'editor'|'viewer'만 쓴다 — 초대로 admin을 줄 수 없다는 계약은
/// `firestore.rules`의 `inviteCodes` create 규칙(`role in ['editor',
/// 'viewer']`)이 강제한다. 타입을 [GroupRole] 그대로 쓰는 이유는
/// [GroupMember.role]과 같은 타입이라 가입 시 그대로 복사할 수 있어서다 —
/// 혹시 'admin'이 실수로 들어와도 그 판정은 규칙이 유일한 진실이어야
/// 하므로 여기서 다시 좁히지 않는다.
@freezed
sealed class InviteCode with _$InviteCode {
  const factory InviteCode({
    required String code,
    required String groupId,
    required GroupRole role,
    required String createdBy,
    required DateTime expiresAt,
    required int maxUses,
    required int useCount,
    required bool revoked,
  }) = _InviteCode;
}
