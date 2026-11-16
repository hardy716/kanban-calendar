import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/board_api_model.dart';
import 'package:kanban_board/domain/models/board/board.dart';

void main() {
  Board build({int? colorValue}) => Board(
        id: 'b1',
        name: 'Sprint 1',
        ownerId: 'u1',
        createdAt: DateTime(2026, 10, 1),
        colorValue: colorValue,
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
  });
}
