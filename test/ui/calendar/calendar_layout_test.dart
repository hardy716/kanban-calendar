import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/ui/calendar/widgets/month_grid.dart';
import 'package:kanban_board/ui/calendar/widgets/week_strip.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';

import '../../helpers/localized.dart';

/// T1(F1)에서 지운, 두 호출부 모두에서 실측상 아무 효과가 없던 높이 지정용
/// 매개변수·상수는 [Expanded] 안이라 레이아웃이 높이를 결정하고 그 값은
/// 무시됐다. 이 테스트는 그 삭제가 안전했다는 증거가 아니라(증거는 이미
/// README/계획에 적힌 실측이다) — 지금 트리 모양을 전제로 한 높이 계산
/// 자체(헤더 분할: `(740-24)/6 = 119.333...`, 단일 줄: `740.0`)를 박아 두는
/// 핀이다. [WeekStrip]의 루트를 [Column]에서 다른 구조로 바꾸는 변경은
/// 잡지 못한다 — 두 호출부 모두 [Expanded]가 바깥 크기를 고정하므로
/// 내부가 [Column]이든 [Stack]이든 이 숫자는 바뀌지 않는다(실측 확인됨).
/// 이 테스트가 잡는 건 높이 계산 로직 자체가 바뀌는 회귀뿐이다.
CalendarRow _emptyRow(DateTime start, DateTime end) =>
    (start: start, end: end, spans: const <PlacedSpan<CalendarEntry>>[]);

void main() {
  group('calendar layout pin (T1 — 높이 지정용 죽은 매개변수 삭제 이후에도 높이는 동일)', () {
    testWidgets('MonthGrid: 390x844 뷰포트, 740px 바디, 6개 빈 줄 → 총 740.0, 각 줄 119.333...', (tester) async {
      final rows = List.generate(
        6,
        (i) => _emptyRow(DateTime(2026, 10, 1 + i * 7), DateTime(2026, 10, 7 + i * 7)),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 740,
              child: MonthGrid(
                rows: rows,
                today: DateTime(2026, 10, 9),
                anchorMonth: DateTime(2026, 10, 1),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final monthGridSize = tester.getSize(find.byType(MonthGrid));
      expect(monthGridSize.height, 740.0);

      // _WeekdayHeaderRow(높이 24)가 Column 맨 위에 고정으로 먼저 차지하고,
      // 남은 (740-24)=716을 6개 WeekStrip이 Expanded로 균등 분배한다 —
      // 716/6 = 119.333...이고 740/6(123.333...)이 아니다.
      final weekStrips = find.byType(WeekStrip);
      expect(weekStrips, findsNWidgets(6));
      for (var i = 0; i < 6; i++) {
        final size = tester.getSize(weekStrips.at(i));
        expect(size.height, closeTo(716 / 6, 0.001));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('WeekStrip: 390x844 뷰포트, 740px 바디, 단일 줄 → 740.0', (tester) async {
      final row = _emptyRow(DateTime(2026, 10, 11), DateTime(2026, 10, 17));

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 740,
              child: Column(
                children: [
                  Expanded(
                    child: WeekStrip(
                      row: row,
                      today: DateTime(2026, 10, 14),
                      showWeekdayHeader: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final size = tester.getSize(find.byType(WeekStrip));
      expect(size.height, 740.0);
      expect(tester.takeException(), isNull);
    });
  });
}
