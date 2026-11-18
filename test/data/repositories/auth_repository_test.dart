// [AuthRepository]가 **계약으로** 약속하는 것만 검증한다 — 구현이 무엇이든
// 지켜야 하는 성질이다. Firebase 구현에 대한 검증은
// `auth_repository_firebase_test.dart`가 따로 한다.
//
// [FakeAuthRepository]를 비공개로 두지 않는 이유: 다음 Task의 ViewModel
// 테스트가 이 대역을 그대로 가져다 쓴다. 각 테스트가 자기 대역을 따로
// 만들면 계약 검증과 대역이 갈라져, 대역만 통과하는 ViewModel이 생긴다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/utils/result.dart';

class _Account {
  _Account({required this.password, required this.verified});

  final String password;
  bool verified;
}

/// [AuthRepository]의 순수 메모리 구현. 네트워크도 Firebase도 없다.
class FakeAuthRepository extends AuthRepository {
  final Map<String, _Account> _accounts = <String, _Account>{};
  String? _currentEmail;

  /// 다음 호출 **하나**를 실패로 만든다. 실패 경로(네트워크 장애 등)를 보는
  /// ViewModel 테스트가 자격 오류와 구분해 쓰기 위한 손잡이다.
  Exception? nextFailure;

  int sendVerificationEmailCalls = 0;
  int passwordResetCalls = 0;
  int reauthenticateCalls = 0;
  int changePasswordCalls = 0;
  int deleteAccountCalls = 0;

  /// 미리 계정을 심는다. [verified]가 false면 인증 대기 상태의 계정이다.
  void seedAccount({
    required String email,
    required String password,
    bool verified = true,
  }) {
    _accounts[email] = _Account(password: password, verified: verified);
  }

  /// 메일함에서 인증 링크를 눌렀다는 뜻. 서버 쪽 변화라서 그 자체로는
  /// 알림을 쏘지 않는다 — 앱은 [checkEmailVerified]로 다시 읽어야 안다.
  void verifyEmailOnServer(String email) {
    _accounts[email]?.verified = true;
  }

  _Account? get _current =>
      _currentEmail == null ? null : _accounts[_currentEmail];

  @override
  bool get isAuthenticated => _current?.verified ?? false;

  @override
  String? get userId => isAuthenticated ? 'uid-$_currentEmail' : null;

  @override
  String? get email => _currentEmail;

  /// 이 대역은 Firebase 배선을 흉내 낸다 — 계정이 여럿 있을 수 있다.
  @override
  bool get supportsMultipleAccounts => true;

  @override
  bool get needsEmailVerification =>
      _current != null && !_current!.verified;

  Exception? _takeFailure() {
    final failure = nextFailure;
    nextFailure = null;
    return failure;
  }

  @override
  Future<Result<SignInOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    final account = _accounts[email];
    // 자격이 틀린 것은 오류가 아니다 — 통신은 됐고 답이 '틀렸다'일 뿐이다.
    if (account == null || account.password != password) {
      return const Result.ok(InvalidCredentials());
    }

    _currentEmail = email;
    notifyListeners();

