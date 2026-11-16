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
    MaterialApp(home: Scaffold(body: LoginForm(viewModel: viewModel))),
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
      '1234!!': 'Include at least one letter',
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

  group('로그인 — 정책이 걸리지 않는다', () {
    testWidgets('짧고 기호도 없는 비밀번호로도 시도된다', (tester) async {
      // 옛 비밀번호를 쓰는 사람이 폼에서 막히면 안 된다.
      final auth = await _form(tester)
        ..seedAccount(email: 'old@user.com', password: 'abc');

      await _submit(tester, 'old@user.com', 'abc', button: 'Login');

      expect(find.textContaining('Include at least'), findsNothing);
      expect(find.textContaining('Use at least'), findsNothing);
      expect(auth.isAuthenticated, isTrue);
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
