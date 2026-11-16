/// 로그인 시도가 **성공적으로 끝났을 때** 그 답이 무엇이었는지.
///
/// 실패(네트워크·권한·알 수 없는 예외)는 여기가 아니라 `Result.failure(AppError)`로
/// 간다. 둘을 나누는 이유: `NeedsEmailVerification`과 `InvalidCredentials`는
/// "서버와 통신이 됐고 답을 받았다"는 뜻이라 오류가 아니다. 사용자가 다음에
/// 할 일도 다르다 — 하나는 메일함을 열고, 하나는 비밀번호를 다시 친다.
sealed class SignInOutcome {
  const SignInOutcome();
}

/// 로그인 완료. 이메일도 인증돼 있다.
class SignedIn extends SignInOutcome {
  const SignedIn();
}

/// 자격 증명은 맞지만 이메일이 아직 인증되지 않았다. 인증 메일을 다시 보냈다.
class NeedsEmailVerification extends SignInOutcome {
  const NeedsEmailVerification();
}

/// 이메일 또는 비밀번호가 틀렸다.
class InvalidCredentials extends SignInOutcome {
  const InvalidCredentials();
}

/// 가입 시도가 성공적으로 끝났을 때의 답.
sealed class SignUpOutcome {
  const SignUpOutcome();
}

/// 계정이 만들어졌고 인증 메일을 보냈다.
class SignedUp extends SignUpOutcome {
  const SignedUp();
}

/// 아래 셋은 사용자가 폼에서 바로잡을 수 있는 입력 문제다. 오류가 아니다.
class EmailAlreadyInUse extends SignUpOutcome {
  const EmailAlreadyInUse();
}

class InvalidEmail extends SignUpOutcome {
  const InvalidEmail();
}

class WeakPassword extends SignUpOutcome {
  const WeakPassword();
}

/// `FirebaseAuthException.code`를 로그인 결과로 읽는다.
///
/// 읽을 수 없으면 `null` — 그건 도메인 결과가 아니라 인프라 실패라는 뜻이고,
/// 호출부가 `reportError`로 `AppError`를 만든다.
/// `invalid-email`도 여기 들어간다. 폼의 validator가 '@'와 '.'가 있는지만
/// 보기 때문에 `"@foo.com"`이나 `"a@@b.com"` 같은 것이 통과해 Firebase까지
/// 간다. 사용자 입장에서는 "이메일이나 비밀번호가 틀렸다"와 같은 일이므로
/// `InvalidCredentials`로 읽는다.
SignInOutcome? signInOutcomeFromCode(String code) => switch (code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-email' =>
        const InvalidCredentials(),
      _ => null,
    };

/// `FirebaseAuthException.code`를 가입 결과로 읽는다. 규칙은 위와 같다.
SignUpOutcome? signUpOutcomeFromCode(String code) => switch (code) {
      'email-already-in-use' => const EmailAlreadyInUse(),
      'invalid-email' => const InvalidEmail(),
      'weak-password' => const WeakPassword(),
      _ => null,
    };

/// 계정 삭제 시도가 **성공적으로 끝났을 때** 그 답.
///
/// 비밀번호가 틀린 것은 오류가 아니다 — 서버와 통신이 됐고 답을 받았다.
/// 로그인의 [InvalidCredentials]와 정확히 같은 경계다: 사용자가 할 일은
/// 비밀번호를 다시 치는 것이지 "잠시 후 다시 시도"가 아니다.
sealed class DeleteAccountOutcome {
  const DeleteAccountOutcome();
}

/// 데이터와 계정이 모두 지워졌다.
class AccountDeleted extends DeleteAccountOutcome {
  const AccountDeleted();
}

/// 재인증에서 비밀번호가 틀렸다. **아무것도 지우지 않았다.**
class WrongPassword extends DeleteAccountOutcome {
  const WrongPassword();
}

/// 비밀번호 변경 시도가 **성공적으로 끝났을 때** 그 답.
///
/// 현재 비밀번호가 틀린 것은 오류가 아니다 — 서버와 통신이 됐고 답을 받았다.
/// [InvalidCredentials]·[WrongPassword]와 같은 경계다.
sealed class ChangePasswordOutcome {
  const ChangePasswordOutcome();
}

/// 바뀌었다. 다음 로그인부터 새 비밀번호를 쓴다.
class PasswordChanged extends ChangePasswordOutcome {
  const PasswordChanged();
}

/// 현재 비밀번호가 틀렸다. **아무것도 바꾸지 않았다.**
class WrongCurrentPassword extends ChangePasswordOutcome {
  const WrongCurrentPassword();
}

/// 서버가 새 비밀번호를 약하다고 거절했다.
///
/// 폼의 정책이 Firebase의 하한보다 엄격하므로 정상 경로에서는 오지 않는다.
/// 그래도 두는 이유는 그 하한이 **서버 설정**이라 바뀔 수 있기 때문이다 —
/// 떨어뜨리면 사용자가 "알 수 없는 오류"를 보게 된다.
class NewPasswordTooWeak extends ChangePasswordOutcome {
  const NewPasswordTooWeak();
}
