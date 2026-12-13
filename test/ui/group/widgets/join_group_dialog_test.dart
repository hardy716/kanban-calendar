// `showJoinGroupDialog` — Task 10의 핵심 주장들.
//
// 필수 검증 1: "없는 코드"와 "쓸 수 없는 코드"(만료·소진·폐기)가 **같은**
// 문구를 보여주는가 — 다르면 코드 존재 여부가 새어 나간다.
// 필수 검증 2: 이미 멤버인 그룹의 코드를 다시 넣으면 멱등하게 성공하는가.
// 필수 검증 4: 코드 입력이 대소문자를 가리지 않는가.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/invite_repository_memory.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/group/widgets/join_group_dialog.dart';
import 'package:kanban_board/utils/result.dart';

import '../../../helpers/localized.dart';
import '../../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

const _uid = 'u1';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late GroupRepositoryMemory groupRepository;
  late InviteRepositoryMemory inviteRepository;
  late JoinGroupUseCase joinGroupUseCase;
  late GroupViewModel groupViewModel;

  setUp(() {
    // 데모 배선(`config/dependencies.dart`)과 같은 모양이다 — 그룹을
    // 만드는 Repository와 초대로 가입시키는 Repository가 **같은**
    // `LocalDataService`를 나눠 가져야, 가입이 만든 멤버 문서를
    // `groupRepository`의 조회가 실제로 본다. 각자 기본값(인자 없는
    // 생성자)을 쓰면 둘이 서로 다른 상태를 보게 되는데, 이 파일의
    // 테스트는 정확히 그 공유 여부를 전제로 한다.
    final local = LocalDataService(ownerId: _uid);
    groupRepository = GroupRepositoryMemory(localDataService: local);
    inviteRepository = InviteRepositoryMemory(localDataService: local);
    joinGroupUseCase = JoinGroupUseCase(inviteRepository: inviteRepository);
    groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _uid),
    );
  });

  tearDown(() {
    groupViewModel.dispose();
    groupRepository.dispose();
  });

  Future<void> pumpOpener(
    WidgetTester tester, {
    double width = 800,
    Locale locale = testLocale,
    String uid = _uid,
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
                onPressed: () => showJoinGroupDialog(
                  context,
                  joinGroupUseCase: joinGroupUseCase,
                  groupViewModel: groupViewModel,
                  uid: uid,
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

  Future<void> submit(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField), code);
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
  }

  group('필수 검증 1 — 코드 존재 여부를 흘리지 않는다', () {
    testWidgets('없는 코드 — 통일된 안내문', (tester) async {
      await pumpOpener(tester);

      await submit(tester, 'NOPE1234');

      expect(
        find.text('This code is invalid or has expired.'),
        findsOneWidget,
      );
      // 다이얼로그는 열려 있다 — 다시 시도할 수 있어야 한다.
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('만료된 코드 — 없는 코드와 글자 그대로 같은 문구', (tester) async {
      final invite = _ok(
        await inviteRepository.create(
          groupId: 'g1',
          createdBy: 'admin',
          role: GroupRole.editor,
          validFor: const Duration(seconds: -1),
        ),
      );
      await pumpOpener(tester);

      await submit(tester, invite.code);

      // "없는 코드" 테스트와 **같은 문자열**을 찾는다 — 구분 자체가 없다는
      // 증거다. 다른 문구(예: "만료됨")를 보여주면 이 expect가 실패해야
      // 한다.
      expect(
        find.text('This code is invalid or has expired.'),
        findsOneWidget,
      );
    });

    testWidgets('사용 횟수를 다 쓴 코드 — 같은 문구', (tester) async {
      final invite = _ok(
        await inviteRepository.create(
          groupId: 'g1',
          createdBy: 'admin',
          role: GroupRole.editor,
          maxUses: 1,
        ),
      );
      _ok(await inviteRepository.join(code: invite.code, uid: 'other-user'));

      await pumpOpener(tester);
      await submit(tester, invite.code);

      expect(
        find.text('This code is invalid or has expired.'),
        findsOneWidget,
      );
    });

    testWidgets('폐기된 코드 — 같은 문구', (tester) async {
      final invite = _ok(
        await inviteRepository.create(
          groupId: 'g1',
          createdBy: 'admin',
          role: GroupRole.editor,
        ),
      );
      await inviteRepository.revoke(invite.code);

      await pumpOpener(tester);
      await submit(tester, invite.code);

      expect(
        find.text('This code is invalid or has expired.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('필수 검증 2 — 이미 멤버인 그룹의 코드를 다시 쓰면 멱등하게 성공한다',
      (tester) async {
    final group = _ok(
      await groupRepository.create(ownerId: _uid, name: '내 그룹'),
    );
    final invite = _ok(
      await inviteRepository.create(
        groupId: group.id,
        createdBy: _uid,
        role: GroupRole.editor,
      ),
    );
    // 미리 한 번 가입해 둔다 — admin인 소유자는 이미 멤버지만, 코드로도
    // "이미 멤버"인 경로를 거쳐야 하므로 다른 uid로 먼저 join 시킨다.
    _ok(await inviteRepository.join(code: invite.code, uid: 'already-member'));

    await pumpOpener(tester, uid: 'already-member');
    await submit(tester, invite.code);

    // 성공 — 다이얼로그가 닫히고 오류가 없다.
    expect(find.byType(AlertDialog), findsNothing);

    final after = _ok(await inviteRepository.getByCode(invite.code));
    expect(after!.useCount, 1, reason: '재사용은 useCount를 올리지 않는다');
  });

  testWidgets('필수 검증 4 — 코드 입력은 대소문자를 가리지 않는다', (tester) async {
    final group = _ok(
      await groupRepository.create(ownerId: _uid, name: '내 그룹'),
    );
    final invite = _ok(
      await inviteRepository.create(
        groupId: group.id,
        createdBy: _uid,
        role: GroupRole.viewer,
      ),
    );

    await pumpOpener(tester, uid: 'lowercase-typer');
    await submit(tester, invite.code.toLowerCase());

    expect(find.byType(AlertDialog), findsNothing,
        reason: '소문자로 쳐도 가입에 성공해야 한다');
    final role = _ok(
      await groupRepository.myRole(groupId: group.id, uid: 'lowercase-typer'),
    );
    expect(role, GroupRole.viewer);
  });

  testWidgets('유효한 코드로 가입하면 그 그룹이 선택된다', (tester) async {
    // 다른 관리자가 만든 그룹에, `groupViewModel`이 구독하는 바로 그
    // uid(_uid)로 가입한다 — 그래야 `selectGroup` 호출이 실제로 이
    // `groupViewModel`에 반영되는지를 볼 수 있다.
    final group = _ok(
      await groupRepository.create(ownerId: 'other-admin', name: '남의 그룹'),
    );
    final invite = _ok(
      await inviteRepository.create(
        groupId: group.id,
        createdBy: 'other-admin',
        role: GroupRole.editor,
      ),
    );

    await pumpOpener(tester, uid: _uid);
    await submit(tester, invite.code);

    expect(find.byType(AlertDialog), findsNothing);
    expect(groupViewModel.selectedGroupId, group.id);
  });

  testWidgets('360px에서 오버플로가 없다', (tester) async {
    await pumpOpener(tester, width: 360);
    expect(tester.takeException(), isNull);
  });

  testWidgets('두 로케일 모두 렌더된다 — ko', (tester) async {
    await pumpOpener(tester, locale: const Locale('ko'));
    expect(tester.takeException(), isNull);
    expect(find.text('코드로 참여'), findsOneWidget);
  });
}
