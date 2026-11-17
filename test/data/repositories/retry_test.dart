// 재시도 정책의 게이트.
//
// 이 동작은 한 번 사라졌다가 돌아왔다 — Riverpod의 `appRetryPolicy`가
// `ProviderScope`와 함께 없어졌고, 그 사실을 알아챈 테스트가 하나도
// 없었다. 정책이 provider 레이어에 달려 있어 아무 단위 테스트도 그것을
// 보지 않았기 때문이다. 이 파일이 그 자리를 메운다.
//
// 시계는 주입한다. 실제로 기다리면 테스트가 1.4초씩 느려지고, 대기
// 시간을 **단정**할 수도 없다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/shared/retry.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

/// 대기한 시간을 기록만 하고 실제로는 기다리지 않는다.
class _FakeClock {
  final List<Duration> slept = [];

  Future<void> sleep(Duration duration) async => slept.add(duration);
}

/// 정해진 결과를 순서대로 돌려주는 동작. 호출 횟수를 센다.
class _Action<T> {
  _Action(this._results);

  final List<Result<T>> _results;
  int calls = 0;

  Future<Result<T>> call() async {
    final result = _results[calls.clamp(0, _results.length - 1)];
    calls++;
    return result;
  }
}

Result<int> get _network => Result.error(const NetworkUnavailable());

void main() {
  late _FakeClock clock;

  setUp(() => clock = _FakeClock());

  test('성공하면 한 번만 부르고 그대로 돌려준다', () async {
    final action = _Action([const Result.ok(7)]);

    final result = await withRetry(action.call, sleep: clock.sleep);

    expect((result as Ok<int>).value, 7);
    expect(action.calls, 1);
    expect(clock.slept, isEmpty);
  });

  test('네트워크 실패는 다시 시도하고, 성공하면 거기서 멈춘다', () async {
    final action = _Action([_network, _network, const Result.ok(7)]);

    final result = await withRetry(action.call, sleep: clock.sleep);

    expect((result as Ok<int>).value, 7);
    expect(action.calls, 3, reason: '두 번 실패했으니 세 번 불려야 한다');
    expect(clock.slept, hasLength(2), reason: '재시도 사이에만 기다린다');
  });

  test('대기는 200ms에서 시작해 두 배씩 늘어난다', () async {
    // 옛 appRetryPolicy가 쓰던 값 그대로다. 간격을 고정해 두지 않으면
    // 조용히 바뀌어도 아무도 모른다.
    final action = _Action([_network]);

    await withRetry(action.call, sleep: clock.sleep);

    expect(clock.slept, [
      const Duration(milliseconds: 200),
      const Duration(milliseconds: 400),
      const Duration(milliseconds: 800),
    ]);
  });

  test('계속 실패하면 네 번 부르고 마지막 실패를 돌려준다', () async {
    // 재시도 3회 = 최초 1회 + 3회.
    final action = _Action([_network]);

    final result = await withRetry(action.call, sleep: clock.sleep);

    expect(action.calls, 4);
    expect((result as Error<int>).error, isA<NetworkUnavailable>());
  });

  group('다시 시도하지 않는 원인', () {
    // 기다린다고 달라지지 않는 실패들. 재시도하면 사용자만 더 기다린다.
    final terminal = <String, AppError>{
      'PermissionDenied': const PermissionDenied(),
      'Unauthenticated': const Unauthenticated(),
      'NotFound': const NotFound(),
      'EmailNotVerified': const EmailNotVerified(),
      // 이건 다시 시도하는 것이 **해롭다** — 잠금만 길어진다.
      'TooManyRequests': const TooManyRequests(),
    };

    for (final entry in terminal.entries) {
      test('${entry.key}는 즉시 돌려준다', () async {
        final action = _Action<int>([Result.error(entry.value)]);

        final result = await withRetry(action.call, sleep: clock.sleep);

        expect(action.calls, 1);
        expect(clock.slept, isEmpty);
        expect((result as Error<int>).error, same(entry.value));
      });
    }

    test('Unexpected도 즉시 돌려준다 — 무슨 일인지 모르는데 되풀이하지 않는다',
        () async {
      final error = Unexpected(Exception('?'), StackTrace.empty);
      final action = _Action<int>([Result.error(error)]);

      final result = await withRetry(action.call, sleep: clock.sleep);

      expect(action.calls, 1);
      expect((result as Error<int>).error, same(error));
    });

    test('분류되지 않은 날것의 예외도 즉시 돌려준다', () async {
      // Repository가 분류를 빠뜨린 경로다. NetworkUnavailable이 아니므로
      // 재시도하지 않는다 — 모르는 실패를 되풀이하는 쪽이 위험하다.
      final action = _Action<int>([Result.error(Exception('raw'))]);

      await withRetry(action.call, sleep: clock.sleep);

      expect(action.calls, 1);
    });
  });

  test('attempts를 0으로 두면 재시도하지 않는다', () async {
    final action = _Action([_network]);

    await withRetry(action.call, attempts: 0, sleep: clock.sleep);

    expect(action.calls, 1);
    expect(clock.slept, isEmpty);
  });
}
