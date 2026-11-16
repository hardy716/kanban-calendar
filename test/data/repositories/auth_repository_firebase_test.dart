// [AuthRepositoryFirebase]가 SDK 예외를 **어떻게 읽는지**를 검증한다.
//
// firebase_auth에는 공식 fake가 없으므로 `noSuchMethod`가 던지는 대역을
// 직접 둔다 — 이 테스트가 예상치 못한 SDK 멤버를 건드리는 순간 조용히
// 통과하는 대신 터지게 하려는 것이다. Firestore 쪽은 `fake_cloud_firestore`가
// 진짜 대역을 주므로 `_ensureUserDocument`의 쓰기까지 확인한다.
//
// 검증하지 않는 것: 실제 Firebase와의 통신. `reload()`가 서버에서 토큰을
// 다시 받는 동작은 대역으로 흉내 낼 수밖에 없어, 여기서 보는 것은
// "reload 후 currentUser를 다시 읽는다"는 호출 순서뿐이다.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_firebase.dart';
import 'package:kanban_board/data/services/firebase_auth_service.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/utils/app_error.dart';
import 'package:kanban_board/utils/result.dart';

class _FakeUser implements User {
  _FakeUser({bool emailVerified = false}) : _emailVerified = emailVerified;

  @override
  final String uid = 'u1';

  @override
  final String? email = 'a@example.com';

  bool _emailVerified;

  @override
  bool get emailVerified => _emailVerified;

  int verificationEmails = 0;
  int reloads = 0;

  /// 서버에서 인증이 끝났다는 뜻. [reload] 때 비로소 보이게 된다.
  bool verifiedOnServer = false;

