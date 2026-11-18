import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/result.dart';
import 'auth_repository.dart';

/// 서버 없이 도는 [AuthRepository]. 데모 빌드가 쓴다.
///
/// **처음부터 로그인된 상태로 시작한다.** 포트폴리오를 보러 온 사람이 로그인
/// 화면에서 멈추지 않고 바로 보드를 보게 하려는 것이다.
///
/// 그러면서도 **어떤 버튼도 숨기지 않는다.** 로그아웃하면 정말 로그아웃되고,
/// 그 뒤 아무 자격으로나 다시 들어올 수 있다. 탈퇴도 실제로 동작해서 데이터가
/// 사라진다 — 새로고침하면 시드로 돌아오므로 되돌릴 수 없는 일이 아니다.
///
/// **들어온 주소를 그대로 신원으로 쓴다.** 한동안 [email]과 [userId]가
/// 무엇으로 로그인하든 고정값이었는데, 그러면 '다른 계정으로 로그인'이
/// 데모에서만 아무 일도 하지 않는다 — 창은 뜨고 스낵바도 뜨는데 AppBar의
/// 계정은 그대로이고, 같은 계정인지 보는 검사도 영영 걸리지 않는다. 버튼을
/// 숨기지 않겠다고 해 놓고 동작만 숨긴 셈이었다.
///
/// 그래서 다른 주소로 들어오면 **그 계정의 (빈) 작업 공간**이 열린다.
/// 보드가 하나도 없는 것이 맞는 답이다. 시드가 붙어 있는 [demoEmail]로
/// 돌아오면 원래 데이터가 그대로 있다.
///
/// 이 "아무것도 숨기지 않는다"가 중요하다. 데모 전용으로 UI를 분기하기
/// 시작하면 방문자가 보는 앱과 실제 앱이 달라지고, 그 분기는 운영 코드에
/// 남는다. 여기서는 `AuthRepository` 구현 하나를 바꾸는 것으로 끝난다.
class AuthRepositoryMemory extends AuthRepository {
  AuthRepositoryMemory({
    this.demoUserId = defaultUserId,
    this.demoEmail = 'hardy@test.com',
  });

  /// 데모 세션의 uid. [LocalDataService]가 읽어 오는 데이터의 소유자와
  /// **같아야 한다** — 어긋나면 소유자 필터에 걸려 빈 보드가 열린다.
  static const defaultUserId = 'demo-user';

  final String demoUserId;
  final String demoEmail;

  bool _signedIn = true;

  /// 지금 들어와 있는 주소. 처음에는 시드가 붙어 있는 [demoEmail]이다.
  late String _email = demoEmail;

  @override
  bool get isAuthenticated => _signedIn;

  @override
  String? get userId => _signedIn ? _userIdOf(_email) : null;

  @override
  String? get email => _signedIn ? _email : null;

  /// 주소에서 uid를 만든다.
  ///
  /// [demoEmail]만 [demoUserId]로 간다 — 번들 JSON의 소유자가 그 값이라,
  /// 어긋나면 소유자 필터에 걸려 시드가 보이지 않는다. 다른 주소는 각자
  /// 다른 uid를 받아 서로의 보드를 보지 못한다.
  String _userIdOf(String email) =>
      email == demoEmail ? demoUserId : 'demo-$email';

  /// 주소를 신원으로 쓰기 전에 다듬는다. 대소문자와 앞뒤 공백만 무시하면
  /// 되고, 그 규칙은 전환 창이 같은 계정인지 보는 규칙과 같아야 한다
  /// (`SwitchAccountViewModel`).
  static String _normalize(String email) => email.trim().toLowerCase();

  /// 데모에는 인증 대기 상태가 없다. 메일함이 없으니 빠져나올 길도 없다.
  @override
  bool get needsEmailVerification => false;

  /// 자격을 보지 않는다 — 아무 이메일·비밀번호로나 들어온다.
  ///
  /// 데모에서 자격을 검사할 근거가 없다. 틀렸다고 돌려보내면 방문자는 적어둔
  /// 비밀번호를 찾으러 README로 돌아가야 하는데, 비밀번호를 없애려고 로컬
  /// 데모를 고른 것이다.
  @override
  Future<Result<SignInOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    _email = _normalize(email);
    _signedIn = true;
    notifyListeners();
    return const Result.ok(SignedIn());
  }

  @override
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  }) async {
    // 가입도 바로 통과시킨다. 인증 메일을 받을 곳이 없으므로 인증 대기로
    // 보내면 거기서 갇힌다. 가입한 주소가 곧 신원이다 — 로그인과 같다.
    _email = _normalize(email);
    _signedIn = true;
    notifyListeners();
    return const Result.ok(SignedUp());
  }

  @override
  Future<Result<void>> sendVerificationEmail() async => const Result.ok(null);

  @override
  Future<Result<bool>> checkEmailVerified() async => const Result.ok(true);

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) async =>
      const Result.ok(null);

  /// 비어 있지만 않으면 통과한다. 빈 값은 화면의 가드가 먼저 막는다.
  @override
  Future<Result<bool>> reauthenticate({required String password}) async =>
      Result.ok(password.isNotEmpty);

  /// 데모에는 저장된 비밀번호가 없으므로 비어 있지만 않으면 바꾼 셈 친다.
  ///
  /// 실제로 저장하고 다음 로그인에 요구하면, 바꾼 값을 잊은 방문자가 데모에서
  /// 갇힌다. 새로고침하면 어차피 처음으로 돌아가는 빌드다.
  @override
  Future<Result<ChangePasswordOutcome>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword.isEmpty) {
      return const Result.ok(WrongCurrentPassword());
    }
    return const Result.ok(PasswordChanged());
  }

  /// 세션만 비운다. 보드·태스크를 지우는 것은 호출부의 몫이다 —
  /// Repository는 서로를 모른다.
  @override
  Future<Result<void>> deleteAccount() async {
    _signedIn = false;
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> signOut() async {
    _signedIn = false;
    notifyListeners();
    return const Result.ok(null);
  }
}
