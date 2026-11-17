import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/ui/core/ui/date_accent.dart';

import '../../helpers/localized.dart';

/// 날짜 선택기(범위/단일)가 초록이 아니라 노란 계열 강조색을 쓰는지 실제로
/// 피커를 열어서 검증한다.
///
/// `DatePickerThemeData` 필드만으로는 부족했던 두 지점을 커버한다:
/// - 범위 선택기 캘린더 모드의 "오늘" 글자색/테두리
///   (`_DayItemState`가 `colorScheme.primary`를 직접 읽는 문제)
/// - 범위 선택기 입력 모드의 Cancel/OK 버튼 글자색
///   (`_InputDateRangePickerDialog`의 `TextButton`이 스타일 없이 만들어져
///   기본값 `colorScheme.primary`로 떨어지는 문제)
///
/// `wrapWithDateAccentTheme`가 로컬 `Theme`의 `colorScheme.primary`까지
/// 덮어써서 고친 뒤이므로, 이 테스트는 Flutter SDK 내부가 바뀌어 다시
/// `colorScheme.primary`를 직접 읽는 식으로 회귀하면 잡아낸다.
void main() {
  // 실제 시스템 시계 대신 고정된 날을 "오늘"로 취급한다 — currentDate
  // 파라미터가 그 역할을 한다. initialDate/initialDateRange를 같은 달로
  // 둬서 처음 펼쳐지는 달에 "오늘" 셀이 바로 보이게 한다.
  final currentDate = DateTime(2026, 6, 15);
  final firstDate = DateTime(2020, 1, 1);
  final lastDate = DateTime(2030, 12, 31);

  final themes = {'light': AppTheme.lightTheme, 'dark': AppTheme.darkTheme};

  Future<void> pumpAndOpen(
    WidgetTester tester,
    ThemeData theme,
    void Function(BuildContext context) openPicker,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: theme,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () => openPicker(context),
                child: const Text('open'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// 버튼의 실제 렌더링 글자색 — `ButtonStyleButton`이 이 색을 감싸는
  /// `Material.textStyle`에 적용한다
  /// (`packages/flutter/lib/src/material/button_style_button.dart:601`).
  Color? effectiveButtonTextColor(WidgetTester tester, Finder buttonFinder) {
    final material = tester.widget<Material>(
      find
          .descendant(of: buttonFinder, matching: find.byType(Material))
          .first,
    );
    return material.textStyle?.color;
  }

  for (final entry in themes.entries) {
    final themeName = entry.key;
    final theme = entry.value;
    final accent = dateAccent(theme.colorScheme);
    final appGreenPrimary = theme.colorScheme.primary;

    testWidgets('showDatePicker ($themeName): 예외 없이 열린다', (tester) async {
      await pumpAndOpen(tester, theme, (context) {
        showDatePicker(
          context: context,
          initialDate: currentDate,
          currentDate: currentDate,
          firstDate: firstDate,
          lastDate: lastDate,
          builder: (ctx, child) => wrapWithDateAccentTheme(ctx, child!),
        );
      });

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'showDateRangePicker 캘린더 모드 ($themeName): 오늘 글자색이 초록이 아니라 accent다',
      (tester) async {
        await pumpAndOpen(tester, theme, (context) {
          showDateRangePicker(
            context: context,
            initialDateRange: null,
            currentDate: currentDate,
            firstDate: firstDate,
            lastDate: lastDate,
            builder: (ctx, child) => wrapWithDateAccentTheme(ctx, child!),
          );
        });

        expect(tester.takeException(), isNull);

        final dayTextFinder = find.text('${currentDate.day}');
        expect(dayTextFinder, findsWidgets);

        var foundAccentColored = false;
        for (final element in dayTextFinder.evaluate()) {
          final textWidget = element.widget as Text;
          final color = textWidget.style?.color;
          // 회귀 방지: 오늘 셀이 앱의 초록 primary로 돌아가면 안 된다.
          expect(
            color,
            isNot(equals(appGreenPrimary)),
            reason: '오늘 날짜 글자색이 앱 전역 초록(primary)이면 안 된다',
          );
          if (color == accent) {
            foundAccentColored = true;
          }
        }
        expect(
          foundAccentColored,
          isTrue,
          reason: '오늘 날짜 글자색 중 하나는 accent색이어야 한다',
        );
      },
    );

    testWidgets(
      'showDateRangePicker 입력 모드 ($themeName): Cancel/OK 글자색이 초록이 아니라 accent다',
      (tester) async {
        await pumpAndOpen(tester, theme, (context) {
          showDateRangePicker(
            context: context,
            initialDateRange: null,
            currentDate: currentDate,
            firstDate: firstDate,
            lastDate: lastDate,
            initialEntryMode: DatePickerEntryMode.input,
            builder: (ctx, child) => wrapWithDateAccentTheme(ctx, child!),
          );
        });

        expect(tester.takeException(), isNull);

        final cancelFinder = find.widgetWithText(TextButton, 'Cancel');
        final okFinder = find.widgetWithText(TextButton, 'OK');
        expect(cancelFinder, findsOneWidget);
        expect(okFinder, findsOneWidget);

        final cancelColor = effectiveButtonTextColor(tester, cancelFinder);
        final okColor = effectiveButtonTextColor(tester, okFinder);

        expect(
          cancelColor,
          isNot(equals(appGreenPrimary)),
          reason: 'Cancel 글자색이 앱 전역 초록(primary)이면 안 된다',
        );
        expect(
          okColor,
          isNot(equals(appGreenPrimary)),
          reason: 'OK 글자색이 앱 전역 초록(primary)이면 안 된다',
        );
        expect(cancelColor, equals(accent));
        expect(okColor, equals(accent));
      },
    );
  }
}
