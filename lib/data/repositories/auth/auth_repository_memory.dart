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
/// **신원은 하나뿐이다.** 무엇으로 로그인하든 [demoEmail]·[demoUserId]다.
/// 한때 들어온 주소를 그대로 신원으로 썼는데, 그러면 로그아웃한 방문자가
/// 아무 주소나 쳤을 때 시드가 없는 빈 작업 공간에 떨어진다 — 위에 적은
/// "아무 자격으로나 다시 들어올 수 있다"가 "들어올 수는 있지만 아무것도
/// 없다"가 된다. 자격을 검사하지 않는 저장소에서 주소를 신원으로 쓰는 것은
/// 다중 계정처럼 보이기만 할 뿐 아무것도 지키지 않는다.
///
/// 그래서 [supportsAccountManagement]가 false다. 계정 저장소가 없다는 사실을
/// 저장소 스스로 말하고, 화면은 그 답을 보고 계정 메뉴(전환·비밀번호 변경·
/// 탈퇴)를 통째로 내지 않는다. 위젯에 `if (데모)`를 넣지 않는 것이
/// 핵심이다(머리말 참고).
///
/// **로그인과 로그아웃은 남는다.** 그 둘은 세션을 켜고 끄는 일이라 계정
/// 저장소가 없어도 말이 되고, 방문자가 로그인 화면까지 둘러볼 수 있다.
/// 나머지 셋은 그렇지 않다 — 바꿀 비밀번호도, 지울 계정도 여기 없다.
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


  @override
  bool get isAuthenticated => _signedIn;

  @override
  String? get userId => _signedIn ? demoUserId : null;

  @override
  String? get email => _signedIn ? demoEmail : null;

  /// 계정 저장소가 없다 — 머리말 참고.
  @override
  bool get supportsAccountManagement => false;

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
    // 보내면 거기서 갇힌다.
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
