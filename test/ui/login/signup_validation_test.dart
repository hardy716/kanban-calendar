// 정책이 **폼에서 실제로 작동하는지** 본다.
//
// `credential_policy_test.dart`는 순수 함수를 검사한다. 그 함수가 맞아도
// validator에 연결되지 않았거나, 가입에만 걸어야 할 것을 로그인에도 걸었다면
// 사용자에게 보이는 결과는 틀린다. 그 연결을 여기서 확인한다.
//
// 특히 **로그인에는 정책이 걸리지 않는다**는 것이 중요하다. 정책을 뒤에
// 바꾸면 그 전에 만들어진 비밀번호를 쓰는 사람이 폼에서 막히는데, 그
// 비밀번호는 서버에서 여전히 유효하다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/login/view_models/login_viewmodel.dart';
import 'package:kanban_board/ui/login/widgets/login_form.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;

/// 폼을 세우고, [register]면 가입 모드로 바꾼다.
Future<FakeAuthRepository> _form(
  WidgetTester tester, {
  bool register = false,
}) async {
  final auth = FakeAuthRepository();
  final viewModel = LoginViewModel(authRepository: auth);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,home: Scaffold(body: LoginForm(viewModel: viewModel))),
  );

  if (register) {
    await tester.tap(find.text("Don't have an account? Create one"));
    await tester.pumpAndSettle();
  }
  return auth;
}

Future<void> _submit(
  WidgetTester tester,
  String email,
  String password, {
  required String button,
}) async {
  await tester.enterText(find.byType(TextFormField).first, email);
  await tester.enterText(find.byType(TextFormField).last, password);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

void main() {
  group('가입 — 비밀번호 정책이 걸린다', () {
    const cases = <String, String>{
      'test12': 'Include at least one symbol (e.g. ! @ #)',
      'test!!': 'Include at least one number',
      '1234!!': 'Include at least one lowercase letter',
      'ABCD12!': 'Include at least one lowercase letter',
      'a1!': 'Use at least 6 characters',
    };

    cases.forEach((password, message) {
      testWidgets('"$password" → $message', (tester) async {
        final auth = await _form(tester, register: true);

        await _submit(tester, 'hardy@test.com', password,
            button: 'Create Account');

        expect(find.text(message), findsOneWidget);
        // 막혔으면 서버로 가지 않는다.
        expect(auth.isAuthenticated, isFalse);
      });
    });

    testWidgets('정책을 지키면 통과한다 — README가 적는 값이다', (tester) async {
      final auth = await _form(tester, register: true);

      await _submit(tester, 'hardy@test.com', 'test123!',
          button: 'Create Account');

      // 가입이 실제로 일어났다(대역은 인증 대기 상태로 만든다).
      expect(auth.needsEmailVerification, isTrue);
    });
  });

  group('로그인 — 정책이 똑같이 걸린다', () {
    testWidgets('정책을 지키면 들어간다', (tester) async {
      final auth = await _form(tester)
        ..seedAccount(email: 'hardy@test.com', password: 'test123!');

      await _submit(tester, 'hardy@test.com', 'test123!', button: 'Login');

      expect(auth.isAuthenticated, isTrue);
    });

    testWidgets('정책 이전의 약한 비밀번호는 폼에서 막힌다', (tester) async {
      // 서버에서는 여전히 유효한 비밀번호다. 그래도 막는다 — 들어오는
      // 길목에서 걸러야 약한 비밀번호가 계속 쓰이지 않는다.
      final auth = await _form(tester)
        ..seedAccount(email: 'old@user.com', password: 'abc');

      await _submit(tester, 'old@user.com', 'abc', button: 'Login');

      expect(find.text('Use at least 6 characters'), findsOneWidget);
      expect(auth.isAuthenticated, isFalse);
    });

    testWidgets('막힌 사람에게 탈출구가 보인다 — Reset Password', (tester) async {
      // 이것이 없으면 정책 이전의 비밀번호를 쓰는 사람은 갇힌다:
      // 폼이 제출을 막으므로 오류 배너가 뜨지 않고, 배너 안에만 있던
      // Reset Password는 영영 보이지 않는다.
      await _form(tester);

      await _submit(tester, 'old@user.com', 'abc', button: 'Login');

      expect(find.text('Reset Password?'), findsOneWidget);
    });

    testWidgets('이메일이 비면 서버로 가지 않고 그 자리에서 말한다',
        (tester) async {
      // 비밀번호를 잊은 사람이 받는 답이다. 고치기 전에는 빈 칸으로 눌러도
      // 서버까지 갔고, Firebase의 `invalid-email`이 매핑에 없어
      // "문제가 발생했습니다."라는 일반 문구가 돌아왔다 — 무엇을 해야
      // 하는지 알 수 없는 문구다.
      final auth = await _form(tester);

      await tester.tap(find.text('Reset Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your email'), findsOneWidget);
      expect(auth.passwordResetCalls, 0, reason: '서버로 보냈다');
    });

    testWidgets('이메일 형식이 틀리면 서버로 가지 않는다', (tester) async {
      final auth = await _form(tester);

      await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a valid email'), findsOneWidget);
      expect(auth.passwordResetCalls, 0, reason: '서버로 보냈다');
    });

    testWidgets('비밀번호 칸은 건드리지 않는다 — 모르니까 누르는 버튼이다',
        (tester) async {
      // 폼 전체를 검증하면 비밀번호 칸까지 빨개진다. 재설정은 비밀번호를
      // 모르는 사람이 누르는 버튼이라, 그 빨간 줄은 "비밀번호를 채워라"는
      // 엉뚱한 지시가 된다.
      await _form(tester);

      await tester.enterText(
          find.byType(TextFormField).first, 'user@example.com');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your password'), findsNothing);
    });

    testWidgets('올바른 이메일이면 서버로 보낸다', (tester) async {
      final auth = await _form(tester);

      await tester.enterText(
          find.byType(TextFormField).first, 'user@example.com');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Password?'));
      await tester.pumpAndSettle();

      expect(auth.passwordResetCalls, 1);
      expect(find.text('Password reset email sent.'), findsOneWidget);
    });

    testWidgets('Reset Password는 오류가 없어도 처음부터 보인다', (tester) async {
      await _form(tester);

      expect(find.text('Reset Password?'), findsOneWidget);
    });

    testWidgets('가입 모드에는 Reset Password가 없다', (tester) async {
      await _form(tester, register: true);

      expect(find.text('Reset Password?'), findsNothing);
    });

    testWidgets('빈 비밀번호는 여전히 막는다', (tester) async {
      await _form(tester);

      await _submit(tester, 'old@user.com', '', button: 'Login');

      expect(find.text('Please enter your password'), findsOneWidget);
    });
  });

  group('이메일 — 형식 검사는 양쪽 모두에 걸린다', () {
    testWidgets('로그인에서도 형식을 본다', (tester) async {
      await _form(tester);

      await _submit(tester, 'hardy@test', 'whatever', button: 'Login');

      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('옛 검사를 통과하던 "a@@b.com"을 이제 막는다', (tester) async {
      // 옛 조건은 contains('@') && contains('.')뿐이라 이것이 통과했다.
      await _form(tester, register: true);

      await _submit(tester, 'a@@b.com', 'test123!',
          button: 'Create Account');

      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('별칭 주소는 통과한다', (tester) async {
      final auth = await _form(tester, register: true);

      await _submit(tester, 'tester+qa3@gmail.com', 'test123!',
          button: 'Create Account');

      expect(find.text('Please enter a valid email'), findsNothing);
      expect(auth.needsEmailVerification, isTrue);
    });
  });
}
