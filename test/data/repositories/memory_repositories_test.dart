// 데모 빌드가 쓰는 메모리 구현들의 **계약**을 검증한다.
//
// 이것들은 테스트 대역이 아니라 `lib/`에 사는 운영 코드다 — 데모 사이트에
// 실제로 배포된다. 그래서 Firebase 구현과 같은 수준으로 검사한다.
//
// 특히 보는 것: 시드가 들어오는가, 쓰기가 스트림으로 흘러나가는가(화면이
// 다시 그려지는 근거), Undo의 "같은 id로 되살린다" 계약이 지켜지는가.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_memory.dart';
import 'package:kanban_board/data/repositories/board/board_repository_memory.dart';
import 'package:kanban_board/data/repositories/task/task_repository_memory.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/result.dart';

const _owner = 'demo-user';

/// 번들을 건드리지 않는 [LocalDataService]. 시드 내용을 테스트가 쥔다.
LocalDataService _seed({List<Map<String, dynamic>> boards = const [],
    List<Map<String, dynamic>> tasks = const []}) =>
    LocalDataService(
      ownerId: _owner,
      loadAsset: (key) async =>
          jsonEncode(key.endsWith('boards.json') ? boards : tasks),
    );

Map<String, dynamic> _boardRow(String id, String name, {int days = 1}) =>
    {'id': id, 'name': name, 'createdDaysAgo': days};

Map<String, dynamic> _taskRow(String id,
        {String board = 'b1', String status = 'backlog'}) =>
    {'id': id, 'boardId': board, 'title': id, 'status': status,
     'createdDaysAgo': 1};

T _value<T>(Result<T> result) => switch (result) {
      Ok(:final value) => value,
      Error(:final error) => fail('expected Ok but got Error($error)'),
    };


/// asset 읽기를 **붙잡아 두는** 서비스. 시딩이 끝나기 전에 두 번째 호출이
/// 들어오는 상황을 그대로 만든다.
LocalDataService _slowSeed({
  required Completer<void> gate,
  List<Map<String, dynamic>> boards = const [],
  List<Map<String, dynamic>> tasks = const [],
}) =>
    LocalDataService(
      ownerId: _owner,
      loadAsset: (key) async {
        await gate.future;
        return jsonEncode(key.endsWith('boards.json') ? boards : tasks);
      },
    );