    if (!account.verified) {
      sendVerificationEmailCalls++;
      return const Result.ok(NeedsEmailVerification());
    }
    return const Result.ok(SignedIn());
  }

  @override
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  }) async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    if (_accounts.containsKey(email)) {
      return const Result.ok(EmailAlreadyInUse());
    }

    _accounts[email] = _Account(password: password, verified: false);
    _currentEmail = email;
    sendVerificationEmailCalls++;
    notifyListeners();
    return const Result.ok(SignedUp());
  }

  @override
  Future<Result<void>> sendVerificationEmail() async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    if (_current == null) return Result.error(Exception('no signed-in user'));

    sendVerificationEmailCalls++;
    return const Result.ok(null);
  }

  @override
  Future<Result<bool>> checkEmailVerified() async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    final account = _current;
    if (account == null) return Result.error(Exception('no signed-in user'));

    // 미인증은 실패가 아니라 '아직 아니다'라는 답이다.
    if (!account.verified) return const Result.ok(false);

    notifyListeners();
    return const Result.ok(true);
  }

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    passwordResetCalls++;
    return const Result.ok(null);
  }

  @override
  Future<Result<bool>> reauthenticate({required String password}) async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    final account = _current;
    if (account == null) return Result.error(Exception('no signed-in user'));

    reauthenticateCalls++;
    // 틀린 비밀번호는 실패가 아니라 '아니다'라는 답이다 —
    // checkEmailVerified와 같은 모양이다.
    return Result.ok(account.password == password);
  }

  @override
  Future<Result<ChangePasswordOutcome>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    final email = _currentEmail;
    final account = _current;
    if (email == null || account == null) {
      return Result.error(Exception('no signed-in user'));
    }

    // 틀린 현재 비밀번호는 실패가 아니라 답이다.
    if (account.password != currentPassword) {
      return const Result.ok(WrongCurrentPassword());
    }

    _accounts[email] =
        _Account(password: newPassword, verified: account.verified);
    changePasswordCalls++;
    return const Result.ok(PasswordChanged());
  }

  @override
  Future<Result<void>> deleteAccount() async {
    final failure = _takeFailure();
    if (failure != null) return Result.error(failure);

    final email = _currentEmail;
    if (email == null) return Result.error(Exception('no signed-in user'));

    _accounts.remove(email);
    _currentEmail = null;
    deleteAccountCalls++;
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> signOut() async {
    final failure = _takeFailure();
    _currentEmail = null;
    // 실패했더라도 로컬 세션은 비우고 알린다. 화면에 남은 세션이 실제보다
    // 더 위험하다 — 사용자는 로그아웃됐다고 믿는데 아니기 때문이다.
    notifyListeners();
    if (failure != null) return Result.error(failure);
    return const Result.ok(null);
  }
}

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());

  group('로그아웃 상태', () {
    test('인증도 인증대기도 아니고 uid가 없다', () {
      expect(repository.isAuthenticated, isFalse);
      expect(repository.needsEmailVerification, isFalse);
      expect(repository.userId, isNull);
      expect(repository.email, isNull);
    });

    test('로그아웃 상태에서도 자격 오류는 Result.ok(InvalidCredentials)다', () async {
      final result = await repository.signIn(
        email: 'nobody@example.com',
        password: 'whatever',
      );

      expect(result, isA<Ok<SignInOutcome>>());
      expect((result as Ok<SignInOutcome>).value, isA<InvalidCredentials>());
    });
  });

  group('로그인했지만 미인증', () {
    setUp(() {
      repository.seedAccount(
        email: 'pending@example.com',
        password: 'pw',
        verified: false,
      );
    });

    // 이 갈라짐이 이 계약의 전부다. 합쳐 두는 바람에 미인증 사용자가
    // '세션이 만료됐다'는 안내를 받은 버그가 이 레포에 실제로 있었다.
    test('isAuthenticated는 false, needsEmailVerification은 true', () async {
      final result = await repository.signIn(
        email: 'pending@example.com',
        password: 'pw',
      );

      expect((result as Ok<SignInOutcome>).value,
          isA<NeedsEmailVerification>());
      expect(repository.isAuthenticated, isFalse);
      expect(repository.needsEmailVerification, isTrue);
    });

    test('uid는 주지 않지만 이메일은 준다 — 인증 대기 화면이 보여줄 값이다',
        () async {
      await repository.signIn(email: 'pending@example.com', password: 'pw');

      expect(repository.userId, isNull);
      expect(repository.email, 'pending@example.com');
    });

    test('checkEmailVerified는 false를 성공으로 돌려준다 — 실패가 아니다', () async {
      await repository.signIn(email: 'pending@example.com', password: 'pw');

      final result = await repository.checkEmailVerified();

      expect(result, isA<Ok<bool>>());
      expect((result as Ok<bool>).value, isFalse);
    });
  });

  group('인증 완료', () {
    setUp(() {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');
    });

    test('isAuthenticated는 true, needsEmailVerification은 false', () async {
      final result =
          await repository.signIn(email: 'ok@example.com', password: 'pw');

      expect((result as Ok<SignInOutcome>).value, isA<SignedIn>());
      expect(repository.isAuthenticated, isTrue);
      expect(repository.needsEmailVerification, isFalse);
      expect(repository.userId, 'uid-ok@example.com');
    });

    test('미인증에서 서버 인증 후 checkEmailVerified가 true로 넘어간다', () async {
      repository.seedAccount(
        email: 'late@example.com',
        password: 'pw',
        verified: false,
      );
      await repository.signIn(email: 'late@example.com', password: 'pw');
      expect(repository.needsEmailVerification, isTrue);

      repository.verifyEmailOnServer('late@example.com');
      final result = await repository.checkEmailVerified();

      expect((result as Ok<bool>).value, isTrue);
      expect(repository.isAuthenticated, isTrue);
      expect(repository.needsEmailVerification, isFalse);
    });
  });

  // refreshListenable이 동작하는 근거다. 알림이 없으면 라우터는 로그아웃을
  // 알지 못하고 사용자는 빈 화면 앞에 남는다.
  group('상태가 바뀌면 리스너를 부른다', () {
    test('로그인', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');
      var calls = 0;
      repository.addListener(() => calls++);

      await repository.signIn(email: 'ok@example.com', password: 'pw');

      expect(calls, 1);
    });

    test('로그아웃', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');
      await repository.signIn(email: 'ok@example.com', password: 'pw');
      var calls = 0;
      repository.addListener(() => calls++);

      await repository.signOut();

      expect(calls, 1);
      expect(repository.isAuthenticated, isFalse);
      expect(repository.userId, isNull);
    });

    test('이메일 인증이 확인되는 순간', () async {
      repository.seedAccount(
        email: 'late@example.com',
        password: 'pw',
        verified: false,
      );
      await repository.signIn(email: 'late@example.com', password: 'pw');
      repository.verifyEmailOnServer('late@example.com');
      var calls = 0;
      repository.addListener(() => calls++);

      await repository.checkEmailVerified();

      expect(calls, 1,
          reason: '인증 확인은 authStateChanges가 보지 못하는 전이다 — '
              'Repository가 직접 알려야 라우터가 안다');
    });

    test('자격이 틀린 로그인은 상태를 바꾸지 않으므로 알리지 않는다', () async {
      var calls = 0;
      repository.addListener(() => calls++);

      await repository.signIn(email: 'ok@example.com', password: 'wrong');

      expect(calls, 0);
    });
  });
}
