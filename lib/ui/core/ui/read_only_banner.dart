import 'package:flutter/material.dart';

/// "지금 보기만 할 수 있다"는 것을 알리는 한 줄 배너(Task 13).
///
/// 버튼·드래그가 **그냥 사라지면** 고장처럼 보인다 — 계획서의 요구가
/// 그것이다. 그래서 칸반 보드 상단과 읽기 전용 [TaskDialog] 둘 다 이
/// 배너로 "왜 조작할 수 없는지"를 말로 적는다.
///
/// [StatusBanner](`status_banner.dart`)와 모양은 같지만(아이콘 + 한 줄
/// 텍스트를 테마 색 컨테이너에 담는다) 그것을 재사용하지 않는다 — 그
/// 위젯은 성공/실패라는 두 값(`isError`)만 알고, 그 둘 중 하나로 읽기
/// 전용 상태를 끼워 넣으면 "실패도 성공도 아닌 중립 정보"라는 뜻이
/// 흐려진다. `TaskBar`의 `isInteractive`와 `onOpenSeries`를 하나로
/// 합치지 않은 것과 같은 판단이다(`task_bar.dart`의 dartdoc 참고) — 뜻이
/// 다른 상태는 플래그 하나에 욱여넣지 않고 별도 통로를 둔다.
class ReadOnlyBanner extends StatelessWidget {
  const ReadOnlyBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.visibility_outlined,
            color: colors.onSurfaceVariant,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
