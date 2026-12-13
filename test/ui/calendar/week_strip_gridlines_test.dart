import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/ui/calendar/widgets/month_grid.dart';
import 'package:kanban_board/ui/calendar/widgets/week_strip.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';

import '../../helpers/localized.dart';

/// T2: 칸 경계 그리드 선. [WeekStripGridPainter]가 각 [WeekStrip] 인스턴스마다
/// 정확히 하나씩 깔리는지(month는 6개, week는 1개), 그리고 그 색이
/// `Theme.of(context).dividerColor`에서 오는지(밝기별로 달라지는지)를 검증한다.
CalendarRow _emptyRow(DateTime start, DateTime end) =>
    (start: start, end: end, spans: const <PlacedSpan<CalendarEntry>>[]);

/// [WeekStrip]이 그린 [CustomPaint] 중 그리드 선 레이어([WeekStripGridPainter])만
/// 골라낸다 — [TaskBar] 등 다른 [CustomPaint] 사용자가 생기더라도 흔들리지 않게
/// painter 타입으로 걸러낸다.
Finder _gridPaintFinder() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is WeekStripGridPainter,
);

void main() {
  group('T2 — WeekStrip 그리드 선 레이어', () {
    testWidgets('month 모드: WeekStrip 6개 → 그리드 선 페인터 6개', (tester) async {
      final rows = List.generate(
        6,
        (i) => _emptyRow(
          DateTime(2026, 10, 1 + i * 7),
          DateTime(2026, 10, 7 + i * 7),
        ),
      );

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

      expect(find.byType(WeekStrip), findsNWidgets(6));
      expect(_gridPaintFinder(), findsNWidgets(6));
      expect(tester.takeException(), isNull);
    });

    testWidgets('week 모드: WeekStrip 1개 → 그리드 선 페인터 1개', (tester) async {
      final row = _emptyRow(DateTime(2026, 10, 11), DateTime(2026, 10, 17));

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

      expect(find.byType(WeekStrip), findsOneWidget);
      expect(_gridPaintFinder(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('T2 — 그리드 선 색은 Theme.dividerColor에서 온다', () {
    Future<Color> pumpAndGetColor(
      WidgetTester tester,
      Brightness brightness,
    ) async {
      final row = _emptyRow(DateTime(2026, 10, 11), DateTime(2026, 10, 17));

      // 같은 테스트 안에서 MaterialApp을 두 번째로 pump하면 Navigator/Focus
      // 쪽 GlobalKey가 이전 트리에 아직 붙어 있어 재부착 오류가 난다. 빈
      // 트리를 한 번 끼워 넣어 이전 트리를 완전히 치운다.
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pumpWidget(
        MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
          theme: ThemeData(brightness: brightness),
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

      final customPaint = tester.widget<CustomPaint>(_gridPaintFinder());
      final painter = customPaint.painter! as WeekStripGridPainter;
      return painter.color;
    }

    testWidgets('light와 dark 테마에서 그리드 선 색이 서로 다르다', (tester) async {
      final lightColor = await pumpAndGetColor(tester, Brightness.light);
      final darkColor = await pumpAndGetColor(tester, Brightness.dark);

      expect(lightColor, isNot(equals(darkColor)));
      expect(tester.takeException(), isNull);
    });
  });
}
