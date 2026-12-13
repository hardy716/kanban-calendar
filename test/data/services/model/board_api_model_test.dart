import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';

void main() {
  Board build({
    int? colorValue,
    String? groupId,
    GroupRole? minRole,
  }) =>
      Board(
        id: 'b1',
        name: 'Sprint 1',
        ownerId: 'u1',
        createdAt: DateTime(2026, 10, 1),
        colorValue: colorValue,
        groupId: groupId,
        minRole: minRole,
      );

  group('boardFromData', () {
    // CRITICAL(gate 2): 실제 운영 Firestore의 보드 문서는 전부 `colorValue`
    // 키가 없다. 이 테스트가 깨지면(=이 키가 없는 문서를 읽다가 던지면) 이
    // 기능이 배포되는 순간 기존 보드가 전부 읽기 실패로 터진다.
    //
    // 주입 증명: `board_api_model.dart`의 `data['colorValue'] as int?`를
    // `as int`로 잠깐 바꾸고 이 테스트만 다시 돌리면
    //   type 'Null' is not a subtype of type 'int' in type cast
    // 로 RED가 뜬다. 되돌리면 다시 GREEN.
    test('colorValue 키가 전혀 없으면 던지지 않고 colorValue는 null이다', () {
      final data = <String, dynamic>{
        'name': 'Sprint 1',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      final board = boardFromData('b1', data);

      expect(board.colorValue, isNull);
    });

    test('colorValue가 숫자로 있으면 그대로 읽힌다', () {
      final data = <String, dynamic>{
        'name': 'Sprint 1',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
        'colorValue': 0xFF123456,
      };

      final board = boardFromData('b1', data);

      expect(board.colorValue, 0xFF123456);
    });

    test('colorValue가 명시적으로 null이어도 던지지 않는다', () {
      final data = <String, dynamic>{
        'name': 'Sprint 1',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
        'colorValue': null,
      };

      final board = boardFromData('b1', data);

      expect(board.colorValue, isNull);
    });

    // createdAt·updatedAt이 Timestamp가 아니면 `as Timestamp?` 캐스트가
    // 던진다 — 이 함수는 보드 목록의 스냅샷 스트림이 문서마다 도는 자리에서
    // 불리므로, 깨진 문서 하나가 보드 목록 전체를 날린다. `firestoreDate`를
    // 거쳐 던지지 않아야 한다.
    test('createdAt·updatedAt이 Timestamp가 아니어도 던지지 않는다', () {
      final data = <String, dynamic>{
        'name': 'Sprint 1',
        'ownerId': 'u1',
        'createdAt': 'not-a-timestamp',
        'updatedAt': 'not-a-timestamp',
      };

      expect(() => boardFromData('b1', data), returnsNormally);
      // firestoreDate가 날짜가 아닌 값을 null로 떨어뜨리므로, createdAt은
      // `?? DateTime.now()` 폴백을 그대로 탄다.
      final board = boardFromData('b1', data);
      expect(board.updatedAt, isNull);
    });
  });

  group('Board.toFirestore', () {
    test('colorValue가 없으면 키를 유지하고 null을 보낸다', () {
      final map = build().toFirestore();

      expect(map.containsKey('colorValue'), isTrue);
      expect(map['colorValue'], isNull);
    });

    test('colorValue가 있으면 그대로 보낸다', () {
      final map = build(colorValue: 0xFF123456).toFirestore();

      expect(map['colorValue'], 0xFF123456);
    });

    test('groupId·minRole이 없으면(개인 보드) 키는 유지하고 null을 보낸다', () {
      final map = build().toFirestore();

      expect(map.containsKey('groupId'), isTrue);
      expect(map['groupId'], isNull);
      expect(map.containsKey('minRole'), isTrue);
      expect(map['minRole'], isNull);
    });

    test('groupId·minRole이 있으면 이름(enum.name)으로 보낸다', () {
      final map =
          build(groupId: 'g1', minRole: GroupRole.editor).toFirestore();

      expect(map['groupId'], 'g1');
      expect(map['minRole'], 'editor');
    });
  });

  // Task 5 필수 검증 1: groupId 없는 보드가 개인으로 읽히는가.
  group('groupId·minRole — 개인/그룹 구분', () {
    test('groupId 키가 없으면 개인 보드로 읽힌다 — groupId·minRole 둘 다 null', () {
      final data = <String, dynamic>{
        'name': 'Sprint 1',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      final board = boardFromData('b1', data);

      expect(board.groupId, isNull);
      expect(board.minRole, isNull);
    });

    test('groupId·minRole이 유효한 값이면 그대로 읽힌다', () {
      final data = <String, dynamic>{
        'name': 'a group board',
        'ownerId': groupOwnerId('g1'),
        'groupId': 'g1',
        'minRole': 'editor',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      final board = boardFromData('b1', data);

      expect(board.groupId, 'g1');
      expect(board.minRole, GroupRole.editor);
    });

    // Task 5 필수 검증 2: minRole이 모르는 값이면? 던지는가, 기본값인가.
    //
    // 결과: 던지지 않는다. groupId가 있는데(그룹 보드다) minRole 값이
    // 오타(예: 'Admin')면 `groupRoleFromName`과 같은 "닫히는 쪽으로 실패"
    // 규율을 따라 가장 낮은 권한(viewer)으로 떨어진다 — null로 떨어뜨리면
    // "그룹 보드인데 역할이 없다"는 더 혼란스러운 상태가 된다.
    test('minRole이 모르는 값이면 던지지 않고 가장 낮은 권한으로 떨어진다', () {
      final data = <String, dynamic>{
        'name': 'broken group board',
        'ownerId': groupOwnerId('g1'),
        'groupId': 'g1',
        'minRole': 'Admin', // 오타 — 유효한 값은 소문자 'admin'뿐이다.
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      final board = boardFromData('b1', data);

      expect(board.minRole, GroupRole.viewer);
    });

    test('minRole 키가 아예 없으면(groupId만 있는 기형 문서) null이다 — 던지지 않는다', () {
      final data = <String, dynamic>{
        'name': 'broken group board',
        'ownerId': groupOwnerId('g1'),
        'groupId': 'g1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      final board = boardFromData('b1', data);

      expect(board.minRole, isNull);
    });

    // Task 5 필수 검증 3: boardFromData의 data['ownerId'] as String은
    // non-null 필수다. 그룹 보드도 ownerId가 항상 문자열(`groupOwnerId`가
    // 돌려주는 값)이므로 안전하지만, 그 보장을 테스트로 고정한다.
    test('그룹 보드의 ownerId도 항상 문자열이라 캐스트가 던지지 않는다', () {
      final data = <String, dynamic>{
        'name': 'a group board',
        'ownerId': groupOwnerId('g1'),
        'groupId': 'g1',
        'minRole': 'viewer',
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1)),
      };

      expect(() => boardFromData('b1', data), returnsNormally);
      expect(boardFromData('b1', data).ownerId, isA<String>());
    });
  });

  // Task 5 필수 검증 4 — 1.0.0 격리의 전부가 이 사실 하나다: uid는 콜론을
  // 포함하지 않으므로 "group:<gid>"는 어떤 uid와도 같을 수 없다.
  group('groupOwnerId — 1.0.0 격리 불변 조건', () {
    test('"group:g1"은 콜론을 포함한다', () {
      expect(groupOwnerId('g1'), 'group:g1');
      expect(groupOwnerId('g1').contains(':'), isTrue);
    });

    test('"group:g1"은 realistic한 Firebase uid 1000개 중 어느 것과도 같지 않다', () {
      // Firebase uid 모양을 흉내낸다: 28자, [A-Za-z0-9] — 콜론이 없는
      // 알파벳이다. 실제 uid는 이 알파벳을 벗어나지 않으므로, 이 알파벳
      // 안에서 충돌이 없다는 것은 실제 uid와도 충돌이 없다는 뜻이다.
      const alphabet =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
      final random = Random(42); // 결정적 — 테스트가 매번 같은 값을 돈다.
      final uids = List.generate(
        1000,
        (_) =>
            List.generate(28, (_) => alphabet[random.nextInt(alphabet.length)])
                .join(),
      );

      final groupTag = groupOwnerId('g1');

      expect(uids.contains(groupTag), isFalse);
      for (final uid in uids) {
        expect(uid == groupTag, isFalse);
        // 핵심 메커니즘: uid 알파벳에 콜론이 없다. groupOwnerId는 항상
        // 콜론을 포함한다. 그래서 등호 비교 전에 이미 다른 집합이다.
        expect(uid.contains(':'), isFalse);
      }
    });
  });
}
