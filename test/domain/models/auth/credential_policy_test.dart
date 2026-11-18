// 가입 폼이 서버에 보내기 전에 거르는 규칙들.
//
// 표로 두는 이유: 규칙 하나를 고칠 때 **어떤 입력이 통과하고 어떤 것이
// 막히는지**를 한눈에 보고 고치게 하려는 것이다. 흩어진 테스트로는 "이
// 입력이 왜 통과하지"를 찾으려면 파일을 훑어야 한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/auth/credential_policy.dart';

void main() {
  group('서버 허용 목록과 어긋나지 않는다', () {
    // 서버(Identity Platform)의 `allowedNonAlphanumericCharacters`에는
    // `+`와 `=`가 **없다**. 클라이언트가 "영문·숫자가 아니면 전부 기호"로
    // 보던 때는 `abc123+`가 이 폼을 통과한 뒤 서버에서 400으로 거절당했고,
    // 사용자는 "문제가 발생했습니다"라는 일반 문구를 받았다 — 폼이
    // 통과시킨 비밀번호가 왜 거절됐는지 알 길이 없었다. 운영에서 실제로
    // 눌러 확인한 동작이다.

    test('허용 목록에 없는 기호만 있으면 막는다', () {
      expect(validateNewPassword('abc123+'),
          PasswordProblem.unsupportedSymbol);
      expect(validateNewPassword('abc123='),
          PasswordProblem.unsupportedSymbol);
    });

    test('기호가 아예 없는 것과는 다른 문제로 구분한다', () {
      // 둘을 같은 문제로 뭉개면 `abc123+`를 친 사람이 "기호를 넣으세요"를
      // 받는다 — 넣었는데 넣으라고 한다.
      expect(validateNewPassword('abc123'), PasswordProblem.missingSymbol);
    });

    test('허용 목록의 기호는 통과한다', () {
      const allowed = ['!', '@', '#', r'$', '%', '^', '&', '*', '_', '-',
          '.', '?', '~', '(', ')', '[', ']', '{', '}', '<', '>', ':', ';',
          '|', ',', '/', "'", '"', '`'];
      for (final symbol in allowed) {
        expect(validateNewPassword('abc123$symbol'), isNull,
            reason: '허용 기호 $symbol 이 막혔다');
      }
    });

    test('허용 기호가 하나라도 있으면 통과한다', () {
      // `+`가 섞여 있어도 `!`가 요건을 채운다. 서버의 목록은 "무엇이
      // 요건을 채우는가"를 정하는 것이지 다른 글자를 금지하지 않는다.
      expect(validateNewPassword('abc123!+'), isNull);
    });
  });

  group('validateEmail — 통과해야 하는 것', () {
    const valid = [
      'hardy@test.com',
      'a@b.c',
      // 별칭. 막으면 멀쩡한 주소를 거절한다 — 이 레포의 QA 계정이 이 꼴이다.
      'tester+qa3@gmail.com',
      'first.last@sub.example.co.kr',
      "o'brien!#\$%&*+/=?^_`{|}~-@example.com",
      'UPPER@EXAMPLE.COM',
      // 앞뒤 공백은 떼고 본다.
      '  hardy@test.com  ',
    ];

    for (final email in valid) {
      test('"$email"', () => expect(validateEmail(email), isNull));
    }
  });

  group('validateEmail — 막아야 하는 것', () {
    const cases = <String, EmailProblem>{
      '': EmailProblem.empty,
      '   ': EmailProblem.empty,
      'hardy': EmailProblem.malformed,
      'hardy@': EmailProblem.malformed,
      '@test.com': EmailProblem.malformed,
      // 점이 없는 도메인. 옛 검사(`contains('.')`)도 잡던 것이다.
      'hardy@test': EmailProblem.malformed,
      // 옛 검사를 **통과하던** 것들 — 정규식이 새로 잡는 자리다.
      '@foo.com': EmailProblem.malformed,
      'a@@b.com': EmailProblem.malformed,
      'a b@test.com': EmailProblem.malformed,
      'hardy@test..com': EmailProblem.malformed,
      'hardy@-test.com': EmailProblem.malformed,
      'hardy@test.com.': EmailProblem.malformed,
    };

    cases.forEach((email, expected) {
      test('"$email" → ${expected.name}',
          () => expect(validateEmail(email), expected));
    });
  });

  test('validateEmail은 null도 비어 있는 것으로 본다', () {
    expect(validateEmail(null), EmailProblem.empty);
  });

  group('validateNewPassword — 통과해야 하는 것', () {
    const valid = [
      // README가 데모 자격으로 적는 값. 여기서 깨지면 문서가 거짓말이 된다.
      'test123!',
      'a1!aaa',
      'Pa55w0rd!',   // 대소문자 섞여도 소문자가 있으면 된다
      'aaa1 !',   // 공백도 기호로 센다
    ];

    for (final password in valid) {
      test('"$password"', () => expect(validateNewPassword(password), isNull));
    }
  });

  group('validateNewPassword — 막아야 하는 것', () {
    const cases = <String, PasswordProblem>{
      '': PasswordProblem.empty,
      'a1!': PasswordProblem.tooShort,
      'a1!aa': PasswordProblem.tooShort,          // 5자
      '123456!': PasswordProblem.missingLowercase,
      // 서버 정책이 표현할 수 있는 조건이 '소문자'뿐이라 대문자만으로는 안 된다.
      'ABCDEF1!': PasswordProblem.missingLowercase,
      'abcdef!': PasswordProblem.missingDigit,
      'abcd1234': PasswordProblem.missingSymbol,
      'test123': PasswordProblem.missingSymbol,   // 기호만 빠진 흔한 실수
      // 한글은 소문자가 아니다 — 기호로 세어지므로 symbol은 채우지만
      // lowercase는 못 채운다.
      '한글123!': PasswordProblem.missingLowercase,
    };

    cases.forEach((password, expected) {
      test('"$password" → ${expected.name}',
          () => expect(validateNewPassword(password), expected));
    });
  });

  test('앞 규칙부터 하나만 돌려준다 — 폼이 문단을 띄우지 않게', () {
    // 짧고, 영문도 숫자도 기호도 없다. 그래도 '짧다'만 나온다.
    expect(validateNewPassword('가나'), PasswordProblem.tooShort);
  });

  test('비밀번호는 공백을 떼지 않는다 — 공백도 적법한 글자다', () {
    // 떼면 사용자가 친 것과 서버에 가는 것이 달라진다.
    expect(validateNewPassword('  a1!  '), isNull);
    expect(validateNewPassword('      '), PasswordProblem.missingLowercase);
  });

  test('최소 길이는 Firebase의 하한과 같다', () {
    // 더 낮추면 서버가 weak-password로 되돌려보낸다.
    expect(minPasswordLength, 6);
  });
}
