import 'package:flutter/material.dart';

import '../../../domain/models/calendar/bar_layout.dart';
import '../../../domain/models/calendar/task_span.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';

/// 달력 막대 하나(월/주 뷰의 수평 막대).
///
/// 보드 색을 **직접 고르지 않는다** — [color]로 받는다. 예전에는
/// `boardColorProvider`를 watch했는데, 색 결정(보드에 저장된 `colorValue`가
/// 있으면 그 색, 없으면 해시 폴백)은 [CalendarViewModel.boardColorOf]의 몫이
/// 되었다. 그래서 이 위젯은 provider도 ViewModel도 모르는 순수한 잎이고,
/// 오버플로 트립와이어 테스트가 색 하나만 넘겨 마운트할 수 있다.
///
/// 글자는 [Task.title]만 보여준다(4a) — 보드명은 뺐다. week 모드에서
/// 그리던 작은 상태 점(옛 생성자 플래그)은 완전히 삭제했다(⑧=B) — 라이트
/// 6색 중 4색이 보드 팔레트와 ARGB까지 같아 그 점이 보이지 않았다(설계
/// 문서 §6-2). 유일하게 막대에서 보여주는 상태는 `done`이고, 흰/검 체크
/// 아이콘 + 제목 취소선으로 표시한다. 다른 상태는 막대에 아무것도 그리지
/// 않는다.
///
/// 글자·아이콘·취소선 색은 하드코딩된 `Colors.white`가 아니라
/// [ThemeData.estimateBrightnessForColor]로 보드 색의 밝기를 직접 재서
/// 고른다(4e) — 밝은 보드 색 위에 흰 글자를 그리면 대비가 사라진다.
///
/// 상태별 전용 색(day 모드 배지가 쓰는 함수)은 여기서 쓸 수 없다 — 배경이
/// 보드 색이라 상태 색과 충돌한다. day 모드 배지(`day_agenda.dart`)는
/// 배경이 Card 표면이라 다르다.
///
/// 열림 끝(마감일 없음) 표시는 `bar_layout.dart`의 [PlacedSpan]이 모르는
/// 정보라 [taskSpanOf]를 다시 불러 얻는다 — 순수 함수 재계산일 뿐 레이어
/// 위반이 아니다.
///
/// 탭 동작은 [onTap]으로 받는다. 편집 다이얼로그를 여는 쪽은 ViewModel을
/// 쥔 [CalendarView]다 — 칸반의 `KanbanColumn`이 `onTaskTap`을 받는 것과
/// 같은 모양이다.
class TaskBar extends StatelessWidget {
  const TaskBar({
    super.key,
    required this.span,
    required this.color,
    this.onTap,
  });

  final PlacedSpan<Task> span;

  /// 막대 배경 = 보드 색.
  final Color color;

  /// null이면 탭에 반응하지 않는다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final task = span.payload;
    final openEnded = taskSpanOf(task)?.openEnded ?? false;
    final theme = Theme.of(context);
    final isDone = task.status == TaskStatus.done;

    // 밝은 보드 색 위엔 어두운 글자, 어두운 보드 색 위엔 흰 글자 — 하드코딩
    // 대신 실제 색의 밝기를 잰다(4e).
    final onBarColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.light
            ? Colors.black87
            : Colors.white;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (span.continuesBefore)
              Icon(Icons.chevron_left, size: 12, color: onBarColor),
            if (isDone)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(Icons.check_rounded, size: 12, color: onBarColor),
              ),
            Flexible(
              child: Text(
                task.title,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: onBarColor,
                  fontSize: 11,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                  decorationColor: onBarColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (openEnded)
              Icon(Icons.arrow_forward, size: 12, color: onBarColor),
            if (span.continuesAfter)
              Icon(Icons.chevron_right, size: 12, color: onBarColor),
          ],
        ),
      ),
    );
  }
}
