import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/ui/error_indicator.dart';

import '../../helpers/localized.dart';

void main() {
  group('ErrorIndicator', () {
    testWidgets('무엇이 실패했는지와 재시도 문구를 보여준다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
          home: Scaffold(
            body: ErrorIndicator(
              title: 'Failed to load tasks',
              label: 'Try again',
              onPressed: () {},
            ),
          ),
        ),
      );

      expect(find.text('Failed to load tasks'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('버튼을 누르면 재시도가 정확히 한 번 불린다', (tester) async {
      // 한 번 눌러 두 번 재시도하면 Command가 중복 실행된다.
      var calls = 0;

      await tester.pumpWidget(
        MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
          home: Scaffold(
            body: ErrorIndicator(
              title: 'Failed to load tasks',
              label: 'Try again',
              onPressed: () => calls++,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Try again'));
      await tester.pump();

      expect(calls, 1);
    });

    testWidgets('360px 하한에서 넘치지 않는다', (tester) async {
      // 360px는 이 앱이 지원하는 가장 좁은 폭이다. MaterialApp이 안에서
      // MediaQuery.fromView로 자기 MediaQuery를 다시 깔기 때문에, 바깥에
      // MediaQuery를 씌우는 것만으로는 폭이 좁아지지 않는다 — view 크기를
      // 직접 줄여야 실제로 360px에서 레이아웃된다.
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 640)),
          child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
            home: Scaffold(
              body: ErrorIndicator(
                title: 'Something went wrong while loading your board',
                label: 'Try again',
                onPressed: _noop,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}

void _noop() {}
