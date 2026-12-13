import 'package:flutter/material.dart';

import '../../../domain/models/filter/period_scope.dart';
import 'date_labels.dart';
import '../localization/generated/app_localizations.dart';

/// 칸반·달력이 함께 쓰는 기간 스코프 바. 단위 칩 넷(일/주/월/년), 앞뒤 이동
/// + 오늘 버튼, 지금 범위를 글로 보여주는 라벨을 한 줄에 담는다.
///
/// **상태를 갖지 않는다.** 스코프의 단일 주인은 `PeriodScopeViewModel`이다
/// — 이 바가 자기 상태를 따로 들면 `date_range_filter_bar.dart`의 주석이
/// 기록한 바로 그 버그가 난다: 필터(여기서는 스코프)의 주인이 둘이 되어
/// 바와 본문이 서로 다른 범위를 보게 된다. 그래서 이 위젯은 값([scope])을
/// 받아 그리기만 하고, 고른 값은 콜백으로만 되돌린다.
///
/// 가로 스크롤 안에 모든 것을 둔다 — `DateRangeFilterBar`가 360px 폭에서
/// 오버플로를 막은 것과 같은 방법이다. 단위 칩 넷 + 이동 버튼 셋 + 범위
/// 라벨을 한 줄에 다 펴면 좁은 화면에서 넘칠 수밖에 없다.
///
/// [PreferredSizeWidget]을 구현해 `AppBar.bottom`에 바로 들어갈 수 있다 —
/// `DateRangeFilterBar`와 같은 모양이라 기존 `filter_bar_slot.dart`가 그대로
/// 받는다.
class PeriodScopeBar extends StatelessWidget implements PreferredSizeWidget {
  const PeriodScopeBar({
    super.key,
    required this.scope,
    required this.onUnitChanged,
    required this.onShift,
    required this.onToday,
  });

  /// 지금 보여줄 스코프. 그리기만 할 뿐 이 위젯이 들고 있지 않는다.
  final PeriodScope scope;

  /// 단위 칩을 고르면 불린다.
  final ValueChanged<PeriodUnit> onUnitChanged;

  /// 앞뒤 이동 버튼을 누르면 불린다. -1은 이전, 1은 다음이다.
  final ValueChanged<int> onShift;

  /// "오늘" 버튼을 누르면 불린다.
  final VoidCallback onToday;

  static const double height = 48;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  static String _unitLabel(PeriodUnit unit, AppLocalizations l10n) =>
      switch (unit) {
        PeriodUnit.day => l10n.periodDay,
        PeriodUnit.week => l10n.periodWeek,
        PeriodUnit.month => l10n.periodMonth,
        PeriodUnit.year => l10n.periodYear,
      };

  /// 지금 범위를 글로 보여준다. 단위 칩만으로는 "지금 어느 달인지"를 알 수
  /// 없다 — 그래서 `utils/dates.dart`(번역 없는 숫자 전용 포맷)가 아니라
  /// `date_labels.dart`(로케일 인식 월 이름)를 쓴다.
  static String _rangeLabel(PeriodScope scope, String locale) {
    final anchor = scope.anchor;
    return switch (scope.unit) {
      PeriodUnit.day => fullDateLabel(anchor, locale),
      PeriodUnit.week => () {
          final range = scope.toRange();
          return '${numericDateLabel(range.from!, locale)} – '
              '${numericDateLabel(range.to!, locale)}';
        }(),
      PeriodUnit.month => monthYearLabel(anchor, locale),
      // 연도는 번역할 이름이 없는 숫자다 — 로케일마다 "2026"의 자릿수
      // 표기가 달라지지 않으므로 date_labels.dart를 거칠 이유가 없다.
      PeriodUnit.year => '${anchor.year}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final unit in PeriodUnit.values) ...[
              ChoiceChip(
                label: Text(_unitLabel(unit, l10n)),
                selected: scope.unit == unit,
                onSelected: (_) => onUnitChanged(unit),
              ),
              const SizedBox(width: 8),
            ],
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: l10n.periodPrevious,
              onPressed: () => onShift(-1),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: l10n.periodNext,
              onPressed: () => onShift(1),
            ),
            IconButton(
              icon: const Icon(Icons.today),
              tooltip: l10n.periodToday,
              onPressed: onToday,
            ),
            const SizedBox(width: 8),
            Text(
              _rangeLabel(scope, locale),
              // 테스트가 "지금 어느 범위를 보여주는지"를 겨냥할 자리다 —
              // 글자 내용이 매번 바뀌므로(월마다 다른 라벨) 문자열로는
              // 안정적으로 못 찾는다. 단위 칩들도 똑같이 Text를 쓰므로
              // 타입만으로도 못 찾는다.
              key: const Key('periodScopeRangeLabel'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }
}
