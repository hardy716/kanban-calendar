import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/view_models/locale_viewmodel.dart';
import '../../settings/widgets/locale_toggle_button.dart';
import '../view_models/login_viewmodel.dart';
import 'login_form.dart';

/// 로그인 라우트의 화면. Scaffold 조립만 한다.
///
/// 공식 아키텍처로 넘어온 **마지막** 화면이다. 칸반·보드 목록·달력과 달리
/// StatefulWidget이 아니고 [LoginViewModel]을 dispose하지도 않는다. 이유는
/// 둘이다.
///
/// 하나, 끊어줄 것이 없다 — 저 세 ViewModel이 dispose에서 끊던 Firestore
/// 스트림 구독이 이 모델엔 없다(인증 상태는 `AuthRepository`가 들고 라우터가
/// 듣는다). 둘, 로그인이 성공하면 라우터가 이 화면을 곧바로 걷어내는데 그
/// 시점에 dispose하면 아직 돌아오지 않은 `signIn`의 본문이 dispose된
/// `ChangeNotifier`에 알리려다 단정 위반으로 터진다.
///
/// 또 [initState]에서 실행할 load가 없다 — 로그인 화면은 처음부터 보여줄
/// 데이터가 없고, 모든 명령은 사용자가 누를 때 시작한다.
///
/// **언어 전환 버튼이 여기 있는 이유.** 다른 화면은 AppBar에 그것을 두는데
/// 이 화면에는 AppBar가 없다. 그래서 한국어 사용자가 앱을 처음 열면 영문
/// 로그인 화면을 보고도 바꿀 길이 없다 — 로그인해야 버튼이 있는 화면에
/// 닿기 때문이다. 앱에서 처음 만나는 화면이 전환을 제공하지 못하면 그
/// 기능은 필요한 순간에 없는 것과 같다. 테마 토글은 여기 두지 않는다:
/// 기본 테마로도 화면을 읽을 수 있지만, 읽을 수 없는 언어는 막힌 문이다.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.viewModel});

  final LoginViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // 뷰포트보다 내용이 길면 스크롤로 넘기고, 짧으면 가운데에 둔다.
            //
            // `Center`를 그냥 [SingleChildScrollView]로 감싸면 안 된다 —
            // 스크롤 뷰가 높이를 무한으로 주기 때문에 센터링이 사라져
            // 폼이 창 위쪽에 붙는다. [ConstrainedBox]로 뷰포트 높이만큼
            // **최소 높이**를 다시 깔아 줘야 둘 다 성립한다.
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 400),
                      padding: const EdgeInsets.all(32),
                      child: LoginForm(viewModel: viewModel),
                    ),
                  ),
                ),
              ),
            ),
            // 폼 위에 겹쳐 둔다 — Column에 넣으면 폼이 세로 중앙에서
            // 밀려나 낮은 창에서 입력란이 키보드에 가린다. 스크롤 영역
            // **밖**이기도 하다 — 안에 넣으면 폼을 올렸을 때 같이 올라가
            // 사라지는데, 이 화면은 앱에서 처음 만나는 화면이라 언어를
            // 바꿀 다른 길이 없다.
            Positioned(
              top: 8,
              right: 8,
              child: LocaleToggleButton(
                viewModel: context.read<LocaleViewModel>(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
