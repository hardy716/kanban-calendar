import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// 전환에 넘기는 자격 묶음.
///
/// [Command1]이 인자를 하나만 받아서 존재한다. `ui/login/`의
/// `CredentialsArgs`와 모양이 같지만 **가져다 쓰지 않는다** — 그것은 다른
/// 화면 단위의 타입이고, 끌어오면 두 단위가 한 덩어리가 된다
/// (`test/architecture`의 '화면 단위는 서로를 모른다'). 필드 둘을 베끼는
/// 값이 그 결합보다 싸다.
@immutable
class SwitchAccountArgs {
  const SwitchAccountArgs({required this.email, required this.password});

  final String email;
  final String password;
}

/// 다른 계정으로 갈아타는 다이얼로그의 ViewModel.
///
/// **먼저 로그아웃하지 않는다.** 흐름을 말로 적으면 "지금 계정에서 나가서
/// 새 계정으로 들어간다"지만, 그 순서로 구현하면 비밀번호 오타 한 번에
/// 쓰고 있던 세션이 사라진다 — 돌아갈 곳 없이 로그인 화면에 떨어진다.
///
/// Firebase의 `signInWithEmailAndPassword`는 **성공했을 때만** 현재 사용자를
/// 갈아 끼운다. 실패하면 옛 세션이 그대로 남는다. 그래서 로그인만 부르고,
/// 로그아웃은 그 성공의 결과로 저절로 일어나게 둔다. 관찰되는 동작은 같고
/// 실패 경로만 다르다.
///
/// 같은 계정인지는 **서버에 묻기 전에** 거른다([SameAccount] 참고).
///
/// [ChangePasswordViewModel]처럼 `ChangeNotifier`가 아니다 — 화면에 보여줄
/// 상태는 실행 중인지와 결과뿐이고, 전자는 `Command`가 자기 안에 들고 있다.
class SwitchAccountViewModel {
  SwitchAccountViewModel({required AuthRepository authRepository})
      : _authRepository = authRepository {
    switchAccount = Command1(_switchAccount);
  }

  final AuthRepository _authRepository;

  late final Command1<void, SwitchAccountArgs> switchAccount;

  SwitchAccountOutcome? _outcome;

  /// 마지막 시도가 받은 답. 아직 시도하지 않았거나 그 시도가 인프라 실패로
  /// 끝났으면 null이다.
  ///
  /// `switchAccount.completed`와 다른 사실이다 — 비밀번호가 틀려도 그 호출은
  /// 성공이라 completed가 된다. 화면은 이 값을 봐야 한다.
  SwitchAccountOutcome? get outcome => _outcome;

  /// 지금 로그인된 계정의 주소. 다이얼로그가 안내 문구에 쓴다.
  String? get currentEmail => _authRepository.email;

  /// 전환이 **뜻이 있는 배선인가.** 메뉴가 항목을 낼지 정하는 데 쓴다.
  ///
  /// 저장소의 능력을 그대로 넘긴다 — 화면이 `AuthRepository`를 직접 읽으면
  /// 데이터 레이어를 아는 위젯이 하나 늘고, 그것을 막는 것이 ViewModel이
  /// 있는 이유다.
  bool get supportsMultipleAccounts =>
      _authRepository.supportsMultipleAccounts;

