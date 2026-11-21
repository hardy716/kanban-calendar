import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../localization/generated/app_localizations.dart';

/// 알 수 없는 주소로 들어왔을 때 보이는 화면.
///
/// 라우터의 `errorBuilder`와 `/error` 라우트가 함께 쓴다
/// (`lib/routing/router.dart`).
///
/// 한동안 이 자리는 `const Placeholder()`였다. 배포 전 QA에서 `/#/nope`을
/// 열어 보고서야 드러났다 — 사용자는 **빈 화면에 대각선 두 줄**을 봤고,
/// 돌아갈 길도 없었다. 포트폴리오 링크를 잘못 적거나 옛 링크를 눌렀을 때
/// 처음 만나는 화면이 그것이었다.
///
/// 돌아가는 버튼은 보드 목록으로 보낸다. 로그인하지 않았다면 라우터의
/// redirect가 거기서 다시 로그인으로 보내므로, 이 화면이 세션을 알 필요는
/// 없다.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.explore_off_outlined,
                    size: 64,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    l10n.pageNotFound,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.pageNotFoundBody,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: () => context.goNamed(Routes.boardListName),
                    child: Text(l10n.goToMyBoards),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
