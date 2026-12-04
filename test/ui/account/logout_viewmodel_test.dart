import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/account/view_models/logout_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;

/// 로그아웃이 끝나는 시점을 테스트가 쥐는 가짜.
///
/// [FakeAuthRepository]의 `nextFailure`는 실패를 주입하지만 지연은 못 준다 —
/// 재진입 차단을 보려면 호출을 열어둔 채로 잡고 있어야 한다.
class _HangingAuthRepository extends FakeAuthRepository {
  final gate = Completer<void>();
  var signOutCalls = 0;

  @override
  Future<Result<void>> signOut() async {
    signOutCalls++;
    await gate.future;
    return super.signOut();
  }
}

/// 로그인까지 끝난 가짜를 만든다.
Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository()
    ..seedAccount(email: 'a@b.com', password: 'pw');
  await auth.signIn(email: 'a@b.com', password: 'pw');
  return auth;
}

void main() {
  group('LogoutViewModel', () {
    test('실행 전에는 running도 error도 아니다', () {
      final viewModel = LogoutViewModel(authRepository: FakeAuthRepository());
      addTearDown(viewModel.dispose);

      expect(viewModel.logout.running, isFalse);
      expect(viewModel.logout.completed, isFalse);
      expect(viewModel.logout.error, isFalse);
    });

    test('성공하면 저장소가 로그아웃 상태가 된다', () async {
      final auth = await _signedIn();
      expect(auth.isAuthenticated, isTrue);

      final viewModel = LogoutViewModel(authRepository: auth);
      addTearDown(viewModel.dispose);

      await viewModel.logout.execute();

      expect(viewModel.logout.completed, isTrue);
      expect(viewModel.logout.error, isFalse);
      expect(auth.isAuthenticated, isFalse);
    });

    test('실패는 error로 들어오고 execute가 던지지 않는다', () async {
      // 버튼이 try/catch 없이 쓸 수 있어야 한다는 것이 Command의 계약이다.
      final boom = Exception('network down');
      final auth = await _signedIn();
      auth.nextFailure = boom;

      final viewModel = LogoutViewModel(authRepository: auth);
      addTearDown(viewModel.dispose);

      await expectLater(viewModel.logout.execute(), completes);

      expect(viewModel.logout.error, isTrue);
      expect(viewModel.logout.completed, isFalse);
      expect((viewModel.logout.result! as Error<void>).error, same(boom));
    });

    test('실행 중에는 두 번째 실행이 무시된다', () async {
      // 버튼이 running일 때 비활성화되긴 하지만, 그건 그리기의 문제고
      // 중복 요청을 막는 책임은 Command에 있다.
      final auth = _HangingAuthRepository()
        ..seedAccount(email: 'a@b.com', password: 'pw');
      await auth.signIn(email: 'a@b.com', password: 'pw');

      final viewModel = LogoutViewModel(authRepository: auth);
      addTearDown(viewModel.dispose);

      final first = viewModel.logout.execute();
      expect(viewModel.logout.running, isTrue);

      await viewModel.logout.execute();
      expect(auth.signOutCalls, 1);

      auth.gate.complete();
      await first;

      expect(auth.signOutCalls, 1);
      expect(viewModel.logout.running, isFalse);
    });

    test('상태가 바뀔 때마다 Command가 리스너를 부른다', () async {
      // 버튼의 ListenableBuilder가 running을 보고 다시 그리는 근거다.
      final viewModel = LogoutViewModel(authRepository: FakeAuthRepository());
      addTearDown(viewModel.dispose);

      var notifications = 0;
      viewModel.logout.addListener(() => notifications++);

      await viewModel.logout.execute();

      // 시작할 때 1번, 끝날 때 1번.
      expect(notifications, 2);
    });

    test('dispose가 Command까지 끊는다', () async {
      // 라우터가 refresh하면 ViewModel이 새로 들어온다. 옛 것을 끊지 않으면
      // Command가 화면 수명을 넘겨 쌓인다.
      //
      // 폐기 여부를 `hasListeners`로 보지 않는 이유는 그게 `@protected`라
      // 바깥에서 읽을 수 없기 때문이다. 대신 폐기된 `ChangeNotifier`가
      // `notifyListeners()`에서 던진다는 성질을 쓴다 — `Command.execute`가
      // 시작하자마자 그걸 부르므로, 끊겼다면 여기서 터진다.
      //
      // 던지는 타입은 프레임워크 사정으로 바뀐다. Flutter 3.50에서
      // `ChangeNotifier`가 `package:listen`으로 빠지면서 `FlutterError`가
      // `StateError`가 됐다. 우리가 증명하려는 것은 "끊겼으면 터진다"이지
      // 타입이 아니므로, 타입만 따라 맞춘다.
      final viewModel = LogoutViewModel(authRepository: FakeAuthRepository());

      viewModel.dispose();

      await expectLater(
        viewModel.logout.execute(),
        throwsA(isA<StateError>()),
      );
    });
  });
}
