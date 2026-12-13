// 보드 편집 다이얼로그의 색 선택 게이트.
//
// 공식 아키텍처로 넘어오면서 상태를 심는 방법만 바뀌었다 —
// `boardListProvider` override가 아니라 인메모리 Repository 위의
// [BoardListViewModel] 주입이다. 주장은 그대로다.
//
// T8이 `rename`과 `changeColor`를 분리한 이유(Firestore `update()`는 넘긴
// 필드만 건드리므로, 한 메서드로 합치면 이름만 고치는 편집이 색을 지울 수
// 있다)가 여기서도 지켜지는지 보려고 두 호출을 따로 기록한다. 보드의 최종
// 상태만 보면 "색을 같은 값으로 다시 썼다"와 "색을 아예 안 건드렸다"를
// 구분할 수 없어 게이트4가 공허해진다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/group/group_repository_memory.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/board_list/widgets/board_dialogs.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../helpers/localized.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

/// `rename`/`changeColor` 호출을 기록하는 [InMemoryBoardRepository].
class _RecordingBoardRepository extends InMemoryBoardRepository {
  final List<(String, String)> renameCalls = <(String, String)>[];
  final List<(String, int?)> colorCalls = <(String, int?)>[];

  @override
  Future<Result<void>> rename({
    required String boardId,
    required String name,
  }) {
    renameCalls.add((boardId, name));
    return super.rename(boardId: boardId, name: name);
  }

  @override
  Future<Result<void>> changeColor({
    required String boardId,
    required int? colorValue,
  }) {
    colorCalls.add((boardId, colorValue));
    return super.changeColor(boardId: boardId, colorValue: colorValue);
  }
}

const _ownerId = 'u1';

Board _board({required String id, String name = 'Sprint 1', int? colorValue}) =>
    Board(
      id: id,
      name: name,
      ownerId: _ownerId,
      createdAt: DateTime(2026, 10, 1),
      colorValue: colorValue,
    );

