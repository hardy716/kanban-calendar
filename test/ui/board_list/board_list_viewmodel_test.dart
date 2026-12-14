// 보드 목록 화면의 ViewModel. 공식 아키텍처로 넘어온 **두 번째** 화면이다.
//
// 대역은 test/data/repositories/ 의 공개 인메모리 구현을 그대로 가져다 쓴다 —
// 그 파일들이 Repository 계약을 따로 검증하고 있으므로, 여기서 또 가짜를
// 만들면 "대역만 통과하는 ViewModel"이 생긴다.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository_memory.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/ui/board_list/view_models/board_list_viewmodel.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/board_repository_test.dart'
    show InMemoryBoardRepository;
import '../../data/repositories/task_repository_test.dart'
    show InMemoryTaskRepository;

/// [GroupViewModel]의 생성자(Firestore 스트림·비동기 역할 조회)를 거치지
/// 않는 대역. 이 파일의 관심사는 "BoardListViewModel이 GroupViewModel의
/// 상태에 올바르게 반응하는가"이지 GroupViewModel 자신의 동작이 아니다 —
/// 그건 `test/ui/group/group_viewmodel_test.dart`가 따로, 실제
/// `GroupRepositoryMemory`·`AuthRepository`로 검증한다. 여기서까지 그걸
/// 다시 움직이면 비동기 타이밍이 두 파일에서 같은 것을 두 번 증명하면서도
/// 서로 다르게 깨질 수 있다.
///
/// **밑줄 없이 공개한다.** Task 13의 칸반·태스크 다이얼로그 테스트도
/// 똑같은 대역이 필요하다 — "역할만 바뀌고 그룹은 그대로"인 상황
/// ([pushState])을 실제 `GroupRepositoryMemory`·스트림 타이밍 없이
/// 재현해야 하는 요구가 같기 때문이다. `InMemoryBoardRepository` 등을
/// `show`로 가져오는 이 저장소의 기존 관례를 그대로 따른다 — 가짜를
/// 두 번 짓지 않고, 그 가짜를 소유한 파일에서 `show`로 가져온다.
class FakeGroupViewModel extends ChangeNotifier implements GroupViewModel {
  @override
  bool isLoading = false;

  @override
  List<Group> myGroups = const [];

  BoardScope _scope = const MyScope();

  /// 실제 구현과 같은 관계를 지킨다 — [selectedGroupId]는 [scope]에서
  /// 유도되고, 전체·My일 때 null이다. 둘을 따로 들고 있으면 대역이
  /// 실제로는 불가능한 조합("전체인데 selectedGroupId가 있다")을 만들 수
  /// 있어, 그 위에서 초록인 테스트가 진짜 코드에서는 깨진다.
  @override
  BoardScope get scope => _scope;

  @override
  String? get selectedGroupId => _scope.groupId;

  @override
  GroupRole? myRole;

  /// 목록 구독이 실패했는가. 이 대역은 스트림을 돌리지 않으므로 기본값은
  /// 늘 거짓이다 — 실패를 흉내 내야 하는 테스트는 이 필드를 직접 세운다.
  @override
  bool loadFailed = false;

  /// 실제 구현은 구독을 다시 연다. 여기에는 구독 자체가 없으므로 표시만
  /// 내린다 — 이 대역을 쓰는 테스트의 관심사는 "BoardListViewModel이
  /// GroupViewModel의 상태에 반응하는가"이지 재구독이 아니다
  /// (`GroupViewModel.retry`의 계약은 group_viewmodel_test.dart가 본다).
  @override
  void retry() {
    loadFailed = false;
    notifyListeners();
  }

  /// 드롭다운이 부르는 바로 그 메서드 — 실제 구현처럼 알린다.
  @override
  Future<void> selectScope(BoardScope next) async {
    _scope = next;
    notifyListeners();
  }

  /// 테스트가 "추방당했다"처럼 [selectScope]를 거치지 않은 변화(스트림이
  /// 스스로 떨어뜨리는 경우)를 흉내 낼 때 쓴다.
  void pushState({required String? groupId, GroupRole? role}) {
    _scope = groupId == null ? const MyScope() : GroupScope(groupId);
    myRole = role;
    notifyListeners();
  }

  /// 전체 스코프를 흉내 낼 때 쓴다. [pushState]가 `String? groupId`를
  /// 받아 전체를 표현할 수 없으므로 따로 둔다 — 그 메서드의 시그니처를
  /// 바꾸면 기존 호출부가 전부 흔들린다.
  void pushScope(BoardScope next) {
    _scope = next;
    notifyListeners();
  }

