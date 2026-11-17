import '../../../data/repositories/auth/auth_repository.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// 로그아웃 버튼의 ViewModel.
///
/// 버튼 하나에 ViewModel을 두는 이유는 공식 가이드가 "View는 비즈니스 로직을
/// 갖지 않는다"고 못 박기 때문이다. 이전에는 [LogoutButton]이 `AuthRepository`를
/// 직접 받아 `signOut()`을 부르고 오류까지 분류했는데, 그건 데이터 로직이라
/// View의 몫이 아니다. compass_app도 같은 자리에 `LogoutViewModel`을 둔다.
///
/// `ChangeNotifier`가 아닌 평범한 클래스다 — 화면에 보여줄 상태가 없고,
/// 알릴 것은 [logout]이 실행 중인지와 실패했는지뿐인데 그건 `Command`
/// 자신이 `ChangeNotifier`로 들고 있다. compass_app의 `LogoutViewModel`도
/// 같은 모양이다.
class LogoutViewModel {
  LogoutViewModel({required AuthRepository authRepository})
      : _authRepository = authRepository {
    logout = Command0(_logout);
  }

  final AuthRepository _authRepository;

  /// 로그아웃한다. 성공하면 `AuthRepository`가 알리고 라우터가 화면을 걷는다.
  late final Command0<void> logout;

  Future<Result<void>> _logout() => _authRepository.signOut();

  /// [logout]이 들고 있는 리스너를 끊는다.
  ///
  /// compass_app은 이걸 하지 않지만, 여기서는 해야 한다 — 라우터가
  /// `refresh()`될 때마다 라우트 builder가 다시 돌아 ViewModel이 새로
  /// 만들어진다. 끊지 않으면 Command가 화면 수명을 넘겨 쌓인다. 이 저장소의
  /// 다른 ViewModel들이 같은 이유로 `dispose`를 갖고 있다.
  void dispose() {
    logout.dispose();
  }
}
