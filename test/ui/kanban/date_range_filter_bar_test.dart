import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/filter/date_range_filter.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/ui/core/ui/breakpoints.dart';
import 'package:kanban_board/ui/kanban/widgets/date_range_filter_bar.dart';

import '../../helpers/localized.dart';

/// 매뉴얼 QA 체크리스트(docs/superpowers/plans/2026-10-09-task-date-filter.md
/// Task 9)의 "360px~1440px로 창을 드래그하며 RenderFlex overflow를 확인한다"
/// 단계를 자동화한다. 오버플로는 레이아웃 중 FlutterError로 보고되므로,
/// 여러 폭 x 테마 조합으로 pump만 해도 리그레션을 잡는다.
///
/// 바가 상태를 갖지 않게 되면서 ProviderScope도, 필터를 심는 절차도
/// 사라졌다 — 필터를 인자로 바로 넘긴다.
void main() {
  void setSurface(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  const widths = [320.0, 360.0, kMobileBreakpoint, 1440.0];
  final themes = {'light': AppTheme.lightTheme, 'dark': AppTheme.darkTheme};

  Widget buildBar({
    required ThemeData theme,
    DateRangeFilter filter = const DateRangeFilter(),
    int visibleCount = 0,
    ValueChanged<DateRangeFilter>? onChanged,
  }) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      theme: theme,
      home: Scaffold(
        appBar: AppBar(
          bottom: DateRangeFilterBar(
            filter: filter,
            visibleCount: visibleCount,
            onChanged: onChanged ?? (_) {},
          ),
        ),
        body: const SizedBox(),
      ),
    );
  }

  group('비활성 필터 (Date range 버튼)', () {
    for (final width in widths) {
      for (final entry in themes.entries) {
        testWidgets(
          'width=$width theme=${entry.key}: 오버플로 없음, 버튼 표시',
          (tester) async {
            setSurface(tester, width);
            await tester.pumpWidget(buildBar(theme: entry.value));
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(find.text('Date range'), findsOneWidget);
          },
        );
      }
    }
  });

  group('활성 필터 (칩 + 개수)', () {
    for (final width in widths) {
      for (final entry in themes.entries) {
        testWidgets(
          'width=$width theme=${entry.key}: 오버플로 없음, 라벨/개수 표시',
          (tester) async {
            setSurface(tester, width);
            await tester.pumpWidget(buildBar(
              theme: entry.value,
              visibleCount: 3,
              filter: DateRangeFilter(
                from: DateTime(2026, 10, 12),
                to: DateTime(2026, 10, 15),
              ),
            ));
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(find.text('10/12 - 10/15 (4 days)'), findsOneWidget);
            expect(find.text('3 tasks'), findsOneWidget);
          },
        );
      }
    }
  });

  testWidgets(
    '매우 긴 범위를 320px에서 골라도 오버플로 없음 (가로 스크롤이 이 케이스를 위해 있다)',
    (tester) async {
      setSurface(tester, 320);
      await tester.pumpWidget(buildBar(
        theme: AppTheme.lightTheme,
        visibleCount: 3,
        filter: DateRangeFilter(
          from: DateTime(2026, 12, 1),
          to: DateTime(2027, 11, 30),
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('칩의 ×를 누르면 빈 필터를 되돌려 준다', (tester) async {
    // 바가 스스로 상태를 지우던 자리다 — 이제는 호출부(ViewModel)에
    // 알리는 것이 전부이므로, 그 알림이 실제로 가는지 짚는다.
    DateRangeFilter? reported;
    await tester.pumpWidget(buildBar(
      theme: AppTheme.lightTheme,
      visibleCount: 3,
      filter: DateRangeFilter(
        from: DateTime(2026, 10, 12),
        to: DateTime(2026, 10, 15),
      ),
      onChanged: (filter) => reported = filter,
    ));

    // 칩의 삭제 아이콘은 테마가 정한다 — 아이콘 코드를 박아 두면 테마를
    // 바꿀 때 조용히 못 찾는다. 칩 안의 아이콘 중 avatar가 아닌 쪽이다.
    final icons = find.descendant(
      of: find.byType(InputChip),
      matching: find.byType(Icon),
    );
    await tester.tap(icons.last);
    await tester.pump();

    expect(reported, isNotNull);
    expect(reported!.isActive, isFalse);
  });
}
