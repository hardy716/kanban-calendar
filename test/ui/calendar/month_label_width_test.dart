// 2026-10-23 hardys 결정: 달력 AppBar의 월/연 라벨("September 2026" 등)은
// 줄이지 않고, 지원 최소 폭을 320에서 360으로 올린다. 이 테스트는 그 결정을
// 기계로 못 박는다 — 2020~2060년 x 12개월, 총 492개 라벨이 실제
// Pretendard-SemiBold 폰트로 측정했을 때 360px 슬롯(W-192)에 전부 들어가는지
// 확인한다.
//
// 320에서는 6개 라벨이 실제로 넘친다(calendar_page_test.dart의 320px 칸은
// 말줄임으로 안전하게 degrade하는지만 본다 — 그쪽은 지우지 않았고 의미도
// 바꾸지 않았다). 이 파일이 "360에서는 전부 들어간다"는 새 보증을 진다.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/ui/date_labels.dart';

void main() {
  // AppBar title 슬롯 = NavigationToolbar가 title에 내주는 가로 폭.
  // 192 = leading(56) + CalendarModeMenu(48) + AppSettingsMenu(48) +
  // trailing SizedBox(8) + NavigationToolbar 기본 middleSpacing(2*16) —
  // test/app/calendar_navigation_test.dart:146-152에서 같은 상수를 고정해
  // 두었다. 360.0을 미리 계산해서 168로 적지 않고 식으로 남긴다 — 어느 쪽
  // 숫자가 바뀌어도 이 파일을 읽는 사람이 유도 과정을 다시 밟을 수 있게.
  const supportedMinWidth = 360.0;
  const titleSlotOverhead = 192.0;
  const maxLabelWidth = supportedMinWidth - titleSlotOverhead;

  late TextStyle titleStyle;

  setUpAll(() async {
    // 실제 폰트를 올려야 한다 — 안 올리면 모든 측정이 Ahem 폴백(글자당
    // 20px 고정폭)으로 떨어지고, 그 폴백 폭은 360 슬롯보다 항상 커서
    // 테스트가 "반대 방향으로" 틀리게 된다(멀쩡한 코드를 빨갛게 만듦).
    // FontLoader는 material.dart가 아니라 services.dart에 있다.
    final fontLoader = FontLoader('Pretendard')
      ..addFont(
        File('assets/fonts/Pretendard-SemiBold.otf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await fontLoader.load();

    titleStyle = AppTheme.lightTheme.appBarTheme.titleTextStyle!;
  });

  double measure(String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: titleStyle),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  test('비공허성: 실제 폰트가 올라가서 Ahem 폴백과 다른 값이 나온다', () {
    const label = 'October 2026';
    final real = measure(label);

    final fallbackPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: titleStyle.copyWith(fontFamily: 'NoSuchFamily'),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    final fallback = fallbackPainter.width;

    // 참고값(2026-10-23 실측): real ≈ 129.931640625, fallback = 240.0.
    expect(fallback, closeTo(240.0, 0.01));
    expect(real, isNot(closeTo(240.0, 0.01)));
    expect(real, closeTo(129.931640625, 0.01));
  });

  // **두 언어 모두** 본다. 이 보증은 한때 영문 라벨만 다뤘다 — 월 이름이
  // 영문 상수 배열이었고 다른 언어가 없었다. 이제 라벨은 로케일마다
  // 다르고(`2026년 10월`), 한쪽만 재면 다른 쪽에서 조용히 잘린다.
  //
  // `testWidgets`인 이유는 로케일별 날짜 심볼이 `GlobalMaterialLocalizations`
  // 의 delegate가 올려 주는 것이기 때문이다 — 등록 없이 `DateFormat('ko')`를
  // 부르면 던진다. 측정 자체는 여전히 `TextPainter`로 한다(위젯을 세워
  // 재면 AppBar의 다른 제약이 섞인다).
  for (final locale in ['en', 'ko']) {
    testWidgets('$locale: 360 슬롯에 2020~2060년 x 12개월 라벨이 전부 들어간다',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(locale),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const SizedBox(),
      ));

      final overflows = <String>[];

      for (var year = 2020; year <= 2060; year++) {
        for (var month = 1; month <= 12; month++) {
          final label = monthYearLabel(DateTime(year, month, 1), locale);
          final width = measure(label);
          if (width > maxLabelWidth) {
            overflows.add('$label: $width');
          }
        }
      }

      expect(
        overflows,
        isEmpty,
        reason: '$locale에서 360 슬롯($maxLabelWidth)을 넘는 라벨: $overflows',
      );
    });
  }
}
