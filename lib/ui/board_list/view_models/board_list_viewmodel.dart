import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import '../../../domain/use_cases/group/set_board_visibility_use_case.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';
import '../../group/view_models/group_viewmodel.dart';

/// [BoardListViewModel.addBoard]의 인자 묶음.
///
/// [minRole]은 그룹을 보는 동안만 뜻이 있다 — My(개인)에서는 무시된다.
/// 이것을 "개인용 `addBoard`"와 "그룹용 `addGroupBoard`" 두 Command로
/// 쪼개지 않은 이유: 그러면 화면이 "지금 개인인가 그룹인가"를 또 한 번
/// 판단해 올바른 Command를 골라야 하는데, 그 판단은 이미
/// [GroupViewModel.selectedGroupId] 하나가 하고 있다(앱 전역 단일
/// 진실) — 여기서 또 판단점을 만들면 둘이 어긋날 길이 생긴다. 그래서
/// Command는 하나로 두고, **어느 Repository 메서드를 부를지**는
/// [_addBoard]가 그 하나의 진실을 보고 고른다.
@immutable
class AddBoardArgs {
  const AddBoardArgs({required this.name, this.minRole, this.target});

  final String name;

  /// 어디에 만들 것인가. null이면 **지금 보고 있는 스코프**다.
  ///
  /// 전체(All)를 보는 동안에만 쓰인다 — 그때는 "지금 보고 있는 것"이
  /// 개인과 그룹 여럿을 한꺼번에 가리켜서 대상이 자명하지 않다. My나
  /// 그룹 하나를 보고 있으면 대상이 하나뿐이라 다이얼로그가 묻지 않고
  /// null을 넘긴다.
  final BoardScope? target;

  /// 그룹 보드 생성에만 쓴다. null이면(개인 보드, 또는 다이얼로그가
  /// 고르게 하지 않은 경우) [_addBoard]가 `GroupRole.viewer`로 떨어뜨린다
  /// — "생성 시 minRole을 고르게 한다. 기본은 viewer(전체 공개)"라는
  /// 계획서의 계약이다.
  final GroupRole? minRole;
}

/// [BoardListViewModel.renameBoard]의 인자 묶음.
///
/// [Command1]이 인자를 하나만 받기 때문에 존재한다. 레코드가 아니라 클래스인
/// 이유는 이름이 붙은 타입이어야 뷰에서 `RenameBoardArgs(...)`로 읽히고,
/// 같은 타입 두 개(String, String)를 위치로 섞어 넣을 수 없기 때문이다 —
/// `(boardId, name)`을 뒤집어 넣는 버그가 타입으로 막히지 않는다.
@immutable
class RenameBoardArgs {
  const RenameBoardArgs({required this.boardId, required this.name});

  final String boardId;
  final String name;
}

/// [BoardListViewModel.changeBoardColor]의 인자 묶음.
///
/// [RenameBoardArgs]와 같은 이유로 존재한다. [colorValue]가 null이면 색을
/// **지운다** — "안 넘김"이 아니다. 지우면 해시 폴백으로 돌아간다.
@immutable
class ChangeBoardColorArgs {
  const ChangeBoardColorArgs({required this.boardId, required this.colorValue});

  final String boardId;
  final int? colorValue;
}

/// [BoardListViewModel.changeBoardVisibility]의 인자 묶음.
///
/// [RenameBoardArgs]와 같은 이유로 존재한다. **그룹 보드에만 뜻이 있다**
/// — 개인 보드는 역할 개념이 없어 이 Command 자체가 UI에 노출되지 않는다
/// ([canManageBoards]·[isGroupContext] 참고).
@immutable
class ChangeBoardVisibilityArgs {
  const ChangeBoardVisibilityArgs({
    required this.boardId,
    required this.minRole,
  });

  final String boardId;
  final GroupRole minRole;
}

