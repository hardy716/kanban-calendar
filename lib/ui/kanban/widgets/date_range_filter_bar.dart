import 'package:flutter/material.dart';

import '../../../domain/models/filter/date_range_filter.dart';
import '../../core/ui/date_accent.dart';
import '../../core/ui/date_labels.dart';
import '../../core/ui/dates.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 보드 화면 상단의 날짜 범위 필터 바.
///
/// 가로 스크롤 안에 들어 있어 360px 폭에서도 오버플로가 나지 않는다.
///
/// 상태를 갖지 않는다 — 필터는 [KanbanViewModel]이 들고 있고, 이 바는
/// 받은 값을 그리고 고른 값을 [onChanged]로 되돌려 준다. 예전에는 이 바가
/// 직접 provider를 읽고 썼는데, 그러면 필터의 주인이 둘(ViewModel과
/// provider)이 되어 본문과 바가 서로 다른 범위를 보게 된다.
class DateRangeFilterBar extends StatelessWidget
    implements PreferredSizeWidget {
  final DateRangeFilter filter;
  final int visibleCount;

  /// 범위를 고르거나 지웠을 때 불린다. 지우기는 빈 [DateRangeFilter]다.
  final ValueChanged<DateRangeFilter> onChanged;

  const DateRangeFilterBar({
    super.key,
    required this.filter,
    required this.visibleCount,
    required this.onChanged,
  });

  static const double height = 48;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  Future<void> _pickRange(BuildContext context) async {
    final window = PickerDateWindow.aroundToday();
    final from = filter.from;
    final to = filter.to;

    // 클램프 자체는 PickerDateWindow가 보장한다. 이 호출부에서 특이한 점은
    // 이 창이 해마다 1월 1일에 1년씩 앞으로 밀린다는 것 — 작년 말에 고른
    // 범위라도 화면이 새해를 넘겨 살아있으면 firstDate보다 앞선 값이 돼
    // 버린다.
    //
    // 좁은 화면에서는 전체화면, 넓은 화면에서는 다이얼로그로 Flutter가
    // 알아서 적응한다. initialEntryMode를 강제하지 않는다.
    final picked = await showDateRangePicker(
      context: context,
      firstDate: window.first,
      lastDate: window.last,
      initialDateRange: from != null && to != null
          ? DateTimeRange(start: window.clamp(from), end: window.clamp(to))
          : null,
      builder: (context, child) => wrapWithDateAccentTheme(context, child!),
    );

    if (picked == null) return;

    onChanged(
      DateRangeFilter(
        from: DateUtils.dateOnly(picked.start),
        to: DateUtils.dateOnly(picked.end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final from = filter.from;
    final to = filter.to;

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            if (!filter.isActive)
              OutlinedButton.icon(
                onPressed: () => _pickRange(context),
                style: dateAccentButtonStyle(theme.colorScheme),
                icon: const Icon(Icons.date_range, size: 18),
                label: Text(AppLocalizations.of(context).dateRange),
              )
            else ...[
              InputChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(
                    dateRangeLabel(from, to, AppLocalizations.of(context))),
                onPressed: () => _pickRange(context),
                onDeleted: () => onChanged(const DateRangeFilter()),
                // Flutter는 삭제 아이콘의 시맨틱스(스크린 리더용) 크기만
                // 48px로 보장하고, 실제 히트 테스트 영역은 넓혀주지 않는다.
                // 칩의 히트 리다이렉션이 세로축은 48px까지 보정해 주므로
                // 모자란 것은 너비뿐이다 — 너비만 넓힌다.
                //
                // minHeight를 함께 주면 안 된다. _RenderChip이
                // `sizes.content >= boxSize.height`를 단정하는데(chip.dart),
                // content 높이는 라벨에서 나오는 ~32px이라 48px 아이콘 상자가
                // 그 단정을 깨뜨린다. 범위를 고른 직후 디버그 빌드가 죽는다.
                deleteIconBoxConstraints: const BoxConstraints(minWidth: 48),
              ),
              const SizedBox(width: 12),
              Text(
                AppLocalizations.of(context).taskCount(visibleCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
