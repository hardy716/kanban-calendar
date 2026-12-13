import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/ui/period_scope_bar.dart';

Widget wrap(Widget child) => MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('네 단위를 모두 보여준다', (tester) async {
    await tester.pumpWidget(wrap(PeriodScopeBar(
      scope: PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2026, 12, 16)),
      onUnitChanged: (_) {},
      onShift: (_) {},
      onToday: () {},
    )));

    for (final label in ['일', '주', '월', '년']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('단위를 고르면 전달한다', (tester) async {
    PeriodUnit? picked;
    await tester.pumpWidget(wrap(PeriodScopeBar(
      scope: PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2026, 12, 16)),
      onUnitChanged: (u) => picked = u,
      onShift: (_) {},
      onToday: () {},
    )));

    await tester.tap(find.text('주'));
    await tester.pumpAndSettle();

    expect(picked, PeriodUnit.week);
  });

  testWidgets('앞뒤 이동을 전달한다', (tester) async {
    final shifts = <int>[];
    await tester.pumpWidget(wrap(PeriodScopeBar(
      scope: PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2026, 12, 16)),
      onUnitChanged: (_) {},
      onShift: shifts.add,
      onToday: () {},
    )));

    await tester.tap(find.byTooltip('이전'));
    await tester.tap(find.byTooltip('다음'));
    await tester.pumpAndSettle();

    expect(shifts, [-1, 1]);
  });

  testWidgets('360px 폭에서 오버플로가 나지 않는다', (tester) async {
    // DateRangeFilterBar가 가로 스크롤로 풀었던 것과 같은 제약이다.
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(PeriodScopeBar(
      scope: PeriodScope(unit: PeriodUnit.year, anchor: DateTime(2026, 12, 16)),
      onUnitChanged: (_) {},
      onShift: (_) {},
      onToday: () {},
    )));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