/// 보드 목록 화면의 상태와 명령.
///
/// 공식 아키텍처로 넘어온 두 번째 화면이다. 예전에는 화면 트리가
/// `boardListProvider`(목록 + 네 가지 쓰기)와 `boardColorProvider`를 각각
/// 읽었는데, 그 둘이 전부 여기로 들어왔다 — 색은 순수 함수
/// `boardColorOf`가 되어 Riverpod을 벗어났다.
///
/// 로딩·오류 상태를 **화면이 들고 있지 않다** — [Command]가 들고 있다.
/// 그래서 뷰에는 `_isLoading`도 `_error`도 없고, 실패 처리는 try/catch가
/// 아니라 `command.error`를 읽는 일이 된다.
///
/// `boardNameProvider`/`boardOptionsProvider`는 아직 Riverpod에 남아 있다 —
/// 캘린더 라우트가 그 둘을 읽고 있고, 그 라우트는 다음 Task의 몫이다.
class BoardListViewModel extends ChangeNotifier {
  BoardListViewModel({
    required BoardRepository boardRepository,
    required TaskRepository taskRepository,
    required DeleteBoardWithTasksUseCase deleteBoardUseCase,
    required SetBoardVisibilityUseCase setBoardVisibilityUseCase,
    required GroupViewModel groupViewModel,
    required String ownerId,
  })  : _boardRepository = boardRepository,
        _taskRepository = taskRepository,
        _deleteBoardUseCase = deleteBoardUseCase,
        _setBoardVisibilityUseCase = setBoardVisibilityUseCase,
        _groupViewModel = groupViewModel,
        _ownerId = ownerId {
    load = Command0(_load);
    addBoard = Command1(_addBoard);
    renameBoard = Command1(_renameBoard);
    changeBoardColor = Command1(_changeBoardColor);
    changeBoardVisibility = Command1(_changeBoardVisibility);
    deleteBoard = Command1(_deleteBoard);

    // 앱 전역 그룹 선택을 듣는다 — 드롭다운이 그룹을 바꾸면(또는 내가
    // 보고 있던 그룹에서 추방돼 조용히 My로 떨어지면) 이 화면이 다른
    // 컬렉션을 구독해야 한다. dispose에서 반드시 뗀다: 이 리스너는 이
    // 화면보다 오래 사는 앱 전역 ChangeNotifier(`GroupViewModel`)에 달려
    // 있어서, 떼지 않으면 떠난 화면의 콜백이 다음 그룹 전환 때도 불려
    // `_resubscribeBoards`가 새 Firestore 구독을 열고, `_notify`가 막는
    // 것은 그중 notifyListeners 단정 위반뿐이다 — 구독 자체는 계속 새로
    // 열리며 샌다. `CalendarViewModel`/`KanbanViewModel`이 `PeriodScopeViewModel`에
    // 거는 것과 같은 패턴이고 같은 이유다.
    _groupViewModel.addListener(_onGroupChanged);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    _resubscribeBoards();
  }

  final BoardRepository _boardRepository;

  /// [taskCount] 하나 때문에 들고 있다. 삭제 확인창이 "몇 개가 함께
  /// 지워지는지"를 보여주려면 보드 밖의 데이터를 읽어야 한다.
  final TaskRepository _taskRepository;

  /// 보드 삭제는 Repository 둘을 걸치므로 UseCase가 조합한다 —
  /// ViewModel이 두 Repository를 직접 순서대로 부르면 "태스크부터 지운다"는
  /// 규칙이 화면 코드에 흩어진다.
  final DeleteBoardWithTasksUseCase _deleteBoardUseCase;

  /// 보드 공개범위 변경은 Repository 셋(보드·태스크·히스토리)을 걸치므로
  /// UseCase가 조합한다 — 위 [_deleteBoardUseCase]와 같은 이유. **태스크·
  /// 히스토리가 먼저, 보드가 마지막**이라는 순서는 이 ViewModel이 아니라
  /// `SetBoardVisibilityUseCase`가 보장한다.
  final SetBoardVisibilityUseCase _setBoardVisibilityUseCase;

