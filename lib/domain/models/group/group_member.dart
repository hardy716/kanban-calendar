import 'package:freezed_annotation/freezed_annotation.dart';

import 'group_role.dart';

part 'group_member.freezed.dart';

/// 그룹 멤버십 1건 — `groups/{gid}/members/{uid}` 문서 하나.
///
/// 문서 id가 이미 [uid]다. [uid]를 필드로도 들고 있는 것은 중복이지만,
/// `collectionGroup('members').where('uid', '==', ...)`로 "내가 속한 그룹을
/// 전부 찾는" 쿼리가 성립하려면 **필드**여야 한다 — Firestore는 문서 id로
/// collectionGroup을 거를 수 없다.
@freezed
sealed class GroupMember with _$GroupMember {
  const factory GroupMember({
    required String uid,
    required String groupId,
    required GroupRole role,
    required DateTime joinedAt,
  }) = _GroupMember;
}
