import 'package:flutter/material.dart';

import '../../../domain/models/calendar/bar_layout.dart';
import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../../../utils/dates.dart';
import '../../core/ui/date_labels.dart';
import '../../core/themes/board_color.dart';
import 'task_bar.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력의 한 줄(7일)을 그리는 유일한 렌더러.
///
/// month는 이 위젯을 6번(칸이 작고 [maxLanes]로 레인을 자른다), week는 1번
/// (칸이 크고 레인 제한이 없다) 호출한다 — 두 모드가 서로 다른 위젯을
/// 만들지 않는다(D-r, D-g).
///
/// [maxLanes]를 넘는 막대는 그려지지 않고 날짜별로 "+N more"로 뭉친다.
/// 탭하면 그 날로 포커스를 옮기고 day 모드로 바꾼다 — 태스크 편집이 아니라
/// 달력 안에서의 이동이다. 그 이동도, 막대 색도, 막대 탭도 **스스로 하지
/// 않는다**: [colorOf]·[onTaskTap]·[onMoreTap]으로 받는다. 옛 버전은
/// `calendarFocusProvider`를 직접 잡았는데, 그 상태는 이제
/// [CalendarViewModel]의 것이고 이 위젯은 그것을 모르는 순수한 렌더러다 —
/// 레이아웃 핀 테스트가 ViewModel 없이 마운트할 수 있는 이유다.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.row,
    required this.today,
    this.maxLanes,
    this.showWeekdayHeader = false,
    this.currentMonth,
    this.colorOf,
    this.onTaskTap,
    this.onOpenSeries,
    this.onMoreTap,
  });

  final CalendarRow row;
  final int? maxLanes;
  final bool showWeekdayHeader;

  /// null이면 다음 달 흐리게 표시를 하지 않는다(week/day는 적용 대상이 아님).
  /// 값이 있으면 그 달에 속하지 않는 날짜 칸을 흐리게 그린다(D-r).
  final DateTime? currentMonth;

  final DateTime today;

  /// 보드 id를 막대 색으로 바꾸는 함수. null이면 해시 폴백만 쓴다 — 보드
  /// 데이터가 없어도 막대는 색을 가져야 하기 때문이다.
  final Color Function(String boardId)? colorOf;

  /// 막대를 탭했을 때(편집 제스처). null이면 막대가 탭에 반응하지 않는다.
  ///
  /// **[TaskBar]가 다시 한번 [CalendarEntry.isInteractive]로 거른다** — 이
  /// 콜백을 넘겨도 히스토리·고스트 막대는 부르지 않는다.
  final void Function(CalendarEntry entry)? onTaskTap;

  /// 고스트 막대를 탭했을 때 그 시리즈를 연다. [onTaskTap]과는 별개
  /// 경로다 — `TaskBar`가 [CalendarEntry.isInteractive]를 보지 않고
  /// `GhostEntry`에서만 이 콜백을 부른다.
  final void Function(String seriesId)? onOpenSeries;

  /// "+N more"를 탭했을 때. null이면 그 자리도 탭에 반응하지 않는다.
  final void Function(DateTime day)? onMoreTap;

  static const double _laneHeight = 20;
  static const double _laneGap = 2;
  static const double _dayHeaderHeight = 22;
  static const double _weekdayHeaderHeight = 18;

  int _dayIndex(DateTime d) => d.difference(row.start).inDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = List.generate(7, (i) => addDays(row.start, i));

    final visibleSpans = <PlacedSpan<CalendarEntry>>[];
    final hiddenCountByDay = List<int>.filled(7, 0);
    for (final span in row.spans) {
      final cap = maxLanes;
      if (cap != null && span.lane >= cap) {
        final startIdx = _dayIndex(span.start).clamp(0, 6);
        final endIdx = _dayIndex(span.end).clamp(0, 6);
        for (var i = startIdx; i <= endIdx; i++) {
          hiddenCountByDay[i]++;
        }
      } else {
        visibleSpans.add(span);
      }
    }

    final laneCount = visibleSpans.isEmpty
        ? 0
        : visibleSpans.map((s) => s.lane).reduce((a, b) => a > b ? a : b) + 1;
    final overflowLane = maxLanes ?? laneCount;
    final hasOverflow = hiddenCountByDay.any((c) => c > 0);
    final totalLanes = hasOverflow ? overflowLane + 1 : laneCount;
    final lanesAreaHeight = totalLanes * (_laneHeight + _laneGap);

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: WeekStripGridPainter(color: theme.dividerColor),
          ),
        ),
        Column(
          children: [
            if (showWeekdayHeader)
              SizedBox(
                height: _weekdayHeaderHeight,
                child: Row(
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Center(
                          child: Text(
                            weekdayAbbrev(
                              d.weekday,
                              Localizations.localeOf(context).toLanguageTag(),
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(
              height: _dayHeaderHeight,
              child: Row(
                children: [
                  for (final d in days)
                    Expanded(
                      child: _DayNumber(
                        day: d,
                        today: today,
                        currentMonth: currentMonth,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final colWidth = constraints.maxWidth / 7;
                  final contentHeight = lanesAreaHeight > constraints.maxHeight
                      ? lanesAreaHeight
                      : constraints.maxHeight;

                  return SingleChildScrollView(
                    child: SizedBox(
                      height: contentHeight,
                      width: constraints.maxWidth,
                      child: Stack(
                        children: [
                          for (final span in visibleSpans)
                            _positionedBar(span, colWidth),
                          for (var i = 0; i < 7; i++)
                            if (hiddenCountByDay[i] > 0)
                              _moreAffordance(
                                context,
                                i,
                                colWidth,
                                overflowLane,
                                hiddenCountByDay[i],
                                days[i],
                              ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _positionedBar(PlacedSpan<CalendarEntry> span, double colWidth) {
    final startIdx = _dayIndex(span.start).clamp(0, 6);
    final endIdx = _dayIndex(span.end).clamp(0, 6);
    final left = startIdx * colWidth;
    final width = (endIdx - startIdx + 1) * colWidth;
    final top = span.lane * (_laneHeight + _laneGap);

    return Positioned(
      left: left + 1,
      top: top,
      width: (width - 2).clamp(0, double.infinity),
      height: _laneHeight,
      child: TaskBar(
        span: span,
        color: (colorOf ?? boardColorFromHash)(span.payload.boardId),
        onTap:
            onTaskTap == null ? null : () => onTaskTap!(span.payload),
        onOpenSeries: onOpenSeries,
      ),
    );
  }

  Widget _moreAffordance(
    BuildContext context,
    int dayIdx,
    double colWidth,
    int laneIdx,
    int hiddenCount,
    DateTime day,
  ) {
    final theme = Theme.of(context);
    final top = laneIdx * (_laneHeight + _laneGap);

    return Positioned(
      left: dayIdx * colWidth + 1,
      top: top,
      width: (colWidth - 2).clamp(0, double.infinity),
      height: _laneHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onMoreTap == null ? null : () => onMoreTap!(day),
        child: Text(
          AppLocalizations.of(context).moreCount(hiddenCount),
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 10,
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DayNumber extends StatelessWidget {
  const _DayNumber({required this.day, required this.today, this.currentMonth});

  final DateTime day;
  final DateTime today;
  final DateTime? currentMonth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = DateUtils.isSameDay(day, today);
    final isAdjacentMonth =
        currentMonth != null && day.month != currentMonth!.month;

    final textColor = isAdjacentMonth
        ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
        : theme.colorScheme.onSurface;

    return Center(
      child: Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: isToday
            ? BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              )
            : null,
        child: Text(
          '${day.day}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: isToday ? theme.colorScheme.onPrimary : textColor,
            fontWeight: isToday ? FontWeight.w700 : null,
          ),
        ),
      ),
    );
  }
}

/// [WeekStrip] 칸 경계를 그리는 페인터. 컬럼 경계 세로줄 6개(7칸을 나누는
/// 경계) + 맨 위 가로줄 1개만 그린다 — month 모드에서는 6개의 [WeekStrip]이
/// 각자 자기 위쪽 가로줄을 그려서 그게 주(week) 사이의 구분선으로 보인다.
/// week 모드는 줄이 하나뿐이라 가로줄은 안 보이고 세로줄만 의미가 있다.
///
/// 막대는 `left + 1`/`width - 2`로 칸 사이 2px 틈에 그려지므로(`_positionedBar`
/// 참고), 틈 중앙에 1px 선을 그리는 이 페인터와 겹치지 않는다.
///
/// 색은 항상 [Theme.dividerColor]에서 온다 — 밝기(light/dark)에 따라 값이
/// 달라지는 게 의도다.
class WeekStripGridPainter extends CustomPainter {
  const WeekStripGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    canvas.drawLine(Offset(0, 0), Offset(size.width, 0), paint);

    final colWidth = size.width / 7;
    for (var i = 1; i < 7; i++) {
      final x = colWidth * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant WeekStripGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
