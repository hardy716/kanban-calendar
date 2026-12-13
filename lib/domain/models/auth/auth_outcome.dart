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
      // Firebase가 쓰는 코드가 둘이다. 커스텀 비밀번호 정책이 켜져 있으면
      // 옛 `weak-password` 대신 아래 코드가 온다 — 그것을 매핑하지 않아
      // 정책에 걸린 가입이 "문제가 발생했습니다"라는 일반 문구를 받았다.
      // 운영에서 `abc123+`로 눌러 보고 찾았다.
      'weak-password' || 'password-does-not-meet-requirements' =>
        const WeakPassword(),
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

/// 소유한 그룹에 다른 멤버가 남아 있어 탈퇴를 막았다. **아무것도
/// 지우지 않았다.**
///
/// [WrongPassword]와 같은 경계다 — 서버(Firestore)와 통신이 됐고 "지금은
/// 안 된다"는 확정된 답을 받았다. 사용자가 할 수 있는 일(다른 멤버를
/// 내보내거나, 그 멤버들이 그룹을 나가기를 기다리거나)이 있는 상태라
/// 오류로 뭉개지 않는다 — `TooManyRequests`가 일반 오류와 나뉘는 것과
/// 같은 이유다.
///
/// **왜 블락인가(소유권 이전이 아니라):** 그룹을 지우면 다른 멤버들의
/// 보드가 함께 사라진다 — 소유자 한 명이 탈퇴했다는 이유로 남의 데이터를
/// 지우는 것은 파괴적이다. 반대로 소유권을 자동으로 넘기면 받는 사람이
/// 동의한 적 없는 책임을 떠안는다. 이 앱에는 소유권 이전 기능 자체가
/// 없고(`ownerId`는 `firestore.rules`의 `ownerUnchanged()`가 생성 시
/// 고정한다 — Task 3 참고) 그룹 삭제 버튼도 아직 없다. 그래서 이
/// 메시지가 가리키는 유일한 실제 경로는 "그룹 관리 화면에서 다른
/// 멤버를 전부 내보내 혼자 남기"다(Task 11의 추방 기능) — 그러면 다음
/// 탈퇴 시도가 [groupNames]의 그룹을 사라지는 쪽으로 자동 처리한다
/// (`DeleteGroupWithContentUseCase`). 그 사실을 아는 상태로 내리는
/// 결정이라는 점이 자동 파괴와 다르다.
class BlockedByGroupOwnership extends DeleteAccountOutcome {
  const BlockedByGroupOwnership(this.groupNames);

  /// 다른 멤버가 남아 있어 탈퇴를 막은 그룹들의 이름. 비어 있지 않다 —
  /// 비었으면 애초에 이 outcome이 나오지 않는다.
  final List<String> groupNames;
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

/// 다른 계정으로 갈아타는 시도가 **성공적으로 끝났을 때** 그 답.
///
/// 각 경우가 "지금 세션이 누구인가"를 함께 말한다. 그것이 이 흐름의 핵심
/// 위험이기 때문이다 — 전환은 지금 쓰고 있는 세션을 건드리는 유일한 동작이라,
/// 실패했을 때 어느 계정에 남아 있는지가 분명하지 않으면 사용자는 자기가
/// 로그아웃됐는지조차 모른다.
sealed class SwitchAccountOutcome {
  const SwitchAccountOutcome();
}

/// 새 계정으로 바뀌었다. 옛 세션은 사라졌다.
class AccountSwitched extends SwitchAccountOutcome {
  const AccountSwitched();
}

/// 지금 로그인된 바로 그 계정이다. **아무 일도 하지 않았다.**
///
/// 서버에 묻지 않고 거른다 — 같은 계정으로 다시 로그인하는 것은 성공해
/// 버리므로, 서버에 맡기면 "전환했다"는 답을 받고 사용자는 무엇이 바뀐
/// 건지 알 수 없다.
class SameAccount extends SwitchAccountOutcome {
  const SameAccount();
}

/// 이메일이나 비밀번호가 틀렸다. **옛 세션은 그대로다.**
///
/// 먼저 로그아웃하지 않는 이유가 이 경우에 있다 — 오타 한 번에 쓰고 있던
/// 세션을 잃으면 안 된다. [SwitchAccountViewModel]의 머리말 참고.
class SwitchCredentialsRejected extends SwitchAccountOutcome {
  const SwitchCredentialsRejected();
}

/// 자격은 맞았지만 그 계정의 이메일이 인증되지 않았다.
///
/// **세션은 이미 그 계정으로 바뀌었다.** Firebase의 로그인은 성공했고,
/// 미인증이라는 사실은 그 뒤에 드러난다(`AuthRepository.signIn`이
/// `NeedsEmailVerification`을 돌려주는 경로와 같다). `isAuthenticated`가
/// false가 되므로 라우터가 로그인 화면으로 보낸다 — 옛 계정으로 돌아가려면
/// 거기서 다시 로그인해야 한다. 그 사실을 사용자에게 말해야 한다.
class SwitchNeedsEmailVerification extends SwitchAccountOutcome {
  const SwitchNeedsEmailVerification();
}
