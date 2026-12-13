// 보드 목록 AppBar의 그룹 드롭다운.
//
// Task 9 필수 검증 1·2·3을 직접 본다(4는 GroupViewModel이 선택을 바꾸고
// 난 뒤 BoardListViewModel이 scope를 바꾸는 쪽 주장이라
// board_list_viewmodel_test.dart가 본다 — 이 파일은 "드롭다운 자신이
// GroupViewModel에 상태를 갖지 않고 그리기만 하는가"에 집중한다).
//
// Task 10부터 "그룹 만들기"·"코드로 참여" 항목이 **활성**이다(옛 "비활성
// 항목" 테스트는 그 전 단계의 계약이라 지웠다) — 각각 `showCreateGroupDialog`
// `showJoinGroupDialog`를 연다. 두 다이얼로그 자체의 계약(이름 길이 제한,
// 코드 오류 문구 등)은 `create_group_dialog_test.dart`·
// `join_group_dialog_test.dart`가 본다 — 여기서는 "메뉴가 그 다이얼로그를
// 여는가"만 본다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/group_dropdown.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _uid = 'u1';

T _ok<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('expected Ok but got Error($error)'),
    };

/// [width]짜리 AppBar 하나에 드롭다운만 얹는다 — `BoardListScreen` 전체를
/// 세우려면 계정·테마 관련 provider가 줄줄이 필요한데, 이 위젯은 그것들과
/// 무관하다.
Widget _wrap(
  GroupViewModel viewModel, {
  required GroupRepository groupRepository,
  required JoinGroupUseCase joinGroupUseCase,
  double width = 800,
  Locale locale = testLocale,
}) =>
    MediaQuery(
      data: MediaQueryData(size: Size(width, 640)),
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: locale,
        home: Scaffold(
          appBar: AppBar(
            title: GroupDropdown(
              viewModel: viewModel,
              groupRepository: groupRepository,
              joinGroupUseCase: joinGroupUseCase,
              uid: _uid,
            ),
          ),
        ),
      ),
    );

void main() {
  late GroupRepositoryMemory groupRepository;
  late GroupViewModel groupViewModel;
  late JoinGroupUseCase joinGroupUseCase;

  setUp(() {
    groupRepository = GroupRepositoryMemory();
    groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      // 처음부터 로그인된 상태로 시작한다 — 드롭다운 자체는 로그인
      // 시점과 무관하다(그건 group_viewmodel_test.dart의 관심사다).
      authRepository: AuthRepositoryMemory(demoUserId: _uid),
    );
    joinGroupUseCase =
        JoinGroupUseCase(inviteRepository: InviteRepositoryMemory());
  });

  tearDown(() {
    groupViewModel.dispose();
    groupRepository.dispose();
  });

  Widget wrap({double width = 800, Locale locale = testLocale}) => _wrap(
        groupViewModel,
        groupRepository: groupRepository,
        joinGroupUseCase: joinGroupUseCase,
        width: width,
        locale: locale,
      );

  testWidgets('필수 검증 1 — 그룹이 하나도 없으면 My 하나뿐인 메뉴가 아니다',
      (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();

    // My 자체는 있다 — 정확히 둘이다: 메뉴를 연 뒤에도 AppBar 타이틀
    // 자리의 글자가 그대로 있고(아직 My를 보고 있으므로), 메뉴 안의
    // 체크 항목에도 같은 글자가 있다.
    expect(find.text('My Boards'), findsNWidgets(2));
    // 그리고 "더 할 수 있는 일"이 적어도 둘 보인다 — 고장처럼 보이지
    // 않는다는 요구의 최소선이다.
    expect(find.text('Create group'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
  });

  testWidgets('그룹 목록이 뜨고, 고르면 GroupViewModel.selectGroup이 불린다',
      (tester) async {
    final group =
        _ok(await groupRepository.create(ownerId: _uid, name: '우리 팀'));
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();
    expect(find.text('우리 팀'), findsOneWidget);

    await tester.tap(find.text('우리 팀'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(groupViewModel.selectedGroupId, group.id);
    // AppBar 타이틀 자체도 바뀐다 — 드롭다운이 GroupViewModel을 그대로
    // 반영한다는 증거다(상태를 갖지 않는다는 Task 9 계약).
    expect(find.text('우리 팀'), findsOneWidget);
    expect(find.text('My Boards'), findsNothing);
  });

  testWidgets('그룹 만들기를 고르면 CreateGroupDialog가 뜬다', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();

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

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join with code'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(AlertDialog, 'Join with code'),
      findsOneWidget,
    );
    expect(groupViewModel.selectedGroupId, isNull);
  });

  testWidgets('360px에서 긴 그룹 이름이 오버플로를 내지 않는다', (tester) async {
    final longName = '아주 아주 아주 아주 아주 아주 아주 아주 긴 그룹 이름입니다 정말로';

    await tester.pumpWidget(wrap(width: 360));
    await tester.pumpAndSettle();

    // 그룹을 화면이 뜬 **뒤에** 만들고 고른다 — watchMyGroups의 전달이
    // 비동기라, pumpAndSettle이 그 사이에 끼어야 selectGroup이 부를
    // 시점에 GroupViewModel이 이미 이 그룹을 멤버로 안다
    // (`GroupViewModel.selectedGroupId`의 계약 — 후보가 목록에 있을
    // 때만 선택이 반영된다).
    final group =
        _ok(await groupRepository.create(ownerId: _uid, name: longName));
    await tester.pumpAndSettle();

    await groupViewModel.selectGroup(group.id);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(groupViewModel.selectedGroupId, group.id,
        reason: '비공허성 — 선택이 실제로 반영돼야 이 테스트가 긴 이름을 그린다');

    // Flexible + ellipsis가 실제로 렌더 폭을 줄였는지까지 확인한다 —
    // 그냥 "예외가 없다"만으로는 레이아웃이 화면 밖으로 잘렸을 뿐 예외를
    // 안 던지는 경우(클리핑)와 구분이 안 된다.
    final textWidget = tester.widget<Text>(find.text(longName));
    expect(textWidget.overflow, TextOverflow.ellipsis);
    expect(textWidget.maxLines, 1);
  });

  testWidgets('두 로케일 모두 렌더된다 — ko', (tester) async {
    await tester.pumpWidget(wrap(locale: const Locale('ko')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();

    // 둘이다 — AppBar 타이틀과 메뉴의 체크 항목(위 '필수 검증 1' 참고).
    expect(find.text('내 보드'), findsNWidgets(2));
    expect(find.text('그룹 만들기'), findsOneWidget);
    expect(find.text('코드로 참여'), findsOneWidget);
  });

  testWidgets('두 로케일 모두 렌더된다 — en', (tester) async {
    await tester.pumpWidget(wrap(locale: const Locale('en')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
    await tester.pumpAndSettle();

    expect(find.text('My Boards'), findsNWidgets(2));
    expect(find.text('Create group'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
  });
}
