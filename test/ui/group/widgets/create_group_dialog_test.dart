// `showCreateGroupDialog` — Task 10 필수 검증 3(이름 길이)과, 성공하면
// 만든 그룹을 즉시 선택하는 계약을 본다. 360px·두 로케일도 여기서 본다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/create_group_dialog.dart';

import '../../../helpers/localized.dart';
import '../../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _uid = 'u1';

void main() {
  late GroupRepository groupRepository;
  late GroupViewModel groupViewModel;

  setUp(() {
    groupRepository = GroupRepositoryMemory();
    groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _uid),
    );
  });

  tearDown(() {
    groupViewModel.dispose();
  });

  Future<void> pumpOpener(
    WidgetTester tester, {
    double width = 800,
    Locale locale = testLocale,
  }) async {
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: Size(width, 640)),
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: locale,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showCreateGroupDialog(
                  context,
                  groupRepository: groupRepository,
                  groupViewModel: groupViewModel,
                  ownerId: _uid,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('빈 이름은 막는다 — 제출해도 다이얼로그가 닫히지 않는다',
      (tester) async {
    await pumpOpener(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AlertDialog, 'Create group'), findsOneWidget);
    expect(groupViewModel.selectedGroupId, isNull);
  });

  testWidgets('50자를 넘는 이름은 입력 단계에서 막힌다 — maxLength', (tester) async {
    await pumpOpener(tester);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.maxLength, 50, reason: '필수 검증 3 — 50자를 넘으면 막아야 한다');
  });

  testWidgets('이름을 채우고 만들면 그 그룹이 즉시 선택된다', (tester) async {
    await pumpOpener(tester);

    await tester.enterText(find.byType(TextField), '새 그룹');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // 다이얼로그가 닫혔다.
    expect(find.byType(AlertDialog), findsNothing);
    expect(groupViewModel.selectedGroupId, isNotNull);

    final created = groupViewModel.myGroups.single;
    expect(created.name, '새 그룹');
    expect(groupViewModel.selectedGroupId, created.id);
  });

  testWidgets('360px에서 오버플로가 없다', (tester) async {
    await pumpOpener(tester, width: 360);

    expect(tester.takeException(), isNull);
  });

  testWidgets('두 로케일 모두 렌더된다 — ko', (tester) async {
    await pumpOpener(tester, locale: const Locale('ko'));

    expect(tester.takeException(), isNull);
    expect(find.text('그룹 만들기'), findsWidgets);
  });
}
