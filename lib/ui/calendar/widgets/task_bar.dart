import 'package:flutter/material.dart';

import '../../../domain/models/calendar/bar_layout.dart';
import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/models/calendar/task_span.dart';
import '../../../domain/models/task/task_status.dart';

/// 달력 막대 하나(월/주 뷰의 수평 막대).
///
/// [span]의 페이로드는 [CalendarEntry]다 — 과거(히스토리)·현재(카드)·
/// 미래(고스트) 세 계층이 한 위젯을 공유한다. 계층은 [CalendarEntry]가
/// 정하는 **출처**로 가르지, '오늘' 날짜와 비교해서 가르지 않는다 — 그
/// 이유는 그 모델의 dartdoc에 있다.
///
/// 보드 색을 **직접 고르지 않는다** — [color]로 받는다. 예전에는
/// `boardColorProvider`를 watch했는데, 색 결정(보드에 저장된 `colorValue`가
/// 있으면 그 색, 없으면 해시 폴백)은 [CalendarViewModel.boardColorOf]의 몫이
/// 되었다. 그래서 이 위젯은 provider도 ViewModel도 모르는 순수한 잎이고,
/// 오버플로 트립와이어 테스트가 색 하나만 넘겨 마운트할 수 있다.
///
/// 글자는 제목만 보여준다(4a) — 보드명은 뺐다. week 모드에서 그리던 작은
/// 상태 점(옛 생성자 플래그)은 완전히 삭제했다(⑧=B) — 라이트 6색 중 4색이
/// 보드 팔레트와 ARGB까지 같아 그 점이 보이지 않았다(설계 문서 §6-2).
/// 유일하게 막대에서 보여주는 상태는 완료 여부이고, 흰/검 체크 아이콘 +
/// 제목 취소선으로 표시한다. 다른 상태는 막대에 아무것도 그리지 않는다.
///
/// 글자·아이콘·취소선 색은 하드코딩된 `Colors.white`가 아니라
/// [ThemeData.estimateBrightnessForColor]로 보드 색의 밝기를 직접 재서
/// 고른다(4e) — 밝은 보드 색 위에 흰 글자를 그리면 대비가 사라진다.
///
/// **계층별 형태.** 색각 이상에서는 색만으로 계층을 구분할 수 없으므로
/// 색이 아니라 형태로도 가른다:
/// - [CardEntry] — 보드 색으로 꽉 채운다. 유일하게 상호작용한다.
/// - [HistoryEntry] — 꽉 채우되 흐리다(완료 여부에 따라 더 흐리거나 덜
///   흐리다). 테두리는 없다 — "과거"라는 사실 자체가 중요하지, 윤곽으로
///   강조할 이유가 없다.
/// - [GhostEntry] — 채우지 않고 **윤곽선만** 그린다(+옅은 배경). Flutter의
///   `Border`는 점선을 지원하지 않고, 이 저장소는 그것 때문에 패키지를
///   더하지 않는다 — "칠해진 막대 vs 윤곽만 있는 막대"라는 형태 차이가
///   점선을 대신한다.
///
/// 열림 끝(마감일 없음) 표시는 `bar_layout.dart`의 [PlacedSpan]이 모르는
/// 정보라 [taskSpanOf]를 다시 불러 얻는다 — 순수 함수 재계산일 뿐 레이어
/// 위반이 아니다. 카드가 아니면(히스토리·고스트) 애초에 하루짜리라 이
/// 표시가 나올 일이 없다.
///
/// 탭 동작은 [onTap]으로 받지만, **[CalendarEntry.isInteractive]가 아니면
/// 절대 부르지 않는다** — 호출부가 실수로 콜백을 넘겨도 이 위젯 안에서
/// 막는다. 편집 다이얼로그를 여는 쪽은 ViewModel을 쥔 [CalendarView]다.
///
/// [onOpenSeries]는 **다른 길**이다. 고스트는 편집 대상이 아니지만(문서가
/// 없다) 탭했을 때 아무 반응이 없으면 막대가 고장난 것처럼 보인다 — 그래서
/// 고스트를 탭하면 그 시리즈의 실제 카드를 연다. `isInteractive`를
/// 느슨하게 풀어서 이걸 만들지 않는다: `isInteractive`는 여전히
/// "드래그·수정 같은 편집 제스처가 통하는가"만 뜻하고(그래서 [onTap] 게이트는
/// 그대로다), [onOpenSeries]는 [GhostEntry]에서만, 그것도 [onTap]과는 별개
/// 콜백으로 불린다. 히스토리는 [onOpenSeries]도 부르지 않는다 — 보여줄
/// 읽기 전용 상세가 없다.
class TaskBar extends StatelessWidget {
  const TaskBar({
    super.key,
    required this.span,
    required this.color,
    this.onTap,
    this.onOpenSeries,
  });

  final PlacedSpan<CalendarEntry> span;

  /// 막대 배경 = 보드 색.
  final Color color;

  /// null이면 탭에 반응하지 않는다. [CalendarEntry.isInteractive]가
  /// false이면(히스토리·고스트) 값이 있어도 무시한다.
  final VoidCallback? onTap;

  /// 고스트를 탭했을 때 그 시리즈(= 원본 태스크 id)를 연다. [CardEntry]·
  /// [HistoryEntry]에서는 값이 있어도 부르지 않는다 — 카드는 [onTap]이
  /// 이미 열고, 히스토리는 열 것이 없다.
  final void Function(String seriesId)? onOpenSeries;

  @override
  Widget build(BuildContext context) {
    final entry = span.payload;
    final theme = Theme.of(context);

    final openEnded = switch (entry) {
      CardEntry(:final task) => taskSpanOf(task)?.openEnded ?? false,
      HistoryEntry() || GhostEntry() => false,
    };

    final isDone = switch (entry) {
      CardEntry(:final task) => task.status == TaskStatus.done,
      HistoryEntry(:final history) => history.done,
      GhostEntry() => false,
    };

    // 계층별 칠/윤곽/흐림. 색은 항상 보드 색 하나지만 쓰는 방식이 다르다.
    final (double fillOpacity, bool outlineOnly) = switch (entry) {
      CardEntry() => (1.0, false),
      HistoryEntry(:final history) => (history.done ? 0.55 : 0.3, false),
      GhostEntry() => (0.12, true),
    };

    final fillColor = color.withValues(alpha: fillOpacity);
    // 윤곽만 그리는 고스트는 글자색도 보드 색 쪽으로 — 배경이 거의
    // 투명해서 테마 표면 위에 떠 있고, estimateBrightnessForColor를
    // 배경이 아니라 보드 색 자체로 재야 일관된 대비가 나온다.
    final brightnessSample = outlineOnly ? color : fillColor;
    final onBarColor =
        ThemeData.estimateBrightnessForColor(brightnessSample) ==
                Brightness.light
            ? Colors.black87
            : Colors.white;

    // 편집 제스처([onTap])는 isInteractive에만 묶인다. 고스트는 거기 묶이지
    // 않는 별도 경로([onOpenSeries])로만 탭에 반응한다 — 히스토리는 둘 다
    // 받지 않는다.
    final effectiveOnTap = switch (entry) {
      CardEntry() || HistoryEntry() => entry.isInteractive ? onTap : null,
      GhostEntry(:final seriesId) =>
        onOpenSeries == null ? null : () => onOpenSeries!(seriesId),
    };

    return InkWell(
      onTap: effectiveOnTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(4),
          border: outlineOnly ? Border.all(color: color, width: 1.5) : null,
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
                entry.title,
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
