import 'package:flutter/material.dart';

/// 다이얼로그 안에서 한 줄로 결과를 말하는 배너.
///
/// SnackBar를 쓰지 않는 자리를 위해 있다. 모달 다이얼로그 위에서는 SnackBar가
/// 화면 맨 아래 가장자리에 뜨는데, 데스크톱 창에서는 누른 버튼과 수백 픽셀이
/// 벌어지고 모달 배리어 **아래**에 그려져 흐려진 회색으로 나온다. 로그인 폼이
/// 실패를 폼 안의 배너로 말하는 것과 같은 이유다 — 답은 그 답을 만든 버튼
/// 옆에 있어야 한다.
///
/// 성공과 실패를 한 위젯이 맡는다. 둘은 색과 아이콘만 다르고, 쪼개면 호출부가
/// 두 위젯 중 하나를 고르는 `if`를 품게 된다.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.text,
    required this.isError,
  });

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background =
        isError ? colors.errorContainer : colors.primaryContainer;
    final foreground =
        isError ? colors.onErrorContainer : colors.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: foreground,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