  /// 지금 보고 있는 그룹의 단일 진실. 이 화면의 주인이 아니다 — 주인은
  /// 앱 전역 하나뿐이고(`GroupViewModel`의 머리말), 이 화면은 그것을
  /// 듣기만 한다.
  final GroupViewModel _groupViewModel;

  final String _ownerId;
  final Logger _log = Logger('BoardListViewModel');

  /// 지금 열려 있는 보드 구독들, **출처별로**.
  ///
  /// 키는 개인이 `'my'`, 그룹이 `'group:<gid>'`다. 하나였던 것이 맵이 된
  /// 이유는 전체(All) 스코프다 — Firestore는 "개인 OR 그룹"을 한 쿼리로
  /// 할 수 없고(규칙이 그룹 쿼리에 `groupId`·`minRole` 필터를 요구한다,
  /// `firestore.rules`의 `isGroupDoc` 주석), 그래서 개인 1개 + 그룹당 1개를
  /// 열어 클라이언트에서 합친다.
  final Map<String, StreamSubscription<List<Board>>> _subscriptions = {};

  /// 출처별 **최신 스냅샷**. [_boards]는 이것들을 합쳐 만든다.
  ///
  /// 출처마다 따로 들고 있어야 하는 이유: 한 출처의 스트림이 흐를 때
  /// 그 목록으로 전체를 덮으면 다른 출처의 보드가 사라진다. 그룹 보드가
  /// 하나 추가됐을 뿐인데 개인 보드가 화면에서 없어지는 식이다.
  final Map<String, List<Board>> _boardsBySource = {};

  /// 각 그룹 출처가 **어떤 역할로** 열렸는가. 역할이 바뀌면 그 쿼리의
  /// `minRole` whereIn 인자가 달라지므로 구독을 다시 열어야 한다 —
  /// 키만 보면 "이미 열려 있다"고 판단해 강등·승격이 반영되지 않는다.
  /// 개인 출처는 null을 담는다.
  final Map<String, GroupRole?> _roleByKey = {};

  /// 개인 보드 출처의 키. 그룹 키는 [_groupSourcePrefix] + 그룹 id라
  /// 이것과 충돌하지 않는다.
  static const String _mySourceKey = 'my';
  static const String _groupSourcePrefix = 'group:';

  // 예전에는 "지금 반영 중인 scope의 지문"(`_subscribedScopeKey`) 문자열
  // 하나로 구독 재개 여부를 판단했다. 전체 스코프가 생기면서 구독이
  // 여럿이 되자 지문 하나로는 "무엇이 열려 있고 무엇이 더 필요한가"를
  // 표현할 수 없게 됐다 — 그 역할은 이제 [_subscriptions]의 키 집합과
  // [_roleByKey]가 함께 맡는다(둘을 비교하는 곳은 [_resubscribeBoards]
  // 하나뿐이다).

  /// 목록 전체를 다시 읽는다. 재시도 버튼도 이 명령을 그대로 쓴다 —
  /// 옛 `ref.invalidate(boardListProvider)`가 하던 일이 ViewModel에서는
  /// "load를 다시 실행한다"와 같아져서 별도 명령이 필요 없다.
  late final Command0<void> load;

  /// 보드를 만든다. id는 Firestore가 발급하고, 만들어진 보드는 버린다 —
  /// 목록은 스트림이 가져온다. My인지 그룹인지는 이 Command가 묻지 않는다
  /// — [AddBoardArgs]의 dartdoc 참고.
  late final Command1<void, AddBoardArgs> addBoard;

  /// 이름만 바꾼다. 색은 [changeBoardColor]가 따로 받는다 — Repository가
  /// 둘을 쪼갠 이유(한 호출에 합치면 이름만 고치는 편집이 색을 지울 수
  /// 있다)가 ViewModel에서 다시 합쳐지면 안 된다.
  late final Command1<void, RenameBoardArgs> renameBoard;
  late final Command1<void, ChangeBoardColorArgs> changeBoardColor;

