import 'package:flutter/material.dart';

import '../../../domain/models/calendar/bar_layout.dart';
import '../../../domain/models/calendar/agenda_order.dart';
import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/models/task/task_status.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../core/themes/board_color.dart';
import '../../core/ui/task_status_color.dart';
import '../../core/ui/task_status_icon.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/date_labels.dart';
import '../../core/ui/status_label.dart';

/// day 모드의 세로 목록. 한 날짜에 걸린 모든 항목(과거·현재·미래)을 보여준다.
///
/// [CardEntry]는 D-a의 네 필드를 전부 보여준다: 보드 이름, 상태, 제목, 설명.
/// 탭하면 [onTaskTap]이 [TaskDialog]를 연다(T11) — 예전에는 이 위젯이
/// `boardNameProvider`·`boardColorProvider`·`crossBoardTaskActionsProvider`를
/// 직접 읽었지만, 그 셋은 모두 [CalendarViewModel]의 몫이 되었고 이 위젯은
/// 이름·색·탭을 인자로 받는 순수한 렌더러가 되었다.
///
/// [HistoryEntry]는 설명이 없고(그런 필드를 들고 있지 않다) 탭에도
/// 반응하지 않는다 — [onTaskTap]을 받아도 [CalendarEntry.isInteractive]가
/// false면 부르지 않는다. [GhostEntry]도 [onTaskTap](편집)에는 반응하지
/// 않지만, [onOpenSeries]로 그 시리즈의 실제 카드를 열 수는 있다 —
/// `task_bar.dart`의 dartdoc에 같은 결정이 적혀 있다.
class DayAgenda extends StatelessWidget {
  const DayAgenda({
    super.key,
    required this.row,
    this.boardNameOf,
    this.colorOf,
    this.onTaskTap,
    this.onOpenSeries,
  });

  final CalendarRow row;

  /// 보드 id를 보드 이름으로 바꾸는 함수. null이면 이름 자리를 비워 둔다 —
  /// 옛 `boardNameProvider`가 아직 못 읽은 보드에 빈 문자열을 주던 것과 같다.
  final String Function(String boardId)? boardNameOf;

  /// 보드 id를 색 띠의 색으로 바꾸는 함수. null이면 해시 폴백만 쓴다.
  final Color Function(String boardId)? colorOf;

  /// 타일을 탭했을 때(편집 제스처). null이거나 항목이 상호작용하지 않으면
  /// 무시된다.
  final void Function(CalendarEntry entry)? onTaskTap;

