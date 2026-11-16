import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/ui/core/ui/error_feedback.dart';

void main() {
  group('errorMessage', () {
    test('원인이 특정되면 구체적으로 말한다', () {
      expect(errorMessage(const PermissionDenied()), contains('permission'));
      expect(errorMessage(const NetworkUnavailable()), contains('network'));
      expect(errorMessage(const NotFound()), contains('no longer exists'));
    });

    test('세션 만료는 권한 부족과 다르게 말한다', () {
      // 둘을 같은 문구로 뭉개면 사용자가 할 수 있는 일을 못 찾는다.
      final expired = errorMessage(const Unauthenticated());
      expect(expired, contains('sign in'));
      expect(expired, isNot(errorMessage(const PermissionDenied())));
    });

    test('이메일 미인증은 세션 만료와 다르게 말한다', () {
      final unverified = errorMessage(const EmailNotVerified());
      expect(unverified, contains('verify'));
      expect(unverified, isNot(errorMessage(const Unauthenticated())));
    });

    test('잦은 시도는 기다리라고 말한다', () {
      final message = errorMessage(const TooManyRequests());
      expect(message, contains('wait'));
      expect(message, isNot(errorMessage(const Unexpected(0, StackTrace.empty))));
    });

    test('원인이 미상이면 일반 문구를 쓴다', () {
      final error = Unexpected(FormatException('bad'), StackTrace.current);
      expect(errorMessage(error), 'Something went wrong.');
    });

    test('일반 문구에 원본 예외 내용이 새어 나가지 않는다', () {
      // 사용자에게 내부 오류 문자열을 보이지 않는다. 원본은 로그로만 간다.
      final error = Unexpected(FormatException('FIRESTORE INTERNAL'), StackTrace.current);
      expect(errorMessage(error), isNot(contains('FIRESTORE')));
    });
  });
}