  /// 그룹 보드의 공개범위(`minRole`)를 바꾼다. **태스크·히스토리 일괄
  /// 수정을 거친다** — `SetBoardVisibilityUseCase`의 머리말이 그 순서의
  /// 근거다. 개인 보드에는 쓰지 않는다(역할 개념이 없다).
  late final Command1<void, ChangeBoardVisibilityArgs> changeBoardVisibility;

  /// 보드와 그 보드의 태스크를 함께 지운다. 태스크 삭제가 실패하면 보드는
  /// 남는다 — 그 순서는 [DeleteBoardWithTasksUseCase]가 보장한다.
  late final Command1<void, String> deleteBoard;

  List<Board> _boards = const [];
  bool _disposed = false;

  /// 화면에 그릴 보드. 최신순은 Repository가 정한다.
  List<Board> get boards => List.unmodifiable(_boards);

  /// 이 화면에서 보드를 더하거나 이름·색·공개범위를 바꾸거나 지울 수
  /// 있는가.
  ///
  /// My(개인)에서는 늘 true다 — 역할 개념이 없으니 누구에게나 열려
  /// 있다. 그룹에서는 **admin일 때만** true다 — `firestore.rules`가
  /// 그룹 보드의 생성·수정(공개범위 포함)·삭제를 admin으로만 제한하므로
  /// (Task 6), 여기서 더 느슨하게 열면 editor·viewer가 버튼을 누른 뒤
  /// 조용히 거부당한다 — 거부당하는 조작은 버그처럼 보인다.
  ///
  /// Task 9까지는 그룹을 보는 동안 무조건 false였다 — 그 시점에는 그룹
  /// 보드 생성·공개범위 변경 경로 자체가 없어서, 역할과 무관하게 이
  /// 화면에서 할 수 있는 그룹 보드 조작이 없었다. Task 12가 그 경로를
  /// 열면서 이 조건이 "My이거나 admin"으로 바뀌었다.
  bool get canManageBoards {
    final groupId = _groupViewModel.selectedGroupId;
    if (groupId == null) return true;
    return _groupViewModel.myRole == GroupRole.admin;
  }

  /// 지금 그룹을 보고 있는가. [canManageBoards]가 이미 (My이거나 admin인
  /// 그룹)으로 걸러 주므로, 이 화면에 보드 추가·수정 UI가 보이는 동안
  /// 이 값이 true면 반드시 **그룹 보드** 경로다 — 다이얼로그(`board_add_
  /// button.dart`·`board_dialogs.dart`)가 이 값으로 공개범위 선택 UI를
  /// 보여줄지 정한다. ViewModel 안에서 `_groupViewModel`을 직접 참조하지
  /// 않도록 화면에 내주는 자리다.
  bool get isGroupContext => _groupViewModel.selectedGroupId != null;

  /// 한 보드의 태스크 수.
  ///
  /// [Command]가 아니다 — 삭제 확인창이 **열리기 전에** 결과를 await해서
  /// 문구를 정하는 값이고, 화면에 running/error를 그리지 않는다. Command로
  /// 감싸면 뷰가 쓸 일 없는 상태를 들여다보게 되고, 두 보드의 확인창을
  /// 연달아 열면 재진입 방어에 막혀 두 번째가 조용히 아무 값도 못 받는다.
  ///
  /// 실패를 0으로 바꾸지 않는다 — 과거에 permission-denied를 삼켜 0을
  /// 돌려주는 바람에 확인창이 "0개가 함께 삭제됩니다"라고 거짓말했다.
  /// 호출부는 [Error]를 받으면 숫자 없이 안내한다.
  ///
  /// `ownerId`는 [_boardOwnerId]가 고른다 — 그룹 보드의 태스크는
  /// `"group:<gid>"`로 쓰여 있다. 안 맞추면 그룹 보드를 지울 때 확인창이
  /// 항상 "0개"로 거짓말한다.
  Future<Result<int>> taskCount(String boardId) => _taskRepository.countByBoard(
        ownerId: _boardOwnerId(boardId),
        boardId: boardId,
      );

