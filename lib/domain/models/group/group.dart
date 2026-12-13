import 'package:freezed_annotation/freezed_annotation.dart';

import 'group_role.dart';

part 'group.freezed.dart';

/// 그룹 1건 — 보드를 공유하는 사람들의 묶음.
///
/// **`ownerId`가 모델에 있다.** `Board`·`Task`의 `ownerId`는 전송 레이어의
/// 소유권 표시일 뿐이라 모델에 없는데(`Repository`가 파라미터로 받아
/// 저장할 때만 붙인다), 그룹의 소유자는 다르다 — "누가 이 그룹을 지울 수
/// 있는가"·"소유권을 넘길 수 있는가"가 전부 **이 uid가 누구인지**에 달린
/// 도메인 규칙이라 화면·UseCase가 항상 읽어야 하는 값이다. 그래서 다른
/// 모델들과 달리 여기서는 `ownerId`를 뺄 이유가 없다.
///
/// **`role`은 Firestore 문서의 필드가 **아니다**.** `groups/{gid}` 문서에는
/// 역할이라는 개념이 없다 — 역할은 `groups/{gid}/members/{uid}` 쪽에
/// 산다. 그런데도 이 모델에 `role`을 둔 이유는 [GroupRepository.watchMyGroups]
/// 하나 때문이다: 그 스트림은 애초에 "내가 속한 그룹"만 흘리므로, 각 원소에
/// "그 그룹에서의 내 역할"을 실어도 의미가 흐려지지 않는다(일반적인 그룹
/// 조회라면 "누구의 역할"이냐는 질문이 성립하지 않아 이 필드가 말이 안
/// 됐을 것이다). `watchMyGroups`는 이미 `groups/*/members`
/// collectionGroup 쿼리에서 역할이 적힌 멤버 문서를 한 번 읽고 그룹 id만
/// 남긴 채 버리고 있었다 — 그 값을 여기 실어 보내면 `GroupViewModel`이
/// 선택된 그룹이 바뀔 때만 역할을 다시 묻는 별도 Future 쿼리
/// (`GroupRepository.myRole`) 없이, **이미 구독 중인 스트림 하나**에서
/// 실시간으로 역할을 읽을 수 있다 — 관리자가 보고 있는 동안 강등돼도
/// 멤버 문서 변경이 이 스트림을 다시 흘리므로 역할이 그 자리에서
/// 갱신된다(`GroupViewModel.myRole`의 dartdoc 참고). 그래서
/// [GroupFirestore.toFirestore]는 이 필드를 쓰지 않는다 — 쓸 문서가 없다.
@freezed
sealed class Group with _$Group {
  const factory Group({
    required String id,
    required String name,
    required String ownerId,
    required DateTime createdAt,
    DateTime? updatedAt,
    GroupRole? role,
  }) = _Group;
}
