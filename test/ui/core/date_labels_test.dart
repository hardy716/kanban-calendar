// 로케일에 따라 달라지는 날짜 표기를 **두 언어 모두에서** 본다.
//
// 이 테스트들은 `test/utils/dates_test.dart`에 있었다. 거기서는 영문 문구만
// 확인했고 — 당시에는 그것이 유일한 언어였다 — `utils/dates.dart`가 월·요일
// 이름 상수 배열을 손으로 들고 있었기 때문이다. 지금 그 일은 `intl`의
// `DateFormat`이 하고, 문구는 `ui/core/ui/date_labels.dart`에 산다.
//
// **한국어 기대값이 이 파일의 존재 이유다.** 영어만 보면 `DateFormat`에
// 로케일을 넘기지 않아도(즉 `Intl.defaultLocale`에 기대도) 초록이 된다 —
// 그때 한국어 사용자만 영문 달력을 본다. 각 기대를 두 언어로 적는다.
//
// 로케일 데이터는 `GlobalMaterialLocalizations.delegate`가 등록한다. 그래서
// 순수 Dart 테스트가 아니라 위젯 테스트다 — 등록 없이 `DateFormat.E('ko')`를
// 부르면 던진다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/ui/date_labels.dart';

import '../../helpers/localized.dart';

/// [body]를 [locale]로 켜진 Localizations 안에서 한 번 실행하고 결과를 준다.
///
/// 문구를 화면에 그리지 않고 **값으로** 받아 비교한다. `find.text`로 보면
/// 같은 문구가 어디서 왔는지(포맷 함수인지 하드코딩인지) 구별되지 않는다.
Future<T> _inLocale<T>(
  WidgetTester tester,
  String locale,
  T Function(BuildContext context, AppLocalizations l10n) body,
) async {
  late T result;

  await tester.pumpWidget(MaterialApp(
    locale: Locale(locale),
    supportedLocales: supportedLocalesForTest,
    localizationsDelegates: appLocalizationsDelegatesForTest,
    home: Builder(builder: (context) {
      result = body(context, AppLocalizations.of(context));
      return const SizedBox();
    }),
  ));

  return result;
}