  /// 전체 스코프가 "내가 속한 모든 그룹"을 돌 때 쓴다. `myGroups`는 위에
  /// 이미 쓰기 가능한 필드로 있으므로 그것을 세우고 알리기만 한다.
  void pushGroups(List<Group> groups) {
    myGroups = groups;
    notifyListeners();
  }
}

/// 스트림만 테스트가 직접 쥐는 [InMemoryBoardRepository].
///
/// dispose가 구독을 끊었는지 보려면 "구독자가 남아 있는가"를 물어야 한다 —
/// 리스너 수만 세면 공허하다. `ChangeNotifier.dispose()`가 리스너 목록을
/// 비우기 때문에, 가드를 떼도 리스너는 어차피 안 불린다.
class _ControlledBoardRepository extends InMemoryBoardRepository {
  final StreamController<List<Board>> allBoards =
      StreamController<List<Board>>.broadcast();

  @override
  Stream<List<Board>> watchAll({required String ownerId}) => allBoards.stream;

  @override
  void dispose() {
    allBoards.close();
    super.dispose();
  }
}

/// 개인·그룹 스트림을 **따로** 테스트가 직접 쥐는 [InMemoryBoardRepository].
///
/// [_ControlledBoardRepository]는 `watchAll` 하나만 가로채므로 scope 전환
/// (My ↔ 그룹)을 보는 테스트에는 못 쓴다 — 두 scope가 각자 다른 스트림을
/// 구독해야, "옛 scope의 구독이 실제로 끊겼는가"와 "새 scope의 첫 이벤트
/// 전까지 비어 있는가"를 구분해서 볼 수 있다.
class _ControlledScopedBoardRepository extends InMemoryBoardRepository {
  final StreamController<List<Board>> personal =
      StreamController<List<Board>>.broadcast();
  final StreamController<List<Board>> group =
      StreamController<List<Board>>.broadcast();

  @override
  Stream<List<Board>> watchAll({required String ownerId}) => personal.stream;

  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) =>
      group.stream;

  @override
  void dispose() {
    personal.close();
    group.close();
    super.dispose();
  }
}

/// 어떤 메서드가 불렸는지 기록하는 [InMemoryBoardRepository].
///
/// `deleteBoard`가 UseCase를 거치는지 보는 테스트가 쓴다 — 보드가 남아
/// 있다는 결과만으로는 "delete를 아예 안 불렀다"와 "불렀는데 실패했다"를
/// 구분하지 못한다.
class _RecordingBoardRepository extends InMemoryBoardRepository {
  final List<String> deleted = <String>[];

  @override
  Future<Result<void>> delete(String boardId) {
    deleted.add(boardId);
    return super.delete(boardId);
  }
}

/// 전체(All) 스코프용 대역 — **그룹마다 다른 스트림**을 준다.
///
/// [_ControlledScopedBoardRepository]는 그룹 스트림이 하나뿐이라 "그룹
/// 둘의 보드가 섞여 들어오는가"를 볼 수 없다. 전체는 개인 1 + 그룹 N개를
/// 동시에 구독하므로, 각 그룹이 독립된 스트림이어야 합치기가 실제로
/// 검증된다.
class _MultiGroupBoardRepository extends InMemoryBoardRepository {
  final StreamController<List<Board>> personal =
      StreamController<List<Board>>.broadcast();
  final Map<String, StreamController<List<Board>>> groups = {};

  /// 그룹 스트림을 몇 번 열었는지. "그룹이 하나 늘어도 기존 구독은 그대로
  /// 두고 새것만 연다"를 보는 데 쓴다 — 전부 다시 열면 화면이 깜빡이고
  /// 읽기 비용이 두 배가 된다.
  int watchGroupBoardsCallCount = 0;

  StreamController<List<Board>> controllerFor(String groupId) =>
      groups.putIfAbsent(
        groupId,
        () => StreamController<List<Board>>.broadcast(),
      );

  @override
  Stream<List<Board>> watchAll({required String ownerId}) => personal.stream;

  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) {
    watchGroupBoardsCallCount++;
    return controllerFor(groupId).stream;
  }

  @override
  void dispose() {
    personal.close();
    for (final c in groups.values) {
      c.close();
    }
    super.dispose();
  }
}

