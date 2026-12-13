// 비밀번호 변경의 계약.
//
// 가장 중요한 성질: **현재 비밀번호에는 정책을 걸지 않는다.** 그것은 이미
// 존재하는 값이고 정책은 그 뒤에 생겼을 수 있다. 걸면 서버에서는 멀쩡한
// 비밀번호를 쓰는 사람이 바꾸지도 못하고 갇힌다 — 정책을 도입한 바로 그
// 사람들이 먼저 막힌다. 그 사람들이야말로 바꿔야 할 사람들이다.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/delete_group_with_content_use_case.dart';
import 'package:kanban_board/ui/core/themes/fonts.gen.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/ui/account/widgets/account_menu_button.dart';
import 'package:kanban_board/ui/account/view_models/change_password_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/switch_account_viewmodel.dart';
import 'package:kanban_board/ui/account/view_models/delete_account_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;
import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _email = 'hardy@test.com';

class _Harness {
  final auth = FakeAuthRepository();
  final boards = InMemoryBoardRepository();
  final tasks = InMemoryTaskRepository();
  late final ChangePasswordViewModel viewModel;

  Future<void> signIn({required String password}) async {
    auth.seedAccount(email: _email, password: password);
    await auth.signIn(email: _email, password: password);
    viewModel = ChangePasswordViewModel(authRepository: auth);
  }

  void dispose() {
    viewModel.dispose();
    boards.dispose();
    tasks.dispose();
  }
}

Future<_Harness> _openDialog(
  WidgetTester tester, {
  String password = 'old123!',
}) async {
  final harness = _Harness();
  await harness.signIn(password: password);
  addTearDown(harness.dispose);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      // **테마를 반드시 준다.** 없으면 기본 Material 테마(Roboto)로 그려지고,
      // 테스트 폰트 폴백 때문에 글자 폭이 실제보다 훨씬 넓게 재어진다.
      // 그러면 제목만으로도 다이얼로그가 충분히 넓어져서, 폭 회귀가
      // 영영 보이지 않는다.
      theme: AppTheme.lightTheme,
      home: Scaffold(
        appBar: AppBar(actions: [
          AccountMenuButton(
            viewModel: DeleteAccountViewModel(
              authRepository: harness.auth,
              boardRepository: harness.boards,
              taskRepository: harness.tasks,
              historyRepository: TaskHistoryRepositoryMemory(),
              groupRepository: GroupRepositoryMemory(),
              deleteGroupWithContentUseCase: DeleteGroupWithContentUseCase(
                boardRepository: harness.boards,
                taskRepository: harness.tasks,
                historyRepository: TaskHistoryRepositoryMemory(),
                groupRepository: GroupRepositoryMemory(),
              ),
            ),
            changePasswordViewModel: harness.viewModel,
            switchAccountViewModel:
                SwitchAccountViewModel(authRepository: harness.auth),
            supportsAccountManagement: true,
          ),
        ]),
      ),
    ),
  );

  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Change password'));
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _fill(
  WidgetTester tester, {
  required String current,
  required String fresh,
  String? confirm,
}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), current);
  await tester.enterText(fields.at(1), fresh);
  await tester.enterText(fields.at(2), confirm ?? fresh);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Change'));
  await tester.pumpAndSettle();
}

Finder _inDialog(String text) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );

