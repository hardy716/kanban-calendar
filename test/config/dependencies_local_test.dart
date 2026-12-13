// `providersLocal` — 데모 빌드(`lib/main_demo.dart`)의 배선.
//
// `dependencies_test.dart`는 `providersFirebase`만 본다. 이 파일은 그
// 대칭이면서, Task 10이 메우는 구멍 하나를 **직접** 겨냥한다: 데모 빌드에서
// 초대 코드로 그룹에 참여했을 때 그 그룹이 실제로 `GroupRepository`에
// 비치는가 — `InviteRepositoryMemory.join()`과 `GroupRepositoryMemory`가
// `config/dependencies.dart`에서 같은 `LocalDataService`를 공유해야만
// 성립하는 주장이다. 공유가 깨지면(둘이 각자 기본값으로 만든 전용
// 인스턴스를 쓰면) 이 테스트가 빨개진다 — "컴파일되고 통과한다"와 "실제로
// 공유한다"를 가르는 자리다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kanban_board/config/dependencies.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/repositories/group/group_repository.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/data/services/shared_preferences_service.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/join_group_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Error(:final error) => fail('expected Ok but got Error($error)'),
};

void main() {
  late List<SingleChildWidget> providers;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    providers = providersLocal(
      sharedPreferencesService: SharedPreferencesService(
        await SharedPreferences.getInstance(),
      ),
    );
  });

  Future<BuildContext> pumpProviders(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets('데모 배선의 모든 타입이 풀린다', (tester) async {
    final context = await pumpProviders(tester);

    final resolved = <Type, Object>{
      AuthRepository: context.read<AuthRepository>(),
      TaskRepository: context.read<TaskRepository>(),
      BoardRepository: context.read<BoardRepository>(),
      TaskHistoryRepository: context.read<TaskHistoryRepository>(),
      GroupRepository: context.read<GroupRepository>(),
      InviteRepository: context.read<InviteRepository>(),
      SettingsRepository: context.read<SettingsRepository>(),
      SharedPreferencesService: context.read<SharedPreferencesService>(),
      VisibleTasksUseCase: context.read<VisibleTasksUseCase>(),
      CalendarRowsUseCase: context.read<CalendarRowsUseCase>(),
      RecurrenceGhostsUseCase: context.read<RecurrenceGhostsUseCase>(),
      YearDensityUseCase: context.read<YearDensityUseCase>(),
      DeleteBoardWithTasksUseCase: context.read<DeleteBoardWithTasksUseCase>(),
      JoinGroupUseCase: context.read<JoinGroupUseCase>(),
      ThemeViewModel: context.read<ThemeViewModel>(),
      GroupViewModel: context.read<GroupViewModel>(),
    };

    expect(resolved.values, everyElement(isNotNull));
  });

  testWidgets(
    '데모 배선의 구멍 — 초대 코드로 참여하면 그 그룹이 GroupRepository에 실제로 비친다',
    (tester) async {
      final context = await pumpProviders(tester);

      final groups = context.read<GroupRepository>();
      final invites = context.read<InviteRepository>();
      final joinGroupUseCase = context.read<JoinGroupUseCase>();

      const ownerUid = AuthRepositoryMemory.defaultUserId;
      const joinerUid = 'demo-joiner';

      // 관리자가 그룹을 만들고 초대 코드를 발급한다.
      final group = _ok(
        await groups.create(ownerId: ownerUid, name: '데모 그룹'),
      );
      final invite = _ok(
        await invites.create(
          groupId: group.id,
          createdBy: ownerUid,
          role: GroupRole.editor,
        ),
      );

      // 다른 사람이 코드로 참여한다 — `InviteRepositoryMemory.join()`이
      // 멤버 문서를 만드는 자리다.
      final joinedGroupId = _ok(
        await joinGroupUseCase.call(code: invite.code, uid: joinerUid),
      );
      expect(joinedGroupId, group.id);

      // `GroupRepositoryMemory`가 **같은 LocalDataService**를 공유하고
      // 있어야만 이 구독이 방금 만든 멤버 문서를 본다 — 공유가 깨지면
      // (두 Repository가 각자 전용 인스턴스를 쓰면) 이 목록은 영원히
      // 비어 있다. 이것이 데모 빌드에서 "참여했는데 드롭다운에 그룹이
      // 안 뜬다"는 구멍 그 자체다.
      final myGroups = await groups.watchMyGroups(uid: joinerUid).first;
      expect(
        myGroups.map((g) => g.id),
        [group.id],
        reason: '코드로 참여한 그룹이 GroupRepository의 watchMyGroups에 '
            '보이지 않는다 — InviteRepositoryMemory와 GroupRepositoryMemory가 '
            'LocalDataService를 공유하지 못하고 있다는 뜻이다',
      );

      final role = _ok(
        await groups.myRole(groupId: group.id, uid: joinerUid),
      );
      expect(role, GroupRole.editor, reason: '초대장이 준 역할 그대로 들어와야 한다');
    },
  );
}
