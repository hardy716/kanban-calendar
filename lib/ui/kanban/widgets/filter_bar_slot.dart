import 'package:flutter/material.dart';

import '../../core/ui/period_scope_bar.dart';
import '../view_models/kanban_viewmodel.dart';

/// 기간 스코프 바에 지금 스코프와 이동 콜백을 공급한다. 바 자체가
/// ViewModel을 듣지 않는 이유는 그 위젯의 오버플로 리그레션 테스트가
/// ViewModel 없이 폭만 바꿔 돌려야 하기 때문이다. 여기서 끊으면 스코프
/// 변화가 AppBar만 리빌드한다.
///
/// 한때 이 자리는 `DateRangeFilterBar`(임의 범위 피커)를 감쌌다 — 전역
/// [PeriodScopeBar]로 바뀌며 칸반이 더 이상 범위를 직접 고르지 않는다.
/// `PeriodScopeViewModel`의 단일 주인 원칙은 [KanbanViewModel]도 지킨다:
/// 이 위젯은 그 ViewModel이 위임하는 [KanbanViewModel.scope]만 본다.
class FilterBarSlot extends StatelessWidget implements PreferredSizeWidget {
  const FilterBarSlot({super.key, required this.viewModel});

  final KanbanViewModel viewModel;

  @override
  Size get preferredSize => const Size.fromHeight(PeriodScopeBar.height);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => PeriodScopeBar(
          scope: viewModel.scope,
          onUnitChanged: viewModel.setUnit,
          onShift: viewModel.shift,
          onToday: viewModel.goToToday,
        ),
      );
}
