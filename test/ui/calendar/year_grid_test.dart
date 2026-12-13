import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/calendar/widgets/year_grid.dart';
import 'package:kanban_board/ui/core/ui/breakpoints.dart';
import 'package:kanban_board/utils/dates.dart';

import '../../helpers/localized.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(body: child),
    );

void main() {
  group('columnsForWidth', () {
    test('360px(폰 폭)는 2열이다', () {
      expect(YearGrid.columnsForWidth(360), 2);
    });

    test('kMobileBreakpoint 미만은 전부 2열이다', () {
      expect(YearGrid.columnsForWidth(kMobileBreakpoint - 1), 2);
    });

    test('kMobileBreakpoint 이상(데스크톱 폭)은 4열이다', () {
      expect(YearGrid.columnsForWidth(kMobileBreakpoint), 4);
      expect(YearGrid.columnsForWidth(1200), 4);
    });
  });

  group('gridCells — month_grid와 같은 줄 경계를 쓴다', () {
    test('미니 월의 첫 칸은 1일이 속한 주의 startOfWeek와 같다', () {
      // month_grid.dart가 이미 의존하는 그 공식이다. 복제하면 미니 월과
      // 큰 월 그리드가 같은 날짜를 서로 다른 줄에 놓을 수 있다.
      final anchor = DateTime(2027, 1, 1); // 2027-01-01은 금요일이다.
      final cells = YearGrid.gridCells(anchor);

      expect(cells.first, startOfWeek(anchor));
      expect(cells.length, 42, reason: '6행 × 7열');
    });

    test('항상 6행이다 — 1일의 요일과 무관하게 42칸', () {
      // 2026-03-01은 일요일이라 첫 줄에 삐져나온 날짜가 없는 경우다.
      expect(YearGrid.gridCells(DateTime(2026, 3, 1)).length, 42);
    });
  });

  group('윤년 — gridCells', () {
    test('2028년 2월은 29일까지 이 달 소속이다', () {
      final cells = YearGrid.gridCells(DateTime(2028, 2, 1));
      final inFebruary = cells.where((d) => d.month == 2).toList();

      expect(inFebruary.length, 29);
      expect(inFebruary.last.day, 29);
    });

    test('2027년 2월은 28일까지만 이 달 소속이다', () {
      final cells = YearGrid.gridCells(DateTime(2027, 2, 1));
      final inFebruary = cells.where((d) => d.month == 2).toList();

      expect(inFebruary.length, 28);
      expect(inFebruary.last.day, 28);
    });
  });

  group('점 — density를 그대로 반영한다', () {
    testWidgets('density에 있는 날에만 점이 뜨고, 숫자 아래에 그려진다', (tester) async {
      const entryDay = 5;
      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: {DateTime(2026, 3, entryDay)},
        today: DateTime(2026, 1, 1), // '오늘'과 겹치지 않게 멀리 둔다.
        onMonthTap: (_) {},
        onDayTap: (_) {},
      )));
      await tester.pumpAndSettle();

      final dotKey = Key('yearGridDot:${DateTime(2026, 3, entryDay).toIso8601String()}:true');
      final numberKey =
          Key('yearGridDayNumber:${DateTime(2026, 3, entryDay).toIso8601String()}:true');

      expect(find.byKey(dotKey), findsOneWidget, reason: '점이 있는 날에는 점이 있어야 한다');

      final numberTop = tester.getTopLeft(find.byKey(numberKey)).dy;
      final dotTop = tester.getTopLeft(find.byKey(dotKey)).dy;
      expect(dotTop, greaterThan(numberTop), reason: '점은 숫자 아래에 있어야 한다 — 가리면 안 된다');

      // 점이 없는 날(3/6)에는 점 위젯 자체가 없다 — 세는 것이 아니라
      // 불리언이라는 증거다.
      final noEntryDotKey =
          Key('yearGridDot:${DateTime(2026, 3, entryDay + 1).toIso8601String()}:true');
      expect(find.byKey(noEntryDotKey), findsNothing);
    });

    testWidgets('여러 항목이 같은 날에 몰려도 점은 하나다', (tester) async {
      // YearDensityUseCase가 이미 불리언 집합을 주므로 여기서 또 셀 일이
      // 없다는 것을 위젯 레벨에서도 확인한다.
      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: {DateTime(2026, 3, 5)},
        today: DateTime(2026, 1, 1),
        onMonthTap: (_) {},
        onDayTap: (_) {},
      )));
      await tester.pumpAndSettle();

      final dotKey =
          Key('yearGridDot:${DateTime(2026, 3, 5).toIso8601String()}:true');
      expect(find.byKey(dotKey), findsOneWidget);
    });
  });

  group('탭', () {
    testWidgets('월 머리글을 탭하면 그 달의 1일로 onMonthTap이 불린다', (tester) async {
      DateTime? tapped;
      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: const {},
        today: DateTime(2026, 1, 1),
        onMonthTap: (month) => tapped = month,
        onDayTap: (_) {},
      )));
      await tester.pumpAndSettle();

      // 영문 로케일이므로 월 약칭은 'Mar'다.
      await tester.tap(find.text('Mar'));
      await tester.pumpAndSettle();

      expect(tapped, DateTime(2026, 3, 1));
    });

    testWidgets('날짜 칸을 탭하면 그 날로 onDayTap이 불린다', (tester) async {
      DateTime? tapped;
      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: const {},
        today: DateTime(2026, 1, 1),
        onMonthTap: (_) {},
        onDayTap: (day) => tapped = day,
      )));
      await tester.pumpAndSettle();

      final numberKey =
          Key('yearGridDayNumber:${DateTime(2026, 3, 5).toIso8601String()}:true');
      await tester.tap(find.byKey(numberKey));
      await tester.pumpAndSettle();

      expect(tapped, DateTime(2026, 3, 5));
    });

    testWidgets('이 달 소속이 아닌(흐린) 칸은 탭해도 아무 일도 없다', (tester) async {
      var dayTaps = 0;
      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: const {},
        today: DateTime(2026, 1, 1),
        onMonthTap: (_) {},
        onDayTap: (_) => dayTaps++,
      )));
      await tester.pumpAndSettle();

      // 1월 미니 월의 그리드에는 2025년 12월의 삐져나온 칸이 있다 —
      // isCurrentMonth가 false인 칸이라 키 접미사가 ':false'다.
      final overflowCells = YearGrid.gridCells(DateTime(2026, 1, 1))
          .where((d) => d.month != 1);
      expect(overflowCells, isNotEmpty, reason: '1월 1일 앞에 12월 삐져나온 칸이 있어야 테스트가 의미 있다');

      final overflowDay = overflowCells.first;
      final overflowKey =
          Key('yearGridDayNumber:${overflowDay.toIso8601String()}:false');
      expect(find.byKey(overflowKey), findsWidgets, reason: '흐린 칸도 그려지긴 한다');

      await tester.tap(find.byKey(overflowKey).first, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(dayTaps, 0);
    });
  });

  group('폭 — 오버플로가 없다', () {
    testWidgets('360px(폰 폭)에서 열두 미니 월을 그려도 오버플로가 없다', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: {DateTime(2026, 3, 5), DateTime(2026, 7, 20)},
        today: DateTime(2026, 6, 15),
        onMonthTap: (_) {},
        onDayTap: (_) {},
      )));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('데스크톱 폭(1280px)에서도 오버플로가 없다', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrap(YearGrid(
        year: 2026,
        density: {DateTime(2026, 3, 5), DateTime(2026, 7, 20)},
        today: DateTime(2026, 6, 15),
        onMonthTap: (_) {},
        onDayTap: (_) {},
      )));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
