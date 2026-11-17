// 실패 **원인**이 서로 다른 말을 받는지 본다.
//
// 이 파일은 순수 Dart 테스트였다. `errorMessage`가 문구를 직접 들고 있었기
// 때문이다 — 지금은 [AppLocalizations]에서 오므로 Localizations 안에서
// 실행해야 한다.
//
// **두 언어 모두에서 본다.** 번역을 추가할 때 가장 흔한 실수는 서로 달라야
// 하는 두 문구에 같은 번역을 넣는 것이다("권한이 없습니다"를 세션 만료에도
// 쓰는 식). 영어만 보면 그 실수가 초록으로 남고, 한국어 사용자만 할 수 있는
// 일을 찾지 못한다. 그래서 '구별된다'는 기대는 로케일마다 돌린다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/ui/error_feedback.dart';
import 'package:kanban_board/utils/app_error.dart';

import '../../helpers/localized.dart';

/// [locale]로 켜진 Localizations에서 [AppLocalizations]를 꺼내 준다.
Future<AppLocalizations> _l10n(WidgetTester tester, String locale) async {
  late AppLocalizations l10n;

  await tester.pumpWidget(MaterialApp(
    locale: Locale(locale),
    supportedLocales: supportedLocalesForTest,
    localizationsDelegates: appLocalizationsDelegatesForTest,
    home: Builder(builder: (context) {
      l10n = AppLocalizations.of(context);
      return const SizedBox();
    }),
  ));

  return l10n;
}

/// 모든 [AppError] 종류. 새 원인이 추가되면 여기 넣어야 — 넣지 않으면
/// 아래 '모두 서로 다르다'가 그것을 보지 못한다.
List<AppError> _allErrors() => [
      const PermissionDenied(),
      const Unauthenticated(),
      const EmailNotVerified(),
      const NetworkUnavailable(),
      const NotFound(),
      const TooManyRequests(),
      Unexpected(const FormatException('bad'), StackTrace.current),
    ];

void main() {
  group('errorMessage — 영어', () {
    testWidgets('원인이 특정되면 구체적으로 말한다', (tester) async {
      final l10n = await _l10n(tester, 'en');
      expect(errorMessage(const PermissionDenied(), l10n),
          contains('permission'));
      expect(errorMessage(const NetworkUnavailable(), l10n),
          contains('network'));
      expect(errorMessage(const NotFound(), l10n), contains('no longer exists'));
    });

    testWidgets('세션 만료는 권한 부족과 다르게 말한다', (tester) async {
      // 둘을 같은 문구로 뭉개면 사용자가 할 수 있는 일을 못 찾는다.
      final l10n = await _l10n(tester, 'en');
      expect(errorMessage(const Unauthenticated(), l10n), contains('sign in'));
    });

    testWidgets('이메일 미인증은 "인증하라"고 말한다', (tester) async {
      final l10n = await _l10n(tester, 'en');
      expect(errorMessage(const EmailNotVerified(), l10n), contains('verify'));
    });

    testWidgets('잦은 시도는 기다리라고 말한다', (tester) async {
      final l10n = await _l10n(tester, 'en');
      expect(errorMessage(const TooManyRequests(), l10n), contains('wait'));
    });

    testWidgets('원인이 미상이면 일반 문구를 쓴다', (tester) async {
      final l10n = await _l10n(tester, 'en');
      final error = Unexpected(const FormatException('bad'), StackTrace.current);
      expect(errorMessage(error, l10n), 'Something went wrong.');
    });
  });

  group('errorMessage — 한국어', () {
    testWidgets('원인이 특정되면 구체적으로 말한다', (tester) async {
      final l10n = await _l10n(tester, 'ko');
      expect(errorMessage(const PermissionDenied(), l10n), contains('권한'));
      expect(
          errorMessage(const NetworkUnavailable(), l10n), contains('네트워크'));
      expect(errorMessage(const NotFound(), l10n),
          contains('존재하지 않'));
    });

    testWidgets('세션 만료는 다시 로그인하라고 말한다', (tester) async {
      final l10n = await _l10n(tester, 'ko');
      expect(errorMessage(const Unauthenticated(), l10n), contains('로그인'));
    });

    testWidgets('이메일 미인증은 인증하라고 말한다', (tester) async {
      final l10n = await _l10n(tester, 'ko');
      expect(errorMessage(const EmailNotVerified(), l10n), contains('인증'));
    });

    testWidgets('잦은 시도는 기다리라고 말한다', (tester) async {
      final l10n = await _l10n(tester, 'ko');
      expect(errorMessage(const TooManyRequests(), l10n),
          contains('잠시 후'));
    });
  });

  group('원인마다 서로 다른 말을 받는다', () {
    // 두 언어 모두에서 본다 — 머리말 참고. 한쪽 ARB에서만 두 키에 같은
    // 번역을 넣는 실수가 이 기대에 걸린다.
    for (final locale in ['en', 'ko']) {
      testWidgets(locale, (tester) async {
        final l10n = await _l10n(tester, locale);
        final messages =
            _allErrors().map((error) => errorMessage(error, l10n)).toList();

        expect(
          messages.toSet(),
          hasLength(messages.length),
          reason: '$locale에서 두 원인이 같은 문구를 받는다 — 사용자가 '
              '무엇을 할 수 있는지 구별되지 않는다: $messages',
        );
        expect(messages.every((m) => m.isNotEmpty), isTrue,
            reason: '$locale에 비어 있는 문구가 있다 — ARB 키 누락이다');
      });
    }
  });

  group('일반 문구에 원본 예외가 새어 나가지 않는다', () {
    for (final locale in ['en', 'ko']) {
      testWidgets(locale, (tester) async {
        // 사용자에게 내부 오류 문자열을 보이지 않는다. 원본은 로그로만 간다.
        final l10n = await _l10n(tester, locale);
        final error = Unexpected(
            const FormatException('FIRESTORE INTERNAL'), StackTrace.current);
        expect(errorMessage(error, l10n), isNot(contains('FIRESTORE')));
      });
    }
  });
}