  /// [boardId]로 지금 화면이 들고 있는 [Board]를 찾아 그 `ownerId`를
  /// 그대로 쓴다 — 개인 보드든 그룹 보드든, Repository가 이미 올바른
  /// 모양(`uid` 또는 `"group:<gid>"`)으로 적어 둔 값이다. [_ownerId]
  /// (이 ViewModel의 개인 uid)로 **다시 조립하지 않는다** — 그러면
  /// `"group:"` 접두사를 만드는 자리가 `groupOwnerId` 하나뿐이어야
  /// 한다는 계약을 지키려고 이 ui/ 레이어가 data/services/를 import해야
  /// 하는데, 그건 아키텍처 규칙이 막는다. 목록에 없으면(스트림이 아직
  /// 안 왔거나 이미 지워진 경우) 개인 [_ownerId]로 떨어진다 — 틀릴 수
  /// 있는 값이지만, 그 경우 호출부(Repository)가 not-found로 거부하므로
  /// 조용히 남의 데이터를 긁지는 않는다.
  String _boardOwnerId(String boardId) {
    for (final board in _boards) {
      if (board.id == boardId) return board.ownerId;
    }
    return _ownerId;
  }

  @override
  void dispose() {
    // 손으로 끊는다 — 옛 `ref.onDispose(subscription.cancel)`의 자리다.
    // 흘려두면 떠난 화면의 snapshots() 리스너가 계속 돌고, 로그아웃 직후
    // 그 리스너가 permission-denied로 터진다.
    // 전체 스코프에서는 구독이 여럿이다 — 하나라도 남으면 떠난 화면의
    // 리스너가 계속 돈다.
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    // 앱 전역 `GroupViewModel`의 리스너도 뗀다 — 생성자의 주석 참고.
    _groupViewModel.removeListener(_onGroupChanged);
    _disposed = true;

    // 명령들은 dispose하지 않는다 — 다이얼로그가 ViewModel보다 오래 살 수
    // 있고(바깥 탭으로 닫히기 전에 라우터가 refresh하는 경우), 그 다이얼로그가
    // 실행하는 명령이 dispose되어 있으면 Command 자신의 notifyListeners에서
    // 단정 위반으로 터진다. 칸반의 Undo SnackBar와 같은 이유다.
    super.dispose();
  }

  /// dispose 뒤에는 알리지 않는다.
  ///
  /// 진행 중인 비동기 콜백이 화면보다 오래 살 수 있다 — 로딩 중에 화면을
  /// 떠나면 [load]의 Future가 dispose 뒤에 끝난다. dispose된
  /// `ChangeNotifier`의 `notifyListeners()`는 단정을 깨고, 그 예외는
  /// 아무도 await하지 않는 Future 위에서 터진다.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  /// 출처 [key]의 새 스냅샷이 왔다. 그 출처만 갈아 끼우고 전부 합친다.
  void _onBoards(String key, List<Board> boards) {
    if (_disposed) return;
    _boardsBySource[key] = boards;
    _recombine();
  }