  /// 고스트 타일을 탭했을 때 그 시리즈를 연다. [onTaskTap]과는 별개
  /// 경로다 — [_DayAgendaTile]이 [CalendarEntry.isInteractive]를 보지
  /// 않고 [GhostEntry]에서만 이 콜백을 부른다.
  final void Function(String seriesId)? onOpenSeries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // row.spans는 placeSpans(bar_layout.dart)가 내놓은 순서다 — day 모드
    // 창에서는 시작/끝 타이브레이크가 전부 같아져 사실상 layoutKey로만
    // 정렬된 것과 같다(T6). 여기서 보여주는 순서는 그 순서가 아니라
    // status→title(카드끼리) + 계층(카드>히스토리>고스트) 순서여야 해서,
    // 복사본을 만들어 다시 정렬한다 — row.spans 자체(테스트에서 const
    // 리스트로 올 수 있다)는 건드리지 않는다.
    final sortedSpans = [...row.spans]
      ..sort((a, b) => _compareEntryOrder(a.payload, b.payload));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              fullDateLabel(
                row.start,
                Localizations.localeOf(context).toLanguageTag(),
              ),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(
          child: sortedSpans.isEmpty
              ? Center(
                  child: Text(
                    l10n.noTasks,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final span in sortedSpans)
                      _DayAgendaTile(
                        span: span,
                        boardName: (boardNameOf ?? _noName)(span.payload.boardId),
                        color: (colorOf ?? boardColorFromHash)(
                          span.payload.boardId,
                        ),
                        onTap:
                            onTaskTap == null ? null : () => onTaskTap!(span.payload),
                        onOpenSeries: onOpenSeries,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

String _noName(String boardId) => '';

/// 계층(카드 > 히스토리 > 고스트) 먼저, 같은 계층 안에서는 타입별 순서.
/// 카드끼리는 `compareAgendaOrder`(status→title)를 그대로 쓴다 — 기존
/// 동작을 조금도 바꾸지 않기 위해서다. 히스토리·고스트는 제목만으로
/// 비교한다 — 상태(TaskStatus)가 없다.
int _compareEntryOrder(CalendarEntry a, CalendarEntry b) {
  final rankA = _layerRank(a);
  final rankB = _layerRank(b);
  if (rankA != rankB) return rankA.compareTo(rankB);

  if (a case CardEntry(task: final taskA)) {
    if (b case CardEntry(task: final taskB)) {
      return compareAgendaOrder(taskA, taskB);
    }
  }
  return a.title.compareTo(b.title);
}

int _layerRank(CalendarEntry entry) => switch (entry) {
      CardEntry() => 0,
      HistoryEntry() => 1,
      GhostEntry() => 2,
    };

class _DayAgendaTile extends StatelessWidget {
  const _DayAgendaTile({
    required this.span,
    required this.boardName,
    required this.color,
    this.onTap,
    this.onOpenSeries,
  });

  final PlacedSpan<CalendarEntry> span;
  final String boardName;
  final Color color;

  /// 편집 제스처. [CalendarEntry.isInteractive]가 아니면(히스토리·고스트)
  /// 값이 있어도 무시한다.
  final VoidCallback? onTap;

  /// 고스트 전용 길. 카드·히스토리에서는 값이 있어도 부르지 않는다 —
  /// `task_bar.dart`의 같은 이름 콜백과 같은 결정이다.
  final void Function(String seriesId)? onOpenSeries;

  @override
  Widget build(BuildContext context) {
    final entry = span.payload;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // 계층별 배지. 카드는 기존과 완전히 같다(TaskStatus 아이콘·색·문구).
    // 히스토리·고스트는 TaskStatus가 없으므로 "완료/미완료"·"다가올 회차"를
    // 아이콘과 흐린 색으로만 표시한다 — 새 번역 문구를 추가하지 않는다.
    final (IconData badgeIcon, Color badgeColor, String badgeLabel) =
        switch (entry) {
      CardEntry(:final task) => (
          taskStatusIcon(task.status),
          taskStatusColor(task.status, theme.brightness),
          statusLabel(task.status, l10n),
        ),
      HistoryEntry(:final history) => (
          history.done ? Icons.check_circle_outline : Icons.circle_outlined,
          history.done
              ? taskStatusColor(TaskStatus.done, theme.brightness)
              : theme.colorScheme.onSurface.withValues(alpha: 0.5),
          history.done ? statusLabel(TaskStatus.done, l10n) : '',
        ),
      GhostEntry() => (
          Icons.event_repeat,
          theme.colorScheme.onSurface.withValues(alpha: 0.5),
          '',
        ),
    };

    final description = switch (entry) {
      CardEntry(:final task) => task.description,
      HistoryEntry() || GhostEntry() => '',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: switch (entry) {
          CardEntry() || HistoryEntry() => entry.isInteractive ? onTap : null,
          GhostEntry(:final seriesId) =>
            onOpenSeries == null ? null : () => onOpenSeries!(seriesId),
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // 보드 색 띠(4b) — 칸반 보드 색과 같은 규칙(`boardColorOf`)을
                  // 쓴다. day 타일은 Card 표면 위라 이 색이 배지 색과
                  // 충돌하지 않는다(task_bar.dart와 다른 자리).
                  Container(
                    width: 4,
                    height: 16,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      boardName,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  // 상태 아이콘 + 글자 배지. 배경이 보드 색이 아니라 Card
                  // 표면이라 상태 색을 그대로 쓸 수 있다(task_bar.dart의
                  // 막대와 다른 자리 — 거기선 보드 색과 충돌해 금지돼 있다).
                  Icon(badgeIcon, size: 14, color: badgeColor),
                  if (badgeLabel.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      badgeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badgeColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                entry.title,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
