import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../utils/dates.dart';
import '../history/task_history.dart';
import '../task/task.dart';

part 'calendar_entry.freezed.dart';

/// 달력이 막대 하나로 그리는 것.
///
/// 세 계층을 **'오늘'이 아니라 '출처'로 가른다.** 날짜 비교로 가르면 전진
/// 패스가 아직 안 돈 첫 프레임에서 계층이 흔들린다.
///
/// - [CardEntry] — 실제 `Task`. 유일하게 상호작용한다(드래그·수정·삭제)
/// - [HistoryEntry] — 지나간 회차의 기록. 읽기 전용
/// - [GhostEntry] — 규칙에서 계산한 미래 회차. **문서가 없다**. 읽기 전용
@freezed
sealed class CalendarEntry with _$CalendarEntry {
  const CalendarEntry._();

  const factory CalendarEntry.card(Task task) = CardEntry;

  const factory CalendarEntry.history(TaskHistory history) = HistoryEntry;

  const factory CalendarEntry.ghost({
    required String seriesId,
    required String boardId,
    required String title,
    required DateTime date,
  }) = GhostEntry;

  /// 막대의 시작일. 히스토리와 고스트는 하루짜리라 [start] == [end]다.
  ///
  /// 카드만 기간을 가질 수 있다 — `startDate`가 없으면 `dueDate`로 수렴한다.
  DateTime? get start => switch (this) {
        CardEntry(:final task) => task.startDate ?? task.dueDate,
        HistoryEntry(:final history) => dateOnly(history.occurrenceDate),
        GhostEntry(:final date) => dateOnly(date),
      };

  DateTime? get end => switch (this) {
        CardEntry(:final task) => task.dueDate ?? task.startDate,
        HistoryEntry(:final history) => dateOnly(history.occurrenceDate),
        GhostEntry(:final date) => dateOnly(date),
      };

  String get title => switch (this) {
        CardEntry(:final task) => task.title,
        HistoryEntry(:final history) => history.title,
        GhostEntry(:final title) => title,
      };

  String get boardId => switch (this) {
        CardEntry(:final task) => task.boardId,
        HistoryEntry(:final history) => history.boardId,
        GhostEntry(:final boardId) => boardId,
      };

  /// 탭·드래그로 고칠 수 있는가. 카드만 true다.
  bool get isInteractive => this is CardEntry;

  /// 레인 배치가 쓰는 식별자.
  ///
  /// **종류를 접두사로 섞는 것이 중요하다.** 같은 시리즈의 카드와 고스트가
  /// 같은 키를 가지면 `placeSpans`가 둘을 한 막대로 이어 붙인다.
  String get layoutKey => switch (this) {
        CardEntry(:final task) => 'card:${task.id}',
        HistoryEntry(:final history) => 'history:${history.id}',
        GhostEntry(:final seriesId, :final date) =>
          'ghost:$seriesId:${dateOnly(date).toIso8601String()}',
      };
}
