import 'package:freezed_annotation/freezed_annotation.dart';

import '../task/task.dart';

part 'board_filter.freezed.dart';

/// 보드 단위로 태스크를 선택하는 필터 — 달력이 어떤 보드의 태스크를 볼지
/// 고르는 유일한 기준이다.
///
/// [boardIds]가 비어 있으면 "전체 보드"를 뜻한다. 특정 보드 id들을 하드코딩해
/// 나열하는 대신 빈 집합을 전체로 취급하므로, 필터를 손댄 이후에 새로 생긴
/// 보드의 태스크도 그대로 보인다.
@freezed
sealed class BoardFilter with _$BoardFilter {
  const BoardFilter._();

  const factory BoardFilter({@Default({}) Set<String> boardIds}) = _BoardFilter;

  bool get isActive => boardIds.isNotEmpty;

  /// [boardIds]가 비었으면 모든 태스크가 통과한다. 그렇지 않으면 해당
  /// 태스크의 [Task.boardId]가 선택된 집합에 있을 때만 통과한다.
  bool matches(Task task) => boardIds.isEmpty || boardIds.contains(task.boardId);
}
