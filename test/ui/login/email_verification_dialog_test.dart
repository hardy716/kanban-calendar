// 인증 대기 다이얼로그가 **다이얼로그 안에서** 답하는지를 본다.
//
// 걱정의 출처: 이 답은 한동안 SnackBar였다. 보이기는 했다 — 라이브 웹에서
// 직접 눌러 확인했다 — 다만 창 맨 아래 가장자리에 떠서, 데스크톱 창에서는
// 누른 버튼과 400픽셀 넘게 벌어졌고 모달 배리어 아래에 그려져 흐려졌다.
// 고친 뒤에도 SnackBar로 되돌아가면 `find.text`만으로는 통과해버리므로,
// 여기서는 문구가 `AlertDialog`의 **자손**인지까지 본다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/login/view_models/login_viewmodel.dart';
import 'package:kanban_board/ui/login/widgets/login_form.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;

const _email = 'pending@example.com';
const _password = 'pw-123456';

/// 미인증 계정 하나를 심은 대역.
FakeAuthRepository _pendingAccount() => FakeAuthRepository()
  ..seedAccount(email: _email, password: _password, verified: false);

/// 로그인 폼을 세우고 미인증 계정으로 로그인해 다이얼로그를 띄운다.
Future<LoginViewModel> _openVerificationDialog(
  WidgetTester tester,
  FakeAuthRepository auth,
) async {
  final viewModel = LoginViewModel(authRepository: auth);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(body: LoginForm(viewModel: viewModel)),
    ),
  );

  await tester.enterText(find.byType(TextFormField).first, _email);
  await tester.enterText(find.byType(TextFormField).last, _password);
  await tester.pumpAndSettle();

  await tester.tap(find.widgetWithText(FilledButton, 'Login'));
  await tester.pumpAndSettle();

  expect(
    find.byType(AlertDialog),
    findsOneWidget,
    reason: '미인증 로그인이 인증 대기 다이얼로그를 띄우지 않았다 — '
        '이 테스트의 전제가 깨졌다',
  );

  return viewModel;
}

/// [text]가 다이얼로그 **안에** 있는지. SnackBar로 되돌아가면 여기서 걸린다.
Finder _inDialog(String text) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );

void main() {
  const notYet = 'Email not verified yet. Please check your inbox.';
  const resent = 'Verification email sent!';

  testWidgets('아직 인증되지 않았으면 다이얼로그 안에서 그렇게 말한다',
      (tester) async {
    final auth = _pendingAccount();
    await _openVerificationDialog(tester, auth);

    // 누르기 전에는 아무 말도 하지 않는다 — 그래야 아래 기대가 이번 탭의
    // 결과라는 것이 보장된다.
    expect(find.text(notYet), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, "I've Verified"));
    await tester.pumpAndSettle();

    expect(_inDialog(notYet), findsOneWidget);
    // 넘어가지 않는다. 미인증 사용자는 여기 남아야 한다.
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('서버에서 인증을 마쳤으면 문구 없이 다이얼로그가 닫힌다',
      (tester) async {
    final auth = _pendingAccount();
    await _openVerificationDialog(tester, auth);

    // 사용자가 메일함에서 링크를 눌렀다.
    auth.verifyEmailOnServer(_email);

    await tester.tap(find.widgetWithText(FilledButton, "I've Verified"));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(notYet), findsNothing);
  });

  testWidgets('재전송 성공도 다이얼로그 안에서 말한다', (tester) async {
    final auth = _pendingAccount();
    await _openVerificationDialog(tester, auth);

    await tester.tap(find.widgetWithText(TextButton, 'Resend Email'));
    await tester.pumpAndSettle();

    expect(_inDialog(resent), findsOneWidget);
  });

  testWidgets('실패는 오류 문구로 다이얼로그 안에서 말한다', (tester) async {
    final auth = _pendingAccount();
    await _openVerificationDialog(tester, auth);

    // 다음 호출 하나만 실패한다. 네트워크 장애 경로다.
    auth.nextFailure = Exception('network down');

    await tester.tap(find.widgetWithText(FilledButton, "I've Verified"));
    await tester.pumpAndSettle();

    // 분류되지 않은 예외의 일반 문구(`errorMessage`의 `Unexpected`).
    expect(_inDialog('Something went wrong.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('새 시도는 앞선 문구를 지운다', (tester) async {
    // 재전송이 성공한 뒤 "확인했다"가 실패하면 성공 배너가 남아 있으면 안
    // 된다 — 사용자는 방금 한 동작의 답을 보고 있다고 믿는다.
    final auth = _pendingAccount();
    await _openVerificationDialog(tester, auth);

    await tester.tap(find.widgetWithText(TextButton, 'Resend Email'));
    await tester.pumpAndSettle();
    expect(_inDialog(resent), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, "I've Verified"));
    await tester.pumpAndSettle();

    expect(find.text(resent), findsNothing);
    expect(_inDialog(notYet), findsOneWidget);
  });
}
