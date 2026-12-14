// AppBar의 그룹 동작 메뉴 — "그룹 만들기"와 "코드로 참여".
//
// 두 항목은 원래 `GroupDropdown`의 아래쪽에 있었고 그 테스트도 거기 있었다.
// 드롭다운이 목록만 담도록 바뀌면서 이쪽으로 옮겨왔다 — Task 9 필수 검증 1
// ("그룹이 하나도 없어도 할 수 있는 일이 보인다 = 고장처럼 보이지 않는다")의
// 담당자도 함께 옮겨왔으므로, 그 요구를 여기서 지킨다.
//
// 두 다이얼로그 자체의 계약(이름 길이 제한, 코드 오류 문구 등)은
// `create_group_dialog_test.dart`·`join_group_dialog_test.dart`가 본다 —
// 여기서는 "메뉴가 그 다이얼로그를 여는가"만 본다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/group_actions_menu.dart';

import '../../../helpers/localized.dart';
import '../../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _uid = 'u1';

void main() {
  late GroupRepositoryMemory groupRepository;
  late GroupViewModel groupViewModel;
  late JoinGroupUseCase joinGroupUseCase;

  setUp(() {
    groupRepository = GroupRepositoryMemory();
    groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _uid),
    );
    joinGroupUseCase =
        JoinGroupUseCase(inviteRepository: InviteRepositoryMemory());
  });

  tearDown(() {
    groupViewModel.dispose();
    groupRepository.dispose();
  });

  /// AppBar 하나에 이 메뉴만 얹는다 — `BoardListScreen` 전체를 세우려면
  /// 계정·테마 provider가 줄줄이 필요한데 이 위젯은 그것들과 무관하다
  /// (`group_dropdown_test.dart`의 `_wrap`과 같은 자리).
  Widget wrap({Locale locale = testLocale}) => MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: locale,
        home: Scaffold(
          appBar: AppBar(
            actions: [
              GroupActionsMenu(
                groupViewModel: groupViewModel,
                groupRepository: groupRepository,
                joinGroupUseCase: joinGroupUseCase,
                uid: _uid,
              ),
            ],
          ),
        ),
      );

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.group_add_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('Task 9 필수 검증 1 — 그룹이 하나도 없어도 두 동작이 모두 보인다',
      (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    // 비공허성 — 정말로 그룹이 없는 상태에서 보는 것이다.
    expect(groupViewModel.myGroups, isEmpty);

    await openMenu(tester);

    expect(find.text('Create group'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
  });

  testWidgets('그룹 만들기를 고르면 CreateGroupDialog가 뜬다', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await openMenu(tester);

    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();

    // 이름 입력 창이 떴다 — `showCreateGroupDialog`가 실제로 열렸다는
    // 증거다. 선택은 아직 바뀌지 않는다(그냥 열었을 뿐, 아무것도 안
    // 만들었다).
    expect(find.widgetWithText(AlertDialog, 'Create group'), findsOneWidget);
    expect(groupViewModel.selectedGroupId, isNull);
  });

  testWidgets('코드로 참여를 고르면 JoinGroupDialog가 뜬다', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await openMenu(tester);

    await tester.tap(find.text('Join with code'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AlertDialog, 'Join with code'), findsOneWidget);
    expect(groupViewModel.selectedGroupId, isNull);
  });

  testWidgets('두 로케일 모두 렌더된다 — ko', (tester) async {
    await tester.pumpWidget(wrap(locale: const Locale('ko')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await openMenu(tester);

    expect(find.text('그룹 만들기'), findsOneWidget);
    expect(find.text('코드로 참여'), findsOneWidget);
  });
}
