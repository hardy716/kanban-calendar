/// 로그인·가입 폼이 **서버에 보내기 전에** 거르는 자격 형식 규칙.
///
/// 여기 있는 것은 전부 순수 함수다 — import가 한 줄도 없다. 그래서 도메인
/// 테스트가 Flutter도 Firebase도 세우지 않고 돈다.
///
/// **문구를 돌려주지 않고 원인을 돌려준다.** 이 레포가 `AppError`에 대해
/// 지키는 규칙과 같다: 원인은 도메인이 정하고, 사용자에게 보일 말은 UI가
/// 고른다. 둘을 한 타입에 묶으면 화면마다 다르게 말할 수도, 다국어화할 수도
/// 없다.
library;

/// 이메일이 어긴 형식 규칙. 문제가 없으면 `null`이 돌아온다.
enum EmailProblem { empty, malformed }

/// **새** 비밀번호가 어긴 정책. 문제가 없으면 `null`이 돌아온다.
///
/// 로그인에는 적용하지 않는다. 정책을 뒤에 바꾸면 그 전에 만들어진 비밀번호를
/// 쓰는 사람이 **로그인 폼에서** 막히는데, 그 비밀번호는 서버에서 여전히
/// 유효하다. 정책은 비밀번호를 **만드는 순간**에만 건다.
enum PasswordProblem {
  empty,
  tooShort,
  missingLowercase,
  missingDigit,
  missingSymbol,

  /// 기호를 넣긴 했는데 **서버가 인정하지 않는** 것뿐이다(`+`·`=` 등).
  /// [missingSymbol]과 나누는 이유는 그쪽 머리말에 적혀 있다.
  unsupportedSymbol,
}

/// 새 비밀번호의 최소 길이. Firebase Auth의 하한(6)과 같은 값이다 —
/// 더 낮추면 서버가 `weak-password`로 되돌려보낸다.
const minPasswordLength = 6;

/// 실무용 이메일 형식. RFC 5322 전체를 구현하지 않는다.
///
/// 목적이 "유효한 주소만 통과시키는 것"이 아니라 "오타를 폼에서 잡는 것"이기
/// 때문이다. 진짜 검증은 인증 메일이 도착하는지로 한다 — 정규식이 아무리
/// 정교해도 수신 가능 여부는 알 수 없다.
///
/// 로컬 파트에 `+`를 허용하는 것이 중요하다. `name+tag@gmail.com` 꼴의
/// 별칭은 실제로 쓰이고(이 레포의 QA 계정이 그렇게 생겼다), 막으면 멀쩡한
/// 주소를 거절하게 된다.
final _emailPattern = RegExp(
  r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+"
  r'@'
  r'[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?'
  r'(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$',
);

/// 대문자가 아니라 **소문자**를 요구한다.
///
/// 서버(Firebase Identity Platform)의 비밀번호 정책이 표현할 수 있는 조건이
/// `containsLowercaseCharacter`뿐이기 때문이다 — "영문 아무거나"라는 조건이
/// 없다. 클라이언트만 느슨하게 두면 `ABCDEF1!` 같은 값이 이 폼을 통과한 뒤
/// 서버에서 거절당하고, 사용자는 어디가 틀렸는지 모르는 일반 문구를 받는다.
/// 양쪽을 **정확히 같은 규칙**으로 맞춘다.
final _lowercase = RegExp(r'[a-z]');
final _digit = RegExp(r'[0-9]');

/// 서버가 **기호로 인정하는** 글자들.
///
/// 한동안 `[^A-Za-z0-9]`였다 — "영문·숫자가 아니면 전부 기호". 열거하면
/// 목록에 없는 기호를 쓴 사람이 막힌다는 것이 이유였는데, **그 사람은
/// 어차피 서버에서 막힌다.** Identity Platform의
/// `allowedNonAlphanumericCharacters`에는 `+`와 `=`가 없어서, `abc123+`는
/// 이 폼을 통과한 뒤 400으로 거절당하고 사용자는 "문제가 발생했습니다"라는
/// 일반 문구를 받았다. 폼이 통과시킨 비밀번호가 왜 거절됐는지 알 길이
/// 없는 상태였고, 운영에서 눌러 보고서야 찾았다.
///
/// 그래서 **서버 목록을 그대로 옮긴다.** 아래 집합은
/// `https://identitytoolkit.googleapis.com/v2/passwordPolicy?key=…`가
/// 돌려주는 값이다(키는 공개 식별자라 누구나 읽을 수 있다). 서버 정책을
/// 바꾸면 여기도 같이 바꿔야 한다 — 어긋나면 그때 다시 같은 증상이 난다.
///
/// 목록에 없는 글자를 **금지하지는 않는다.** 서버의 목록은 "무엇이 기호
/// 요건을 채우는가"를 정하는 것이라, `abc123!+`처럼 허용 기호가 하나라도
/// 있으면 통과한다.
final _symbol = RegExp(r'''[$*.\[\]{}()?"!@#%&/\\,><':;|_~^`-]''');

/// 영문·숫자가 아닌 글자. [_symbol]과 함께 "기호를 넣긴 했는데 서버가
/// 인정하지 않는 것뿐"인 경우를 가려내는 데 쓴다.
final _anyNonAlphanumeric = RegExp(r'[^A-Za-z0-9]');

/// 이메일 형식을 본다. [EmailProblem]이 없으면 `null`.
EmailProblem? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return EmailProblem.empty;
  if (!_emailPattern.hasMatch(email)) return EmailProblem.malformed;
  return null;
}

/// **새** 비밀번호가 정책을 지키는지 본다. 지키면 `null`.
///
/// 앞 규칙부터 하나만 돌려준다. 어긴 것을 한꺼번에 늘어놓으면 폼이 문단을
/// 띄우게 되고, 사용자는 어디부터 고쳐야 할지 더 모른다.
///
/// 공백을 **떼지 않는다.** 이메일과 다른 점이다 — 공백은 비밀번호의 적법한
/// 글자이고, 여기서 떼면 사용자가 친 것과 서버에 가는 것이 달라진다.
PasswordProblem? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return PasswordProblem.empty;
  if (password.length < minPasswordLength) return PasswordProblem.tooShort;
  if (!_lowercase.hasMatch(password)) return PasswordProblem.missingLowercase;
  if (!_digit.hasMatch(password)) return PasswordProblem.missingDigit;
  if (!_symbol.hasMatch(password)) {
    // 기호를 넣긴 했는데 서버가 인정하지 않는 것이면 다른 문제다. 둘을
    // 뭉개면 `abc123+`를 친 사람이 "기호를 넣으세요"를 받는다 — 넣었는데
    // 넣으라고 하는 꼴이다.
    return _anyNonAlphanumeric.hasMatch(password)
        ? PasswordProblem.unsupportedSymbol
        : PasswordProblem.missingSymbol;
  }
  return null;
}
