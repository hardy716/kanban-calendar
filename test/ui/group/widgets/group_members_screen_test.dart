// `GroupMembersScreen` — Task 11의 역할 게이팅이 실제로 화면에 비치는가.
//
// 필수 검증 1: viewer·editor에게는 관리 화면이 읽기 전용이다(메뉴·초대
// 코드 섹션이 아예 그려지지 않는다).
// 필수 검증 2: 관리자의 **자기 행**에는 역할 변경 메뉴가 비활성이다.
// 필수 검증 3: 소유자 행에는 추방 메뉴가 비활성이다.
// 필수 검증 4: 초대 코드·만료일·남은 횟수가 모두 보이고 복사된다.
// 필수 검증 5: 코드 폐기가 화면에 즉시 반영된다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/ui/group/view_models/group_members_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/group_members_screen.dart';
import 'package:kanban_board/utils/result.dart';

import '../../../helpers/localized.dart';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late LocalDataService local;
  late GroupRepositoryMemory groupRepository;
  late InviteRepositoryMemory inviteRepository;

  setUp(() {
    local = LocalDataService(ownerId: 'unused');
    groupRepository = GroupRepositoryMemory(localDataService: local);
    inviteRepository = InviteRepositoryMemory(localDataService: local);
  });

  tearDown(() {
    groupRepository.dispose();
  });

  Future<GroupMembersViewModel> pumpScreen(
    WidgetTester tester,
    String myUid, {
    double width = 800,
    Locale locale = testLocale,
  }) async {
    final group = _ok(
      await groupRepository.create(ownerId: 'owner', name: '관리 화면 테스트'),
    );
    final viewModel = GroupMembersViewModel(
      groupRepository: groupRepository,
      inviteRepository: inviteRepository,
      group: group,
      myUid: myUid,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegatesForTest,
          supportedLocales: supportedLocalesForTest,
          locale: locale,
          home: GroupMembersScreen(viewModel: viewModel),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return viewModel;
  }

  /// [myUid]를 [role]로 가입시킨다. 소유자(admin)가 아닌 역할을 테스트
  /// 하려면 초대 코드 경로를 거쳐야 한다 — `setRole`로 직접 만들면
  /// 가입이라는 전제 자체를 건너뛰어, 이 테스트군이 보려는 "실제로
  /// 가입한 뒤의 화면"과 어긋난다.
  Future<void> joinAs(String uid, GroupRole role, String groupId) async {
    final invite = _ok(
      await inviteRepository.create(
        groupId: groupId,
        createdBy: 'owner',
        role: role,
      ),
    );
    _ok(await inviteRepository.join(code: invite.code, uid: uid));
  }

  testWidgets('필수 검증 1 — viewer는 읽기 전용이다(메뉴·초대 코드 섹션 없음)',
      (tester) async {
    final viewModel = await pumpScreen(tester, 'owner');
    await joinAs('viewer1', GroupRole.viewer, viewModel.group.id);

    // viewer1으로 다시 연다.
    final asViewer = GroupMembersViewModel(
      groupRepository: groupRepository,
      inviteRepository: inviteRepository,
      group: viewModel.group,
      myUid: 'viewer1',
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        home: GroupMembersScreen(viewModel: asViewer),
      ),
    );
    await tester.pumpAndSettle();

    // 멤버 목록은 보인다(읽기) — 이름이 둘 다 떠 있다.
    expect(find.text('owner'), findsOneWidget);
    expect(find.text('viewer1'), findsOneWidget);
    // 관리 수단은 전부 없다.
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.text('Invite codes'), findsNothing);
    expect(find.text('Invite as editor'), findsNothing);
    // `asViewer`는 손으로 dispose하지 않는다 — 테스트가 끝나며 위젯
    // 트리가 걷힐 때 `_GroupMembersScreenState.dispose()`가 이미
    // 부른다(StatefulWidget의 정상 생명주기). 여기서 또 부르면 이미
    // dispose된 ChangeNotifier를 두 번 dispose하는 것이라 단정 위반이다.
  });

  testWidgets('필수 검증 2 — 관리자 자기 행의 역할 메뉴는 비활성이다',
      (tester) async {
    await pumpScreen(tester, 'owner');

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();

    final adminItem = tester.widget<CheckedPopupMenuItem>(
      find.ancestor(
        of: find.text('Admin'),
        matching: find.byWidgetPredicate((w) => w is CheckedPopupMenuItem),
      ),
    );
    expect(adminItem.enabled, isFalse,
        reason: '관리자는 자기 역할을 바꿀 수 없다 — 메뉴 항목이 비활성이어야 한다');
  });

  testWidgets('필수 검증 3 — 소유자 행의 추방 항목은 비활성이다', (tester) async {
    final viewModel = await pumpScreen(tester, 'admin2');
    await joinAs('admin2', GroupRole.admin, viewModel.group.id);

    final asAdmin2 = GroupMembersViewModel(
      groupRepository: groupRepository,
      inviteRepository: inviteRepository,
      group: viewModel.group,
      myUid: 'admin2',
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        home: GroupMembersScreen(viewModel: asAdmin2),
      ),
    );
    await tester.pumpAndSettle();

    // owner 행의 메뉴를 연다 — ListTile 순서는 `members`가 주는 그대로다.
    final ownerTile = find.ancestor(
      of: find.text('owner'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: ownerTile, matching: find.byIcon(Icons.more_vert)),
    );
    await tester.pumpAndSettle();

    final removeItem = tester.widget<PopupMenuItem>(
      find.ancestor(
        of: find.text('Remove'),
        matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
      ),
    );
    expect(removeItem.enabled, isFalse,
        reason: '소유자는 다른 관리자도 추방할 수 없다');
    // 위 테스트와 같은 이유로 `asAdmin2`를 손으로 dispose하지 않는다.
  });

  testWidgets(
      '필수 검증 4 — 초대 코드를 만들면 코드·만료일·남은 횟수가 보이고 복사된다',
      (tester) async {
    final List<MethodCall> clipboardCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      clipboardCalls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final viewModel = await pumpScreen(tester, 'owner');

    await tester.tap(find.text('Invite as editor'));
    await tester.pumpAndSettle();

    final code = viewModel.activeInviteCode!.code;
    expect(find.text(code), findsOneWidget, reason: '코드 자체가 보여야 한다');
    expect(find.textContaining('Expires'), findsOneWidget,
        reason: '필수 검증 4 — 만료일이 보여야 한다');
    expect(find.text('1 of 1 uses left'), findsOneWidget,
        reason: '필수 검증 4 — 남은 사용 횟수가 보여야 한다');

    await tester.tap(find.byIcon(Icons.copy));
    await tester.pumpAndSettle();

    expect(
      clipboardCalls.any((c) => c.method == 'Clipboard.setData'),
      isTrue,
      reason: '복사 버튼이 실제로 클립보드에 썼어야 한다',
    );
    expect(find.text('Code copied'), findsOneWidget);
  });

  testWidgets('필수 검증 5 — 코드 폐기가 화면에 즉시 반영된다', (tester) async {
    await pumpScreen(tester, 'owner');

    await tester.tap(find.text('Invite as viewer'));
    await tester.pumpAndSettle();

    expect(find.text('Revoke'), findsOneWidget);

    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();

    expect(find.text('Revoked'), findsOneWidget);
    expect(find.text('Revoke'), findsNothing,
        reason: '폐기된 코드에는 다시 폐기할 버튼이 없어야 한다');
  });

  testWidgets('360px에서 오버플로가 없다', (tester) async {
    final viewModel = await pumpScreen(tester, 'owner', width: 360);
    await joinAs('viewer-with-a-long-name', GroupRole.viewer, viewModel.group.id);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invite as editor'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('두 로케일 모두 렌더된다 — ko', (tester) async {
    await pumpScreen(tester, 'owner', locale: const Locale('ko'));
    expect(tester.takeException(), isNull);
    expect(find.text('멤버'), findsOneWidget);
    expect(find.text('초대 코드'), findsOneWidget);
  });
}
