import 'package:flutter/foundation.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// 로그인·가입에 넘기는 자격 증명 묶음.
///
/// [Command1]이 인자를 하나만 받기 때문에 존재한다. 레코드가 아니라 클래스인
/// 이유는 이름이 붙은 타입이어야 뷰에서 `CredentialsArgs(...)`로 읽히고,
/// 같은 타입 두 개(String, String)를 위치로 섞어 넣을 수 없기 때문이다 —
/// 이메일과 비밀번호가 뒤바뀐 호출은 컴파일되면 안 된다.
@immutable
class CredentialsArgs {
  const CredentialsArgs({required this.email, required this.password});

  final String email;
  final String password;
}

/// 로그인 화면의 상태와 명령.
///
/// 공식 아키텍처로 넘어온 **마지막** 화면이다. 예전에는 폼이
/// `currentUserProvider.notifier`를 직접 잡아 `_isLoading`과 `_errorMessage`를
/// 손으로 돌렸는데, 그 둘 중 로딩은 [Command.running]으로, 실패는
/// [Command.error]로 옮겨왔다.
///
/// 이 모델의 핵심은 **도메인 결과와 인프라 실패를 섞지 않는다**는 것이다.
/// `InvalidCredentials`·`EmailAlreadyInUse` 같은 답은 `Result.ok`로 와서
/// [signInOutcome]·[signUpOutcome]에 앉고, 명령은 `completed`가 된다.
/// 이것을 `error`로 뭉개면 비밀번호 오타와 네트워크 장애가 구분되지 않아
/// 화면이 "다시 시도해 주세요"밖에 말할 수 없다 — 그 구분이
/// `AuthRepository`가 존재하는 이유의 절반이다.
///
/// 스트림을 구독하지 않으므로 [dispose]를 재정의하지 않는다. 칸반·보드
/// 목록·달력 ViewModel이 `dispose`에서 끊던 Firestore 리스너가 여기엔
/// 없다 — 인증 상태 변화는 `AuthRepository`가 들고 라우터가 듣는다.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({required AuthRepository authRepository})
      : _authRepository = authRepository {
    signIn = Command1(_signIn);
    signUp = Command1(_signUp);
    sendPasswordReset = Command1(_sendPasswordReset);
    sendVerificationEmail = Command0(_sendVerificationEmail);
    checkEmailVerified = Command0(_checkEmailVerified);
  }

  final AuthRepository _authRepository;

  late final Command1<void, CredentialsArgs> signIn;
  late final Command1<void, CredentialsArgs> signUp;

  /// 비밀번호 재설정 메일. 인자는 메일을 받을 주소다 — 로그인 전에도 쓰는
  /// 경로라서 세션에서 꺼낼 수 없다.
  late final Command1<void, String> sendPasswordReset;

  /// 인증 메일 재전송. 인자가 없다 — 대상은 지금 로그인된 사용자다.
  late final Command0<void> sendVerificationEmail;

  /// 서버에서 인증 상태를 다시 읽는다. 결과는 [verified]로 나온다.
  late final Command0<void> checkEmailVerified;

  SignInOutcome? _signInOutcome;
  SignUpOutcome? _signUpOutcome;
  bool _verified = false;

  /// 마지막 [signIn]이 받은 답. 아직 시도하지 않았거나 그 시도가 실패로
  /// 끝났으면 null이다.
  ///
  /// 실패했을 때 null로 되돌리는 것이 중요하다 — 자격 오류 다음에 네트워크
  /// 장애가 오면 배너는 네트워크 문구를 말해야 하는데, 옛 답이 남아 있으면
  /// 사용자는 맞는 비밀번호를 계속 다시 친다.
  SignInOutcome? get signInOutcome => _signInOutcome;

  /// 마지막 [signUp]이 받은 답. 규칙은 [signInOutcome]과 같다.
  SignUpOutcome? get signUpOutcome => _signUpOutcome;

  /// 이메일 인증이 **확인됐는지**. [checkEmailVerified]만 이 값을 올린다.
  ///
  /// `checkEmailVerified.completed`와 다른 사실이다. 서버가 "아직 아니다"
  /// (`Ok(false)`)라고 답해도 그 호출은 성공이므로 명령은 completed가 된다 —
  /// 그걸 넘어갈 신호로 읽어 아직 인증하지 않은 사용자를 빈 보드 목록에
  /// 떨어뜨린 버그가 이 레포에 실제로 있었다. 화면은 이 값을 봐야 한다.
  bool get verified => _verified;

  Future<Result<void>> _signIn(CredentialsArgs args) async {
    // 앞선 답을 먼저 버린다. 이번 시도의 결과만 화면에 남아야 한다.
    _signInOutcome = null;
    notifyListeners();

    final result = await _authRepository.signIn(
      email: args.email,
      password: args.password,
    );

    switch (result) {
      case Ok(:final value):
        _signInOutcome = value;
        notifyListeners();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  Future<Result<void>> _signUp(CredentialsArgs args) async {
    _signUpOutcome = null;
    notifyListeners();

    final result = await _authRepository.signUp(
      email: args.email,
      password: args.password,
    );

    switch (result) {
      case Ok(:final value):
        _signUpOutcome = value;
        notifyListeners();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  Future<Result<void>> _sendPasswordReset(String email) =>
      _authRepository.sendPasswordResetEmail(email);

  Future<Result<void>> _sendVerificationEmail() =>
      _authRepository.sendVerificationEmail();

  Future<Result<void>> _checkEmailVerified() async {
    final result = await _authRepository.checkEmailVerified();

    switch (result) {
      case Ok(:final value):
        // `false`도 성공이다 — 다만 넘어갈 신호는 아니다([verified] 참고).
        _verified = value;
        notifyListeners();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }
}
