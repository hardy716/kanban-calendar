// i18n 배선이 **실제로** 언어를 바꾸는지, 그리고 번역에 구멍이 없는지 본다.
//
// 걱정의 출처가 둘이다.
//
// 하나, ARB 두 벌은 조용히 어긋난다. 영문 템플릿에 키를 추가하면 생성기는
// 한국어가 비어 있어도 **영문으로 폴백한 코드를 만들어** 준다 — 빌드도
// 테스트도 초록인데 한국어 화면 한 구석만 영어로 남는다. 그 구멍은 사람이
// 두 파일을 나란히 읽어야만 보인다. 여기서는 생성된 두 클래스의 getter를
// 전부 호출해 비교한다.
//
// 둘, 전환 자체가 저장만 하고 화면은 그대로일 수 있다. `MaterialApp.locale`에
// ViewModel을 잇는 줄을 빼먹으면 정확히 그렇게 된다 — ViewModel 단위
// 테스트는 통과하고 사용자는 버튼이 고장 난 것을 본다. 그래서 실제 위젯을
// 세워 글자가 바뀌는 것까지 본다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations_en.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations_ko.dart';
import 'package:kanban_board/ui/settings/view_models/locale_viewmodel.dart';
import 'package:kanban_board/ui/core/localization/timeago_locales.dart';
import 'package:kanban_board/ui/settings/widgets/locale_toggle_button.dart';

import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../helpers/localized.dart';

/// 플레이스홀더를 받는 getter는 함수라 값으로 비교할 수 없다. 대표 인자를
/// 넣어 문자열을 만든 뒤 비교한다 — 번역이 비어 있으면 결과도 같아진다.
List<String> _parameterized(AppLocalizations l) => [
      l.deleteBoardConfirm('B'),
      l.deleteBoardTaskLine(3),
      l.deleteBoardTaskLine(1),
      l.deleteBoardTaskLine(0),
      l.createdAgo('5 minutes ago'),
      l.taskCount(2),
      l.taskCount(1),
      l.tasksInView(2),
      l.tasksInView(1),
      l.unscheduledCount(4),
      l.moreCount(2),
      l.useAtLeastChars(6),
      l.dayCount(4),
      l.dayCount(1),
    ];

/// 인자가 없는 문구 전부. 생성된 클래스의 `String get`을 손으로 적는다 —
/// 리플렉션이 없는 환경이라 다른 길이 없고, 적는 행위 자체가 "이 키를
/// 번역했는가"를 한 번 더 묻게 한다.
List<String> _plain(AppLocalizations l) => [
      l.appTitle, l.cancel, l.save, l.create, l.delete, l.edit, l.add,
      l.change, l.clear, l.retry, l.undo, l.today, l.notSet, l.noTasks,
      l.myBoards, l.calendar, l.boards, l.newBoard, l.boardName,
      l.enterBoardName, l.editBoard, l.color, l.deleteBoard,
      l.allTasksAlsoDeleted, l.errorLoadingBoards, l.noBoardsYet,
      l.createFirstBoard, l.addTask, l.editTask, l.errorLoadingTasks,
      l.dropHere, l.dropHereToDelete, l.noTasksInRange, l.clearFilter,
      l.taskDeleted, l.dateRange, l.errorLoadingCalendar, l.viewModeDay,
      l.viewModeWeek, l.viewModeMonth, l.viewMode, l.previousDay,
      l.previousWeek, l.previousMonth, l.nextDay, l.nextWeek, l.nextMonth,
      l.showMore,
      l.taskTitle, l.enterTaskTitle, l.description, l.enterTaskDescription,
      l.status, l.board, l.startDate, l.dueDate, l.dueBeforeStart, l.more,
      l.logout, l.changePassword, l.changePasswordTitle, l.deleteAccount,
      l.deleteAccountTitle, l.deleteAccountWarning, l.enterPasswordToConfirm,
      l.password, l.pleaseEnterPasswordDot, l.incorrectPasswordDot,
      l.currentPassword, l.newPassword, l.confirmNewPassword,
      l.pleaseEnterCurrentPassword, l.passwordsDoNotMatch, l.passwordChanged,
      l.currentPasswordIncorrect, l.serverRejectedPassword,
      l.pleaseEnterNewPassword, l.includeLowercase, l.includeNumber,
      l.includeSymbol, l.email, l.enterYourEmail, l.enterYourPassword,
      l.pleaseEnterEmail, l.pleaseEnterValidEmail, l.pleaseEnterPassword,
      l.invalidEmailOrPassword, l.emailAlreadyRegistered, l.invalidEmailFormat,
      l.passwordTooWeak, l.passwordResetSent, l.resetPassword, l.login,
      l.createAccount, l.alreadyHaveAccount, l.dontHaveAccount,
      l.verifyYourEmail, l.verificationSentBody, l.clickLinkThenTap,
      l.resendEmail, l.iveVerified, l.emailNotVerifiedYet,
      l.verificationEmailSent, l.errorPermissionDenied,
      l.errorUnauthenticated, l.errorEmailNotVerified,
      l.errorNetworkUnavailable, l.errorNotFound, l.errorTooManyRequests,
      l.pageNotFound, l.pageNotFoundBody, l.goToMyBoards,
      l.errorUnexpected, l.lightMode, l.darkMode, l.settings,
      l.statusBacklog, l.statusReady, l.statusInProgress, l.statusInReview,
      l.statusDone, l.statusFix,
    ];