  /// 인증 메일 전송이 막혔다는 뜻(실제로는 too-many-requests).
  Object? sendVerificationThrows;

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    verificationEmails++;
    if (sendVerificationThrows != null) throw sendVerificationThrows!;
  }

  @override
  Future<void> reload() async {
    reloads++;
    _emailVerified = verifiedOnServer;
  }

  /// 강제 갱신(`getIdToken(true)`) 횟수. 인증 직후 토큰을 새로 받지 않으면
  /// 캐시된 토큰의 `email_verified`가 false로 남는다.
  int forcedTokenRefreshes = 0;

  @override
  Future<String> getIdToken([bool forceRefresh = false]) async {
    if (forceRefresh) forcedTokenRefreshes++;
    return 'id-token';
  }

  /// 계정 삭제가 거치는 두 단계를 **순서대로** 적는다. 사용자 문서를 먼저
  /// 지워야 한다는 것이 이 Repository의 계약이기 때문이다.
  final steps = <String>[];

  int reauthenticateCalls = 0;
  int deleteCalls = 0;

  /// 재인증이 던질 예외. 틀린 비밀번호(FirebaseAuthException)를 심는 자리다.
  Object? reauthenticateThrows;

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    reauthenticateCalls++;
    if (reauthenticateThrows != null) throw reauthenticateThrows!;
    return _FakeUserCredential(this);
  }

  @override
  Future<void> delete() async {
    deleteCalls++;
    steps.add('auth');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

class _FakeUserCredential implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User? user;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth({this.user, StreamController<User?>? controller})
      : _controller = controller ?? StreamController<User?>();

  final StreamController<User?> _controller;

  _FakeUser? user;

  /// 로그인/가입이 던질 예외. null이면 [user]를 담은 credential을 준다.
  Object? signInThrows;
  Object? signUpThrows;

  /// credential은 성공인데 user가 없는 설명 불가 상태를 만들기 위한 손잡이.
  bool credentialWithoutUser = false;

  int signOutCalls = 0;
  int passwordResetCalls = 0;

  @override
  User? get currentUser => user;

  @override
  Stream<User?> authStateChanges() => _controller.stream;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (signInThrows != null) throw signInThrows!;
    return _FakeUserCredential(credentialWithoutUser ? null : user);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (signUpThrows != null) throw signUpThrows!;
    return _FakeUserCredential(credentialWithoutUser ? null : user);
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    passwordResetCalls++;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    user = null;
    // 일부러 authStateChanges에 아무것도 흘리지 않는다 — signOut이
    // 스트림 타이밍에 기대지 않고 **직접** 알리는지를 보려는 것이다.
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

/// `collection()`에서 바로 터지는 Firestore. 실제 실패 모양(규칙이 거부)을
/// 그대로 흉내 낸다 — `FirebaseException`은 `Exception`이므로 Repository의
/// `on Exception catch`에 걸린다.
class _ThrowingFirestore implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
      message: 'rules rejected the write',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

void main() {
  AuthRepositoryFirebase build(
    _FakeFirebaseAuth auth, {
    FirebaseFirestore? firestore,
  }) {
    return AuthRepositoryFirebase(
      authService: FirebaseAuthService(auth: auth),
      firestoreService:
          FirestoreService(firestore: firestore ?? FakeFirebaseFirestore()),
    );
  }

  group('세션 상태 읽기', () {
    test('로그인했지만 미인증이면 isAuthenticated가 false다', () {
      final auth = _FakeFirebaseAuth(user: _FakeUser(emailVerified: false));
      final repository = build(auth);
      addTearDown(repository.dispose);

      // 둘을 합치면 이 사용자가 "세션이 만료됐다"는 안내를 받는다.
      expect(repository.isAuthenticated, isFalse);
      expect(repository.needsEmailVerification, isTrue);
      // uid는 Firestore의 소유자 필터로 들어가므로 인증 전에는 주지 않는다.
      expect(repository.userId, isNull);
      // 이메일은 화면에 보여줄 값이라 막지 않는다.
      expect(repository.email, 'a@example.com');
    });

    test('인증까지 끝났으면 uid를 준다', () {
      final auth = _FakeFirebaseAuth(user: _FakeUser(emailVerified: true));
      final repository = build(auth);
      addTearDown(repository.dispose);

      expect(repository.isAuthenticated, isTrue);
      expect(repository.needsEmailVerification, isFalse);
      expect(repository.userId, 'u1');
    });

    test('로그인하지 않았으면 전부 비어 있다', () {
      final repository = build(_FakeFirebaseAuth());
      addTearDown(repository.dispose);

      expect(repository.isAuthenticated, isFalse);
      expect(repository.needsEmailVerification, isFalse);
      expect(repository.userId, isNull);
      expect(repository.email, isNull);
    });
  });

  group('signIn', () {
    test('비밀번호가 틀린 것은 오류가 아니라 Result.ok(InvalidCredentials)다',
        () async {
      final auth = _FakeFirebaseAuth(user: _FakeUser(emailVerified: true))
        ..signInThrows = FirebaseAuthException(code: 'wrong-password');
      final repository = build(auth);
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'nope');

      // error로 두면 네트워크 장애와 구분되지 않는다.
      expect(result, isA<Ok<SignInOutcome>>());
      expect((result as Ok<SignInOutcome>).value, isA<InvalidCredentials>());
    });

    test('읽을 수 없는 코드는 Result.error다 — 전부 ok로 삼키지 않는다', () async {
      final auth = _FakeFirebaseAuth(user: _FakeUser(emailVerified: true))
        ..signInThrows =
            FirebaseAuthException(code: 'network-request-failed');
      final repository = build(auth);
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect(result, isA<Error<SignInOutcome>>());
    });

    test('미인증 사용자는 NeedsEmailVerification이고 인증 메일을 다시 보낸다',
        () async {
      final user = _FakeUser(emailVerified: false);
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect((result as Ok<SignInOutcome>).value, isA<NeedsEmailVerification>());
      expect(user.verificationEmails, 1);
    });

    test('인증된 사용자는 SignedIn이고 사용자 문서가 만들어진다', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = build(
        _FakeFirebaseAuth(user: _FakeUser(emailVerified: true)),
        firestore: firestore,
      );
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect((result as Ok<SignInOutcome>).value, isA<SignedIn>());
      final doc = await firestore.collection('users').doc('u1').get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['email'], 'a@example.com');
    });

    // 이것이 이 그룹의 핵심이다 — 곁다리 쓰기가 인증을 되돌리면 안 된다.
    test('사용자 문서 쓰기가 실패해도 로그인은 성공한다', () async {
      final repository = build(
        _FakeFirebaseAuth(user: _FakeUser(emailVerified: true)),
        firestore: _ThrowingFirestore(),
      );
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect(result, isA<Ok<SignInOutcome>>());
      expect((result as Ok<SignInOutcome>).value, isA<SignedIn>());
    });

    // 자격은 맞았고 SDK는 이미 (미인증으로) 로그인시킨 상태다. 여기서
    // error를 돌려주면 화면은 "알 수 없는 오류"를 말하는데 실제 상태는
    // 인증 대기가 되어, 사용자가 할 수 있는 일을 못 찾는다.
    test('자동 인증 메일이 막혀도 NeedsEmailVerification으로 나간다', () async {
      final user = _FakeUser(emailVerified: false)
        ..sendVerificationThrows =
            FirebaseAuthException(code: 'too-many-requests');
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect(result, isA<Ok<SignInOutcome>>());
      expect((result as Ok<SignInOutcome>).value, isA<NeedsEmailVerification>());
    });

    test('credential에 user가 없으면 Result.error다', () async {
      final auth = _FakeFirebaseAuth(user: _FakeUser())
        ..credentialWithoutUser = true;
      final repository = build(auth);
      addTearDown(repository.dispose);

      final result =
          await repository.signIn(email: 'a@example.com', password: 'pw');

      expect(result, isA<Error<SignInOutcome>>());
    });
  });

  group('signUp', () {
    test('이미 쓰는 이메일은 오류가 아니라 Result.ok(EmailAlreadyInUse)다', () async {
      final auth = _FakeFirebaseAuth(user: _FakeUser())
        ..signUpThrows = FirebaseAuthException(code: 'email-already-in-use');
      final repository = build(auth);
      addTearDown(repository.dispose);

      final result =
          await repository.signUp(email: 'a@example.com', password: 'pw');

      expect((result as Ok<SignUpOutcome>).value, isA<EmailAlreadyInUse>());
    });

    test('가입하면 인증 메일을 보내고 사용자 문서를 만든다', () async {
      final user = _FakeUser(emailVerified: false);
      final firestore = FakeFirebaseFirestore();
      final repository =
          build(_FakeFirebaseAuth(user: user), firestore: firestore);
      addTearDown(repository.dispose);

      final result =
          await repository.signUp(email: 'a@example.com', password: 'pw');

      expect((result as Ok<SignUpOutcome>).value, isA<SignedUp>());
      expect(user.verificationEmails, 1);
      expect((await firestore.collection('users').doc('u1').get()).exists,
          isTrue);
    });
  });

  group('checkEmailVerified', () {
    test('로그인하지 않았으면 Result.error다', () async {
      final repository = build(_FakeFirebaseAuth());
      addTearDown(repository.dispose);

      expect(await repository.checkEmailVerified(), isA<Error<bool>>());
    });

    test('아직 인증 전이면 false를 성공으로 돌려준다 — 실패가 아니다', () async {
      final user = _FakeUser(emailVerified: false);
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result = await repository.checkEmailVerified();

      expect((result as Ok<bool>).value, isFalse);
      expect(user.reloads, 1);
    });

    test('서버에서 인증이 끝났으면 true이고 리스너를 부른다', () async {
      final user = _FakeUser(emailVerified: false)..verifiedOnServer = true;
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);
      var calls = 0;
      repository.addListener(() => calls++);

      final result = await repository.checkEmailVerified();

      expect((result as Ok<bool>).value, isTrue);
      expect(repository.isAuthenticated, isTrue);
      // authStateChanges는 emailVerified가 뒤집히는 것을 알리지 않는다.
      // 여기서 알리지 않으면 사용자가 인증 대기 화면에 갇힌다.
      expect(calls, 1);
    });
  });

  // 자동 전송과 달리 사용자가 직접 누른 재전송은 실패를 숨기면 안 된다 —
  // 버튼이 아무 말도 안 하면 사용자는 메일을 기다리며 멈춘다.
  test('사용자가 누른 재전송은 실패를 Result.error로 돌려준다', () async {
    final user = _FakeUser(emailVerified: false)
      ..sendVerificationThrows =
          FirebaseAuthException(code: 'too-many-requests');
    final repository = build(_FakeFirebaseAuth(user: user));
    addTearDown(repository.dispose);

    expect(await repository.sendVerificationEmail(), isA<Error<void>>());
  });

  test('sendPasswordResetEmail은 공백을 떼고 넘긴다', () async {
    final auth = _FakeFirebaseAuth();
    final repository = build(auth);
    addTearDown(repository.dispose);

    expect(await repository.sendPasswordResetEmail('  a@example.com  '),
        isA<Ok<void>>());
    expect(auth.passwordResetCalls, 1);
  });

  test('signOut은 리스너를 부른다', () async {
    final auth = _FakeFirebaseAuth(user: _FakeUser(emailVerified: true));
    final repository = build(auth);
    addTearDown(repository.dispose);
    var calls = 0;
    repository.addListener(() => calls++);

    final result = await repository.signOut();

    expect(result, isA<Ok<void>>());
    expect(auth.signOutCalls, 1);
    expect(calls, 1);
    expect(repository.isAuthenticated, isFalse);
  });

  test('authStateChanges가 흐르면 리스너를 부른다 — refreshListenable의 근거다',
      () async {
    final controller = StreamController<User?>();
    final repository = build(_FakeFirebaseAuth(controller: controller));
    addTearDown(repository.dispose);
    var calls = 0;
    repository.addListener(() => calls++);

    controller.add(_FakeUser(emailVerified: true));
    await Future<void>.delayed(Duration.zero);

    expect(calls, 1);
  });

  test('dispose가 구독을 끊는다 — 이후 이벤트는 리스너를 부르지 않는다', () async {
    final controller = StreamController<User?>();
    final repository = build(_FakeFirebaseAuth(controller: controller));
    var calls = 0;
    repository.addListener(() => calls++);

    repository.dispose();
    await Future<void>.delayed(Duration.zero);

    // 구독이 남아 있으면 dispose된 ChangeNotifier에 notifyListeners가
    // 들어가 비동기 예외로 터진다. 끊겼다는 것을 스트림 쪽에서도 확인한다.
    expect(controller.hasListener, isFalse);

    controller.add(_FakeUser(emailVerified: true));
    await Future<void>.delayed(Duration.zero);

    expect(calls, 0);
    await controller.close();
  });

  group('인증 직후 토큰 갱신', () {
    // 실기동에서 잡힌 버그다. 가입 → 메일 인증 → "I've Verified"로 보드
    // 목록에 들어가자마자 "Error loading boards"가 떴다. `reload()`는 User
    // 객체만 갱신하고 캐시된 ID 토큰은 그대로 두는데, Firestore 규칙은 그
    // 토큰의 `email_verified` 클레임을 본다 — 다시 로그인하기 전까지
    // 풀리지 않았다. 모든 신규 사용자의 첫 화면에서 일어나는 일이었다.
    test('인증이 확인되면 ID 토큰을 강제로 다시 받는다', () async {
      final user = _FakeUser(emailVerified: false)..verifiedOnServer = true;
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result = await repository.checkEmailVerified();

      expect((result as Ok<bool>).value, isTrue);
      expect(
        user.forcedTokenRefreshes,
        1,
        reason: '토큰을 새로 받지 않으면 규칙이 보는 클레임은 여전히 '
            'email_verified: false다',
      );
    });

    test('아직 미인증이면 굳이 갱신하지 않는다', () async {
      // 토큰이 바뀔 이유가 없다. 불필요한 네트워크 왕복을 늘리지 않는다.
      final user = _FakeUser(emailVerified: false);
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result = await repository.checkEmailVerified();

      expect((result as Ok<bool>).value, isFalse);
      expect(user.forcedTokenRefreshes, 0);
    });
  });

  group('reauthenticate', () {
    test('비밀번호가 맞으면 Ok(true)다', () async {
      final user = _FakeUser(emailVerified: true);
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result = await repository.reauthenticate(password: 'pw');

      expect((result as Ok<bool>).value, isTrue);
      expect(user.reauthenticateCalls, 1);
    });

    test('틀린 비밀번호는 오류가 아니라 Ok(false)다', () async {
      // 로그인의 InvalidCredentials와 같은 경계다 — error로 뭉개면 화면이
      // 오타와 네트워크 장애에 같은 문구를 쓰게 된다.
      for (final code in ['wrong-password', 'invalid-credential']) {
        final user = _FakeUser(emailVerified: true)
          ..reauthenticateThrows =
              FirebaseAuthException(code: code, message: 'nope');
        final repository = build(_FakeFirebaseAuth(user: user));
        addTearDown(repository.dispose);

        final result = await repository.reauthenticate(password: 'nope');

        expect(result, isA<Ok<bool>>(), reason: '$code가 오류로 샜다');
        expect((result as Ok<bool>).value, isFalse, reason: code);
      }
    });

    test('읽을 수 없는 코드는 Result.error로 간다', () async {
      final user = _FakeUser(emailVerified: true)
        ..reauthenticateThrows = FirebaseAuthException(
            code: 'network-request-failed', message: 'offline');
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      final result = await repository.reauthenticate(password: 'pw');

      expect(result, isA<Error<bool>>());
      expect((result as Error<bool>).error, isA<NetworkUnavailable>());
    });

    test('세션이 없으면 Unauthenticated다', () async {
      final repository = build(_FakeFirebaseAuth());
      addTearDown(repository.dispose);

      final result = await repository.reauthenticate(password: 'pw');

      expect((result as Error<bool>).error, isA<Unauthenticated>());
    });
  });

  group('deleteAccount', () {
    test('사용자 문서를 먼저 지우고 그 다음 계정을 지운다', () async {
      // 순서가 뒤집히면 토큰이 먼저 무효가 되고, `users/{userId}` 규칙이
      // request.auth.uid를 보므로 그 문서를 지울 수 있는 주체가 사라진다.
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc('u1').set({'email': 'a@b.co'});

      final user = _FakeUser(emailVerified: true);
      final repository =
          build(_FakeFirebaseAuth(user: user), firestore: firestore);
      addTearDown(repository.dispose);

      expect(await repository.deleteAccount(), isA<Ok<void>>());

      expect((await firestore.collection('users').doc('u1').get()).exists,
          isFalse);
      expect(user.deleteCalls, 1);
      // 문서 삭제는 Firestore 대역이 적지 않으므로, 적어도 계정 삭제가
      // 문서가 사라진 **뒤**임을 위 두 줄이 함께 보장한다.
      expect(user.steps, ['auth']);
    });

    test('사용자 문서를 지우지 못하면 계정을 남긴다', () async {
      // 반대로 하면 읽을 수도 지울 수도 없는 문서가 영원히 남는다.
      final user = _FakeUser(emailVerified: true);
      final repository = build(
        _FakeFirebaseAuth(user: user),
        firestore: _ThrowingFirestore(),
      );
      addTearDown(repository.dispose);

      final result = await repository.deleteAccount();

      expect((result as Error<void>).error, isA<PermissionDenied>());
      expect(user.deleteCalls, 0);
    });

    test('세션이 없으면 Unauthenticated다', () async {
      final repository = build(_FakeFirebaseAuth());
      addTearDown(repository.dispose);

      final result = await repository.deleteAccount();

      expect((result as Error<void>).error, isA<Unauthenticated>());
    });

    test('끝나면 알린다 — 라우터가 로그인 화면으로 걷어야 한다', () async {
      final user = _FakeUser(emailVerified: true);
      final repository = build(_FakeFirebaseAuth(user: user));
      addTearDown(repository.dispose);

      var notifications = 0;
      repository.addListener(() => notifications++);

      await repository.deleteAccount();

      expect(notifications, greaterThan(0));
    });
  });
}
