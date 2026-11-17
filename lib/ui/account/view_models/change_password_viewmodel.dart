import 'package:flutter/foundation.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// 비밀번호 변경에 넘기는 묶음.
///
/// [Command1]이 인자를 하나만 받아서 존재한다. 레코드가 아니라 이름 붙은
/// 타입인 이유는 같은 타입(String) 둘을 위치로 섞어 넣을 수 없게 하려는
/// 것이다 — 현재와 새 비밀번호가 뒤바뀐 호출은 컴파일되면 안 된다.
@immutable
class ChangePasswordArgs {
  const ChangePasswordArgs({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;
}

/// 비밀번호 변경 다이얼로그의 ViewModel.
///
/// [LogoutViewModel]처럼 `ChangeNotifier`가 아니다 — 화면에 보여줄 상태는
/// 실행 중인지와 결과뿐인데, 전자는 `Command`가 자기 안에 들고 있다.
class ChangePasswordViewModel {
  ChangePasswordViewModel({required AuthRepository authRepository})
      : _authRepository = authRepository {
    changePassword = Command1(_changePassword);
  }

  final AuthRepository _authRepository;

  late final Command1<void, ChangePasswordArgs> changePassword;

  ChangePasswordOutcome? _outcome;

  /// 마지막 시도가 받은 답. 아직 시도하지 않았거나 그 시도가 인프라 실패로
  /// 끝났으면 null이다.
  ///
  /// `changePassword.completed`와 다른 사실이다 — 현재 비밀번호가 틀려도 그
  /// 호출은 성공이라 completed가 된다. 화면은 이 값을 봐야 한다.
  ChangePasswordOutcome? get outcome => _outcome;

  Future<Result<void>> _changePassword(ChangePasswordArgs args) async {
    // 앞선 답을 먼저 버린다. 이번 시도의 결과만 화면에 남아야 한다.
    _outcome = null;

    final result = await _authRepository.changePassword(
      currentPassword: args.currentPassword,
      newPassword: args.newPassword,
    );

    switch (result) {
      case Ok(:final value):
        _outcome = value;
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// [changePassword]가 들고 있는 리스너를 끊는다. 라우터가 refresh하면
  /// ViewModel이 새로 들어오므로 옛 것을 끊어야 쌓이지 않는다.
  void dispose() {
    changePassword.dispose();
  }
}