  /// 출처별 최신 스냅샷을 하나의 목록으로 합친다.
  ///
  /// **정렬은 여기서 한 번만 한다.** 각 스트림은 이미 `createdAt` 내림차순
  /// 이지만, 서로 다른 출처를 이어 붙이면 그 순서가 깨진다 — 합친 뒤 다시
  /// 정렬해야 "최신 보드가 위"라는 규칙이 전체 스코프에서도 성립한다.
  void _recombine() {
    final merged = <Board>[
      for (final boards in _boardsBySource.values) ...boards,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _boards = merged;
    _notify();
  }

  /// 스트림 실패는 로그만 남기고 마지막 목록을 유지한다.
  ///
  /// 명령의 실패와 섞지 않는다 — 뷰의 오류 표시는 [load]의 결과를 보고,
  /// 재시도도 [load]가 받는다. 스트림이 회복하면 다음 이벤트로 알아서
  /// 되돌아온다.
  void _onStreamError(String key, Object error, StackTrace stackTrace) {
    _log.warning(
      'board stream failed (source=$key, owner=$_ownerId)',
      error,
      stackTrace,
    );
  }

  void _onGroupChanged() => _resubscribeBoards();

  /// 지금 그룹 선택에 맞는 보드 구독을 연다. scope가 바뀌지 않았으면
  /// 아무것도 하지 않는다([_subscribedScopeKey]의 머리말).
  ///
  /// **scope가 바뀌면 옛 구독을 끊고 목록부터 비운다.** 새 스트림의 첫
  /// 이벤트가 오기 전까지 옛 그룹(또는 My)의 보드가 화면에 남아 있으면
  /// 안 된다 — Task 9 필수 검증 4. 다음 [_onBoards] 호출이 그 빈 목록을
  /// 채운다.
  /// 지금 스코프가 필요로 하는 구독들 — 키와 그 키의 역할.
  ///
  /// 개인은 `'my'`에 null 역할, 그룹은 `'group:<gid>'`에 그 그룹에서의 내
  /// 역할이다.
  ///
  /// **역할을 모르는 그룹은 뺀다.** `minRole` 필터 없는 그룹 쿼리는 문서
  /// 수와 무관하게 permission-denied다(규칙 스파이크 참고) — 역할이 오면
  /// `GroupViewModel`이 `notifyListeners`로 다시 불러주므로
  /// ([_onGroupChanged]) 그때 열린다.
  ///
  /// 전체에서 그룹별 역할은 `Group.role`에서 읽는다 — `watchMyGroups`가
  /// 멤버 문서에서 이미 실어 보낸 값이라 추가 조회가 없다(`Group.role`의
  /// dartdoc).
  Map<String, GroupRole?> _wantedSources() {
    final scope = _groupViewModel.scope;
    switch (scope) {
      case MyScope():
        return {_mySourceKey: null};
      case GroupScope(:final id):
        final role = _groupViewModel.myRole;
        return role == null ? {} : {'group:$id': role};
      case AllScope():
        return {
          _mySourceKey: null,
          for (final group in _groupViewModel.myGroups)
            if (group.role != null) 'group:${group.id}': group.role,
        };
    }
  }

  /// 지금 스코프에 맞게 구독 집합을 맞춘다 — **없는 것만 열고 남는 것만
  /// 닫는다.**
  ///
  /// 전부 끊었다 다시 여는 쪽이 코드는 짧지만, 전체 스코프에서 그룹이
  /// 하나 늘 때마다 모든 스트림이 다시 열려 화면이 깜빡이고 읽기 비용이
  /// 두 배가 된다. 그룹 목록은 `watchMyGroups` 스냅샷마다 흐르므로 이
  /// 경로는 자주 탄다.
  ///
  /// **사라진 출처의 보드는 즉시 걷어낸다.** 그룹에서 빠졌는데 그 그룹의
  /// 보드가 화면에 남아 있으면 안 된다 — Task 9 필수 검증 4를 출처 단위로
  /// 적용한 것이다.
  void _resubscribeBoards() {
    final wanted = _wantedSources();

    var changed = false;

    // 남는 것부터 닫는다. 닫고 열어야 같은 키를 다시 여는 경우(역할 변경)에
    // 리스너가 겹치지 않는다.
    for (final key in _subscriptions.keys.toList()) {
      if (wanted.containsKey(key) && _roleByKey[key] == wanted[key]) continue;
      _subscriptions.remove(key)?.cancel();
      _boardsBySource.remove(key);
      _roleByKey.remove(key);
      changed = true;
    }

    for (final entry in wanted.entries) {
      if (_subscriptions.containsKey(entry.key)) continue;
      _roleByKey[entry.key] = entry.value;
      _subscriptions[entry.key] = _streamFor(entry.key, entry.value).listen(
        (boards) => _onBoards(entry.key, boards),
        onError: (Object e, StackTrace s) => _onStreamError(entry.key, e, s),
      );
      changed = true;
    }

    if (changed) _recombine();
  }

  /// 카드마다 소속(내 보드 / 그룹 이름)을 보여줘야 하는가.
  ///
  /// **전체(All)일 때만 참이다.** My나 그룹 하나를 보고 있을 때는 목록의
  /// 모든 보드가 같은 소속이라 배지가 같은 말을 반복하는 소음이 된다.
  /// 전체에서는 반대로 배지가 없으면 이름이 같은 보드 둘을 구별할 방법이
  /// 아예 없다.
  bool get showsScopeBadge => _groupViewModel.scope is AllScope;

  /// 새 보드를 만들 수 있는 그룹들 — **내가 admin인 것만.**
  ///
  /// 규칙이 그룹 보드 생성을 `hasRole(gid, 'admin')`으로 막는다
  /// (`firestore.rules`). editor·viewer 그룹을 대상 목록에 넣으면 고른
  /// 뒤에야 permission-denied로 실패한다 — 고를 수 없게 하는 쪽이 낫다.
  List<Group> get boardCreatableGroups => [
        for (final group in _groupViewModel.myGroups)
          if (group.role == GroupRole.admin) group,
      ];

  /// [groupId]의 그룹 이름. 모르면 null이다.
  ///
  /// 문구("내 보드")를 여기서 만들지 않는다 — 번역은 화면의 몫이다.
  /// 이 ViewModel은 "그 id의 이름이 무엇인가"만 답한다.
  String? groupNameOf(String groupId) {
    for (final group in _groupViewModel.myGroups) {
      if (group.id == groupId) return group.name;
    }
    return null;
  }

  /// 출처 키 하나에 해당하는 스트림.
  Stream<List<Board>> _streamFor(String key, GroupRole? role) {
    if (key == _mySourceKey) return _boardRepository.watchAll(ownerId: _ownerId);
    final groupId = key.substring(_groupSourcePrefix.length);
    return _boardRepository.watchGroupBoards(groupId: groupId, myRole: role!);
  }

  Future<Result<void>> _load() async {
    if (_groupViewModel.selectedGroupId != null) {
      // 그룹을 보는 동안은 1회성 전체 로드 API가 없다 — Task 7이 그룹
      // 범위에는 실시간 watch만 더했다(`BoardRepository.watchGroupBoards`).
      // 그 구독이 이미 [_resubscribeBoards]로 열려 있으므로, 여기서는
      // "로딩이 끝났다"는 Command 상태만 맞춰 준다 — 재시도 버튼을 눌러도
      // 그룹 화면에서 추가로 할 일이 없다.
      return const Result.ok(null);
    }

    final result = await _boardRepository.loadAll(ownerId: _ownerId);
    switch (result) {
      case Ok(:final value):
        _boards = value;
        _notify();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// 만들어진 보드는 버린다 — 목록은 스트림이 가져온다.
  ///
  /// **개인/그룹 판단은 [_groupViewModel] 하나만 본다** — 호출부(버튼·
  /// 다이얼로그)가 "지금 어느 쪽인지"를 따로 판단해 다른 메서드를
  /// 고르게 하면, 그 판단이 한 번이라도 어긋나는 순간 그룹을 보면서
  /// 추가한 보드가 조용히 개인 보드로 잘못 생긴다(Task 9가 애초에
  /// 이 화면의 보드 조작을 가렸던 이유이기도 하다) — `canManageBoards`가
  /// 이미 admin만 여기 닿게 막으므로, 그룹일 때 이 메서드가 할 일은
  /// "어떤 ownerId를 쓸지"뿐이고 그 답은 항상 `groupOwnerId(groupId)`다.
  Future<Result<void>> _addBoard(AddBoardArgs args) async {
    // 대상을 명시적으로 받았으면 그것이 우선이다(전체 스코프에서
    // 다이얼로그가 고르게 한다). 아니면 지금 보고 있는 스코프 — My와
    // 전체는 둘 다 `groupId`가 null이라 개인 보드가 된다.
    //
    // `args.target?.groupId ?? ...`로 쓰지 않는 이유: 대상이 `MyScope`일
    // 때도 `groupId`가 null이라, `??`를 쓰면 "개인에 만들어 달라"는
    // 명시적 선택이 지금 보고 있는 그룹으로 덮인다.
    final scope = args.target ?? _groupViewModel.scope;
    final groupId = scope.groupId;
    final result = groupId == null
        ? await _boardRepository.add(ownerId: _ownerId, name: args.name)
        : await _boardRepository.addGroupBoard(
            // ownerId는 넘기지 않는다 — `"group:"` 접두사 조립은
            // `BoardRepository.addGroupBoard`의 dartdoc이 설명하는 이유로
            // Repository 구현 안에서 한다(이 ViewModel은 ui/ 레이어라
            // 그 접두사를 만드는 `groupOwnerId`를 import할 수 없다).
            groupId: groupId,
            name: args.name,
            // 생성 시 고르게 하되, 안 골랐으면(또는 호출부가 null을
            // 넘겼으면) viewer — "기본은 viewer(전체 공개)"라는 계획서의
            // 계약.
            minRole: args.minRole ?? GroupRole.viewer,
          );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _renameBoard(RenameBoardArgs args) =>
      _boardRepository.rename(boardId: args.boardId, name: args.name);

  Future<Result<void>> _changeBoardColor(ChangeBoardColorArgs args) =>
      _boardRepository.changeColor(
        boardId: args.boardId,
        colorValue: args.colorValue,
      );

  /// `SetBoardVisibilityUseCase`를 거친다. 직접
  /// `_boardRepository.changeMinRole`을 부르면 그 보드의 태스크·히스토리는
  /// 옛 공개범위로 남아 권한 누수가 된다 — UseCase 머리말 참고.
  ///
  /// [_groupViewModel.selectedGroupId]가 null일 수 없다고 가정한다 —
  /// 이 Command는 그룹 보드의 편집 다이얼로그에서만 노출된다
  /// ([isGroupContext] 참고). null이면(화면이 그 계약을 어겼다는 뜻)
  /// 조용히 성공한 척하지 않고 오류로 알린다.
  Future<Result<void>> _changeBoardVisibility(
    ChangeBoardVisibilityArgs args,
  ) async {
    final groupId = _groupViewModel.selectedGroupId;
    if (groupId == null) {
      return Result.error(
        Exception('개인 보드는 공개범위를 바꿀 수 없다 — groupId가 없다'),
      );
    }
    return _setBoardVisibilityUseCase(
      groupId: groupId,
      boardId: args.boardId,
      minRole: args.minRole,
    );
  }

  /// Repository의 `delete`를 직접 부르지 **않는다**. 직접 부르면 태스크
  /// 삭제가 실패해도 보드가 사라져, 어떤 화면에서도 읽을 수 없는 고아
  /// 태스크가 영원히 남는다.
  ///
  /// `ownerId`는 [_boardOwnerId]가 고른다 — 그룹 보드의 태스크·히스토리는
  /// `"group:<gid>"`로 쓰여 있으므로, 여기서 개인 [_ownerId]를 그대로
  /// 쓰면 그룹 보드를 지울 때 `deleteByBoard`의 쿼리가 아무것도 찾지
  /// 못해 태스크·히스토리가 고아로 남는다.
  Future<Result<void>> _deleteBoard(String boardId) => _deleteBoardUseCase(
        ownerId: _boardOwnerId(boardId),
        boardId: boardId,
      );
}
