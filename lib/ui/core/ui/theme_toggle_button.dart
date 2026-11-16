import 'package:flutter/material.dart';

import '../themes/theme_viewmodel.dart';

/// AppBar의 테마 전환 버튼.
///
/// UI 트리에 남아 있던 **마지막 Riverpod 위젯**이었다 — `ConsumerWidget`으로
/// `appThemeNotifierProvider`를 watch하고 `.notifier`로 toggle을 불렀다. 이제는
/// [ThemeViewModel]을 받는 평범한 [StatelessWidget]이고, 그래서 화면들을
/// 세우는 위젯 테스트에서 `ProviderScope`가 필요 없어졌다.
///
/// 의존성을 `context.watch`로 직접 읽지 않고 생성자로 받는 이유는 같은
/// 디렉터리의 [LogoutButton]과 맞추기 위해서다 — 이 레이어의 규칙은 "위젯은
/// 자기가 쓸 것을 인자로 받고, 그것을 context에서 꺼내는 일은 화면이 한다"다.
/// 다시 그리는 범위는 [ListenableBuilder]가 좁힌다(AppBar 전체가 아니라 이
/// 버튼만) — 화면이 `context.watch`를 했다면 화면 전체가 다시 그려졌을 자리다.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, required this.viewModel});

  final ThemeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => IconButton(
        icon: Icon(
          viewModel.isDark ? Icons.light_mode : Icons.dark_mode,
        ),
        onPressed: viewModel.toggle,
        tooltip: viewModel.isDark ? 'Light mode' : 'Dark mode',
      ),
    );
  }
}
