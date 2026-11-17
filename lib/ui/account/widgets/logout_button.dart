import 'package:flutter/material.dart';

import '../../../utils/result.dart';
import '../view_models/logout_viewmodel.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/localization/generated/app_localizations.dart';

/// AppBar의 로그아웃 버튼.
///
/// `ui/login/`이 아니라 `ui/account/`에 있는 이유는 로그인 화면의 위젯이
/// 아니기 때문이다 — 로그인한 뒤의 화면들이 쓴다(지금은 보드 목록 하나이고,
/// 앞으로 늘면 그 화면도 여기서 가져간다).
///
/// [LogoutViewModel]을 받는다. 예전에는 `AuthRepository`를 직접 받아
/// `signOut()`을 부르고 오류까지 분류했는데, 그건 데이터 로직이라 공식
/// 가이드가 View에 두지 말라고 한 것이다.
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key, required this.viewModel});

  final LogoutViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel.logout,
      builder: (context, _) => IconButton(
        icon: const Icon(Icons.logout),
        tooltip: AppLocalizations.of(context).logout,
        // 실행 중에는 누를 수 없다. Command가 재진입을 막고 있긴 하지만,
        // 버튼이 눌리는 것처럼 보이면서 아무 일도 안 나는 것보다 낫다.
        onPressed: viewModel.logout.running ? null : () => _run(context),
      ),
    );
  }

  Future<void> _run(BuildContext context) async {
    // 메신저를 미리 잡는다 — 로그아웃하면 라우터가 이 화면을 걷어내므로
    // await 뒤의 context는 죽어 있을 수 있다. `ScaffoldMessengerState`는
    // State 객체라 await를 건너 살아남는다.
    final messenger = ScaffoldMessenger.of(context);
    // 문구도 미리 뽑는다 — `AppLocalizations.of`는 context를 필요로 하고,
    // 그 context는 await 뒤에 죽어 있을 수 있다.
    final l10n = AppLocalizations.of(context);

    await viewModel.logout.execute();

    // Command는 던지지 않는다 — 실패는 result에 담겨 온다.
    if (viewModel.logout.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }
}
