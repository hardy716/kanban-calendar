import 'package:flutter/material.dart';

import '../../../domain/models/calendar/bar_layout.dart';
import '../../../utils/dates.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/date_labels.dart';

/// 년 뷰 본문. 12개의 미니 월을 반응형 격자로 늘어놓는다.
///
/// **막대가 없다.** 한 해에 매일 반복 하나만 있어도 365개의 occurrence가
/// 나오고, `placeSpans`의 레인 배치를 그 규모로 돌리는 것도, 결과를 미니
/// 월의 좁은 칸에 욱여넣는 것도 가망이 없다. 그래서 년 모드는
/// `CalendarRowsUseCase.windows`가 빈 줄 목록을 돌려주는 것이고(막대
/// 기반이 아니라는 신호), 이 위젯은 [density](`YearDensityUseCase`의
/// 결과)만 받아 "이 날 뭔가 있나"를 점 하나로 그린다. 탭하면 월·일
/// 모드로 들어가 거기서 막대를 본다.
///
/// 주 시작 요일은 [monthWeekRows]를 그대로 불러 얻는다 — 그 함수가 이미
/// [startOfWeek] 공식 하나를 쓰고 month 그리드([lib/ui/calendar/widgets/
/// month_grid.dart])도 같은 함수에 기대므로, 여기서 다시 계산하면 미니
/// 월과 큰 월의 줄 경계가 어긋날 수 있다.
class YearGrid extends StatelessWidget {
  const YearGrid({
    super.key,
    required this.year,
    required this.density,
    required this.today,
    required this.onMonthTap,
    required this.onDayTap,
  });

  /// 지금 보고 있는 해.
  final int year;

  /// 점을 찍을 날짜들. `YearDensityUseCase`가 카드·히스토리·고스트
  /// 세 계층을 합쳐 계산한 불리언 집합이다.
  final Set<DateTime> density;

  final DateTime today;

  /// 미니 월 머리글을 탭하면 불린다. 그 달의 1일을 넘긴다 — 호출부가
  /// `PeriodScopeViewModel.focus(unit: month, anchor: ...)`로 잇는다.
  final void Function(DateTime month) onMonthTap;

  /// 날짜 칸을 탭하면 불린다. 그 날을 넘긴다 — 호출부가
  /// `PeriodScopeViewModel.focus(unit: day, anchor: ...)`(=`openDay`)로 잇는다.
  final void Function(DateTime day) onDayTap;

  /// 폭에 따른 열 수. [kMobileBreakpoint] 미만이면 2열, 그 이상이면 4열 —
  /// 3열은 12를 나누면 4줄이 되어 2·4열과 줄 수가 같아지고, 폭 경계를
  /// 하나 더 늘리는 값에 비해 이점이 없다.
  static int columnsForWidth(double width) =>
      width < kMobileBreakpoint ? 2 : 4;

  /// [anchor]가 속한 달의 그리드 셀 42개(6행 × 7열), 일요일 시작 순서대로.
  ///
  /// 식을 복제하지 않는다 — [monthWeekRows] 하나를 펼친 것뿐이다. 테스트가
  /// 이 메서드로 "미니 월의 첫 칸이 `startOfWeek`가 주는 날짜와 같은가"
  /// (주 경계가 `month_grid`와 어긋나지 않는가)와 "2월이 윤년에 29일,
  /// 평년에 28일을 보여주는가"를 확인한다.
  @visibleForTesting
  static List<DateTime> gridCells(DateTime anchor) => [
        for (final row in monthWeekRows(anchor))
          for (var i = 0; i < 7; i++) addDays(row.start, i),
      ];

