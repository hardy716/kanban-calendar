import 'package:flutter/material.dart';

import '../../../domain/models/calendar/agenda_order.dart';
import '../../../domain/models/calendar/bar_layout.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../../domain/models/task/task.dart';
import '../../core/themes/board_color.dart';
import '../../core/ui/task_status_color.dart';
import '../../core/ui/task_status_icon.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/date_labels.dart';
import '../../core/ui/status_label.dart';

/// day 모드의 세로 목록. 한 날짜에 걸린 모든 태스크를 보여준다.
///
/// 각 항목은 D-a의 네 필드를 전부 보여준다: 보드 이름, 상태, 제목, 설명.
/// 탭하면 [onTaskTap]이 [TaskDialog]를 연다(T11) — 예전에는 이 위젯이
/// `boardNameProvider`·`boardColorProvider`·`crossBoardTaskActionsProvider`를
/// 직접 읽었지만, 그 셋은 모두 [CalendarViewModel]의 몫이 되었고 이 위젯은
/// 이름·색·탭을 인자로 받는 순수한 렌더러가 되었다.
class DayAgenda extends StatelessWidget {
  const DayAgenda({
    super.key,
    required this.row,
    this.boardNameOf,
    this.colorOf,
    this.onTaskTap,
  });

  final CalendarRow row;

  /// 보드 id를 보드 이름으로 바꾸는 함수. null이면 이름 자리를 비워 둔다 —
  /// 옛 `boardNameProvider`가 아직 못 읽은 보드에 빈 문자열을 주던 것과 같다.
  final String Function(String boardId)? boardNameOf;

  /// 보드 id를 색 띠의 색으로 바꾸는 함수. null이면 해시 폴백만 쓴다.
  final Color Function(String boardId)? colorOf;

  /// 타일을 탭했을 때. null이면 탭에 반응하지 않는다.
  final void Function(Task task)? onTaskTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // row.spans는 placeSpans(bar_layout.dart)가 내놓은 순서다 — day 모드
    // 창에서는 시작/끝 타이브레이크가 전부 같아져 사실상 task.id로만 정렬된
    // 것과 같다(T6). 여기서 보여주는 순서는 그 순서가 아니라 status→title
    // 순서여야 해서, 복사본을 만들어 compareAgendaOrder로 다시 정렬한다 —
    // row.spans 자체(테스트에서 const 리스트로 올 수 있다)는 건드리지 않는다.
    final sortedSpans = [...row.spans]
      ..sort((a, b) => compareAgendaOrder(a.payload, b.payload));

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
                        onTap: onTaskTap == null
                            ? null
                            : () => onTaskTap!(span.payload),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

String _noName(String boardId) => '';

class _DayAgendaTile extends StatelessWidget {
  const _DayAgendaTile({
    required this.span,
    required this.boardName,
    required this.color,
    this.onTap,
  });

  final PlacedSpan<Task> span;
  final String boardName;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final task = span.payload;
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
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
                  // 표면이라 [taskStatusColor]를 그대로 쓸 수 있다
                  // (task_bar.dart의 막대와 다른 자리 — 거기선 보드 색과
                  // 충돌해 금지돼 있다).
                  Icon(
                    taskStatusIcon(task.status),
                    size: 14,
                    color: taskStatusColor(task.status, theme.brightness),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    statusLabel(task.status, AppLocalizations.of(context)),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: taskStatusColor(task.status, theme.brightness),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                task.title,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  task.description,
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