void main() {
  final en = AppLocalizationsEn();
  final ko = AppLocalizationsKo();

  group('번역에 구멍이 없다', () {
    test('지원 로케일은 영어와 한국어 둘이다', () {
      expect(
        AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
        {'en', 'ko'},
      );
    });

    test('빈 문구가 하나도 없다', () {
      // `deleteBoardTaskLine(0)`만 의도적으로 빈 문자열이다 — 지울 태스크가
      // 없으면 그 말을 덧붙이지 않는다.
      for (final (name, l) in [('en', en), ('ko', ko)]) {
        final blanks = [..._plain(l), ..._parameterized(l)]
            .where((s) => s.trim().isEmpty)
            .length;
        expect(blanks, 1,
            reason: '$name에 의도치 않은 빈 문구가 있다 — ARB 키 누락이다');
      }
    });

    test('한국어가 영어를 그대로 베끼지 않는다', () {
      // 누락된 번역은 생성기가 **영문으로 폴백**시킨다. 그래서 "같다"가
      // 곧 "번역되지 않았다"의 신호다.
      //
      // 같아도 되는 것만 예외로 둔다: 제품명, 그리고 "영어로 전환"처럼
      // 그 자체가 상대 언어로 적혀야 하는 문구.
      final allowedSame = {en.appTitle, en.switchToEnglish, en.switchToKorean};

      final untranslated = <String>[];
      final enPlain = _plain(en);
      final koPlain = _plain(ko);

      for (var i = 0; i < enPlain.length; i++) {
        if (enPlain[i] == koPlain[i] && !allowedSame.contains(enPlain[i])) {
          untranslated.add(enPlain[i]);
        }
      }

      expect(untranslated, isEmpty,
          reason: '한국어 번역이 영문과 같다 — ARB에서 빠진 키들이다:\n'
              '${untranslated.join('\n')}');
    });

    test('지원 로케일마다 timeago 메시지가 있다', () {
      // `timeago`는 ARB가 아니라 자기 테이블에서 문구를 꺼낸다. 언어를
      // 추가하는 사람이 `arb/`에 파일 둘을 넣고 끝내면 상대 시각만 영어로
      // 남는데, **예외가 없다** — 경고 한 줄을 콘솔에 찍고 폴백할 뿐이라
      // 릴리스에서는 아무 신호도 없다. 그 조용한 구멍을 여기서 막는다.
      final supported =
          AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();

      expect(
        timeagoMessagesByLanguageCode.keys.toSet(),
        containsAll(supported),
        reason: 'ARB에는 있는데 `timeago_locales.dart`에 없는 언어가 있다. '
            '그 언어 화면에서는 카드의 상대 시각만 영어로 남고, 예외도 '
            '빨간 테스트도 뜨지 않는다.',
      );
    });

    test('timeago 표에 지원하지 않는 언어가 섞여 있지 않다', () {
      // 반대 방향. ARB에서 언어를 빼면서 여기를 안 지우면, 표가 "지원한다"고
      // 주장하는 언어와 실제가 어긋난 채 남는다.
      final supported =
          AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();

      expect(timeagoMessagesByLanguageCode.keys.toSet(), supported);
    });

    test('plural이 영어에서 수에 따라 달라진다', () {
      // ARB의 plural을 `other` 하나로만 적으면 '1 tasks'가 나간다.
      expect(en.taskCount(1), isNot(en.taskCount(2)));
      expect(en.dayCount(1), isNot(en.dayCount(4)));
      expect(en.tasksInView(1), isNot(en.tasksInView(2)));
      expect(en.deleteBoardTaskLine(1), isNot(en.deleteBoardTaskLine(3)));
      // 0은 비어 있어야 한다 — 위 '빈 문구' 테스트가 세는 그 하나다.
      expect(en.deleteBoardTaskLine(0), isEmpty);
      expect(ko.deleteBoardTaskLine(0), isEmpty);
    });
  });

  group('전환이 화면에 닿는다', () {
    /// 버튼 하나와 문구 하나만 있는 최소 앱. 실제 화면을 세우면 Repository
    /// 배선이 끼어들어 "언어가 바뀌는가"가 흐려진다.
    Widget app(LocaleViewModel viewModel) => ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => MaterialApp(
            locale: viewModel.locale,
            supportedLocales: supportedLocalesForTest,
            localizationsDelegates: appLocalizationsDelegatesForTest,
            home: Builder(
              builder: (context) => Scaffold(
                appBar: AppBar(
                  title: Text(AppLocalizations.of(context).myBoards),
                  actions: [LocaleToggleButton(viewModel: viewModel)],
                ),
              ),
            ),
          ),
        );

    testWidgets('버튼을 누르면 화면 글자가 한국어로 바뀐다', (tester) async {
      // 저장된 선택이 없으면 기기 언어를 따른다. 테스트 바인딩의 기본은
      // en이다 — 여기서 영문으로 시작하는 이유다.
      final viewModel =
          LocaleViewModel(settingsRepository: InMemorySettingsRepository());
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(app(viewModel));
      expect(find.text('My Boards'), findsOneWidget);

      await tester.tap(find.byType(LocaleToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('내 보드'), findsOneWidget);
      expect(find.text('My Boards'), findsNothing);
    });

    testWidgets('한 번 더 누르면 영어로 돌아온다', (tester) async {
      final viewModel =
          LocaleViewModel(settingsRepository: InMemorySettingsRepository());
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(app(viewModel));
      await tester.tap(find.byType(LocaleToggleButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LocaleToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('My Boards'), findsOneWidget);
    });

    testWidgets('고른 언어가 저장소에 남는다', (tester) async {
      // 다음 실행에서도 그 언어로 떠야 한다. 저장을 빼먹으면 이 테스트만
      // 빨개지고 위의 두 개는 통과한다.
      final settings = InMemorySettingsRepository();
      final viewModel = LocaleViewModel(settingsRepository: settings);
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(app(viewModel));
      await tester.tap(find.byType(LocaleToggleButton));
      await tester.pumpAndSettle();

      expect(settings.localeCode, 'ko');
    });

    testWidgets('저장된 언어로 시작한다', (tester) async {
      final viewModel = LocaleViewModel(
          settingsRepository: InMemorySettingsRepository(localeCode: 'ko'));
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(app(viewModel));

      expect(find.text('내 보드'), findsOneWidget);
    });

    testWidgets('고른 적이 없으면 locale이 null이다 — 기기 설정을 따른다',
        (tester) async {
      // null을 'en'으로 바꿔 두면 한국어 기기가 영문으로 뜬다.
      final viewModel =
          LocaleViewModel(settingsRepository: InMemorySettingsRepository());
      addTearDown(viewModel.dispose);

      expect(viewModel.locale, isNull);
    });
  });
}
