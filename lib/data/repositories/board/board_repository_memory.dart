import 'dart:async';

import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';
import '../../services/local/local_data_service.dart';
import '../../services/model/board_api_model.dart';
import 'board_repository.dart';

/// 메모리에만 사는 [BoardRepository]. 데모 빌드가 쓴다.
///
/// Firebase 구현과 **같은 계약**을 지키는 다른 구현일 뿐이다. 이 클래스가
/// 존재할 수 있다는 것이 Repository를 추상 타입으로 둔 이유를 증명한다 —
/// 화면도 ViewModel도 데이터가 어디서 오는지 모르므로, 배선 한 줄만 바꾸면
/// 같은 앱이 서버 없이 돈다.
///
/// 초기 내용은 [LocalDataService]가 번들의 JSON에서 읽어 온다 —
/// compass_app의 `*RepositoryLocal`이 `LocalDataService`를 쓰는 것과 같은
/// 층위다. 여기서 직접 `rootBundle`을 만지지 않는다: asset을 읽는 일은
/// Service의 몫이고, Repository는 도메인 모델만 다룬다.
///
/// 영속은 **일부러** 하지 않는다. 새로고침하면 JSON의 내용으로 돌아간다.
/// 데모를 누가 어지럽혀도 다음 방문자는 항상 깨끗한 상태를 본다.
class BoardRepositoryMemory implements BoardRepository {
  BoardRepositoryMemory({required LocalDataService localDataService})
      : _local = localDataService;

  final LocalDataService _local;
  final List<Board> _boards = [];

  /// 첫 접근에서 한 번만 읽는다. 생성자에서 못 읽는 이유는 asset 읽기가
  /// 비동기이고 provider의 `create`는 동기이기 때문이다.
  ///
  /// **플래그가 아니라 Future를 캐시한다.** `if (_seeded) return;` 뒤에
  /// `_seeded = true`를 세우고 await하면, 첫 호출이 asset을 기다리는 동안
  /// 들어온 두 번째 호출이 "이미 했다"를 보고 **빈 목록을 돌려준다.**
  /// 칸반을 보드 목록의 자식 라우트로 옮겨 두 화면이 동시에 읽게 되면서
  /// 실제로 터졌다 — 칸반 AppBar의 보드 이름이 사라졌다.
  /// Future를 캐시하면 두 번째 호출이 같은 작업을 **기다린다.**
  Future<void> _ensureSeeded() => _seeding ??= _seed();

  Future<void>? _seeding;

  Future<void> _seed() async {
    _boards.addAll(await _local.getBoards());
  }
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
    await _ensureSeeded();
    yield _sorted(ownerId);
    yield* _changes.stream.map((_) => _sorted(ownerId));
  }

  /// 데모 빌드에는 그룹 보드를 만드는 경로가 아직 없다(Task 10·12의
  /// 몫) — `add()`가 `groupId`·`minRole`을 받지 않는다. 그래도 그룹
  /// 소유 표시 자체는 일반 `ownerId` 문자열이므로, `_sorted`가 이미
  /// 하는 동등 필터를 `groupOwnerId(groupId)`로 그대로 재사용한다 —
  /// Firebase 쪽이 `groupId` 필드로 가르는 것과 메커니즘은 다르지만,
  /// `"group:<gid>"`는 어떤 uid와도 같지 않다는 같은 불변 조건 위에 선다.
  ///
  /// [myRole]은 받기만 하고 거르는 데 쓰지 않는다 — 메모리 데모는 보안
  /// 규칙이 없는 단일 사용자 환경이라 역할별로 숨길 "남의 열람 범위"가
  /// 애초에 없다. Firebase 구현과 같은 시그니처를 유지하려고 받는다.
  @override
  Stream<List<Board>> watchGroupBoards({
    required String groupId,
    required GroupRole myRole,
  }) async* {
    await _ensureSeeded();
    final tag = groupOwnerId(groupId);
    yield _sorted(tag);
    yield* _changes.stream.map((_) => _sorted(tag));
  }

  @override
  Future<Result<List<Board>>> loadAll({required String ownerId}) async {
    await _ensureSeeded();
    return Result.ok(_sorted(ownerId));
  }

  @override
  Future<Result<Board>> add({
    required String ownerId,
    required String name,
  }) async {
    await _ensureSeeded();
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

  /// 데모 빌드의 그룹 보드 생성 경로(Task 12). `groupOwnerId`로
  /// ownerId를 만든다 — Firebase 구현과 같은 계약.
  @override
  Future<Result<Board>> addGroupBoard({
    required String groupId,
    required String name,
    required GroupRole minRole,
  }) async {
    await _ensureSeeded();
    final created = Board(
      id: 'mem-board-${_nextId++}',
      name: name,
      ownerId: groupOwnerId(groupId),
      createdAt: DateTime.now(),
      groupId: groupId,
      minRole: minRole,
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
    await _ensureSeeded();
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
    await _ensureSeeded();
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    // null이면 지운다 — 해시 폴백으로 돌아간다.
    _boards[at] =
        _boards[at].copyWith(colorValue: colorValue, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  /// Task 12의 보드 공개범위 변경. `changeColor`와 같은 자리 —
  /// 데모에도 `minRole`은 `Board` 모델의 필드라 실제로 바뀐다(Task
  /// 모델과 달리 전송 레이어 전용이 아니다).
  @override
  Future<Result<void>> changeMinRole({
    required String boardId,
    required GroupRole minRole,
  }) async {
    await _ensureSeeded();
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    _boards[at] =
        _boards[at].copyWith(minRole: minRole, updatedAt: DateTime.now());
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> delete(String boardId) async {
    await _ensureSeeded();
    final at = _indexOf(boardId);
    if (at == -1) return Result.error(Exception('no board $boardId'));

    _boards.removeAt(at);
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteByOwner({required String ownerId}) async {
    await _ensureSeeded();
    _boards.removeWhere((board) => board.ownerId == ownerId);
    _changes.add(null);
    return const Result.ok(null);
  }

  /// 데모 빌드의 그룹 삭제 경로. `_sorted`·`watchGroupBoards`와 같은
  /// `groupOwnerId(groupId)` 태그로 가른다 — Firebase 구현이 `minRole`
  /// whereIn을 쓰는 것과 메커니즘은 다르지만(단일 사용자 데모에는 역할별
  /// 접근 조건이 없다), 지우는 범위는 같다.
  @override
  Future<Result<void>> deleteByGroup({required String groupId}) async {
    await _ensureSeeded();
    final tag = groupOwnerId(groupId);
    _boards.removeWhere((board) => board.ownerId == tag);
    _changes.add(null);
    return const Result.ok(null);
  }

  void dispose() => _changes.close();
}