void main() {
  const ownerId = 'u1';

  Board board({
    required String id,
    String name = 'Sprint 1',
    int? colorValue,
    DateTime? createdAt,
  }) =>
      Board(
        id: id,
        name: name,
        ownerId: ownerId,
        createdAt: createdAt ?? DateTime(2026, 10, 1),
        colorValue: colorValue,
      );

  Task task({required String id, required String boardId}) => Task(
        id: id,
        title: id,
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      );

  late InMemoryBoardRepository boards;
  late InMemoryTaskRepository tasks;
  late FakeGroupViewModel groupViewModel;

  BoardListViewModel buildViewModel({
    BoardRepository? boardRepository,
    GroupViewModel? group,
  }) {
    final boardRepo = boardRepository ?? boards;
    return BoardListViewModel(
      boardRepository: boardRepo,
      taskRepository: tasks,
      deleteBoardUseCase: DeleteBoardWithTasksUseCase(
        boardRepository: boardRepo,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      setBoardVisibilityUseCase: SetBoardVisibilityUseCase(
        boardRepository: boardRepo,
        taskRepository: tasks,
        historyRepository: TaskHistoryRepositoryMemory(),
      ),
      groupViewModel: group ?? groupViewModel,
      ownerId: ownerId,
    );
  }

  setUp(() {
    boards = InMemoryBoardRepository();
    tasks = InMemoryTaskRepository();
    // 기본은 My — 대부분의 기존 테스트가 그룹을 전혀 모른 채 짠 것들이라,
    // 여기서 My로 고정해 두면 그 테스트들의 주장이 그대로 유지된다.
    groupViewModel = FakeGroupViewModel();
    boards.boardsByOwner[ownerId] = [board(id: 'b1', name: 'Sprint 1')];
  });

  tearDown(() {
    boards.dispose();
    tasks.dispose();
    groupViewModel.dispose();
  });

  test('load 전에는 목록이 비어 있고 명령도 돌지 않는다', () {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    expect(viewModel.boards, isEmpty);
    expect(viewModel.load.running, isFalse);
    expect(viewModel.load.completed, isFalse);
    expect(viewModel.load.error, isFalse);
  });

  test('load가 끝나면 completed이고 목록이 채워진다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    await viewModel.load.execute();

    expect(viewModel.load.completed, isTrue);
    expect(viewModel.load.running, isFalse);
    expect(viewModel.boards.map((b) => b.name), ['Sprint 1']);
  });

  test('Repository가 실패하면 execute가 던지지 않고 load가 error로 남는다', () async {
    boards.failWith = Exception('offline');
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    // execute 자체는 절대 던지지 않는다 — 뷰가 try/catch가 아니라
    // command.error를 읽게 하는 것이 Command의 계약이다.
    await expectLater(viewModel.load.execute(), completes);

    expect(viewModel.load.error, isTrue);
    expect(viewModel.load.completed, isFalse);
  });

  test('addBoard는 Repository까지 쓴다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.addBoard.execute(
      const AddBoardArgs(name: 'Backlog grooming'),
    );

    expect(viewModel.addBoard.completed, isTrue);
    expect(
      boards.boardsByOwner[ownerId]!.map((b) => b.name),
      contains('Backlog grooming'),
    );
  });

  test('renameBoard는 이름만 바꾸고 색은 건드리지 않는다', () async {
    // 색을 미리 심어 둔다 — 이름 변경이 색을 지우면 여기서 걸린다.
    // Repository가 rename과 changeColor를 쪼개 둔 이유(Firestore update()는
    // 넘긴 필드만 건드린다)가 ViewModel에서도 지켜져야 한다.
    final seeded = board(id: 'b1', name: 'before', colorValue: 0xFF0969DA);
    boards.boardsByOwner[ownerId] = [seeded];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.renameBoard
        .execute(const RenameBoardArgs(boardId: 'b1', name: 'after'));

    expect(viewModel.renameBoard.completed, isTrue);
    final renamed = boards.boardsByOwner[ownerId]!.single;
    expect(renamed.name, 'after');
    // 이름 말고는 아무것도 달라지지 않았다.
    expect(renamed, seeded.copyWith(name: 'after'));
  });

  test('없는 보드를 renameBoard하면 error로 남는다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    await viewModel.renameBoard
        .execute(const RenameBoardArgs(boardId: 'ghost', name: 'nope'));

    expect(viewModel.renameBoard.error, isTrue);
    expect(viewModel.renameBoard.completed, isFalse);
  });

  test('changeBoardColor는 ARGB 값을 쓰고, null이면 색을 지운다', () async {
    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.changeBoardColor.execute(
      const ChangeBoardColorArgs(boardId: 'b1', colorValue: 0xFF8250DF),
    );

    expect(viewModel.changeBoardColor.completed, isTrue);
    expect(boards.boardsByOwner[ownerId]!.single.colorValue, 0xFF8250DF);

    await viewModel.changeBoardColor.execute(
      const ChangeBoardColorArgs(boardId: 'b1', colorValue: null),
    );

    expect(viewModel.changeBoardColor.completed, isTrue);
    // null은 "안 넘김"이 아니라 "지움"이다 — 해시 폴백으로 돌아간다.
    expect(boards.boardsByOwner[ownerId]!.single.colorValue, isNull);
  });

  test('deleteBoard는 보드와 그 보드의 태스크를 함께 지운다', () async {
    tasks.tasksByOwner[ownerId] = [
      task(id: 't1', boardId: 'b1'),
      task(id: 't2', boardId: 'other'),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    await viewModel.deleteBoard.execute('b1');

    expect(viewModel.deleteBoard.completed, isTrue);
    expect(boards.boardsByOwner[ownerId], isEmpty);
    // 다른 보드의 태스크는 살아 있다.
    expect(tasks.tasksByOwner[ownerId]!.map((t) => t.id), ['t2']);
  });

  test('태스크 삭제가 실패하면 보드가 남고 deleteBoard는 error로 끝난다', () async {
    // UseCase를 거치는지 증명하는 테스트다. ViewModel이
    // BoardRepository.delete를 직접 불렀다면 태스크 실패와 무관하게 보드가
    // 지워져 고아 태스크가 영원히 남는다 — 그 경로를 여기서 막는다.
    final recording = _RecordingBoardRepository();
    recording.boardsByOwner[ownerId] = [board(id: 'b1')];
    addTearDown(recording.dispose);

    tasks.tasksByOwner[ownerId] = [task(id: 't1', boardId: 'b1')];

    final viewModel = buildViewModel(boardRepository: recording);
    addTearDown(viewModel.dispose);
    await viewModel.load.execute();

    tasks.failWith = Exception('permission-denied');

    await viewModel.deleteBoard.execute('b1');

    expect(viewModel.deleteBoard.error, isTrue);
    expect(viewModel.deleteBoard.completed, isFalse);
    // 보드는 살아 있다.
    expect(
      recording.boardsByOwner[ownerId]!.map((b) => b.id),
      ['b1'],
    );
    // 그리고 delete를 **아예 부르지 않았다** — "불렀지만 실패했다"와
    // 구분해야 UseCase를 거친다는 주장이 공허하지 않다.
    expect(recording.deleted, isEmpty);
    // 태스크도 그대로다(지워지지 않았다).
    expect(tasks.tasksByOwner[ownerId]!.map((t) => t.id), ['t1']);
  });

  test('taskCount는 실제 개수를 돌려준다', () async {
    tasks.tasksByOwner[ownerId] = [
      task(id: 't1', boardId: 'b1'),
      task(id: 't2', boardId: 'b1'),
      task(id: 't3', boardId: 'other'),
    ];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    expect(await viewModel.taskCount('b1'), isA<Ok<int>>());
    expect((await viewModel.taskCount('b1') as Ok<int>).value, 2);
    expect((await viewModel.taskCount('other') as Ok<int>).value, 1);
    expect((await viewModel.taskCount('empty') as Ok<int>).value, 0);
  });

  test('taskCount는 실패를 0으로 위장하지 않고 Error로 드러낸다', () async {
    tasks.tasksByOwner[ownerId] = [task(id: 't1', boardId: 'b1')];

    final viewModel = buildViewModel();
    addTearDown(viewModel.dispose);

    tasks.failWith = Exception('permission-denied');

    final result = await viewModel.taskCount('b1');

    // 과거 버그: permission-denied를 삼켜 0을 돌려주는 바람에 삭제
    // 확인창이 "0개가 함께 삭제됩니다"라고 거짓말했다.
    expect(result, isA<Error<int>>());
    expect(result, isNot(isA<Ok<int>>()));
  });

  test('dispose는 보드 스트림 구독을 끊는다', () async {
    final controlled = _ControlledBoardRepository();
    controlled.boardsByOwner[ownerId] = [board(id: 'b1')];
    addTearDown(controlled.dispose);

    final viewModel = buildViewModel(boardRepository: controlled);
    await viewModel.load.execute();

    expect(
      controlled.allBoards.hasListener,
      isTrue,
      reason: '구독이 실제로 있어야 이 테스트가 공허하지 않다',
    );

    viewModel.dispose();

    // Riverpod의 autoDispose(ref.onDispose(subscription.cancel))가 하던 일을
    // 손으로 해야 한다. 안 끊으면 떠난 화면의 snapshots() 리스너가 계속 돌고,
    // 로그아웃 뒤 permission-denied로 터진다.
    expect(controlled.allBoards.hasListener, isFalse);
  });

  test('load가 진행 중인 채로 dispose해도 터지지 않는다', () async {
    final viewModel = buildViewModel();

    // 로딩 중에 화면을 떠나는 가장 평범한 순서다. _disposed 가드가 없으면
    // dispose된 ChangeNotifier의 notifyListeners가 단정을 깨고, 그 예외가
    // execute() 밖으로 새어 나온다.
    final pending = viewModel.load.execute();
    viewModel.dispose();

    await expectLater(pending, completes);
  });

  group('그룹 드롭다운이 바꾸는 scope', () {
    // Task 12 이전에는 그룹을 보는 동안 무조건 false였다(아래 주석은 그
    // 시절의 근거) — 그룹 보드 생성·공개범위 변경 경로 자체가 없어서,
    // 역할과 무관하게 이 화면에서 할 수 있는 그룹 보드 조작이 없었다.
    // Task 12가 그 경로를 열면서 "My이거나 admin"으로 바뀌었다 —
    // `firestore.rules`가 그룹 보드의 생성·수정·삭제를 admin으로만
    // 제한하므로(Task 6), UI도 같은 문턱을 걸어야 editor·viewer가 버튼을
    // 누른 뒤 조용히 거부당하지 않는다.
    test('canManageBoards는 My이거나 그룹 admin일 때만 true다', () {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);

      expect(viewModel.canManageBoards, isTrue, reason: 'My는 늘 열려 있다');

      groupViewModel.pushState(groupId: 'g1', role: GroupRole.admin);
      expect(viewModel.canManageBoards, isTrue,
          reason: '그룹 admin은 보드를 만들고 고칠 수 있어야 한다 — '
              '규칙이 이미 그렇게 허용한다');

      groupViewModel.pushState(groupId: 'g1', role: GroupRole.editor);
      expect(viewModel.canManageBoards, isFalse,
          reason: 'editor는 그룹 보드를 만들거나 고칠 수 없다 — 규칙이 '
              '거부하는 조작을 버튼으로 내밀면 안 된다');

      groupViewModel.pushState(groupId: 'g1', role: GroupRole.viewer);
      expect(viewModel.canManageBoards, isFalse);

      groupViewModel.pushState(groupId: null, role: null);
      expect(viewModel.canManageBoards, isTrue);
    });

    test('Task 9 필수 검증 4 — 그룹으로 전환하면 이전(My) 보드가 한 프레임도 남지 않는다',
        () async {
      final controlled = _ControlledScopedBoardRepository();
      addTearDown(controlled.dispose);

      final viewModel = buildViewModel(boardRepository: controlled);
      addTearDown(viewModel.dispose);

      controlled.personal.add([board(id: 'personal-1')]);
      await pumpEventQueue();
      expect(viewModel.boards.map((b) => b.id), ['personal-1']);

      // 드롭다운에서 그룹을 고른다 — 역할까지 한 번에 알려주는 보통
      // 경로다.
      groupViewModel.pushState(groupId: 'g1', role: GroupRole.admin);

      // 새 스트림의 첫 이벤트가 오기 전까지는 **빈 목록**이어야 한다.
      // My의 'personal-1'이 여기서 조금이라도 보이면 위반이다 — 이
      // expect는 await 없이, pushState 직후 동기로 확인한다.
      expect(viewModel.boards, isEmpty);

      controlled.group.add([board(id: 'group-1')]);
      await pumpEventQueue();
      expect(viewModel.boards.map((b) => b.id), ['group-1']);

      // 되돌아갈 때도 같다 — 그룹의 'group-1'이 My로 돌아간 뒤에도 남지
      // 않는다.
      groupViewModel.pushState(groupId: null, role: null);
      expect(viewModel.boards, isEmpty);
      controlled.personal.add([board(id: 'personal-2')]);
      await pumpEventQueue();
      expect(viewModel.boards.map((b) => b.id), ['personal-2']);
    });

    test('역할이 아직 로딩 중이면(GroupViewModel.myRole == null) 그룹 쿼리를 열지 않는다',
        () async {
      final controlled = _ControlledScopedBoardRepository();
      addTearDown(controlled.dispose);
      final viewModel = buildViewModel(boardRepository: controlled);
      addTearDown(viewModel.dispose);

      controlled.personal.add([board(id: 'personal-1')]);
      await pumpEventQueue();

      // 그룹은 정해졌지만 역할은 아직 null이다 — GroupViewModel이 myRole을
      // 비동기로 조회하는 중인 상황을 흉내 낸다.
      groupViewModel.pushState(groupId: 'g1', role: null);

      expect(viewModel.boards, isEmpty, reason: '옛 My 보드가 남아 있으면 안 된다');
      expect(
        controlled.group.hasListener,
        isFalse,
        reason: '역할 없는 그룹 쿼리는 minRole 필터를 만들 수 없어 문서 수와 '
            '무관하게 permission-denied다(스파이크 참고) — 역할이 오기 전에는 '
            '구독 자체를 시작하면 안 된다',
      );

      // 역할이 도착했다.
      groupViewModel.pushState(groupId: 'g1', role: GroupRole.editor);
      controlled.group.add([board(id: 'group-1')]);
      await pumpEventQueue();

      expect(viewModel.boards.map((b) => b.id), ['group-1']);
    });

    test(
        'dispose는 GroupViewModel 리스너도 뗀다 — 떠난 화면이 다음 그룹 전환에 반응하지 않는다',
        () async {
      final controlled = _ControlledScopedBoardRepository();
      addTearDown(controlled.dispose);
      final viewModel = buildViewModel(boardRepository: controlled);

      controlled.personal.add([board(id: 'personal-1')]);
      await pumpEventQueue();

      viewModel.dispose();

      // dispose 뒤에 "드롭다운"이 그룹을 바꾼다. 리스너가 제대로 떼어지지
      // 않았다면 이 호출이 떠난 ViewModel의 _onGroupChanged를 불러 새
      // 그룹 구독을 열거나(group.hasListener가 true가 됨), 이미
      // dispose된 ChangeNotifier에 notifyListeners를 호출해 단정
      // 위반으로 터진다. _disposed 가드가 막아주는 것은 그중
      // notifyListeners 단정 위반뿐이다 — 구독을 여는 부작용은 가드
      // 밖이라 그대로 샌다.
      //
      // 이 테스트는 `_groupViewModel.removeListener(_onGroupChanged)`를
      // 지워서 실제로 빨개지는 것을 확인한 뒤(검증 보고서 참고) 되돌린
      // 상태다 — CalendarViewModel의 같은 테스트와 같은 방법이다.
      expect(
        () => groupViewModel.pushState(groupId: 'g1', role: GroupRole.admin),
        returnsNormally,
      );

      expect(
        controlled.group.hasListener,
        isFalse,
        reason: 'dispose 뒤에는 그룹이 바뀌어도 새 구독을 열면 안 된다 — '
            '리스너가 떼어졌다는 뜻이다',
      );
    });
  });

  group('Task 12 — 그룹 보드 생성·공개범위 변경', () {
    const groupId = 'g1';
    final groupOwner = groupOwnerId(groupId);

    test('addBoard는 그룹을 보는 동안 groupOwnerId(groupId)로 그룹 보드를 만든다',
        () async {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      groupViewModel.pushState(groupId: groupId, role: GroupRole.admin);

      await viewModel.addBoard.execute(
        const AddBoardArgs(name: 'Design Sprint', minRole: GroupRole.editor),
      );

      expect(viewModel.addBoard.completed, isTrue);
      final created = boards.boardsByOwner[groupOwner]!.single;
      expect(created.name, 'Design Sprint');
      expect(created.ownerId, groupOwner);
      expect(created.groupId, groupId);
      expect(created.minRole, GroupRole.editor);
      // 개인 보드 목록(ownerId)에는 늘어난 게 없다 — setUp이 심어 둔
      // 'b1' 하나 그대로다.
      expect(boards.boardsByOwner[ownerId]!.map((b) => b.id), ['b1']);
    });

    test('addBoard는 그룹에서 minRole을 안 고르면 viewer로 떨어진다 — 기본은 전체 공개',
        () async {
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      groupViewModel.pushState(groupId: groupId, role: GroupRole.admin);

      await viewModel.addBoard.execute(const AddBoardArgs(name: 'No Role Picked'));

      final created = boards.boardsByOwner[groupOwner]!.single;
      expect(created.minRole, GroupRole.viewer);
    });

    test('changeBoardVisibility는 SetBoardVisibilityUseCase를 거쳐 보드와 태스크를 함께 바꾼다',
        () async {
      boards.boardsByOwner[groupOwner] = [
        Board(
          id: 'gb1',
          name: 'group board',
          ownerId: groupOwner,
          createdAt: DateTime(2026, 10, 1),
          groupId: groupId,
          minRole: GroupRole.viewer,
        ),
      ];
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      groupViewModel.pushState(groupId: groupId, role: GroupRole.admin);

      await viewModel.changeBoardVisibility.execute(
        const ChangeBoardVisibilityArgs(boardId: 'gb1', minRole: GroupRole.admin),
      );

      expect(viewModel.changeBoardVisibility.completed, isTrue);
      expect(boards.boardsByOwner[groupOwner]!.single.minRole, GroupRole.admin);
      // UseCase가 보드보다 먼저 태스크 쪽을 불렀다는 증거 — Repository
      // 대역이 호출을 기록한다(`InMemoryTaskRepository.minRoleUpdateCalls`).
      expect(tasks.minRoleUpdateCalls, [
        (groupId: groupId, boardId: 'gb1', minRole: GroupRole.admin),
      ]);
    });

    test('deleteBoard는 그룹 보드를 지울 때 그 보드 자신의 ownerId를 쓴다 — 개인 ownerId가 아니다',
        () async {
      boards.boardsByOwner[groupOwner] = [
        Board(
          id: 'gb1',
          name: 'group board',
          ownerId: groupOwner,
          createdAt: DateTime(2026, 10, 1),
          groupId: groupId,
          minRole: GroupRole.viewer,
        ),
      ];
      tasks.tasksByOwner[groupOwner] = [
        task(id: 'gt1', boardId: 'gb1'),
      ];
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      groupViewModel.pushState(groupId: groupId, role: GroupRole.admin);
      // `_boardOwnerId`가 `_boards`에서 그룹 보드를 찾으려면, 그룹 구독의
      // 첫 이벤트가 (비동기로) 도착할 때까지 기다려야 한다 — 평범한
      // `test()`라 `pumpEventQueue()`가 안전하다(위젯 바인딩이 없다).
      await pumpEventQueue();

      await viewModel.deleteBoard.execute('gb1');

      expect(viewModel.deleteBoard.completed, isTrue);
      expect(boards.boardsByOwner[groupOwner], isEmpty);
      // 태스크도 같은 ownerId 태그를 봐야 함께 지워진다 — _ownerId(개인
      // uid)를 썼다면 이 쿼리가 아무것도 못 찾아 태스크가 고아로 남는다.
      expect(tasks.tasksByOwner[groupOwner], isEmpty);
    });

    test('taskCount는 그룹 보드를 셀 때도 그 보드의 ownerId를 쓴다', () async {
      boards.boardsByOwner[groupOwner] = [
        Board(
          id: 'gb1',
          name: 'group board',
          ownerId: groupOwner,
          createdAt: DateTime(2026, 10, 1),
          groupId: groupId,
          minRole: GroupRole.viewer,
        ),
      ];
      tasks.tasksByOwner[groupOwner] = [
        task(id: 'gt1', boardId: 'gb1'),
        task(id: 'gt2', boardId: 'gb1'),
      ];
      final viewModel = buildViewModel();
      addTearDown(viewModel.dispose);
      groupViewModel.pushState(groupId: groupId, role: GroupRole.admin);
      await pumpEventQueue();

      final result = await viewModel.taskCount('gb1');

      expect(result, isA<Ok<int>>());
      expect((result as Ok<int>).value, 2);
    });
  });

  // 전체(All) 스코프 — 개인 1 + 그룹 N개의 스트림을 합친다.
  //
  // Firestore는 "개인 OR 그룹"을 한 쿼리로 못 한다. 규칙이 그룹 쿼리에
  // groupId·minRole 필터를 **요구**하기 때문이다(firestore.rules의
  // isGroupDoc 주석 — 규칙이 읽는 필드는 쿼리가 반드시 제약해야 한다).
  // 그래서 합치는 일이 클라이언트 몫이다.
  group('전체 스코프', () {
    late _MultiGroupBoardRepository repo;

    Group g(String id) => Group(
          id: id,
          name: '그룹 $id',
          ownerId: ownerId,
          createdAt: DateTime(2026, 1, 1),
          role: GroupRole.editor,
        );

    Board groupBoard(String id, String groupId, DateTime createdAt) => Board(
          id: id,
          name: id,
          ownerId: 'group:$groupId',
          groupId: groupId,
          minRole: GroupRole.viewer,
          createdAt: createdAt,
        );

    setUp(() {
      repo = _MultiGroupBoardRepository();
    });

    tearDown(() => repo.dispose());

    test('개인 보드와 모든 그룹 보드를 합쳐 createdAt 내림차순으로 준다', () async {
      groupViewModel.pushGroups([g('g1'), g('g2')]);
      groupViewModel.pushScope(const AllScope());
      final viewModel = buildViewModel(boardRepository: repo);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      repo.personal.add([board(id: '개인', createdAt: DateTime(2026, 1, 2))]);
      repo.controllerFor('g1')
          .add([groupBoard('A보드', 'g1', DateTime(2026, 1, 3))]);
      repo.controllerFor('g2')
          .add([groupBoard('B보드', 'g2', DateTime(2026, 1, 1))]);
      await pumpEventQueue();

      expect(viewModel.boards.map((b) => b.id), ['A보드', '개인', 'B보드'],
          reason: '세 출처가 하나의 목록으로 섞이고 최신순으로 정렬된다');
    });

    test('한 출처만 갱신돼도 나머지는 그대로 남는다', () async {
      groupViewModel.pushGroups([g('g1')]);
      groupViewModel.pushScope(const AllScope());
      final viewModel = buildViewModel(boardRepository: repo);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      repo.personal.add([board(id: '개인', createdAt: DateTime(2026, 1, 2))]);
      repo.controllerFor('g1')
          .add([groupBoard('팀보드', 'g1', DateTime(2026, 1, 1))]);
      await pumpEventQueue();
      expect(viewModel.boards.length, 2);

      // 그룹 스트림만 다시 흐른다 — 개인 보드가 사라지면 안 된다.
      repo.controllerFor('g1').add([
        groupBoard('팀보드', 'g1', DateTime(2026, 1, 1)),
        groupBoard('팀보드2', 'g1', DateTime(2026, 1, 4)),
      ]);
      await pumpEventQueue();

      expect(viewModel.boards.map((b) => b.id), ['팀보드2', '개인', '팀보드'],
          reason: '출처별 최신 스냅샷을 각각 들고 있어야 한다 — 마지막에 '
              '흐른 스트림으로 목록을 통째로 덮으면 다른 출처가 사라진다');
    });

    test('그룹이 하나 늘면 그 그룹만 추가로 구독한다', () async {
      groupViewModel.pushGroups([g('g1')]);
      groupViewModel.pushScope(const AllScope());
      final viewModel = buildViewModel(boardRepository: repo);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();
      expect(repo.watchGroupBoardsCallCount, 1);

      groupViewModel.pushGroups([g('g1'), g('g2')]);
      await pumpEventQueue();

      expect(repo.watchGroupBoardsCallCount, 2,
          reason: 'g1 구독은 그대로 두고 g2만 연다 — 전부 다시 열면 화면이 '
              '깜빡이고 읽기 비용이 두 배가 된다');
    });

    test('전체에서 My로 바꾸면 그룹 구독이 끊기고 그룹 보드가 사라진다', () async {
      groupViewModel.pushGroups([g('g1')]);
      groupViewModel.pushScope(const AllScope());
      final viewModel = buildViewModel(boardRepository: repo);
      addTearDown(viewModel.dispose);
      await pumpEventQueue();

      repo.personal.add([board(id: '개인', createdAt: DateTime(2026, 1, 2))]);
      repo.controllerFor('g1')
          .add([groupBoard('팀보드', 'g1', DateTime(2026, 1, 1))]);
      await pumpEventQueue();
      expect(viewModel.boards.length, 2, reason: '비공허성 — 정말로 섞여 있었다');

      groupViewModel.pushScope(const MyScope());
      await pumpEventQueue();
      repo.personal.add([board(id: '개인', createdAt: DateTime(2026, 1, 2))]);
      await pumpEventQueue();

      expect(viewModel.boards.map((b) => b.id), ['개인']);
      expect(repo.controllerFor('g1').hasListener, isFalse,
          reason: '스코프를 좁혔는데 그룹 리스너가 남아 있으면 읽기 비용이 '
              '계속 나간다');
    });

    test('dispose는 모든 출처의 구독을 끊는다', () async {
      groupViewModel.pushGroups([g('g1'), g('g2')]);
      groupViewModel.pushScope(const AllScope());
      final viewModel = buildViewModel(boardRepository: repo);
      await pumpEventQueue();

      expect(repo.personal.hasListener, isTrue);
      expect(repo.controllerFor('g1').hasListener, isTrue);
      expect(repo.controllerFor('g2').hasListener, isTrue);

      viewModel.dispose();

      expect(repo.personal.hasListener, isFalse);
      expect(repo.controllerFor('g1').hasListener, isFalse);
      expect(repo.controllerFor('g2').hasListener, isFalse);
    });
  });
}
