import 'package:flutter/material.dart';

import '../../../domain/models/calendar/calendar_view_mode.dart';
import '../view_models/calendar_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 뷰 모드(day/week/month) 전환 버튼.
///
/// 이전엔 `SegmentedButton<CalendarViewMode>`(192px)였다 — 아이콘 전용으로
/// 바꿔도 세 세그먼트가 360px/375px에서 AppBar를 넘쳤다(상세는
/// `calendar_screen.dart`의 이전 커밋 기록). `PopupMenuButton`(48px)으로
/// 바꿔 AppBar에 돌아갈 버튼(뒤로가기)이 들어올 자리를 만든다.
///
/// 트레이드오프: 모드 전환이 1탭에서 2탭(메뉴 열기 → 항목 선택)으로
/// 늘어난다. 의도된 선택이다(Google Calendar 모바일과 같은 패턴) — 1탭
/// 유지는 이 작업의 범위가 아니다. 버튼 자체의 아이콘이 현재 모드를
/// 반영하므로 정보 손실은 없다.
///
/// 버튼 아이콘과 체크 표시가 현재 모드를 비추므로 모드가 바뀌면 다시
/// 그려야 한다 — [CalendarNavBar]와 같은 이유로 [ListenableBuilder]를 쓴다.
class CalendarModeMenu extends StatelessWidget {
  const CalendarModeMenu({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  /// 모드 이름. `switch`라서 모드가 추가되면 컴파일이 깨진다 — Map으로
  /// 두면 `_labels[value]!`가 런타임에 터진다(실제로 `!`가 거기 있었다).
  static String _label(CalendarViewMode mode, AppLocalizations l10n) =>
      switch (mode) {
        CalendarViewMode.day => l10n.viewModeDay,
        CalendarViewMode.week => l10n.viewModeWeek,
        CalendarViewMode.month => l10n.viewModeMonth,
      };

  static const _icons = {
    CalendarViewMode.day: Icons.view_day,
    CalendarViewMode.week: Icons.view_week,
    CalendarViewMode.month: Icons.calendar_view_month,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final mode = viewModel.mode;
        final l10n = AppLocalizations.of(context);

        return PopupMenuButton<CalendarViewMode>(
          icon: Icon(_icons[mode]),
          tooltip: l10n.viewMode,
          onSelected: viewModel.setViewMode,
          itemBuilder: (context) => CalendarViewMode.values
              .map((value) => PopupMenuItem(
                    value: value,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: value == mode
                              ? const Icon(Icons.check, size: 18)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Text(_label(value, l10n)),
                      ],
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}
