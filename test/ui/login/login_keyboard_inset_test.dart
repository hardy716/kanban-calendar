// 소프트 키보드가 올라온 로그인 화면이 **잘리지 않는지** 본다.
//
// iOS QA에서 나온 결함이다. 이메일 칸을 탭하면 `BOTTOM OVERFLOWED BY
// 91 PIXELS`가 뜨고, 로그인 버튼이 글자 중간에서 잘리고, 그 아래
// "계정이 없으신가요? 만들기"가 통째로 사라졌다. 처음 온 사용자가 이메일
// 칸을 건드리는 순간 가입 경로가 없어진다.
//
// **기존 테스트가 못 잡은 이유가 둘이다.** 하나, `test/ui/login/`의 어떤
// 파일도 화면 크기를 세우지 않아 전부 기본 800x600에서 돈다. 둘, 키보드
// 인셋(`viewInsets`)을 세우는 테스트가 저장소 전체에 하나도 없었다.
// 넘침 배너는 디버그에서만 그려지므로 릴리스에서는 아무 신호도 없다.
//
// 플랫폼으로 가르지 않는다. 웹에는 소프트 키보드가 없어 `viewInsets.bottom`이
// 0이고, 그 값이 0이면 아래 수정은 아무 일도 하지 않는다 — 마지막 그룹이
// 그 '아무 일도 없음'을 고정한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kanban_board/ui/login/view_models/login_viewmodel.dart';
import 'package:kanban_board/ui/login/widgets/login_screen.dart';
import 'package:kanban_board/ui/settings/view_models/locale_viewmodel.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;

/// iPhone 16 Pro 세로. 인셋 값은 iOS 26 시뮬레이터 실측이다.
const _phone = Size(393, 852);
const _keyboardHeight = 336.0;

void main() {
  /// [keyboard]만큼 아래가 키보드에 먹힌 폰 화면을 세운다.
  ///
  /// `Scaffold`는 기본값 `resizeToAvoidBottomInset: true`라 이 값만큼 body를
  /// **줄인다**. 결함은 줄어든 뷰포트에 내용이 대응하지 못한 것이다.
  Future<void> pumpLogin(
    WidgetTester tester, {
    Size size = _phone,
    double keyboard = 0,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);

    final viewModel = LoginViewModel(authRepository: FakeAuthRepository());
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<LocaleViewModel>.value(
        value: localeViewModelForTest(),
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: testLocale,
          home: LoginScreen(viewModel: viewModel),
        ),
      ),
    );
    await tester.pump();
  }

  /// 폼을 감싼 바깥 스크롤 뷰의 위치. `TextField`도 제 안에 [Scrollable]을
  /// 갖고 있으므로 타입만으로 집으면 엉뚱한 것을 잰다.
  ScrollPosition outerScrollPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        ).first,
      )
      .position;

  /// 지금 보이는 뷰포트. 키보드가 먹은 만큼은 빠진다.
  Rect visibleArea(WidgetTester tester, {required double keyboard}) {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    return Rect.fromLTWH(0, 0, size.width, size.height - keyboard);
  }

  group('키보드가 올라와도 내용이 잘리지 않는다', () {
    testWidgets('넘침 예외가 나지 않는다', (tester) async {
      await pumpLogin(tester, keyboard: _keyboardHeight);

      expect(tester.takeException(), isNull,
          reason: '키보드가 뷰포트를 줄였을 때 내용이 넘쳤다');
    });

    testWidgets('가입 전환 링크에 닿을 수 있다', (tester) async {
      // 결함의 핵심이다. 로그인 버튼은 반쯤이라도 보였지만 이 링크는
      // 통째로 사라졌고, 스크롤할 방법이 없어 가입 경로가 막혔다.
      await pumpLogin(tester, keyboard: _keyboardHeight);

      final signUpLink = find.text("Don't have an account? Create one");
      expect(signUpLink, findsOneWidget);

      await tester.ensureVisible(signUpLink);
      await tester.pump();

      expect(
        visibleArea(tester, keyboard: _keyboardHeight)
            .contains(tester.getCenter(signUpLink)),
        isTrue,
        reason: '스크롤해도 가입 링크가 보이는 영역 안으로 들어오지 않는다',
      );
    });

    testWidgets('로그인 버튼 전체가 보이는 영역 안에 들어온다', (tester) async {
      await pumpLogin(tester, keyboard: _keyboardHeight);

      final loginButton = find.widgetWithText(FilledButton, 'Login');
      await tester.ensureVisible(loginButton);
      await tester.pump();

      final visible = visibleArea(tester, keyboard: _keyboardHeight);
      final button = tester.getRect(loginButton);

      expect(visible.contains(button.topLeft), isTrue);
      expect(visible.contains(button.bottomRight), isTrue,
          reason: '버튼 아래쪽이 키보드에 잘린다');
    });

    testWidgets('언어 전환 버튼은 스크롤을 따라가지 않고 제자리에 있다',
        (tester) async {
      // 스크롤 영역 **안에** 넣으면 폼을 올렸을 때 같이 올라가 사라진다.
      // 앱에서 처음 만나는 화면의 유일한 언어 전환 수단이다.
      await pumpLogin(tester, keyboard: _keyboardHeight);

      final toggle = find.text('한');
      final before = tester.getRect(toggle);

      await tester.ensureVisible(find.text("Don't have an account? Create one"));
      await tester.pump();

      expect(tester.getRect(toggle), before,
          reason: '언어 전환 버튼이 폼과 함께 스크롤됐다');
    });
  });

  group('키보드가 없으면 아무것도 달라지지 않는다 (웹·데스크톱 조건)', () {
    testWidgets('폼이 세로 가운데에 남는다', (tester) async {
      // `Center`를 스크롤 뷰로 그냥 감싸면 높이가 무한이 되어 센터링이
      // 사라지고 폼이 위로 붙는다 — 그게 이 수정의 진짜 회귀 위험이다.
      await pumpLogin(tester, size: const Size(1280, 900));

      final form = tester.getRect(find.byType(Form));
      final viewportCenter = 900 / 2;

      expect((form.center.dy - viewportCenter).abs(), lessThan(1.0),
          reason: '폼이 세로 중앙에서 벗어났다 — 스크롤 뷰가 센터링을 먹었다');
    });

    testWidgets('스크롤할 것이 없다', (tester) async {
      await pumpLogin(tester, size: const Size(1280, 900));

      expect(outerScrollPosition(tester).maxScrollExtent, 0.0,
          reason: '내용이 들어가는데도 스크롤이 생겼다');
    });

    testWidgets('낮은 창에서는 넘치는 대신 스크롤된다', (tester) async {
      // 데스크톱·웹에서 창을 폼보다 낮게 줄인 경우. 지금은 조용히 잘린다.
      await pumpLogin(tester, size: const Size(900, 500));

      expect(tester.takeException(), isNull);

      expect(outerScrollPosition(tester).maxScrollExtent, greaterThan(0),
          reason: '이 높이에서 내용이 넘치지 않으면 위 단정이 공짜로 통과한다');
    });
  });
}
