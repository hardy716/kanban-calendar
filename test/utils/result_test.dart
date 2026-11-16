import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/utils/result.dart';

void main() {
  group('Result', () {
    test('Ok는 값을 담는다', () {
      const result = Result.ok(42);
      expect(result, isA<Ok<int>>());
      expect((result as Ok<int>).value, 42);
    });

    test('Error는 예외를 담는다', () {
      final boom = Exception('boom');
      final result = Result<int>.error(boom);
      expect(result, isA<Error<int>>());
      expect((result as Error<int>).error, same(boom));
    });

    test('switch가 두 갈래로 망라된다', () {
      // sealed이므로 Ok와 Error만 있으면 default 없이 컴파일된다.
      String describe(Result<int> r) => switch (r) {
            Ok<int>() => 'ok:${r.value}',
            Error<int>() => 'err:${r.error}',
          };

      expect(describe(const Result.ok(1)), 'ok:1');
      expect(describe(Result.error(Exception('x'))), startsWith('err:'));
    });
  });
}
