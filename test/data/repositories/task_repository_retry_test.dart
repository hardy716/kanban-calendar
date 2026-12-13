// 재시도가 **저장소에 실제로 물려 있는지**를 본다.
//
// retry_test.dart는 `withRetry` 자체의 동작만 본다 — 그 테스트가 전부
// 초록이어도 Repository가 그것을 부르지 않으면 사용자에게는 아무것도
// 달라지지 않는다. 아키텍처 테스트도 "부르는지"까지만 본다. 여기서는
// Firestore가 일시적으로 터지는 상황을 만들어 끝까지 통하는지 본다.
//
// FakeFirebaseFirestore는 실패를 주입할 방법이 없으므로, Service를
// 가로채 정해진 횟수만큼 `unavailable`로 던진다. Service가 Repository의
// 생성자 인자라서 가능한 일이다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/board/board_repository_firebase.dart';
import 'package:kanban_board/data/repositories/task/task_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

/// 처음 [failures]번은 `unavailable`로 던지고, 그 뒤로는 통과시킨다.
///
/// 실제 Firestore가 일시적 장애에 주는 코드다 — `firebaseAppError`가
/// 그것을 [NetworkUnavailable]로 분류하고, `withRetry`가 그 타입만 보고
/// 다시 시도한다. 세 조각이 모두 맞물려야 이 테스트가 통과한다.
class _FlakyFirestoreService implements FirestoreService {
  _FlakyFirestoreService(this._inner, {required this.failures});

  final FirestoreService _inner;
  int failures;
  int calls = 0;

  void _maybeThrow() {
    calls++;
    if (failures <= 0) return;
    failures--;
    throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) {
    _maybeThrow();
    return _inner.collection(name);
  }

  @override
  Query<Map<String, dynamic>> collectionGroup(String name) {
    _maybeThrow();
    return _inner.collectionGroup(name);
  }

  @override
  WriteBatch batch() => _inner.batch();

  @override
  Future<T> runTransaction<T>(Future<T> Function(Transaction) handler) =>
      _inner.runTransaction(handler);
}

void main() {
  late FakeFirebaseFirestore fake;

  setUp(() => fake = FakeFirebaseFirestore());

  FirestoreService real() => FirestoreService(firestore: fake);

  test('일시적 실패 뒤의 읽기는 재시도로 성공한다', () async {
    await fake.collection('tasks').add({
      'ownerId': 'o1',
      'boardId': 'b1',
      'title': 'survivor',
      'description': '',
      'status': TaskStatus.backlog.name,
      'createdAt': Timestamp.fromDate(DateTime(2026)),
    });

    final flaky = _FlakyFirestoreService(real(), failures: 2);
    final repository = TaskRepositoryFirebase(firestoreService: flaky);

    final result = await repository.loadByBoard(ownerId: 'o1', boardId: 'b1');

    expect(result, isA<Ok<List<Task>>>(),
        reason: '두 번 실패했지만 세 번째에 성공해야 한다');
    expect((result as Ok<List<Task>>).value, hasLength(1));
    expect(flaky.calls, 3);
  });

  test('재시도를 다 써도 실패하면 NetworkUnavailable로 돌려준다', () async {
    // 횟수를 넉넉히 둬서 네 번 모두 실패시킨다.
    final flaky = _FlakyFirestoreService(real(), failures: 99);
    final repository = TaskRepositoryFirebase(firestoreService: flaky);

    final result = await repository.loadAll(ownerId: 'o1');

    expect((result as Error<List<Task>>).error, isA<NetworkUnavailable>());
    // 최초 1회 + 재시도 3회.
    expect(flaky.calls, 4);
  });

  test('add는 재시도하지 않는다 — 중복 문서를 만들 수 있다', () async {
    // 이 단정이 깨지면 네트워크가 불안한 사용자가 태스크 하나를 누르고
    // 두세 개를 얻는다.
    final flaky = _FlakyFirestoreService(real(), failures: 99);
    final repository = TaskRepositoryFirebase(firestoreService: flaky);

    final result = await repository.add(
      ownerId: 'o1',
      task: Task(
        id: '',
        title: 'once',
        status: TaskStatus.backlog,
        boardId: 'b1',
        createdAt: DateTime(2026),
      ),
    );

    expect(result, isA<Error<Task>>());
    expect(flaky.calls, 1, reason: 'add를 다시 시도했다');
  });

  test('보드 저장소도 같은 정책을 따른다', () async {
    final flaky = _FlakyFirestoreService(real(), failures: 1);
    final repository = BoardRepositoryFirebase(firestoreService: flaky);

    expect(await repository.loadAll(ownerId: 'o1'), isA<Ok<Object?>>());
    expect(flaky.calls, 2);
  });

  test('영구적 실패는 다시 시도하지 않는다', () async {
    // permission-denied를 주는 Service. 재시도하면 사용자가 800ms를 더
    // 기다리고도 같은 오류를 본다.
    final denying = _DenyingFirestoreService();
    final repository = TaskRepositoryFirebase(firestoreService: denying);

    final result = await repository.loadAll(ownerId: 'o1');

    expect((result as Error<List<Task>>).error, isA<PermissionDenied>());
    expect(denying.calls, 1);
  });
}

class _DenyingFirestoreService implements FirestoreService {
  int calls = 0;

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) {
    calls++;
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
  }

  @override
  Query<Map<String, dynamic>> collectionGroup(String name) =>
      throw UnimplementedError();

  @override
  WriteBatch batch() => throw UnimplementedError();

  @override
  Future<T> runTransaction<T>(Future<T> Function(Transaction) handler) =>
      throw UnimplementedError();
}
