import 'package:freezed_annotation/freezed_annotation.dart';

part 'group.freezed.dart';

/// 그룹 1건 — 보드를 공유하는 사람들의 묶음.
///
/// **`ownerId`가 모델에 있다.** `Board`·`Task`의 `ownerId`는 전송 레이어의
/// 소유권 표시일 뿐이라 모델에 없는데(`Repository`가 파라미터로 받아
/// 저장할 때만 붙인다), 그룹의 소유자는 다르다 — "누가 이 그룹을 지울 수
/// 있는가"·"소유권을 넘길 수 있는가"가 전부 **이 uid가 누구인지**에 달린
/// 도메인 규칙이라 화면·UseCase가 항상 읽어야 하는 값이다. 그래서 다른
/// 모델들과 달리 여기서는 `ownerId`를 뺄 이유가 없다.
@freezed
sealed class Group with _$Group {
  const factory Group({
    required String id,
    required String name,
    required String ownerId,
    required DateTime createdAt,
    DateTime? updatedAt,
  }) = _Group;
}