  static const double _spacing = 8;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = columnsForWidth(width);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalSpacing = _spacing * (columns - 1);
        final itemWidth = (constraints.maxWidth - totalSpacing) / columns;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(_spacing),
          child: Wrap(
            spacing: _spacing,
            runSpacing: _spacing,
            children: [
              for (var month = 1; month <= 12; month++)
                SizedBox(
                  width: itemWidth,
                  child: _MiniMonth(
                    anchor: DateTime(year, month),
                    density: density,
                    today: today,
                    onMonthTap: onMonthTap,
                    onDayTap: onDayTap,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.anchor,
    required this.density,
    required this.today,
    required this.onMonthTap,
    required this.onDayTap,
  });

  /// 이 미니 월이 그릴 달의 1일.
  final DateTime anchor;
  final Set<DateTime> density;
  final DateTime today;
  final void Function(DateTime month) onMonthTap;
  final void Function(DateTime day) onDayTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    // month_grid.dart가 이미 의존하는 그 공식 하나를 [YearGrid.gridCells]를
    // 거쳐 그대로 쓴다 — 복제하면 미니 월과 큰 월의 줄 경계가 어긋난다
    // (이 파일 머리말 참고).
    final cells = YearGrid.gridCells(anchor);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => onMonthTap(anchor),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              monthAbbrev(anchor, locale),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        for (var rowStart = 0; rowStart < cells.length; rowStart += 7)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _MiniDay(
                    day: cells[rowStart + i],
                    isCurrentMonth: cells[rowStart + i].month == anchor.month,
                    isToday: isSameDate(cells[rowStart + i], today),
                    hasEntry: density.contains(cells[rowStart + i]),
                    onTap: onDayTap,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _MiniDay extends StatelessWidget {
  const _MiniDay({
    required this.day,
    required this.isCurrentMonth,
    required this.isToday,
    required this.hasEntry,
    required this.onTap,
  });

  final DateTime day;

  /// 이 달 소속이 아닌 칸(앞뒤 달이 삐져나온 자리)은 탭에 반응하지 않는다 —
  /// month_grid의 흐린 표시와 같은 규칙(D-r)이지만, 여기는 더 나아가
  /// 아예 탭을 막는다. 년 뷰에서는 그 칸이 "다른 미니 월"로도 그려지므로
  /// 탭할 수 있는 자리가 이미 따로 있다.
  final bool isCurrentMonth;
  final bool isToday;

  /// [density]에 이 날짜가 있는가. 숫자를 세지 않는다 — 점 하나뿐이다.
  final bool hasEntry;
  final void Function(DateTime day) onTap;

  static const double _numberSize = 18;
  static const double _dotSize = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final textColor = !isCurrentMonth
        ? theme.colorScheme.onSurface.withValues(alpha: 0.25)
        : (isToday ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface);

    final showDot = hasEntry && isCurrentMonth;

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            // 테스트가 "점이 숫자 아래에 있는가"를 좌표로 확인하는 자리다
            // (`year_grid_test.dart`) — 키가 없으면 같은 날이 여러 달에
            // 걸쳐 중복으로 그려질 수 있어(이번 달 소속 칸 + 다음 달 미니
            // 월의 앞머리 칸) 날짜만으로는 찾을 수 없다. isCurrentMonth도
            // 섞어 유일하게 만든다.
            key: Key('yearGridDayNumber:${day.toIso8601String()}:$isCurrentMonth'),
            width: _numberSize,
            height: _numberSize,
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  )
                : null,
            child: Text(
              '${day.day}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: isToday ? FontWeight.w700 : null,
              ),
            ),
          ),
          // 점은 숫자 **아래**에 그린다 — 숫자를 가리면 그 날이 무슨
          // 날인지부터 안 보인다. 점이 없을 때도 같은 자리를 SizedBox로
          // 비워 둬야 점이 있는 날과 없는 날의 줄 높이가 같다.
          const SizedBox(height: 2),
          SizedBox(
            width: _dotSize,
            height: _dotSize,
            child: showDot
                ? DecoratedBox(
                    key: Key('yearGridDot:${day.toIso8601String()}:$isCurrentMonth'),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );

    if (!isCurrentMonth) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(day),
      child: content,
    );
  }
}
