import 'package:flutter/material.dart';

import '../view_models/kanban_viewmodel.dart';
import 'date_range_filter_bar.dart';

/// 필터 바에 "몇 개 보이는지"를 공급한다. 바 자체가 ViewModel을 듣지 않는
/// 이유는 그 위젯의 오버플로 리그레션 테스트가 ViewModel 없이 폭만 바꿔
/// 돌려야 하기 때문이다. 여기서 끊으면 개수 변화가 AppBar만 리빌드한다.
class FilterBarSlot extends StatelessWidget implements PreferredSizeWidget {
  const FilterBarSlot({super.key, required this.viewModel});

  final KanbanViewModel viewModel;

  @override
  Size get preferredSize => const Size.fromHeight(DateRangeFilterBar.height);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => DateRangeFilterBar(
          filter: viewModel.dateFilter,
          visibleCount: viewModel.visibleTasks.length,
          onChanged: viewModel.setDateRange,
        ),
      );
}
