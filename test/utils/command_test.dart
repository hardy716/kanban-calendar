import 'dart:async';

import 'package:flutter/foundation.dart';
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
  test('실행 도중 폐기돼도 완료할 때 던지지 않는다', () async {
    // 명령이 **자기 화면을 걷어내는** 동작일 때 실제로 일어난다. 계정
    // 전환은 로그아웃을 거쳐 라우터를 움직이는데, 그때 그 명령을 소유한
    // 보드 목록 화면이 뜯기면서 ViewModel이 `dispose`된다. 서버 응답은
    // 그 뒤에 돌아온다.
    //
    // 고치기 전에는 여기서 `A Command0<void> was used after being disposed`가
    // 올라왔다. 대역에는 지연이 없어 명령이 철거보다 먼저 끝나므로 위젯
    // 테스트로는 드러나지 않았다 — 실제 네트워크에서만 터지는 종류였다.
    final gate = Completer<void>();
    final command = Command0<void>(() async {
      await gate.future;
      return const Result.ok(null);
    });

    final running = command.execute();
    command.dispose();
    gate.complete();

    await expectLater(running, completes);
  });

  test('이미 폐기된 명령을 실행하면 시작할 때 던진다', () async {
    // 위와 반대 방향이다. 폐기된 뒤에 **새로** 실행하는 것은 호출부의
    // 버그이고, 조용히 삼키면 `logout_viewmodel_test.dart`가 폐기 전파를
    // 증명할 방법을 잃는다.
    final command = Command0<void>(() async => const Result.ok(null));
    command.dispose();

    await expectLater(command.execute(), throwsA(isA<FlutterError>()));
  });
}
