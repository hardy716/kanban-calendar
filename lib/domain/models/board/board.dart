import 'package:freezed_annotation/freezed_annotation.dart';

import '../group/group_role.dart';

part 'board.freezed.dart';

@freezed
sealed class Board with _$Board {
  const factory Board({
    required String id,
    required String name,
    required String ownerId,
    required DateTime createdAt,
    DateTime? updatedAt,
    int? colorValue,
    /// 이 보드가 속한 그룹. null이면 개인 보드다 — `groupId`의 유무가
    /// 개인/그룹을 가르는 유일한 신호다(`ownerId`는 전송 레이어라 읽는
    /// 쪽에서 매번 "group:" 접두사를 파싱하게 만들고 싶지 않다).
    String? groupId,
    /// 이 보드를 읽을 수 있는 최소 역할. 개인 보드는 null — 역할 개념이
    /// 아예 없다. 그룹 보드는 생성 시 반드시 값이 있어야 한다
    /// (`firestore.rules`의 `validRole`이 쓰기에서 강제한다).
    GroupRole? minRole,
  }) = _Board;
}
