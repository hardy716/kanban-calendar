// 보드 추가 다이얼로그(Task 12) — 개인 보드와 그룹 보드 생성 경로를 함께
// 가른다.
//
// `board_dialogs_test.dart`와 같은 모양이다 — 버튼 하나만 띄우고
// [BoardAddButton]을 직접 테스트한다. 화면 전체(BoardListScreen)가 아니라
// 이 위젯 하나만 보는 이유는, 그룹 보드 생성이 열리려면
// `BoardListViewModel.isGroupContext`가 true여야 하는데 그 조건은
// `GroupViewModel.selectedGroupId`가 정하므로 화면 전체를 세우지 않고도
// 재현할 수 있다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_add_button.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

const _ownerId = 'u1';

void main() {
  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
  });

  void setSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// [groupName]을 채우면 그 이름의 그룹을 만들어(즉시 admin) 선택해 둔다
  /// — `board_dialogs_test.dart`의 `pumpOpener`와 같은 패턴.
  Future<void> pumpAddButton(WidgetTester tester, {String? groupName}) async {
    final groupRepository = GroupRepositoryMemory();
    addTearDown(groupRepository.dispose);
    final groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _ownerId),
    );
    addTearDown(groupViewModel.dispose);

    if (groupName != null) {
      final created =
          await groupRepository.create(ownerId: _ownerId, name: groupName);
      final group = switch (created) {
        Ok(:final value) => value,
        Error(:final error) => throw StateError('그룹을 못 만들었다: $error'),
      };
      await groupViewModel.selectScope(GroupScope(group.id));
      // 그룹 목록·역할 조회가 비동기다 — `BoardListViewModel` 생성 전에
      // 마이크로태스크 큐를 비운다(`board_dialogs_test.dart`의 같은
      // 주석 참고). `testWidgets` 안이므로 `pumpEventQueue()`가 아니라
      // `tester.pump()`로 가짜 시계를 돌린다.
      await tester.pump();
    }

    final viewModel = BoardListViewModel(
      boardRepository: boards,
      taskRepository: tasks,
      deleteBoardUseCase: DeleteBoardWithTasksUseCase(
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      setBoardVisibilityUseCase: SetBoardVisibilityUseCase(
        boardRepository: boards,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      groupViewModel: groupViewModel,
      ownerId: _ownerId,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegatesForTest,
        supportedLocales: supportedLocalesForTest,
        locale: testLocale,
        home: Scaffold(
          floatingActionButton: BoardAddButton(viewModel: viewModel),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapCreate(WidgetTester tester) async {
    final createButton = find.widgetWithText(FilledButton, 'Create');
    await tester.ensureVisible(createButton);
    await tester.tap(createButton);
    await tester.pumpAndSettle();
  }

  group('My(개인) — 공개범위 선택지가 없다', () {
    testWidgets('이름만 입력하고 Create하면 개인 보드가 생긴다 — minRole을 묻지 않는다',
        (tester) async {
      setSurface(tester);
      await pumpAddButton(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<GroupRole>), findsNothing);

      await tester.enterText(find.byType(TextField), 'Backlog grooming');
      await tapCreate(tester);

      final created = boards.boardsByOwner[_ownerId]!.single;
      expect(created.name, 'Backlog grooming');
      expect(created.groupId, isNull);
      expect(created.minRole, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('그룹 — 공개범위를 고를 수 있다 (Task 12)', () {
    testWidgets('기본 선택은 Viewer다 — 계획서의 "기본은 전체 공개" 계약',
        (tester) async {
      setSurface(tester);
      await pumpAddButton(tester, groupName: 'Design Team');

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<GroupRole>), findsOneWidget);
      expect(find.text('Viewer'), findsOneWidget);
    });

    testWidgets('Editor를 고르고 Create하면 그 역할로 그룹 보드가 생긴다',
        (tester) async {
      setSurface(tester);
      await pumpAddButton(tester, groupName: 'Design Team');

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Design Sprint');
      await tester.tap(find.byType(DropdownButtonFormField<GroupRole>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editor').last);
      await tester.pumpAndSettle();

      await tapCreate(tester);

      // 그룹 보드는 개인 ownerId 밑이 아니라 group: 태그 아래 생긴다 —
      // 이 테스트는 개인 보드를 하나도 만들지 않았으므로 그 키 자체가
      // 아예 없을 수 있다(null)과 "있는데 비었다"를 둘 다 받아준다.
      expect(boards.boardsByOwner[_ownerId] ?? const [], isEmpty);
      final created = boards.boardsByOwner.entries
          .firstWhere((e) => e.key != _ownerId)
          .value
          .single;
      expect(created.name, 'Design Sprint');
      expect(created.ownerId, groupOwnerId(created.groupId!));
      expect(created.minRole, GroupRole.editor);
      expect(tester.takeException(), isNull);
    });
  });
}