void main() {
  testWidgets('메뉴에서 열린다', (tester) async {
    await _openDialog(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_inDialog('Change Password'), findsOneWidget);
  });

  testWidgets('바꾸면 닫히고 저장소의 비밀번호가 실제로 바뀐다', (tester) async {
    final harness = await _openDialog(tester, password: 'old123!');

    await _fill(tester, current: 'old123!', fresh: 'new456@');

    expect(find.byType(AlertDialog), findsNothing);
    expect(harness.viewModel.outcome, isA<PasswordChanged>());
    expect(harness.auth.changePasswordCalls, 1);

    // 새 비밀번호로 로그인된다.
    await harness.auth.signOut();
    final result = await harness.auth.signIn(email: _email, password: 'new456@');
    expect((result as Ok<SignInOutcome>).value, isA<SignedIn>());
  });

  group('현재 비밀번호에는 정책을 걸지 않는다', () {
    // 정책 이전의 약한 비밀번호를 쓰는 사람이 바로 이 기능을 써야 한다.
    for (final weak in ['abc', 'pw', '123456', 'password']) {
      testWidgets('"$weak"로도 변경을 시작할 수 있다', (tester) async {
        final harness = await _openDialog(tester, password: weak);

        await _fill(tester, current: weak, fresh: 'new456@');

        expect(find.byType(AlertDialog), findsNothing);
        expect(harness.viewModel.outcome, isA<PasswordChanged>());
      });
    }
  });

  group('새 비밀번호에는 정책을 건다', () {
    const cases = <String, String>{
      'new456': 'Include at least one symbol (e.g. ! @ #)',
      'newnew@': 'Include at least one number',
      '123456@': 'Include at least one lowercase letter',
      'a1!': 'Use at least 6 characters',
    };

    cases.forEach((password, message) {
      testWidgets('"$password" → $message', (tester) async {
        final harness = await _openDialog(tester);

        await _fill(tester, current: 'old123!', fresh: password);

        expect(find.text(message), findsOneWidget);
        expect(harness.auth.changePasswordCalls, 0);
      });
    });
  });

  testWidgets('확인란이 다르면 막는다 — 오타로 계정을 잠그지 않게', (tester) async {
    final harness = await _openDialog(tester);

    await _fill(
        tester, current: 'old123!', fresh: 'new456@', confirm: 'new456#');

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(harness.auth.changePasswordCalls, 0);
  });

  testWidgets('현재 비밀번호가 틀리면 창 안에서 말하고 닫지 않는다', (tester) async {
    final harness = await _openDialog(tester, password: 'old123!');

    await _fill(tester, current: 'not-it', fresh: 'new456@');

    expect(_inDialog('Current password is incorrect.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(harness.viewModel.outcome, isA<WrongCurrentPassword>());
  });

  testWidgets('현재 비밀번호가 비면 서버로 가지 않는다', (tester) async {
    final harness = await _openDialog(tester);

    await _fill(tester, current: '', fresh: 'new456@');

    expect(find.text('Please enter your current password'), findsOneWidget);
    expect(harness.auth.changePasswordCalls, 0);
  });

  testWidgets('인프라 실패는 오류 문구로 창 안에서 말한다', (tester) async {
    final harness = await _openDialog(tester);
    harness.auth.nextFailure = Exception('network down');

    await _fill(tester, current: 'old123!', fresh: 'new456@');

    expect(_inDialog('Something went wrong.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  _widthRegression();

  testWidgets('Cancel은 아무것도 바꾸지 않는다', (tester) async {
    final harness = await _openDialog(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(harness.auth.changePasswordCalls, 0);
  });
}

// 폭 회귀. 입력 셋뿐인 본문은 고유 폭이 없어서, 폭을 정해 주지 않으면
// AlertDialog가 **제목의 고유 폭**으로 줄어들고 "Confirm new password"가
// 잘린다. 라이브 배포본에서 실제로 "Confirm new passwo…"로 잘려 있었다.
//
// **실제 폰트를 올려야 한다.** 올리지 않으면 모든 글자가 고정폭 폴백으로
// 재어져서, 제목의 고유 폭이 실제보다 넓게 나오고 다이얼로그가 저절로
// 충분히 넓어진다 — 그러면 이 테스트는 잘림을 영영 못 본다. 처음에 정확히
// 그렇게 짰다가 변이 테스트에서 들통났다(`month_label_width_test.dart`가
// 같은 이유로 같은 일을 한다).
void _widthRegression() {
  setUpAll(() async {
    final loader = FontLoader(FontFamily.pretendard);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(File('assets/fonts/Pretendard-$weight.otf')
          .readAsBytes()
          .then(ByteData.sublistView));
    }
    await loader.load();
  });

  testWidgets('넓은 화면에서 본문이 제목 폭으로 줄지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);

    await _openDialog(tester);

    // 의도한 본문 폭은 380이다. 폭을 정해 주지 않으면 제목("Change
    // Password")의 고유 폭까지만 넓어져 300도 되지 않는다.
    final field = tester.getRect(find.byType(TextFormField).at(2));
    expect(field.width, greaterThan(360));
  });

  testWidgets('좁은 화면에서는 넘치지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await _openDialog(tester);

    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byType(TextFormField).at(2)).width,
        lessThanOrEqualTo(360));
  });
}
