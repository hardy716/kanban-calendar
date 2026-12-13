import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/ui/calendar/widgets/day_agenda.dart';

import '../../helpers/localized.dart';

// [DayAgenda]는 더 이상 provider를 읽지 않으므로 ProviderScope가 필요 없다.
Widget _wrap(CalendarRow row) => MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(body: DayAgenda(row: row)),
    );

void main() {
  group('DayAgenda', () {
    testWidgets('태스크가 0개여도 날짜 헤더는 보인다 (T3)', (tester) async {
      // 2026-10-23은 금요일이다.
      final row = (
        start: DateTime(2026, 10, 23),
        end: DateTime(2026, 10, 23),
        spans: const <PlacedSpan<CalendarEntry>>[],
      );

      await tester.pumpWidget(_wrap(row));
      await tester.pumpAndSettle();

      expect(find.text('Friday, October 23, 2026'), findsOneWidget);
      expect(find.text('No tasks'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
