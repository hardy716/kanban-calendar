import '../../../utils/app_error.dart';
import '../shared/firebase_app_error.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/result.dart';
import '../../services/firebase_auth_service.dart';
import '../../services/firestore_service.dart';
import 'auth_repository.dart';

/// [AuthRepository]의 Firebase 구현.
///
/// 오류를 도메인 결과와 인프라 실패로 **나누는 자리**가 여기다. Service는
/// SDK 예외를 그대로 던지고, 그걸 읽어 "자격이 틀렸다"인지 "서버에 닿지
/// 못했다"인지 정하는 일은 Repository의 몫이다.
class AuthRepositoryFirebase extends AuthRepository {
  AuthRepositoryFirebase({
    required FirebaseAuthService authService,
    required FirestoreService firestoreService,
  })  : _auth = authService,
        _firestore = firestoreService {
    // 로그인·로그아웃이 일어나면 라우터가 알 수 있도록 알린다.
    _sub = _auth.authStateChanges().listen((_) => _notify());
  }

  static const String _usersCollection = 'users';

  final FirebaseAuthService _auth;
  final FirestoreService _firestore;
  final Logger _log = Logger('AuthRepositoryFirebase');

  late final StreamSubscription<User?> _sub;
  bool _disposed = false;

  User? get _currentUser => _auth.currentUser;

  @override
  bool get isAuthenticated {
    final user = _currentUser;
    return user != null && user.emailVerified;
  }

  @override
  String? get userId => isAuthenticated ? _currentUser?.uid : null;

  @override
  String? get email => _currentUser?.email;

  /// Firebase가 계정을 들고 있다.
  @override
  bool get supportsAccountManagement => true;

  @override
  bool get needsEmailVerification {
    final user = _currentUser;
    return user != null && !user.emailVerified;
  }

  @override
  Future<Result<SignInOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signIn(
        email: email.trim(),
        password: password.trim(),
      );

      final user = credential.user;
      // 성공을 돌려줬는데 user가 없는 것은 설명할 수 없는 상태다.
      if (user == null) {
        return Result.error(
          Unexpected(
            Exception('signIn returned no user'),
            StackTrace.current,
          ),
        );
      }

      if (!user.emailVerified) {
        await _tryResendVerification(user);
        return const Result.ok(NeedsEmailVerification());
      }