  Future<Result<void>> _switchAccount(SwitchAccountArgs args) async {
    // 앞선 답을 먼저 버린다. 이번 시도의 결과만 화면에 남아야 한다.
    _outcome = null;

    if (_isCurrentAccount(args.email)) {
      _outcome = const SameAccount();
      return const Result.ok(null);
    }

    final result = await _authRepository.signIn(
      email: args.email,
      password: args.password,
    );

    switch (result) {
      case Ok(:final value):
        switch (value) {
          case InvalidCredentials():
            _outcome = const SwitchCredentialsRejected();
            return const Result.ok(null);
          case NeedsEmailVerification():
            _outcome = const SwitchNeedsEmailVerification();
            return const Result.ok(null);
          case SignedIn():
            return _restartSession(args);
        }
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// 입력한 주소가 지금 계정인지.
  ///
  /// 대소문자를 무시하고 공백을 떼고 비교한다 — 이메일의 도메인부는
  /// 대소문자를 가리지 않고, Firebase도 주소를 정규화해 들고 있다.
  /// `Hardy@Test.com`을 쳤을 때 "다른 계정"으로 읽어 서버까지 보내면
  /// 같은 계정으로 다시 로그인되고 사용자는 아무것도 안 바뀐 화면을 본다.
  /// 세션을 한 번 **끊었다 다시 연다.** 화면을 새 사용자로 다시 세우는
  /// 유일한 방법이다.
  ///
  /// 왜 필요한가: 화면들의 ViewModel은 `ownerId`를 라우트가 만들어질 때 한
  /// 번 받는데(`routing/router.dart`), go_router는 위치가 그대로면 라우트를
  /// 다시 만들지 않는다. 그래서 로그인만 갈아 끼우면 **세션은 새 계정인데
  /// 화면은 옛 계정의 보드를 그대로 보여준다.**
  ///
  /// 네 가지를 재어 보고 고른 유일한 수단이다 — `go('/boards')`,
  /// `refresh()`, `go('/login')` 뒤 리다이렉트, 두 번 `go` 모두 화면을
  /// 바꾸지 못했다. 로그아웃이 `isAuthenticated`를 false로 만들어 라우터가
  /// **정말로** `/login`으로 옮겨 가고 그때 페이지들이 버려지는 것만 통했다.
  /// `test/ui/account/switch_account_test.dart`의 첫 테스트가 그것을 지킨다.
  ///
  /// **왜 로그아웃을 먼저 하지 않는가.** 그러면 비밀번호 오타 한 번에 쓰고
  /// 있던 세션이 사라진다. 먼저 로그인해 자격이 맞는 것을 확인한 뒤에만
  /// 끊으므로, 여기까지 왔다면 다시 들어갈 수 있다는 것이 이미 증명돼 있다.
  /// 값은 로그인 한 번이 더 가는 것이다.
  Future<Result<void>> _restartSession(SwitchAccountArgs args) async {
    final signedOut = await _authRepository.signOut();
    if (signedOut case Error(:final error)) return Result.error(error);

    // **로그아웃이 화면에 반영될 때까지 기다린다.** 라우터는 알림을 받고
    // 프레임 안에서 `/login`으로 옮겨 가며 그때 옛 페이지들이 버려진다.
    // 곧바로 다시 로그인해 버리면 그 사이에 프레임이 없어 라우터가 떠난
    // 적이 없게 되고, 페이지도 ViewModel도 그대로 남는다 — 실제 네트워크
    // 지연이 있을 때는 우연히 프레임이 끼어 동작하고 대역에서는 동작하지
    // 않는, 가장 나쁜 종류의 의존이다. 기다림을 코드에 적어 둔다.
    await SchedulerBinding.instance.endOfFrame;

    final result = await _authRepository.signIn(
      email: args.email,
      password: args.password,
    );

    switch (result) {
      case Ok(:final value):
        // 방금 통과한 자격이라 여기서 거절당할 이유가 없다. 그래도 답을
        // 그대로 읽는다 — 서버 상태는 두 호출 사이에 바뀔 수 있고(계정
        // 비활성화 등), 그때 "전환했다"고 말하면 거짓말이 된다.
        _outcome = value is SignedIn
            ? const AccountSwitched()
            : const SwitchCredentialsRejected();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// 명령이 들고 있는 리스너를 끊는다. 화면이 부른다 —
  /// [ChangePasswordViewModel]과 같은 계약이다.
  void dispose() {
    switchAccount.dispose();
  }

  bool _isCurrentAccount(String email) {
    final current = _authRepository.email;
    if (current == null) return false;
    return current.trim().toLowerCase() == email.trim().toLowerCase();
  }
}
