import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';

void main() {
  group('커스텀 비밀번호 정책의 코드도 읽는다', () {
    // Identity Platform에 커스텀 정책을 켜면 Firebase가 옛 `weak-password`
    // 대신 아래 코드를 보낸다. 매핑하지 않던 때는 정책에 걸린 가입이
    // `Unexpected`로 떨어져 "문제가 발생했습니다"라는 일반 문구를 받았다 —
    // 운영에서 `abc123+`로 눌러 보고 찾았다.
    test('password-does-not-meet-requirements를 WeakPassword로 읽는다', () {
      expect(signUpOutcomeFromCode('password-does-not-meet-requirements'),
          isA<WeakPassword>());
    });

    test('옛 코드도 그대로 읽는다 — 정책을 끄면 그쪽이 온다', () {
      expect(signUpOutcomeFromCode('weak-password'), isA<WeakPassword>());
    });
  });

  group('signInOutcomeFromCode', () {
    test('자격 증명이 틀린 세 코드는 InvalidCredentials로', () {
      for (final code in ['user-not-found', 'wrong-password', 'invalid-credential']) {
        expect(signInOutcomeFromCode(code), isA<InvalidCredentials>(), reason: code);
      }
    });

    test('invalid-email도 InvalidCredentials로 — 폼 validator가 다 못 거른다', () {
      // validator가 '@'와 '.' 유무만 봐서 "@foo.com" 같은 게 통과한다.
      expect(signInOutcomeFromCode('invalid-email'), isA<InvalidCredentials>());
    });

    test('모르는 코드는 null — 호출부가 AppError로 분류한다', () {
      expect(signInOutcomeFromCode('too-many-requests'), isNull);
      expect(signInOutcomeFromCode('network-request-failed'), isNull);
    });
  });

  group('signUpOutcomeFromCode', () {
    test('사용자가 폼에서 고칠 수 있는 세 코드는 각각의 결과로', () {
      expect(signUpOutcomeFromCode('email-already-in-use'), isA<EmailAlreadyInUse>());
      expect(signUpOutcomeFromCode('invalid-email'), isA<InvalidEmail>());
      expect(signUpOutcomeFromCode('weak-password'), isA<WeakPassword>());
    });

    test('모르는 코드는 null', () {
      expect(signUpOutcomeFromCode('operation-not-allowed'), isNull);
      expect(signUpOutcomeFromCode('network-request-failed'), isNull);
    });
  });

  group('각 매퍼는 그 호출이 실제로 낼 수 있는 코드만 읽는다', () {
    test('한쪽에만 나는 코드가 다른 쪽에서 매치되지 않는다', () {
      // 매치되면 엉뚱한 안내가 나간다.
      expect(signUpOutcomeFromCode('wrong-password'), isNull);
      expect(signInOutcomeFromCode('weak-password'), isNull);
    });

    test('invalid-email은 두 호출 모두에서 나므로 양쪽이 읽는다', () {
      // Firebase가 signIn/createUser 둘 다에서 내는 코드다. 겹치는 게 맞다.
      expect(signInOutcomeFromCode('invalid-email'), isA<InvalidCredentials>());
      expect(signUpOutcomeFromCode('invalid-email'), isA<InvalidEmail>());
    });
  });
}
