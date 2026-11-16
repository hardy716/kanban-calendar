import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/utils/command.dart';
import 'package:kanban_board/utils/result.dart';

void main() {
  group('Command0', () {
    test('실행 전에는 running도 completed도 아니다', () {
      final command = Command0<int>(() async => const Result.ok(1));
      expect(command.running, isFalse);
      expect(command.completed, isFalse);
      expect(command.error, isFalse);
      expect(command.result, isNull);
    });

    test('성공하면 completed가 된다', () async {
      final command = Command0<int>(() async => const Result.ok(1));
      await command.execute();
      expect(command.completed, isTrue);
      expect(command.error, isFalse);
      expect(command.running, isFalse);
    });

    test('실패하면 error가 된다', () async {
      final command = Command0<int>(
        () async => Result.error(Exception('boom')),
      );
      await command.execute();
      expect(command.error, isTrue);
      expect(command.completed, isFalse);
    });

    test('실행 중에는 두 번째 실행이 무시된다', () async {
      // 버튼 연타로 같은 동작이 두 번 나가는 것을 막는 핵심 성질이다.
      var calls = 0;
      final gate = Completer<void>();
      final command = Command0<void>(() async {
        calls++;
        await gate.future;
        return const Result.ok(null);
      });

      final first = command.execute();
      expect(command.running, isTrue);
      await command.execute(); // 무시되어야 한다
      expect(calls, 1);

      gate.complete();
      await first;
      expect(calls, 1);
      expect(command.running, isFalse);
    });

    test('clearResult가 결과를 비운다', () async {
      final command = Command0<int>(() async => const Result.ok(1));
      await command.execute();
      expect(command.completed, isTrue);
      command.clearResult();
      expect(command.completed, isFalse);
      expect(command.result, isNull);
    });

    test('상태가 바뀔 때마다 리스너를 부른다', () async {
      var notifications = 0;
      final command = Command0<int>(() async => const Result.ok(1))
        ..addListener(() => notifications++);
      await command.execute();
      // 시작할 때 1번, 끝날 때 1번.
      expect(notifications, 2);
    });
  });

  group('Command1', () {
    test('인자를 액션에 넘긴다', () async {
      String? seen;
      final command = Command1<void, String>((arg) async {
        seen = arg;
        return const Result.ok(null);
      });
      await command.execute('hello');
      expect(seen, 'hello');
      expect(command.completed, isTrue);
    });
  });
}
