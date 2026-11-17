import 'package:flutter/material.dart';

import '../../../domain/models/calendar/calendar_view_mode.dart';
import '../view_models/calendar_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력의 기준 날짜를 옮기는 세 버튼(이전/다음/오늘).
///
/// 이 버튼들이 없는 동안 달력은 **오늘이 포함된 달만** 볼 수 있었다 —
/// `next`/`previous`/`today`가 전부 구현돼 있는데 호출부가 하나도 없었다.
/// 게이트는 "이게 맞나"만 묻고 "이걸로 충분한가"는 묻지 않기 때문에 12개
/// 태스크가 전부 초록인 채로 빠져 있었다.
///
/// 툴팁이 한 번 누르면 얼마나 움직이는지 말해 준다(Previous month vs
/// Previous week). 그래서 모드가 바뀌면 다시 그려야 하고, [ListenableBuilder]로
/// [CalendarViewModel]을 듣는다 — 옛 버전이 `select`로 mode만 watch했던
/// 이유의 절반이다. 나머지 절반(autoDispose가 상태를 버리지 않게 provider를
/// 살려 두기)은 사라졌다: 상태를 ViewModel이 들고 있으므로 아무도 watch하지
/// 않아도 증발하지 않는다.
class CalendarNavBar extends StatelessWidget {
  const CalendarNavBar({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);

        // 단위를 자리표시자로 끼워 넣지 않고 모드별 문구를 통째로 고른다 —
        // `previousDay`의 ARB 설명 참고('이전 일'이 아니라 '이전 날'이다).
        final (previous, next) = switch (viewModel.mode) {
          CalendarViewMode.day => (l10n.previousDay, l10n.nextDay),
          CalendarViewMode.week => (l10n.previousWeek, l10n.nextWeek),
          CalendarViewMode.month => (l10n.previousMonth, l10n.nextMonth),
        };

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: previous,
              onPressed: viewModel.previous,
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: next,
              onPressed: viewModel.next,
            ),
            IconButton(
              icon: const Icon(Icons.today),
              tooltip: l10n.today,
              onPressed: viewModel.goToToday,
            ),
          ],
        );
      },
    );
  }
}