void main() {
  late _RecordingBoardRepository boards;
  late InMemoryTaskRepository tasks;

  setUp(() {
    boards = _RecordingBoardRepository();
    tasks = InMemoryTaskRepository();
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
  });

  /// [showEditBoardDialog]를 여는 버튼 하나만 띄운다. 다이얼로그 함수를
  /// 직접 테스트하므로 화면 전체는 필요 없다 — ProviderScope도 필요 없다
  /// (이 트리에 Riverpod 위젯이 하나도 남지 않았다는 것 자체가 확인이다).
  Future<BoardListViewModel> pumpOpener(
      WidgetTester tester, Board board) async {
    boards.boardsByOwner[_ownerId] = [board];

    final groupRepository = GroupRepositoryMemory();
    addTearDown(groupRepository.dispose);
    // 이 파일은 My(개인) 색 선택 게이트만 본다 — 그룹은 쓰지 않는다.
    final groupViewModel = GroupViewModel(
      groupRepository: groupRepository,
      settingsRepository: InMemorySettingsRepository(),
      authRepository: AuthRepositoryMemory(demoUserId: _ownerId),
    );
    addTearDown(groupViewModel.dispose);

    final viewModel = BoardListViewModel(
      boardRepository: boards,
      taskRepository: tasks,
      deleteBoardUseCase: DeleteBoardWithTasksUseCase(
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
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showEditBoardDialog(context, viewModel, board),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    return viewModel;
  }

  // showDialog의 액션 버튼은 기본 800x600 뷰포트에서 히트테스트가 안 된다 —
  // 더 큰 뷰포트로 키우고 ensureVisible로 스크롤해야 탭이 먹힌다.
  void setSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> tapSave(WidgetTester tester) async {
    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
  }

  group('showEditBoardDialog 색 선택', () {
    testWidgets(
        '게이트2: 팔레트 칩을 탭하고 Save하면 changeColor가 그 칩의 ARGB 값으로 불린다',
        (tester) async {
      setSurface(tester);
      await pumpOpener(tester, _board(id: 'b1', colorValue: null));

      final targetColor = kBoardPalette[0];
      final swatchKey = ValueKey('board-color-swatch-${targetColor.toARGB32()}');
      await tester.tap(find.byKey(swatchKey));
      await tester.pump();

      await tapSave(tester);

      expect(boards.colorCalls, [('b1', targetColor.toARGB32())]);
      // Repository까지 실제로 닿았다 — 기록만 남고 쓰기가 없으면 안 된다.
      expect(
        boards.boardsByOwner[_ownerId]!.single.colorValue,
        targetColor.toARGB32(),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '게이트3: "기본값" 칩을 탭하고 Save하면 changeColor가 null로 불린다',
        (tester) async {
      setSurface(tester);
      await pumpOpener(tester, _board(id: 'b1', colorValue: 0xFF112233));

      const defaultKey = ValueKey('board-color-default');
      await tester.tap(find.byKey(defaultKey));
      await tester.pump();

      await tapSave(tester);

      expect(boards.colorCalls, [('b1', null)]);
      // null은 "안 넘김"이 아니라 "지움"이다.
      expect(boards.boardsByOwner[_ownerId]!.single.colorValue, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '게이트4: 이름만 고치고 Save하면 changeColor는 안 불리고 rename만 1회 불린다',
        (tester) async {
      setSurface(tester);
      await pumpOpener(
          tester, _board(id: 'b1', name: 'Sprint 1', colorValue: null));

      await tester.enterText(find.byType(TextField), 'Sprint 2');
      await tester.pump();

      await tapSave(tester);

      expect(boards.colorCalls, isEmpty);
      expect(boards.renameCalls, [('b1', 'Sprint 2')]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '현재 선택은 board.colorValue에서 읽는다 — 해시 폴백과 우연히 같은 색을 고른 것으로 보이면 안 된다',
        (tester) async {
      setSurface(tester);
      // 해시 폴백이 kBoardPalette 중 어느 색을 주는지 찾는다 — colorValue가
      // null인데도 그 색의 스와치가 "선택됨"으로 보이면 버그다
      // (boardColorOf를 읽었다는 뜻이라서).
      final board = _board(id: 'hash-fallback-probe', colorValue: null);
      final fallbackColor = boardColorFromHash(board.id);

      await pumpOpener(tester, board);

      final fallbackSwatchKey =
          ValueKey('board-color-swatch-${fallbackColor.toARGB32()}');
      const defaultKey = ValueKey('board-color-default');

      // 해시 폴백 색의 스와치 안에는 선택 체크가 없어야 한다.
      expect(
        find.descendant(
          of: find.byKey(fallbackSwatchKey),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      // "기본값" 칩이 선택돼 있어야 한다.
      expect(
        find.descendant(
          of: find.byKey(defaultKey),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
    });
  });

  group('낮은 창 높이', () {
    // AlertDialog는 액션을 고정해 주지만 content는 기본적으로 **스크롤하지
    // 않는다**(scrollable: false). Edit Board는 색 팔레트가 Wrap으로
    // 여러 줄이 되므로, 창이 낮으면 내용이 그대로 넘친다.
    const height = 320.0;

    testWidgets('Edit Board가 오버플로 없이 뜨고 Save가 화면 안에 있다',
        (tester) async {
      tester.view.physicalSize = const Size(900, height);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpOpener(tester, _board(id: 'b1'));

      expect(tester.takeException(), isNull,
          reason: '내용이 넘쳐 RenderFlex overflow가 났다');

      // 비공허성: 이 높이에서 내용이 실제로 넘쳐야 단정에 뜻이 있다.
      final scrollable = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      );
      expect(scrollable, findsWidgets,
          reason: 'content가 스크롤되지 않으면 낮은 창에서 넘친다');

      final buttons = {
        'Save': find.widgetWithText(FilledButton, 'Save'),
        'Cancel': find.widgetWithText(TextButton, 'Cancel'),
      };
      for (final entry in buttons.entries) {
        final rect = tester.getRect(entry.value);
        expect(rect.bottom, lessThanOrEqualTo(height),
            reason: '${entry.key}가 화면 밖이다 (bottom=${rect.bottom})');
      }
    });
  });
}