/// 지금 그려지는 로케일을 그대로 넘긴다 — 화면이 하는 것과 같은 방식이다.
String _tag(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();

void main() {
  group('monthYearLabel', () {
    testWidgets('영어: 월 이름과 연도', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => monthYearLabel(DateTime(2026, 10, 9), _tag(c))),
        'October 2026',
      );
    });

    testWidgets('한국어: 연도가 앞에 온다', (tester) async {
      // 어순이 영어와 다르다. 조각을 손으로 이어 붙이면 여기서 깨진다.
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => monthYearLabel(DateTime(2026, 10, 9), _tag(c))),
        '2026년 10월',
      );
    });

    testWidgets('연 경계 근처 (1월)', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => monthYearLabel(DateTime(2027, 1, 3), _tag(c))),
        'January 2027',
      );
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => monthYearLabel(DateTime(2027, 1, 3), _tag(c))),
        '2027년 1월',
      );
    });
  });

  group('weekdayAbbrev', () {
    testWidgets('영어: DateTime.weekday 7개 값 전체', (tester) async {
      final labels = await _inLocale(
        tester,
        'en',
        (c, _) => [
          for (final day in const [
            DateTime.sunday,
            DateTime.monday,
            DateTime.tuesday,
            DateTime.wednesday,
            DateTime.thursday,
            DateTime.friday,
            DateTime.saturday,
          ])
            weekdayAbbrev(day, _tag(c)),
        ],
      );

      expect(labels, ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']);
    });

    testWidgets('한국어: 7개 값 전체', (tester) async {
      final labels = await _inLocale(
        tester,
        'ko',
        (c, _) => [
          for (final day in const [
            DateTime.sunday,
            DateTime.monday,
            DateTime.tuesday,
            DateTime.wednesday,
            DateTime.thursday,
            DateTime.friday,
            DateTime.saturday,
          ])
            weekdayAbbrev(day, _tag(c)),
        ],
      );

      expect(labels, ['일', '월', '화', '수', '목', '금', '토']);
    });

    testWidgets('0..6(일요일=0) 인덱스도 같은 자리에 떨어진다', (tester) async {
      // 월 그리드의 요일 머리글이 `DateTime` 없이 i=0..6을 그대로 넘긴다.
      // `% 7`이 두 관례를 같은 자리로 보내는 것이 계약이다 — 7 % 7 == 0.
      final byIndex = await _inLocale(tester, 'en',
          (c, _) => [for (var i = 0; i < 7; i++) weekdayAbbrev(i, _tag(c))]);

      expect(byIndex, ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']);
    });
  });

  group('fullDateLabel', () {
    testWidgets('영어: 요일, 월 일, 연', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => fullDateLabel(DateTime(2026, 10, 23), _tag(c))),
        'Friday, October 23, 2026',
      );
    });

    testWidgets('한국어: 연월일 뒤에 요일이 온다', (tester) async {
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => fullDateLabel(DateTime(2026, 10, 23), _tag(c))),
        '2026년 10월 23일 금요일',
      );
    });

    testWidgets('미국 봄철 일광절약시각 시작일(2026-03-08, 일요일)',
        (tester) async {
      // weekday 인덱싱이 깨지면 DST 경계일에서만 드러나는 종류의 버그다.
      // 요일 이름 룩업 자체는 DST와 무관하지만 경계일을 박아 둔다.
      expect(
        await _inLocale(tester, 'en',
            (c, _) => fullDateLabel(DateTime(2026, 3, 8), _tag(c))),
        'Sunday, March 8, 2026',
      );
    });

    testWidgets('미국 가을철 일광절약시각 종료일(2026-11-01, 일요일)',
        (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => fullDateLabel(DateTime(2026, 11, 1), _tag(c))),
        'Sunday, November 1, 2026',
      );
    });

    testWidgets('시각 성분이 있어도 날짜 필드만 본다', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => fullDateLabel(DateTime(2026, 10, 23, 15, 30), _tag(c))),
        'Friday, October 23, 2026',
      );
    });
  });

  group('numericDateLabel', () {
    testWidgets('영어: 월/일/연', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, _) => numericDateLabel(DateTime(2026, 11, 19), _tag(c))),
        '11/19/2026',
      );
    });

    testWidgets('한국어: 연. 월. 일.', (tester) async {
      // 이 자리는 한때 `2026-11-19`를 손으로 이어 붙였다. 숫자뿐이라 번역
      // 테스트에는 걸리지 않았고, 앱 안에서 혼자 로케일을 무시했다.
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => numericDateLabel(DateTime(2026, 11, 19), _tag(c))),
        '2026. 11. 19.',
      );
    });

    testWidgets('한 자리 월·일에 0을 덧대지 않는다', (tester) async {
      // 옛 표기는 `padLeft(2, '0')`으로 `2026-03-07`을 냈다. 로케일 포맷은
      // 그 자리를 각 언어의 관습에 맡긴다.
      expect(
        await _inLocale(tester, 'en',
            (c, _) => numericDateLabel(DateTime(2026, 3, 7), _tag(c))),
        '3/7/2026',
      );
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => numericDateLabel(DateTime(2026, 3, 7), _tag(c))),
        '2026. 3. 7.',
      );
    });

    testWidgets('연도를 버리지 않는다 — shortDate와 갈리는 지점', (tester) async {
      // 카드 배지의 `shortDate`는 `3/7`이라 내년 마감이 올해처럼 보인다.
      // 값을 확인하는 칸에서는 그러면 안 된다.
      final label = await _inLocale(tester, 'en',
          (c, _) => numericDateLabel(DateTime(2027, 3, 7), _tag(c)));

      expect(label, contains('2027'));
    });

    testWidgets('시각 성분이 있어도 날짜 필드만 본다', (tester) async {
      expect(
        await _inLocale(tester, 'ko',
            (c, _) => numericDateLabel(DateTime(2026, 11, 19, 23, 59), _tag(c))),
        '2026. 11. 19.',
      );
    });
  });

  group('dateRangeLabel', () {
    testWidgets('영어: 범위와 일수를 함께 보여준다', (tester) async {
      expect(
        await _inLocale(
            tester,
            'en',
            (c, l10n) => dateRangeLabel(
                DateTime(2026, 10, 12), DateTime(2026, 10, 15), l10n)),
        '10/12 - 10/15 (4 days)',
      );
    });

    testWidgets('한국어: 같은 범위를 한국어 일수로', (tester) async {
      expect(
        await _inLocale(
            tester,
            'ko',
            (c, l10n) => dateRangeLabel(
                DateTime(2026, 10, 12), DateTime(2026, 10, 15), l10n)),
        '10/12 - 10/15 (4일)',
      );
    });

    testWidgets('하루짜리 범위는 영어에서 단수를 쓴다', (tester) async {
      // 'days'가 박혀 있으면 여기서 걸린다. 한국어는 수에 따라 변하지
      // 않으므로 이 구분이 ARB의 plural로만 표현된다.
      expect(
        await _inLocale(
            tester,
            'en',
            (c, l10n) => dateRangeLabel(
                DateTime(2026, 10, 12), DateTime(2026, 10, 12), l10n)),
        '10/12 - 10/12 (1 day)',
      );
      expect(
        await _inLocale(
            tester,
            'ko',
            (c, l10n) => dateRangeLabel(
                DateTime(2026, 10, 12), DateTime(2026, 10, 12), l10n)),
        '10/12 - 10/12 (1일)',
      );
    });

    testWidgets('마감만 지정된 범위는 여는 표기를 쓴다', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, l10n) => dateRangeLabel(null, DateTime(2026, 10, 15), l10n)),
        '~ 10/15',
      );
    });

    testWidgets('시작만 지정된 범위는 닫는 표기를 쓴다', (tester) async {
      expect(
        await _inLocale(tester, 'en',
            (c, l10n) => dateRangeLabel(DateTime(2026, 10, 12), null, l10n)),
        '10/12 ~',
      );
    });

    testWidgets('양쪽 모두 없으면 빈 문자열이다', (tester) async {
      expect(
        await _inLocale(tester, 'en', (c, l10n) => dateRangeLabel(null, null, l10n)),
        '',
      );
    });
  });
}
