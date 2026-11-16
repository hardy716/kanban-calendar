import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/board/board_repository.dart';
import '../../../data/repositories/task/task_repository.dart';
import '../../../domain/models/board/board.dart';
import '../../../domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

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
    required String ownerId,
  })  : _boardRepository = boardRepository,
        _taskRepository = taskRepository,
        _deleteBoardUseCase = deleteBoardUseCase,
        _ownerId = ownerId {
    load = Command0(_load);
    addBoard = Command1(_addBoard);
    renameBoard = Command1(_renameBoard);
    changeBoardColor = Command1(_changeBoardColor);
    deleteBoard = Command1(_deleteBoard);

    // 구독은 생성자에서 시작한다 — 쓰기 결과가 스트림으로 돌아오므로,
    // load가 끝나기 전에 끊겨 있으면 첫 쓰기의 결과를 놓친다.
    _subscription = _boardRepository
        .watchAll(ownerId: _ownerId)
        .listen(_onBoards, onError: _onStreamError);
  }

  final BoardRepository _boardRepository;

  /// [taskCount] 하나 때문에 들고 있다. 삭제 확인창이 "몇 개가 함께
  /// 지워지는지"를 보여주려면 보드 밖의 데이터를 읽어야 한다.
  final TaskRepository _taskRepository;

  /// 보드 삭제는 Repository 둘을 걸치므로 UseCase가 조합한다 —
  /// ViewModel이 두 Repository를 직접 순서대로 부르면 "태스크부터 지운다"는
  /// 규칙이 화면 코드에 흩어진다.
  final DeleteBoardWithTasksUseCase _deleteBoardUseCase;

  final String _ownerId;
  final Logger _log = Logger('BoardListViewModel');

  late final StreamSubscription<List<Board>> _subscription;

  /// 목록 전체를 다시 읽는다. 재시도 버튼도 이 명령을 그대로 쓴다 —
  /// 옛 `ref.invalidate(boardListProvider)`가 하던 일이 ViewModel에서는
  /// "load를 다시 실행한다"와 같아져서 별도 명령이 필요 없다.
  late final Command0<void> load;

  /// 보드 이름만 받는다. id는 Firestore가 발급하고, 만들어진 보드는
  /// 버린다 — 목록은 스트림이 가져온다.
  late final Command1<void, String> addBoard;

  /// 이름만 바꾼다. 색은 [changeBoardColor]가 따로 받는다 — Repository가
  /// 둘을 쪼갠 이유(한 호출에 합치면 이름만 고치는 편집이 색을 지울 수
  /// 있다)가 ViewModel에서 다시 합쳐지면 안 된다.
  late final Command1<void, RenameBoardArgs> renameBoard;
  late final Command1<void, ChangeBoardColorArgs> changeBoardColor;

  /// 보드와 그 보드의 태스크를 함께 지운다. 태스크 삭제가 실패하면 보드는
  /// 남는다 — 그 순서는 [DeleteBoardWithTasksUseCase]가 보장한다.
  late final Command1<void, String> deleteBoard;

  List<Board> _boards = const [];
  bool _disposed = false;

  /// 화면에 그릴 보드. 최신순은 Repository가 정한다.
  List<Board> get boards => List.unmodifiable(_boards);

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
  Future<Result<int>> taskCount(String boardId) =>
      _taskRepository.countByBoard(ownerId: _ownerId, boardId: boardId);

  @override
  void dispose() {
    // 손으로 끊는다 — 옛 `ref.onDispose(subscription.cancel)`의 자리다.
    // 흘려두면 떠난 화면의 snapshots() 리스너가 계속 돌고, 로그아웃 직후
    // 그 리스너가 permission-denied로 터진다.
    _subscription.cancel();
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

  void _onBoards(List<Board> boards) {
    if (_disposed) return;
    _boards = boards;
    _notify();
  }

  /// 스트림 실패는 로그만 남기고 마지막 목록을 유지한다.
  ///
  /// 명령의 실패와 섞지 않는다 — 뷰의 오류 표시는 [load]의 결과를 보고,
  /// 재시도도 [load]가 받는다. 스트림이 회복하면 다음 이벤트로 알아서
  /// 되돌아온다.
  void _onStreamError(Object error, StackTrace stackTrace) {
    _log.warning('board stream failed for owner $_ownerId', error, stackTrace);
  }

  Future<Result<void>> _load() async {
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
  Future<Result<void>> _addBoard(String name) async {
    final result = await _boardRepository.add(ownerId: _ownerId, name: name);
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

  /// Repository의 `delete`를 직접 부르지 **않는다**. 직접 부르면 태스크
  /// 삭제가 실패해도 보드가 사라져, 어떤 화면에서도 읽을 수 없는 고아
  /// 태스크가 영원히 남는다.
  Future<Result<void>> _deleteBoard(String boardId) => _deleteBoardUseCase(
        ownerId: _ownerId,
        boardId: boardId,
      );
}