void main() {
  group('BoardRepositoryMemory', () {
    test('시드를 그대로 돌려준다', () async {
      final repository = BoardRepositoryMemory(
        localDataService: _seed(boards: [
          _boardRow('b1', '제품 개발'),
          _boardRow('b2', '학습'),
          _boardRow('b3', '개인'),
        ]),
      );
      addTearDown(repository.dispose);

      final loaded = _value(await repository.loadAll(ownerId: _owner));
      expect(loaded.map((b) => b.name), containsAll(['제품 개발', '학습', '개인']));
    });

    test('남의 보드는 돌려주지 않는다', () async {
      final repository = BoardRepositoryMemory(
        localDataService: _seed(boards: [_boardRow('b1', '제품 개발')]),
      );
      addTearDown(repository.dispose);

      expect(_value(await repository.loadAll(ownerId: 'someone-else')), isEmpty);
    });

    test('add는 새 id를 발급하고 최신순 맨 앞에 온다', () async {
      final repository = BoardRepositoryMemory(localDataService: _seed());
      addTearDown(repository.dispose);

      final created = _value(await repository.add(ownerId: _owner, name: '새 보드'));
      expect(created.id, isNotEmpty);
      expect(created.ownerId, _owner);

      final all = _value(await repository.loadAll(ownerId: _owner));
      expect(all.first.name, '새 보드');
    });

    test('rename·changeColor·delete가 반영된다', () async {
      final repository = BoardRepositoryMemory(localDataService: _seed());
      addTearDown(repository.dispose);
      final created = _value(await repository.add(ownerId: _owner, name: '처음'));

      await repository.rename(boardId: created.id, name: '바뀜');
      await repository.changeColor(boardId: created.id, colorValue: 0xFF112233);
      var all = _value(await repository.loadAll(ownerId: _owner));
      expect(all.single.name, '바뀜');
      expect(all.single.colorValue, 0xFF112233);

      // null은 색을 지운다 — 해시 폴백으로 돌아간다.
      await repository.changeColor(boardId: created.id, colorValue: null);
      all = _value(await repository.loadAll(ownerId: _owner));
      expect(all.single.colorValue, isNull);

      await repository.delete(created.id);
      expect(_value(await repository.loadAll(ownerId: _owner)), isEmpty);
    });

    test('없는 보드를 고치면 오류다 — 조용히 통과하지 않는다', () async {
      final repository = BoardRepositoryMemory(localDataService: _seed());
      addTearDown(repository.dispose);

      expect(await repository.rename(boardId: 'nope', name: 'x'),
          isA<Error<void>>());
      expect(await repository.delete('nope'), isA<Error<void>>());
    });

    test('쓰기가 watchAll로 흘러나간다 — 화면이 다시 그려지는 근거다', () async {
      final repository = BoardRepositoryMemory(localDataService: _seed());
      addTearDown(repository.dispose);

      final names = repository
          .watchAll(ownerId: _owner)
          .map((boards) => boards.map((b) => b.name).toList());

      final expectation = expectLater(
        names,
        emitsInOrder([
          <String>[],
          ['첫 보드'],
        ]),
      );
      // `watchAll`이 async*라 구독이 붙기까지 한 틈이 필요하다. 여기서
      // 기다리지 않으면 첫 쓰기가 먼저 끝나 "빈 목록" 방출을 놓친다.
      await pumpEventQueue();

      await repository.add(ownerId: _owner, name: '첫 보드');
      await expectation;
    });
  });

  group('TaskRepositoryMemory', () {
    TaskRepositoryMemory build({List<Map<String, dynamic>> rows = const []}) {
      final repository =
          TaskRepositoryMemory(localDataService: _seed(tasks: rows));
      addTearDown(repository.dispose);
      return repository;
    }

    // 자산 **내용**(상태 분포·미배치 태스크 등)은 여기서 보지 않는다.
    // 진짜 JSON 파일을 읽어 검사하는 것은 local_data_service_test.dart다.
    // 여기서 보는 것은 "Service가 준 것을 저장소가 어떻게 다루는가"다.
    test('시드가 보드별로 갈라진다', () async {
      final repository = build(rows: [
        _taskRow('t1', board: 'demo-board-product'),
        _taskRow('t2', board: 'demo-board-study', status: 'done'),
      ]);

      final product = _value(await repository.loadByBoard(
          ownerId: _owner, boardId: 'demo-board-product'));
      final study = _value(await repository.loadByBoard(
          ownerId: _owner, boardId: 'demo-board-study'));

      expect(product, isNotEmpty);
      expect(study, isNotEmpty);
      expect(product.every((t) => t.boardId == 'demo-board-product'), isTrue);
    });

    test('move가 상태만 바꾼다', () async {
      final repository = build(rows: [_taskRow('t1')]);

      await repository.move(taskId: 't1', status: TaskStatus.done);
      final all = _value(await repository.loadAll(ownerId: _owner));

      expect(all.single.status, TaskStatus.done);
      expect(all.single.title, 't1');
    });

    test('restore는 같은 id로 되살린다 — Undo의 계약이다', () async {
      final repository = build(rows: [_taskRow('t1')]);
      final before = _value(await repository.loadAll(ownerId: _owner)).single;

      await repository.delete('t1');
      expect(_value(await repository.loadAll(ownerId: _owner)), isEmpty);

      await repository.restore(ownerId: _owner, task: before);
      final after = _value(await repository.loadAll(ownerId: _owner)).single;
      expect(after.id, 't1');
      expect(after, before);
    });

    test('countByBoard는 그 보드만 센다', () async {
      final repository = build(rows: [
        _taskRow('t1', board: 'b1'),
        _taskRow('t2', board: 'b1'),
        _taskRow('t3', board: 'b2'),
      ]);

      expect(
          _value(await repository.countByBoard(ownerId: _owner, boardId: 'b1')),
          2);
      expect(
          _value(await repository.countByBoard(ownerId: _owner, boardId: 'b2')),
          1);
    });

    test('deleteByBoard는 그 보드만 지운다', () async {
      final repository = build(rows: [
        _taskRow('t1', board: 'b1'),
        _taskRow('t2', board: 'b2'),
      ]);

      await repository.deleteByBoard(ownerId: _owner, boardId: 'b1');
      final all = _value(await repository.loadAll(ownerId: _owner));
      expect(all.map((t) => t.id), ['t2']);
    });

    test('deleteByOwner는 전부 지운다 — 탈퇴가 쓴다', () async {
      final repository = build(rows: [
        _taskRow('t1', board: 'b1'),
        _taskRow('t2', board: 'b2'),
      ]);

      await repository.deleteByOwner(ownerId: _owner);
      expect(_value(await repository.loadAll(ownerId: _owner)), isEmpty);
    });
  });

  group('AuthRepositoryMemory', () {
    test('처음부터 로그인된 상태다 — 방문자가 로그인 화면에서 멈추지 않는다', () {
      final auth = AuthRepositoryMemory();

      expect(auth.isAuthenticated, isTrue);
      expect(auth.userId, isNotNull);
      expect(auth.needsEmailVerification, isFalse);
    });

    test('소유자 id가 시드와 맞는다 — 어긋나면 데모가 빈 보드로 열린다', () {
      final auth = AuthRepositoryMemory();
      expect(auth.userId, AuthRepositoryMemory.defaultUserId);
    });

    test('로그아웃은 정말 로그아웃된다 — 버튼을 숨기지 않기 때문이다', () async {
      final auth = AuthRepositoryMemory();

      await auth.signOut();

      expect(auth.isAuthenticated, isFalse);
      expect(auth.userId, isNull);
    });

    test('아무 자격으로나 다시 들어올 수 있고 시드도 그대로다', () async {
      // 뒷부분이 중요하다. 한때 들어온 주소를 신원으로 썼는데, 그러면
      // 로그아웃한 방문자가 아무 주소나 쳤을 때 시드가 없는 빈 작업 공간에
      // 떨어진다 — "들어올 수는 있지만 아무것도 없다"가 된다.
      final auth = AuthRepositoryMemory();
      await auth.signOut();

      final result = await auth.signIn(email: '아무거나', password: '아무거나');

      expect((result as Ok<SignInOutcome>).value, isA<SignedIn>());
      expect(auth.isAuthenticated, isTrue);
      expect(auth.userId, AuthRepositoryMemory.defaultUserId,
          reason: '아무 자격으로 들어왔는데 시드 데이터를 못 보게 됐다');
      expect(auth.email, 'hardy@test.com');
    });

    test('계정이 여럿일 수 없다고 말한다 — 화면이 전환을 내지 않는 근거', () {
      // 자격을 검사하지 않는 저장소에서 '다른 계정으로 로그인'은 빈 작업
      // 공간을 하나 더 만드는 일밖에 되지 않는다. 화면은 "데모인가"가
      // 아니라 이 답을 보고 항목을 낸다.
      expect(AuthRepositoryMemory().supportsAccountManagement, isFalse);
    });

    test('가입도 인증 대기 없이 바로 통과한다 — 메일을 받을 곳이 없다', () async {
      final auth = AuthRepositoryMemory();

      final result = await auth.signUp(email: 'a@b.co', password: 'pw');

      expect((result as Ok<SignUpOutcome>).value, isA<SignedUp>());
      expect(auth.isAuthenticated, isTrue);
    });

    test('탈퇴는 세션만 비운다 — 데이터는 호출부가 지운다', () async {
      final auth = AuthRepositoryMemory();

      expect(await auth.deleteAccount(), isA<Ok<void>>());
      expect(auth.isAuthenticated, isFalse);
    });

    test('빈 비밀번호는 재인증에 실패한다', () async {
      final auth = AuthRepositoryMemory();

      expect((await auth.reauthenticate(password: '') as Ok<bool>).value,
          isFalse);
      expect((await auth.reauthenticate(password: 'x') as Ok<bool>).value,
          isTrue);
    });

    test('상태가 바뀌면 알린다 — 라우터가 듣는 신호다', () async {
      final auth = AuthRepositoryMemory();
      var notifications = 0;
      auth.addListener(() => notifications++);

      await auth.signOut();
      await auth.signIn(email: 'a', password: 'b');

      expect(notifications, 2);
    });
  });

  group('시딩이 끝나기 전에 두 번째 호출이 들어와도 빈 손으로 돌아가지 않는다', () {
    // 실제로 겪은 결함이다. 칸반을 보드 목록의 자식 라우트로 옮기자
    // `/boards/b1`을 주소로 열 때 **두 화면이 동시에** 저장소를 읽게 됐고,
    // 칸반의 AppBar에서 보드 이름이 사라졌다. 태스크는 멀쩡히 떴기 때문에
    // 한참을 엉뚱한 곳에서 찾았다.
    //
    // 원인은 `_ensureSeeded`가 **await 앞에서** `_seeded = true`를 세운
    // 것이다. 첫 호출이 asset을 기다리는 동안 두 번째 호출이 들어오면
    // "이미 시딩했다"를 보고 곧바로 빈 목록을 돌려준다.

    test('보드: 동시에 두 번 읽으면 둘 다 시드를 본다', () async {
      final gate = Completer<void>();
      final repository = BoardRepositoryMemory(
        localDataService: _slowSeed(
          gate: gate,
          boards: [_boardRow('b1', 'Sprint 1')],
        ),
      );

      final first = repository.loadAll(ownerId: _owner);
      final second = repository.loadAll(ownerId: _owner);
      gate.complete();

      final results = await Future.wait([first, second]);

      for (final (index, result) in results.indexed) {
        expect(_value(result).map((board) => board.id), ['b1'],
            reason: '${index + 1}번째 호출이 시드를 못 봤다 — '
                '시딩이 끝나기 전에 "이미 했다"고 답했다');
      }
    });

    test('태스크: 동시에 두 번 읽으면 둘 다 시드를 본다', () async {
      final gate = Completer<void>();
      final repository = TaskRepositoryMemory(
        localDataService: _slowSeed(gate: gate, tasks: [_taskRow('t1')]),
      );

      final first = repository.loadAll(ownerId: _owner);
      final second = repository.loadByBoard(ownerId: _owner, boardId: 'b1');
      gate.complete();

      final results = await Future.wait([first, second]);

      for (final (index, result) in results.indexed) {
        expect(_value(result).map((task) => task.id), ['t1'],
            reason: '${index + 1}번째 호출이 시드를 못 봤다');
      }
    });
  });
}
