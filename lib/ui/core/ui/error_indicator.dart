import 'package:flutter/material.dart';

/// 동작이 실패했을 때 보여주는 공통 표시.
///
/// 공식 가이드에서 Command의 error 상태를 소비하는 자리다 —
/// 화면마다 따로 만들면 문구와 재시도 동작이 갈라진다.
class ErrorIndicator extends StatelessWidget {
  const ErrorIndicator({
    super.key,
    required this.title,
    required this.label,
    required this.onPressed,
  });

  /// 무엇이 실패했는지.
  final String title;

  /// 재시도 버튼의 문구.
  final String label;

  /// 재시도 동작. 보통 Command의 execute를 그대로 넘긴다.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onPressed, child: Text(label)),
          ],
        ),
      ),
    );
  }
}
