import 'package:flutter/material.dart';

import '../../../domain/models/filter/board_filter.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 상단의 보드 필터 칩 바.
///
/// `date_range_filter_bar.dart`와 같은 이유로 가로 스크롤 안에 칩을
/// 둔다 — 보드가 여러 개면 360px 폭에서 Row가 그대로 오버플로 난다.
///
/// 상태를 갖지 않는다 — 필터는 [CalendarViewModel]이 들고 있고, 이 바는 받은
/// 값을 그리고 누른 칩을 [onToggle]로 되돌려 준다. 예전에는 이 바가 직접
/// provider를 읽고 썼는데, 그러면 필터의 주인이 둘(ViewModel과 provider)이
/// 되어 본문과 바가 서로 다른 집합을 보게 된다. ViewModel을 통째로 받지
/// 않는 이유는 `date_range_filter_bar.dart`와 같다 — 이 위젯의 오버플로
/// 리그레션 테스트가 폭만 바꿔 가며 돌아야 한다.
///
/// 기본 상태(빈 [BoardFilter.boardIds] = 전체)에서 모든 칩이 선택된 것으로
/// 그려진다 — 모델이 말하는 "전체 보이는 상태"와 화면이 어긋나지 않게 한다.
/// 그 전제에서 칩 탭의 뜻이 정해지므로 토글 규칙은
/// [CalendarViewModel.toggleBoard]의 dartdoc에 있다.
class BoardFilterBar extends StatelessWidget {
  const BoardFilterBar({
    super.key,
    required this.boardOptions,
    required this.selection,
    required this.visibleCount,
    required this.colorOf,
    required this.onToggle,
  });

  /// 칩으로 그릴 보드. `CalendarViewModel.boardOptions`를 그대로 받는다.
  final List<({String id, String name})> boardOptions;

  /// 지금 걸린 필터. 빈 집합은 "전체"다.
  final BoardFilter selection;

  /// 지금 창에 걸치는 서로 다른 태스크 수. 이 바가 직접 세지 않는 이유는
  /// 창(뷰 모드 + 기준 날짜)을 모르기 때문이다.
  final int visibleCount;

  /// 칩 앞 색 점. 보드 색의 단일 진실은
  /// `ui/core/themes/board_color.dart`이고, 이 바는 그 결과만 받는다.
  final Color Function(String boardId) colorOf;

  /// 칩을 눌렀을 때 불린다. 인자는 누른 보드의 id뿐이다 — "켜기"인지
  /// "끄기"인지는 모델이 판단한다.
  final ValueChanged<String> onToggle;

  static const double height = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final option in boardOptions) ...[
              FilterChip(
                avatar: CircleAvatar(backgroundColor: colorOf(option.id)),
                label: Text(option.name),
                selected: selection.boardIds.isEmpty ||
                    selection.boardIds.contains(option.id),
                onSelected: (_) => onToggle(option.id),
              ),
              const SizedBox(width: 8),
            ],
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context).tasksInView(visibleCount),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
