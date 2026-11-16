import 'dart:async';

import '../../../domain/models/board/board.dart';
import '../../../utils/result.dart';
import 'board_repository.dart';

/// 메모리에만 사는 [BoardRepository]. 데모 빌드가 쓴다.
///
/// Firebase 구현과 **같은 계약**을 지키는 다른 구현일 뿐이다. 이 클래스가
/// 존재할 수 있다는 것이 Repository를 추상 타입으로 둔 이유를 증명한다 —
/// 화면도 ViewModel도 데이터가 어디서 오는지 모르므로, 배선 한 줄만 바꾸면
/// 같은 앱이 서버 없이 돈다.
///
/// 영속은 **일부러** 하지 않는다. 새로고침하면 [seed]로 돌아간다. 데모를
/// 누가 어지럽혀도 다음 방문자는 항상 깨끗한 상태를 본다.
class BoardRepositoryMemory implements BoardRepository {
  BoardRepositoryMemory({List<Board> seed = const []})
      : _boards = [...seed];

  final List<Board> _boards;
  int _nextId = 1;

  /// 쓰기가 일어날 때마다 흘려 `watchAll`을 다시 내보낸다. Firestore의
  /// 스냅샷 스트림이 하던 일을 대신한다.
  final StreamController<void> _changes =
      StreamController<void>.broadcast(sync: true);

  /// 보드 목록이 최신순으로 읽는 것과 맞춘다.
  List<Board> _sorted(String ownerId) =>
      _boards.where((board) => board.ownerId == ownerId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int _indexOf(String boardId) =>
      _boards.indexWhere((board) => board.id == boardId);

  @override
  Stream<List<Board>> watchAll({required String ownerId}) async* {
    yield _sorted(ownerId);
    yield* _changes.stream.map((_) => _sorted(ownerId));
  }

  @override
  Future<Result<List<Board>>> loadAll({required String ownerId}) async =>
      Result.ok(_sorted(ownerId));

  @override
  Future<Result<Board>> add({
    required String ownerId,
    required String name,
  }) async {
    // Firestore가 id를 발급하는 것과 같은 자리다.
    final created = Board(
      id: 'mem-board-${_nextId++}',
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
    );
    _boards.add(created);
    _changes.add(null);
    return Result.ok(created);
  }

  @override
  Future<Result<void>> rename({
    required String boardId,
    required String name,
  }) async {
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    _boards[at] = _boards[at].copyWith(name: name, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> changeColor({
    required String boardId,
    required int? colorValue,
  }) async {
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    // null이면 지운다 — 해시 폴백으로 돌아간다.
    _boards[at] =
        _boards[at].copyWith(colorValue: colorValue, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String boardId) async {
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    _boards.removeAt(at);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    _boards.removeWhere((board) => board.ownerId == ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}
