// 탈퇴 확인창이 **문을 제대로 걸어 잠그는지**를 본다.
//
// 되돌릴 수 없는 동작이므로 화면 쪽 관심사가 둘이다. 하나는 비밀번호 없이는
// 아무 일도 일어나지 않는 것, 다른 하나는 틀린 비밀번호를 쳤을 때 그 사실이
// **다이얼로그 안에서** 보이는 것 — SnackBar는 모달 배리어 아래에 흐리게
// 깔린다(`StatusBanner` 머리말 참고).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/ui/account/widgets/account_menu_button.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _email = 'owner@example.com';
const _password = 'pw-123456';

class _Harness {
  final auth = FakeAuthRepository();
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();

  late final DeleteAccountViewModel viewModel;

  Future<void> signIn() async {
    auth.seedAccount(email: _email, password: _password);
    await auth.signIn(email: _email, password: _password);
    viewModel = DeleteAccountViewModel(
      authRepository: auth,
      boardRepository: boards,
      taskRepository: tasks,
      historyRepository: TaskHistoryRepositoryMemory(),
    );
  }

  void dispose() {
    viewModel.dispose();
    boards.dispose();
    tasks.dispose();
  }
}

/// 메뉴 버튼을 단 화면을 세우고, 메뉴를 열어 탈퇴 항목을 누른다.
Future<_Harness> _openViaMenu(WidgetTester tester) async {
  final harness = _Harness();
  await harness.signIn();
  addTearDown(harness.dispose);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(
        appBar: AppBar(
          actions: [
            AccountMenuButton(
              viewModel: harness.viewModel,
              changePasswordViewModel:
                  ChangePasswordViewModel(authRepository: harness.auth),
              switchAccountViewModel:
                  SwitchAccountViewModel(authRepository: harness.auth),
              supportsAccountManagement: true,
            ),
          ],
        ),
      ),
    ),
  );

  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete account'));
  await tester.pumpAndSettle();

  return harness;
}

/// [text]가 다이얼로그 **안에** 있는지. SnackBar로 되돌아가면 여기서 걸린다.
Finder _inDialog(String text) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );

Future<void> _enterPassword(WidgetTester tester, String password) async {
  await tester.enterText(find.byType(TextField), password);
  await tester.pumpAndSettle();
}

Future<void> _tapDelete(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('더보기 메뉴에서 확인창이 열린다', (tester) async {
    // 메뉴를 닫는 애니메이션과 겹치면 다이얼로그가 메뉴 라우트에 묶여 함께
    // 사라진다. postFrameCallback으로 미뤄 둔 이유가 그것이다.
    await _openViaMenu(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_inDialog('Delete Account'), findsOneWidget);
  });

  testWidgets('되돌릴 수 없다는 것을 먼저 말한다', (tester) async {
    await _openViaMenu(tester);

    expect(
      find.textContaining('cannot be undone'),
      findsOneWidget,
      reason: '경고 없이 비밀번호만 묻는 창은 탈퇴를 가볍게 만든다',
    );
  });

  testWidgets('비밀번호가 비어 있으면 아무것도 지우지 않는다', (tester) async {
    final harness = await _openViaMenu(tester);

    await _tapDelete(tester);

    expect(_inDialog('Please enter your password.'), findsOneWidget);
    expect(harness.auth.reauthenticateCalls, 0);
    expect(harness.auth.deleteAccountCalls, 0);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('틀린 비밀번호는 다이얼로그 안에서 말하고 창을 닫지 않는다',
      (tester) async {
    final harness = await _openViaMenu(tester);

    await _enterPassword(tester, 'not-the-password');
    await _tapDelete(tester);

    expect(_inDialog('Incorrect password.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(harness.viewModel.outcome, isA<WrongPassword>());
    expect(harness.auth.deleteAccountCalls, 0);
    expect(harness.auth.isAuthenticated, isTrue);
  });

  testWidgets('맞는 비밀번호면 지우고 창을 닫는다', (tester) async {
    final harness = await _openViaMenu(tester);

    await _enterPassword(tester, _password);
    await _tapDelete(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(harness.viewModel.outcome, isA<AccountDeleted>());
    expect(harness.auth.deleteAccountCalls, 1);
    expect(harness.auth.isAuthenticated, isFalse);
  });

  testWidgets('실패는 오류 문구로 다이얼로그 안에서 말한다', (tester) async {
    final harness = await _openViaMenu(tester);
    harness.auth.nextFailure = Exception('network down');

    await _enterPassword(tester, _password);
    await _tapDelete(tester);

    // 분류되지 않은 예외의 일반 문구(`errorMessage`의 `Unexpected`).
    expect(_inDialog('Something went wrong.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(harness.auth.isAuthenticated, isTrue);
  });

  testWidgets('Cancel은 아무것도 지우지 않고 닫는다', (tester) async {
    final harness = await _openViaMenu(tester);

    await _enterPassword(tester, _password);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(harness.auth.reauthenticateCalls, 0);
    expect(harness.auth.isAuthenticated, isTrue);
  });

  testWidgets('비밀번호는 기본으로 가려져 있다', (tester) async {
    await _openViaMenu(tester);

    expect(tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue);

    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(find.byType(TextField)).obscureText,
        isFalse);
  });
}
