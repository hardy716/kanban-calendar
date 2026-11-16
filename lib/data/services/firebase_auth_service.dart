import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Auth SDK를 감싼다.
///
/// 공식 가이드의 Service다 — 상태를 갖지 않고 SDK 호출만 중계한다.
/// 오류를 분류하거나 사용자 문서를 만드는 일은 Repository의 몫이다.
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) =>
      _auth.createUserWithEmailAndPassword(email: email, password: password);

  /// [actionCodeSettings]를 받는 자리를 남겨둔다 — 기존
  /// `FirebaseUserService.sendEmailVerification`이 이 인자를 받아 그대로
  /// SDK에 넘기고 있어서, 없으면 Repository가 그 표면을 재현할 수 없다.
  Future<void> sendEmailVerification(
    User user, {
    ActionCodeSettings? actionCodeSettings,
  }) =>
      user.sendEmailVerification(actionCodeSettings);

  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> reload(User user) => user.reload();

  /// ID 토큰을 **강제로** 다시 받는다.
  ///
  /// [reload]와 다른 일을 한다. `reload()`는 서버의 사용자 레코드를 다시 읽어
  /// `User.emailVerified` 같은 속성을 갱신하지만, 이미 캐시된 ID 토큰은 건드리지
  /// 않는다. Firestore 보안 규칙이 보는 것은 그 **토큰 안의 클레임**이므로,
  /// 토큰을 새로 받지 않으면 방금 인증을 마친 사용자가 한 시간 동안
  /// `email_verified: false`인 토큰을 들고 다니게 된다.
  Future<void> refreshIdToken(User user) => user.getIdToken(true);

  /// 비밀번호로 다시 로그인해 토큰을 갱신한다.
  ///
  /// [email]을 인자로 받는 이유는 `user.email`이 null일 수 있기 때문이다 —
  /// 그 판단(이메일/비밀번호 계정이 맞는가)은 Repository의 몫이고, 여기는
  /// 받은 값을 SDK에 넘기기만 한다.
  Future<void> reauthenticate(
    User user, {
    required String email,
    required String password,
  }) =>
      user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );

  /// 비밀번호를 바꾼다. Firebase가 최근 로그인을 요구하므로 호출 전에
  /// [reauthenticate]를 거쳐야 한다.
  Future<void> updatePassword(User user, String password) =>
      user.updatePassword(password);

  /// 계정 자체를 지운다. 되돌릴 수 없다.
  Future<void> deleteUser(User user) => user.delete();

  Future<void> signOut() => _auth.signOut();
}
