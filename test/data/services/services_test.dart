// 이 파일이 검증하는 것은 딱 하나다: Service가 **주입된 SDK 인스턴스로만**
// 동작하고 자기 상태를 갖지 않는다는 것.
//
// 검증하지 않는 것(오해 금지):
//   - 실제 Firebase와의 통신. 초기화된 앱이 없으면 불가능하고, 네트워크를
//     건드리는 메서드는 여기서 단 하나도 호출하지 않는다.
//   - `FirebaseFirestore.instance` / `FirebaseAuth.instance` 폴백 경로.
//     인자를 비우고 생성하면 [core/no-app]으로 죽으므로 테스트할 수 없다.
//   - 쿼리 결과·오류 분류·소유자 필터 같은 규칙. 애초에 Service의 몫이
//     아니다(Repository가 들어오는 다음 Task의 과제다).
//
// Firestore 쪽은 `fake_cloud_firestore`가 진짜 대역을 주므로 위임까지
// 확인한다. Auth 쪽은 가짜 패키지가 없어 `noSuchMethod` 대역을 직접 두고,
// "싱글턴이 아니라 주입된 인스턴스를 본다"는 것까지만 확인한다.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/firebase_auth_service.dart';
import 'package:kanban_board/data/services/firestore_service.dart';

/// 호출되면 안 되는 멤버는 전부 [noSuchMethod]로 떨어뜨린다 — 이 테스트가
/// 네트워크를 건드리는 순간 조용히 통과하는 대신 터지게 하려는 것이다.
class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this._stream);

  final Stream<User?> _stream;
  int signOutCalls = 0;

  @override
  User? get currentUser => null;

  @override
  Stream<User?> authStateChanges() => _stream;

  @override
  Future<void> signOut() async => signOutCalls++;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

void main() {
  group('FirestoreService', () {
    test('주입된 Firestore로 컬렉션 참조를 돌려준다', () {
      final firestore = FakeFirebaseFirestore();
      final service = FirestoreService(firestore: firestore);

      expect(service.collection('tasks').path, 'tasks');
    });

    test('주입된 Firestore로 배치를 돌려준다', () {
      final service = FirestoreService(firestore: FakeFirebaseFirestore());

      expect(service.batch(), isNotNull);
    });

    // 상태 없음의 관찰 가능한 형태: 같은 SDK 인스턴스를 받은 두 Service가
    // 구분되지 않는다. 캐시나 필드가 생기면 이 성질이 먼저 깨진다.
    test('상태를 들지 않는다 — 두 번 물어도 같은 컬렉션을 준다', () {
      final firestore = FakeFirebaseFirestore();
      final a = FirestoreService(firestore: firestore);
      final b = FirestoreService(firestore: firestore);

      expect(a.collection('boards').path, b.collection('boards').path);
    });
  });

  group('FirebaseAuthService', () {
    test('싱글턴이 아니라 주입된 Auth를 읽는다', () {
      final auth = _FakeFirebaseAuth(const Stream<User?>.empty());
      final service = FirebaseAuthService(auth: auth);

      // FirebaseAuth.instance를 봤다면 [core/no-app]으로 여기서 터진다.
      expect(service.currentUser, isNull);
    });

    test('authStateChanges를 그대로 중계한다', () {
      final stream = const Stream<User?>.empty();
      final service = FirebaseAuthService(auth: _FakeFirebaseAuth(stream));

      expect(service.authStateChanges(), same(stream));
    });

    test('signOut을 주입된 Auth로 넘긴다', () async {
      final auth = _FakeFirebaseAuth(const Stream<User?>.empty());
      await FirebaseAuthService(auth: auth).signOut();

      expect(auth.signOutCalls, 1);
    });

    // 네트워크를 타는 메서드들은 호출하지 않고 **표면만** 확인한다 —
    // Repository가 쓸 이름과 시그니처가 사라지면 컴파일 단계에서 걸린다.
    test('Repository가 쓸 메서드 표면이 존재한다', () {
      final service =
          FirebaseAuthService(auth: _FakeFirebaseAuth(const Stream.empty()));

      expect(service.signIn, isA<Function>());
      expect(service.signUp, isA<Function>());
      expect(service.sendEmailVerification, isA<Function>());
      expect(service.sendPasswordResetEmail, isA<Function>());
      expect(service.reload, isA<Function>());
    });
  });
}
