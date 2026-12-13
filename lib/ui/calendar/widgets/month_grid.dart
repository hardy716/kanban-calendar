import 'package:flutter/material.dart';

import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../core/ui/date_labels.dart';
import 'week_strip.dart';

/// month 모드 전체 그리드. [rows]는 항상 6개([monthWeekRows] 참고) — 6개의
/// [WeekStrip]을 [Expanded]로 균등 분배해 쌓는다.
///
/// 각 줄은 `maxLanes: 3`으로 레인을 제한한다(D-r) — 넘치는 막대는
/// [WeekStrip] 내부에서 "+N more"로 뭉친다.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.rows,
    required this.today,
    required this.anchorMonth,
    this.colorOf,
    this.onTaskTap,
    this.onOpenSeries,
    this.onMoreTap,
  });

  final List<CalendarRow> rows;
  final DateTime today;
  final DateTime anchorMonth;

  /// 아래 [WeekStrip]으로 그대로 흘려보내는 네 콜백. 뜻은 그 파일에 있다 —
  /// 이 위젯은 줄을 쌓는 일만 한다.
  final Color Function(String boardId)? colorOf;
  final void Function(CalendarEntry entry)? onTaskTap;
  final void Function(String seriesId)? onOpenSeries;
  final void Function(DateTime day)? onMoreTap;

  static const int _maxLanes = 3;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _WeekdayHeaderRow(),
        for (final row in rows)
          Expanded(
            child: WeekStrip(
              row: row,
              maxLanes: _maxLanes,
              today: today,
              currentMonth: anchorMonth,
              colorOf: colorOf,
              onTaskTap: onTaskTap,
              onOpenSeries: onOpenSeries,
              onMoreTap: onMoreTap,
            ),
          ),
      ],
    );
  }
}

class _WeekdayHeaderRow extends StatelessWidget {
  const _WeekdayHeaderRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Center(
                child: Text(
                  weekdayAbbrev(
                    i,
                    Localizations.localeOf(context).toLanguageTag(),
                  ),
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
