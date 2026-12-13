import 'package:flutter/material.dart';

import '../view_models/calendar_viewmodel.dart';
import '../../core/ui/period_scope_bar.dart';
import 'board_filter_bar.dart';

/// AppBar 아래 한 줄. 왼쪽 절반을 기간 스코프 바에, 오른쪽 절반을 보드 필터
/// 칩 바에 준다.
///
/// 한때 왼쪽은 `CalendarNavBar`(이전/다음/오늘 아이콘 세 개, 48px x 3)였고
/// 그 위 AppBar actions에는 `CalendarModeMenu`(모드 팝업, 48px)가 따로
/// 있었다 — 전역 [PeriodScopeBar]가 단위 선택·이동·"지금 범위" 라벨을 한
/// 위젯으로 합치며 그 둘이 사라졌다.
///
/// **이 줄의 높이를 늘리지 않는다.** 줄을 추가하면 `CalendarView`의 높이가
/// 그만큼 줄어들어 월간 뷰 `+N more`의 기기 임계치가 같이 올라간다(README
/// "캘린더 뷰" 참고 — 지금 공식은 `screenHeight - topInset - 104`,
/// 104 = AppBar(56) + 이 줄(48)). hardys가 `+N more`를 그대로 두기로 정한
/// 전제가 본문 높이 불변이다 — 그래서 [PeriodScopeBar]를 별도의 줄로
/// 올리지 않고 이 줄 안에서 [BoardFilterBar]와 폭을 나눠 쓴다. 둘 다 내부
/// 가로 스크롤로 오버플로를 막으므로(`DateRangeFilterBar`와 같은 방법)
/// 어느 쪽에 얼마를 주든 넘치지 않는다 — 폭이 좁아질수록 보이는 칩 수가
/// 줄 뿐이다.
///
/// [BoardFilterBar]에 값을 여기서 넣어 주는 자리다 — 바 자체가 ViewModel을
/// 듣지 않는 이유는 그 위젯의 오버플로 리그레션 테스트가 폭만 바꿔 가며
/// 돌아야 하기 때문이다. 여기서 끊으면 개수·필터 변화가 AppBar만
/// 리빌드한다(`lib/ui/kanban/widgets/filter_bar_slot.dart`와 같은 이유).
class CalendarBottomBar extends StatelessWidget implements PreferredSizeWidget {
  const CalendarBottomBar({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  @override
  Size get preferredSize => const Size.fromHeight(BoardFilterBar.height);

  void _onShift(int direction) =>
      direction < 0 ? viewModel.previous() : viewModel.next();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: BoardFilterBar.height,
      child: Row(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: viewModel,
              builder: (context, _) => PeriodScopeBar(
                scope: viewModel.scope,
                onUnitChanged: viewModel.setViewMode,
                onShift: _onShift,
                onToday: viewModel.goToToday,
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: viewModel,
              builder: (context, _) => BoardFilterBar(
                boardOptions: viewModel.boardOptions,
                selection: viewModel.boardFilter,
                visibleCount: viewModel.visibleTaskCount,
                colorOf: viewModel.boardColorOf,
                onToggle: viewModel.toggleBoard,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
