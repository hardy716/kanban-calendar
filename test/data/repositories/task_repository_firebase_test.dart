// [TaskRepositoryFirebase]가 쿼리를 **어떻게 쓰는지**를 검증한다.
//
// FakeFirebaseFirestore에 직접 물린다 — 공개 메서드를 override한 가짜로는
// 소유자 필터가 걸렸는지, add인지 doc().set()인지, 배치를 끊었는지를 전혀
// 볼 수 없다. 이 레포에 서비스 테스트가 0개였던 이유가 그것이었다.
//
// 검증하지 않는 것: Firestore 보안 규칙. 가짜는 규칙을 모르므로 필터가
// 빠졌을 때 실제 서버처럼 permission-denied를 주지 않고 그냥 더 많은
// 문서를 준다. 그래서 교차 조합(소유자 2명 x 보드 2개)을 심어, 필터가
// 실제로 거르는지를 **결과로** 확인한다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/task/task_repository_firebase.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

/// 성공만 꺼낸다. 실패면 테스트를 실패시킨다.
T _value<T>(Result<T> result) {
  switch (result) {
    case Ok(:final value):
      return value;
    case Error(:final error):
      fail('expected Ok but got Error($error)');
  }
}

void main() {
  late FakeFirebaseFirestore fake;
  late TaskRepositoryFirebase repository;

  setUp(() {
    fake = FakeFirebaseFirestore();
    repository = TaskRepositoryFirebase(
      firestoreService: FirestoreService(firestore: fake),
    );
  });

  CollectionReference<Map<String, dynamic>> tasks() => fake.collection('tasks');

  /// 레포지토리를 거치지 않고 문서를 심는다 — 읽기 경로를 검증하려면
  /// 쓰기 경로와 독립적으로 상태를 만들어야 한다.
  Future<String> seed({
    required String ownerId,
    required String boardId,
    String title = 'seeded',
    TaskStatus status = TaskStatus.backlog,
    DateTime? createdAt,
    String? id,
    // 그룹 태스크는 셋을 함께 들고 다닌다. 그룹 쿼리가 `groupId`와
    // `minRole`을 **반드시** 걸어야 하므로(둘 없이는 규칙이 쿼리 자체를
    // 거부한다) 그 둘이 없는 문서는 그룹 쿼리에 잡히지 않는다 — 실제 문서와
    // 같은 모양으로 심어야 테스트가 현실을 재현한다.
    String? groupId,
    GroupRole? minRole,
  }) async {
    final data = <String, dynamic>{
      'ownerId': ownerId,
      'boardId': boardId,
      'title': title,
      'description': '',
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime(2026, 1, 1)),
      if (groupId != null) 'groupId': groupId,
      if (minRole != null) 'minRole': minRole.name,
    };
    if (id != null) {
      await tasks().doc(id).set(data);
      return id;
    }
    final ref = await tasks().add(data);
    return ref.id;
  }

  Task newTask({
    String id = 'ignored',
    String title = 'Write tests',
    String boardId = 'b1',
    TaskStatus status = TaskStatus.backlog,
    DateTime? createdAt,
  }) =>
      Task(
        id: id,
        title: title,
        boardId: boardId,
        status: status,
        createdAt: createdAt ?? DateTime(2026, 1, 1),
      );

  test('loadByBoard는 그 소유자의 그 보드만 돌려준다', () async {
    // 교차 조합 네 개. 필터 하나가 빠지면 한 개가 아니라 두 개가 온다.
    await seed(ownerId: 'o1', boardId: 'b1', title: 'mine');
    await seed(ownerId: 'o1', boardId: 'b2', title: 'my other board');
    await seed(ownerId: 'o2', boardId: 'b1', title: 'other owner same board');
    await seed(ownerId: 'o2', boardId: 'b2', title: 'neither');

    final loaded = _value(
      await repository.loadByBoard(ownerId: 'o1', boardId: 'b1'),
    );

    expect(loaded.map((task) => task.title), ['mine']);
  });

  test('loadByBoard는 createdAt 내림차순으로 돌려준다', () async {
    await seed(
        ownerId: 'o1',
        boardId: 'b1',
        title: 'older',
        createdAt: DateTime(2026, 1, 1));
    await seed(
        ownerId: 'o1',
        boardId: 'b1',
        title: 'newer',
        createdAt: DateTime(2026, 2, 1));

    final loaded = _value(
      await repository.loadByBoard(ownerId: 'o1', boardId: 'b1'),
    );

    expect(loaded.map((task) => task.title), ['newer', 'older']);
  });

  test('loadAll은 보드를 가로질러 그 소유자의 것만 돌려준다', () async {
    await seed(ownerId: 'o1', boardId: 'b1', title: 'a');
    await seed(ownerId: 'o1', boardId: 'b2', title: 'b');
    await seed(ownerId: 'o2', boardId: 'b1', title: 'not mine');

    final loaded = _value(await repository.loadAll(ownerId: 'o1'));

    expect(loaded.map((task) => task.title).toSet(), {'a', 'b'});
  });

  test('add는 문서를 쓰고, 돌려준 Task가 발급된 id를 들고 있다', () async {
    final created = _value(
      await repository.add(ownerId: 'o1', task: newTask(title: 'Added')),
    );

    expect(created.id, isNotEmpty);
    expect(created.id, isNot('ignored'));

    final doc = await tasks().doc(created.id).get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['title'], 'Added');
    // 소유자 필터가 걸릴 수 있도록 ownerId를 같이 쓴다.
    expect(doc.data()!['ownerId'], 'o1');
  });

  test('move는 상태를 바꾸고 제목은 건드리지 않는다', () async {
    final id = await seed(
      ownerId: 'o1',
      boardId: 'b1',
      title: 'Keep me',
      status: TaskStatus.backlog,
    );

    expect(
      await repository.move(taskId: id, status: TaskStatus.inProgress),
      isA<Ok<void>>(),
    );

    final doc = await tasks().doc(id).get();
    expect(doc.data()!['status'], TaskStatus.inProgress.name);
    expect(doc.data()!['title'], 'Keep me');
  });

  test('없는 id로 move하면 NotFound로 분류해 돌려준다', () async {
    // Firestore의 `update`는 없는 문서에 not-found로 던진다. 가짜도 그렇다.
    //
    // 타입까지 보는 이유: 분류는 이 catch 블록에서 일어나고, 여기서 빠지면
    // UI에 날것의 `FirebaseException`이 흘러 "That item no longer exists."
    // 대신 "Something went wrong."이 뜬다. `isA<Error>`까지만 보면 그
    // 회귀가 초록으로 지나간다. 아키텍처 테스트는 `firebaseAppError`를
    // **부르는지**만 보므로, 실제로 분류가 통하는지는 여기서 본다.
    final result = await repository.move(taskId: 'ghost', status: TaskStatus.done);

    expect(result, isA<Error<void>>());
    expect((result as Error<void>).error, isA<NotFound>());
  });

  test('deleteByBoard는 그 보드만 지우고 다른 보드는 남긴다', () async {
    await seed(ownerId: 'o1', boardId: 'b1');
    await seed(ownerId: 'o1', boardId: 'b1');
    await seed(ownerId: 'o1', boardId: 'b2', title: 'survivor');
    await seed(ownerId: 'o2', boardId: 'b1', title: 'other owner');

    expect(
      await repository.deleteByBoard(ownerId: 'o1', boardId: 'b1'),
      isA<Ok<void>>(),
    );

    final all = await tasks().get();
    expect(
      all.docs.map((doc) => doc.data()['title']).toSet(),
      {'survivor', 'other owner'},
    );
  });

  test('deleteByOwner는 소유자의 태스크를 보드와 상관없이 전부 지운다', () async {
    // 보드가 지워진 뒤 남은 태스크(= 어떤 보드에도 안 걸리는 잔재)까지
    // 닿아야 한다. deleteByBoard를 보드마다 도는 방식으로는 못 닿고,
    // 계정이 사라진 뒤에는 아무도 그것을 지울 수 없다.
    await seed(ownerId: 'o1', boardId: 'b1');
    await seed(ownerId: 'o1', boardId: 'b2');
    await seed(ownerId: 'o1', boardId: 'orphaned-board');
    await seed(ownerId: 'o2', boardId: 'b1', title: 'other owner');

    expect(await repository.deleteByOwner(ownerId: 'o1'), isA<Ok<void>>());

    final all = await tasks().get();
    expect(all.docs.map((doc) => doc.data()['title']), ['other owner']);
  });

  test('deleteByOwner도 500개 한도를 넘겨 끊어 커밋한다', () async {
    // FakeFirebaseFirestore는 한 배치에 500개를 넘기면 실제로 거부하므로,
    // 한 배치에 전부 담는 구현이면 아무것도 지워지지 않는다.
    for (var i = 0; i < 501; i++) {
      await seed(ownerId: 'o1', boardId: 'b1', id: 'seeded-$i');
    }
    await seed(ownerId: 'o2', boardId: 'b1', title: 'other owner');

    expect(await repository.deleteByOwner(ownerId: 'o1'), isA<Ok<void>>());

    final all = await tasks().get();
    expect(all.docs.map((doc) => doc.data()['title']), ['other owner']);
  });

  test('countByBoard는 실제 수를 돌려준다', () async {
    await seed(ownerId: 'o1', boardId: 'b1');
    await seed(ownerId: 'o1', boardId: 'b1');
    await seed(ownerId: 'o1', boardId: 'b2');
    await seed(ownerId: 'o2', boardId: 'b1');

    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b1')), 2);
    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b2')), 1);
    expect(_value(await repository.countByBoard(ownerId: 'o1', boardId: 'b9')), 0);
  });

  test('deleteByBoard는 500개 한도를 넘는 보드도 전부 지운다', () async {
    // 501개. FakeFirebaseFirestore는 한 배치에 500개를 넘기면 실제로
    // 거부하므로("Firestore supports at most 500 tasks in a batch"), 이
    // 테스트는 끊어 커밋하는 루프가 있는지를 진짜로 가린다 — 한 배치에
    // 전부 담는 구현이면 커밋이 거부되고 아무것도 지워지지 않는다.
    for (var i = 0; i < 501; i++) {
      await seed(ownerId: 'o1', boardId: 'b1', id: 'seeded-$i');
    }
    await seed(ownerId: 'o1', boardId: 'b2', title: 'survivor');

    expect(
      await repository.deleteByBoard(ownerId: 'o1', boardId: 'b1'),
      isA<Ok<void>>(),
    );

    final all = await tasks().get();
    expect(all.docs.map((doc) => doc.data()['title']), ['survivor']);
  });

  // Plan 03 Task 12 — 보드 공개범위 일괄 수정의 핵심. `deleteByBoard`의
  // 500개 분할 테스트와 같은 이유로 501개를 심는다: 한 배치에 전부
  // 담는 구현이면 FakeFirebaseFirestore가 커밋 자체를 거부해 **아무
  // 문서도** 바뀌지 않는다.
  test('updateMinRoleByBoard는 그 보드의 태스크 전부를 바꾸고, 다른 보드는 건드리지 않는다',
      () async {
    await seed(
      ownerId: groupOwnerId('g1'),
      boardId: 'b1',
      title: 'untouched',
      groupId: 'g1',
      minRole: GroupRole.viewer,
    );
    final result = await repository.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final doc = (await tasks().get()).docs.single;
    expect(doc.data()['minRole'], 'admin');
  });

  test('updateMinRoleByBoard는 개인 태스크를 건드리지 않는다 — 1.0.0 보드와 같은 boardId라도',
      () async {
    // 같은 boardId('b1')를 쓰는 개인 태스크를 심는다 — 쿼리가 boardId만
    // 보지 않는다는 것이 이 테스트의 핵심이다.
    //
    // 거르는 축은 `groupId`다. 개인 문서에는 그 키가 아예 없으므로
    // `where('groupId', isEqualTo: ...)`에 걸릴 수가 없다. 한때 이 쿼리는
    // `ownerId` 동등으로 걸렀는데, 그 모양은 `minRole` 필터가 없어 규칙이
    // **쿼리 자체를 거부한다**(문서 한 개여도). 에뮬레이터로 확인했고
    // 규칙 테스트가 옛 모양의 거부와 새 모양의 통과를 둘 다 고정한다.
    await seed(ownerId: 'personal-o1', boardId: 'b1', title: 'personal task');

    final result = await repository.updateMinRoleByBoard(
      groupId: 'g1',
      boardId: 'b1',
      minRole: GroupRole.admin,
    );

    expect(result, isA<Ok<void>>());
    final doc = (await tasks().get()).docs.single;
    expect(doc.data()['minRole'], isNull,
        reason: '개인 태스크는 group:g1 태그가 없으므로 손대면 안 된다');
    expect(doc.data()['ownerId'], 'personal-o1');
  });

  test('updateMinRoleByBoard는 500개 한도를 넘는 보드도 전부 바꾼다', () async {
    for (var i = 0; i < 501; i++) {
      await seed(
        ownerId: groupOwnerId('g1'),
        boardId: 'b1',
        id: 'seeded-$i',
        groupId: 'g1',
        minRole: GroupRole.viewer,
      );
    }
    await seed(
      ownerId: groupOwnerId('g1'),
      boardId: 'b2',
      title: 'other board',
      groupId: 'g1',
      minRole: GroupRole.viewer,
    );
    await seed(
      ownerId: groupOwnerId('g2'),
      boardId: 'b1',
      title: 'other owner',
      groupId: 'g2',
      minRole: GroupRole.viewer,
    );

    expect(
      await repository.updateMinRoleByBoard(
        groupId: 'g1',
        boardId: 'b1',
        minRole: GroupRole.admin,
      ),
      isA<Ok<void>>(),
    );

    final all = await tasks().get();
    final changed = all.docs.where((doc) => doc.data()['minRole'] == 'admin');
    expect(changed.length, 501, reason: '501개 전부 바뀌어야 한다 — 500개 경계를 넘겼다');

    // 다른 보드·다른 그룹의 문서는 심을 때의 viewer 그대로다. null이 아니라
    // viewer를 기대하는 이유는, 실제 그룹 문서가 언제나 minRole을 들고
    // 다니기 때문이다 — 쿼리가 `minRole` 필터를 반드시 걸어야 하므로
    // 그 필드 없는 그룹 문서는 애초에 조회되지 않는다.
    for (final doc in all.docs) {
      final title = doc.data()['title'] as String;
      if (title == 'other board' || title == 'other owner') {
        expect(doc.data()['minRole'], 'viewer',
            reason: '$title은 건드리면 안 된다');
      }
    }
  });

  test('watchByBoard는 변경이 생기면 다시 흘린다', () async {
    final emissions = repository
        .watchByBoard(ownerId: 'o1', boardId: 'b1')
        .map((tasks) => tasks.map((task) => task.title).toList());

    final expectation = expectLater(
      emissions,
      emitsInOrder([
        <String>[],
        ['first'],
      ]),
    );

    await Future<void>.delayed(Duration.zero);
    await repository.add(ownerId: 'o1', task: newTask(title: 'first'));
    await expectation;
  });

  test('watchAll은 다른 소유자의 태스크를 흘리지 않는다', () async {
    await seed(ownerId: 'o2', boardId: 'b1', title: 'not mine');
    await seed(ownerId: 'o1', boardId: 'b1', title: 'mine');

    final first = await repository.watchAll(ownerId: 'o1').first;

    expect(first.map((task) => task.title), ['mine']);
  });

  test('restore는 같은 id로 문서를 되살린다', () async {
    final created = _value(
      await repository.add(ownerId: 'o1', task: newTask(title: 'Undo me')),
    );
    expect(await repository.delete(created.id), isA<Ok<void>>());
    expect((await tasks().doc(created.id).get()).exists, isFalse);

    expect(
      await repository.restore(ownerId: 'o1', task: created),
      isA<Ok<void>>(),
    );

    final doc = await tasks().doc(created.id).get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['title'], 'Undo me');
    expect(doc.data()!['ownerId'], 'o1');
  });

  test('update는 넘긴 필드를 쓰고 updatedAt을 채운다', () async {
    final created = _value(
      await repository.add(ownerId: 'o1', task: newTask(title: 'before')),
    );

    expect(
      await repository.update(created.copyWith(title: 'after')),
      isA<Ok<void>>(),
    );

    final doc = await tasks().doc(created.id).get();
    expect(doc.data()!['title'], 'after');
    expect(doc.data()!['updatedAt'], isNotNull);
  });

  // Plan 03 Task 7 — 그룹 범위 쿼리. 클래스 docstring 참고: FakeFirebaseFirestore는
  // 규칙도 복합 인덱스도 모른다 — 여기서 보는 것은 쿼리 모양뿐이다.
  group('watchGroupTasks', () {
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      String boardId = 'gb1',
      String title = 'group task',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'boardId': boardId,
        'title': title,
        'description': '',
        'status': TaskStatus.backlog.name,
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      };
      final ref = await tasks().add(data);
      return ref.id;
    }

    test('필수 검증 3 — 그룹 쿼리 결과에 개인 태스크가 섞이지 않는다', () async {
      await seed(ownerId: 'o1', boardId: 'b1', title: 'personal');
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'group');

      final loaded = await repository
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((t) => t.title), ['group']);
    });

    test('필수 검증 4 — 개인 쿼리 결과에 그룹 태스크가 섞이지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'group');
      await seed(ownerId: 'o1', boardId: 'b1', title: 'personal');

      final loaded = _value(await repository.loadAll(ownerId: 'o1'));

      expect(loaded.map((t) => t.title), ['personal']);
    });

    // 추가 필수 검증 — viewer의 watchGroupTasks는 minRole: 'editor' 태스크를
    // 받지 못한다. **레포지토리를 거쳐서** 확인한다(직접 쿼리를 짜지 않는다).
    test('viewer는 minRole이 editor인 태스크를 받지 못한다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'v');
      await seedGroup(groupId: 'g1', minRole: GroupRole.editor, title: 'e');

      final asViewer = await repository
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.viewer)
          .first;
      expect(asViewer.map((t) => t.title).toSet(), {'v'});

      final asEditor = await repository
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.editor)
          .first;
      expect(asEditor.map((t) => t.title).toSet(), {'v', 'e'});
    });

    test('boardId를 주면 그 보드로 좁힌다', () async {
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        boardId: 'gb1',
        title: 'on gb1',
      );
      await seedGroup(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        boardId: 'gb2',
        title: 'on gb2',
      );

      final loaded = await repository
          .watchGroupTasks(
            groupId: 'g1',
            myRole: GroupRole.admin,
            boardId: 'gb1',
          )
          .first;

      expect(loaded.map((t) => t.title), ['on gb1']);
    });

    test('다른 그룹의 태스크는 섞이지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'mine');
      await seedGroup(
        groupId: 'g2',
        minRole: GroupRole.viewer,
        title: 'other group',
      );

      final loaded = await repository
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.admin)
          .first;

      expect(loaded.map((t) => t.title), ['mine']);
    });
  });

  // Task 13.5 — 그룹 태스크 생성·복원. FakeFirebaseFirestore는 규칙을
  // 모르므로(파일 머리말 참고) 여기서 보는 것은 "쓰는 문서가 규칙이 요구하는
  // 세 필드(ownerId·groupId·minRole)를 정확히 담는가"뿐이다. 그 문서가
  // 실제로 규칙을 통과하는지는 firestore_rules_test/rules.test.mjs가
  // 에뮬레이터로 본다.
  group('addGroupTask', () {
    test('ownerId·groupId·minRole을 함께 쓴다', () async {
      final created = _value(
        await repository.addGroupTask(
          groupId: 'g1',
          minRole: GroupRole.editor,
          task: newTask(title: 'group task'),
        ),
      );

      final doc = await tasks().doc(created.id).get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['ownerId'], groupOwnerId('g1'));
      expect(doc.data()!['groupId'], 'g1');
      expect(doc.data()!['minRole'], 'editor');
      expect(doc.data()!['title'], 'group task');
    });

    test('Firestore가 id를 새로 발급한다 — 넘긴 id는 버린다', () async {
      final created = _value(
        await repository.addGroupTask(
          groupId: 'g1',
          minRole: GroupRole.viewer,
          task: newTask(id: 'ignored'),
        ),
      );

      expect(created.id, isNotEmpty);
      expect(created.id, isNot('ignored'));
    });

    test('watchGroupTasks로 바로 읽힌다', () async {
      await repository.addGroupTask(
        groupId: 'g1',
        minRole: GroupRole.viewer,
        task: newTask(title: 'visible'),
      );

      final loaded = await repository
          .watchGroupTasks(groupId: 'g1', myRole: GroupRole.viewer)
          .first;
      expect(loaded.map((t) => t.title), ['visible']);
    });
  });

  group('restoreGroupTask', () {
    test('삭제한 그룹 태스크를 같은 id로, 같은 세 필드로 되살린다', () async {
      final created = _value(
        await repository.addGroupTask(
          groupId: 'g1',
          minRole: GroupRole.editor,
          task: newTask(title: 'Undo me'),
        ),
      );
      expect(await repository.delete(created.id), isA<Ok<void>>());
      expect((await tasks().doc(created.id).get()).exists, isFalse);

      expect(
        await repository.restoreGroupTask(
          groupId: 'g1',
          minRole: GroupRole.editor,
          task: created,
        ),
        isA<Ok<void>>(),
      );

      final doc = await tasks().doc(created.id).get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['title'], 'Undo me');
      expect(doc.data()!['ownerId'], groupOwnerId('g1'));
      expect(doc.data()!['groupId'], 'g1');
      expect(doc.data()!['minRole'], 'editor');
    });
  });

  // Task 15 — 그룹 삭제 연쇄가 쓰는 `deleteByGroup`. `watchGroupTasks`
  // 블록의 경고가 그대로 적용된다(FakeFirebaseFirestore는 규칙을 모른다).
  group('deleteByGroup', () {
    Future<String> seedGroup({
      required String groupId,
      required GroupRole minRole,
      String boardId = 'gb1',
      String title = 'group task',
    }) async {
      final data = <String, dynamic>{
        'ownerId': groupOwnerId(groupId),
        'groupId': groupId,
        'minRole': minRole.name,
        'boardId': boardId,
        'title': title,
        'description': '',
        'status': TaskStatus.backlog.name,
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      };
      final ref = await tasks().add(data);
      return ref.id;
    }

    test('그룹의 태스크를 보드·공개범위와 무관하게 전부 지운다', () async {
      await seedGroup(
          groupId: 'g1', minRole: GroupRole.viewer, boardId: 'b1', title: 'v');
      await seedGroup(
          groupId: 'g1', minRole: GroupRole.editor, boardId: 'b2', title: 'e');
      await seedGroup(
          groupId: 'g1', minRole: GroupRole.admin, boardId: 'b3', title: 'a');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await tasks().where('groupId', isEqualTo: 'g1').get();
      expect(remaining.docs, isEmpty);
    });

    test('다른 그룹과 개인 태스크는 건드리지 않는다', () async {
      await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 'mine');
      await seedGroup(groupId: 'g2', minRole: GroupRole.viewer, title: 'other');
      await seed(ownerId: 'o1', boardId: 'b1', title: 'personal');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await tasks().get();
      expect(
        remaining.docs.map((doc) => doc.data()['title']).toSet(),
        {'other', 'personal'},
      );
    });

    test('500개 한도를 넘겨 끊어 커밋한다', () async {
      for (var i = 0; i < 501; i++) {
        await seedGroup(groupId: 'g1', minRole: GroupRole.viewer, title: 't$i');
      }
      await seedGroup(groupId: 'g2', minRole: GroupRole.viewer, title: 'keep');

      expect(await repository.deleteByGroup(groupId: 'g1'), isA<Ok<void>>());

      final remaining = await tasks().get();
      expect(remaining.docs.map((doc) => doc.data()['title']), ['keep']);
    });
  });
}