      await _ensureUserDocument(user);
      return const Result.ok(SignedIn());
    } on FirebaseAuthException catch (e, s) {
      // 도메인 결과로 읽히면 **성공**이다 — 서버와 통신이 됐고 답을 받았다.
      // 이걸 Result.error로 두면 비밀번호 오타가 네트워크 장애와 구분되지
      // 않아, 화면이 "다시 시도해 주세요"밖에 말할 수 없게 된다.
      final outcome = signInOutcomeFromCode(e.code);
      if (outcome != null) return Result.ok(outcome);

      _log.warning('signIn failed with unmapped code: ${e.code}', e, s);
      return Result.error(firebaseAppError(e, s));
    } on Exception catch (e, s) {
      _log.warning('signIn failed', e, s);
      return Result.error(firebaseAppError(e, s));
    } finally {
      _notify();
    }
  }

  @override
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signUp(
        email: email.trim(),
        password: password.trim(),
      );

      final user = credential.user;
      if (user == null) {
        return Result.error(
          Unexpected(
            Exception('signUp returned no user'),
            StackTrace.current,
          ),
        );
      }

      await _tryResendVerification(user);
      await _ensureUserDocument(user);
      return const Result.ok(SignedUp());
    } on FirebaseAuthException catch (e, s) {
      // 위와 같은 이유로, 폼에서 바로잡을 수 있는 입력 문제는 오류가 아니다.
      final outcome = signUpOutcomeFromCode(e.code);
      if (outcome != null) return Result.ok(outcome);

      _log.warning('signUp failed with unmapped code: ${e.code}', e, s);
      return Result.error(firebaseAppError(e, s));
    } on Exception catch (e, s) {
      _log.warning('signUp failed', e, s);
      return Result.error(firebaseAppError(e, s));
    } finally {
      _notify();
    }
  }

  @override
  Future<Result<void>> sendVerificationEmail() async {
    final user = _currentUser;
    if (user == null) {
      // 세션이 없다는 것은 설명 못 할 실패가 아니라 특정된 원인이다 —
      // 사용자가 할 일은 다시 로그인하는 것이고, 화면은 그렇게 말해야 한다.
      return const Result.error(Unauthenticated());
    }

    try {
      await _auth.sendEmailVerification(user);
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('sendVerificationEmail failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<bool>> checkEmailVerified() async {
    final user = _currentUser;
    if (user == null) {
      return const Result.error(Unauthenticated());
    }

    try {
      await _auth.reload(user);
      final refreshed = _currentUser;

      if (refreshed != null && refreshed.emailVerified) {
        // 토큰을 **반드시** 다시 받는다. `reload()`는 User 객체만 갱신하고
        // 캐시된 ID 토큰은 그대로 두는데, Firestore 규칙이 보는 것은 그
        // 토큰 안의 `email_verified` 클레임이다. 이게 빠지면 인증을 막
        // 마친 사용자가 보드 목록에 들어가자마자 permission-denied를 맞고
        // "Error loading boards"를 본다 — 모든 신규 사용자의 첫 화면에서
        // 실제로 일어났던 일이고, 다시 로그인하기 전까지 풀리지 않았다.
        await _auth.refreshIdToken(refreshed);
        await _ensureUserDocument(refreshed);
        return const Result.ok(true);
      }
      // 미인증은 실패가 아니라 "아직 아니다"라는 답이다.
      return const Result.ok(false);
    } on Exception catch (e, s) {
      _log.warning('checkEmailVerified failed', e, s);
      return Result.error(firebaseAppError(e, s));
    } finally {
      // `authStateChanges`는 이 전이를 보지 못한다 — 로그인/로그아웃에만
      // 반응하고 emailVerified가 뒤집히는 것은 알리지 않는다. 여기서 직접
      // 알리지 않으면 인증을 마친 사용자가 인증 대기 화면에 갇힌다.
      _notify();
    }
  }

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email.trim());
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('sendPasswordResetEmail failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<bool>> reauthenticate({required String password}) async {
    final user = _currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      // 이메일이 없는 세션은 이메일/비밀번호 계정이 아니다. 지금 이 앱이
      // 만드는 계정은 전부 그 종류이므로, 여기 오면 세션이 이상한 것이다.
      return const Result.error(Unauthenticated());
    }

    try {
      await _auth.reauthenticate(
        user,
        email: email,
        password: password.trim(),
      );
      return const Result.ok(true);
    } on FirebaseAuthException catch (e, s) {
      // 로그인과 같은 코드 집합을 쓴다 — 틀린 비밀번호는 도메인 답이다.
      if (signInOutcomeFromCode(e.code) is InvalidCredentials) {
        return const Result.ok(false);
      }

      _log.warning('reauthenticate failed with unmapped code: ${e.code}', e, s);
      return Result.error(firebaseAppError(e, s));
    } on Exception catch (e, s) {
      _log.warning('reauthenticate failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<ChangePasswordOutcome>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    // 현재 비밀번호를 먼저 확인한다. 틀리면 아무것도 바꾸지 않는다.
    final reauthenticated = await reauthenticate(password: currentPassword);
    switch (reauthenticated) {
      case Error<bool>(:final error):
        return Result.error(error);
      case Ok<bool>(value: false):
        return const Result.ok(WrongCurrentPassword());
      case Ok<bool>():
        break;
    }

    // 재인증이 성공했으므로 세션은 확실히 있다. 그래도 다시 집는 이유는
    // reauthenticate가 토큰을 새로 받으면서 User 인스턴스를 갈아끼울 수
    // 있기 때문이다.
    final user = _currentUser;
    if (user == null) return const Result.error(Unauthenticated());

    try {
      // 공백을 떼지 않는다 — 공백은 비밀번호의 적법한 글자다. 여기서 떼면
      // 사용자가 친 것과 서버에 저장되는 것이 달라져, 다음 로그인에 실패한다.
      await _auth.updatePassword(user, newPassword);
      return const Result.ok(PasswordChanged());
    } on FirebaseAuthException catch (e, s) {
      // 폼의 정책이 서버와 같은 규칙이라 정상 경로에서는 오지 않는다.
      // 서버 설정은 바뀔 수 있으므로 그래도 읽는다. 코드가 둘인 이유는
      // `signUpOutcomeFromCode` 옆에 적혀 있다.
      if (e.code == 'weak-password' ||
          e.code == 'password-does-not-meet-requirements') {
        return const Result.ok(NewPasswordTooWeak());
      }

      _log.warning('changePassword failed with unmapped code: ${e.code}', e, s);
      return Result.error(firebaseAppError(e, s));
    } on Exception catch (e, s) {
      _log.warning('changePassword failed', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<void>> deleteAccount() async {
    final user = _currentUser;
    if (user == null) return const Result.error(Unauthenticated());

    final uid = user.uid;

    try {
      // 사용자 문서를 **먼저** 지운다. 계정이 사라지는 순간 토큰이 무효가
      // 되는데 `users/{userId}` 규칙은 `request.auth.uid == userId`를
      // 요구하므로, 순서를 뒤집으면 그 문서를 지울 수 있는 주체가 세상에서
      // 사라진다 — 콘솔로 손수 지우기 전까지 영원히 남는다.
      await _firestore.collection(_usersCollection).doc(uid).delete();
      await _auth.deleteUser(user);
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('deleteAccount failed for $uid', e, s);
      return Result.error(firebaseAppError(e, s));
    } finally {
      // 계정이 사라졌으면 라우터가 로그인 화면으로 걷어야 한다.
      // 실패했더라도 알린다 — 현재 상태를 다시 읽게 하는 쪽이 안전하다.
      _notify();
    }
  }

  @override
  Future<Result<void>> signOut() async {
    try {
      await _auth.signOut();
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('signOut failed', e, s);
      return Result.error(firebaseAppError(e, s));
    } finally {
      // 실패했더라도 알린다. 라우터가 현재 상태를 다시 읽게 하는 것이
      // 화면에 남은 세션보다 안전하다.
      _notify();
    }
  }

  /// 로그인·가입에 딸린 자동 인증 메일. 실패해도 호출부의 결과를 바꾸지
  /// 않는다.
  ///
  /// 기존 `FirebaseUserService`는 이걸 try 안에 두어, 메일 전송이
  /// `too-many-requests`로 막히면 자격이 맞는 로그인이 `Result.error`로
  /// 나갔다. 그 순간 SDK는 이미 사용자를 (미인증 상태로) 로그인시켰으므로,
  /// 화면은 "알 수 없는 오류"를 말하는데 실제 상태는 인증 대기다 — 이
  /// 레포가 갈라 놓으려는 바로 그 어긋남이다. 사용자가 메일을 못 받았으면
  /// 인증 대기 화면의 재전송 버튼([sendVerificationEmail])으로 다시
  /// 보내면 되고, 그 경로는 실패를 제대로 돌려준다.
  Future<void> _tryResendVerification(User user) async {
    try {
      await _auth.sendEmailVerification(user);
    } on Exception catch (e, s) {
      _log.warning('automatic verification email failed for ${user.uid}', e, s);
    }
  }

  /// 사용자 프로필 문서를 보장한다.
  ///
  /// 실패해도 호출부의 결과를 바꾸지 않는다 — 인증은 이미 끝났고 이건 곁다리
  /// 쓰기다. 문서가 없다고 사용자를 앱 밖에 세워 둘 이유가 없고, 다음
  /// 로그인에 다시 시도된다. 다만 삼키지는 않는다. 규칙을 배포하기 전까지는
  /// 여기서 permission-denied가 로그에 남는 것이 정상이다.
  Future<void> _ensureUserDocument(User user) async {
    try {
      final docRef = _firestore.collection(_usersCollection).doc(user.uid);
      final doc = await docRef.get();

      if (!doc.exists) {
        await docRef.set({
          'email': user.email,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } on Exception catch (e, s) {
      _log.warning('ensureUserDocument failed for ${user.uid}', e, s);
    }
  }

  /// [dispose] 이후의 `notifyListeners`는 던진다. 위 메서드들은 `await`를
  /// 건너 `finally`에서 알리므로, 호출이 떠 있는 동안 화면이 사라지면 그
  /// 경로를 실제로 밟는다 — 그때 터지는 대신 조용히 그만둔다.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    // Riverpod의 autoDispose가 하던 일을 손으로 한다.
    _sub.cancel();
    _disposed = true;
    super.dispose();
  }
}
