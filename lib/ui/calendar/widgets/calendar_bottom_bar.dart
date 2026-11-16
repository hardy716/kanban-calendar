import 'package:flutter/material.dart';

import '../view_models/calendar_viewmodel.dart';
import 'board_filter_bar.dart';
import 'calendar_nav_bar.dart';

/// AppBar 아래 한 줄. 왼쪽에 날짜 이동 버튼을 고정하고 남은 폭을 보드 필터
/// 칩 바에 준다.
///
/// 날짜 이동을 **새 줄로 만들지 않고 이 줄에 끼우는** 이유: 줄을 추가하면
/// `CalendarView`의 높이가 그만큼 줄어들어 월간 뷰 `+N more`의 기기 임계치가
/// 같이 올라간다(README "캘린더 뷰" 참고 — 지금 공식은
/// `screenHeight - topInset - 104`). hardys가 `+N more`를 그대로 두기로
/// 정한 전제가 본문 높이 불변이므로 세로를 1px도 쓰지 않는다.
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

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: BoardFilterBar.height,
      child: Row(
        children: [
          // 날짜 이동 버튼은 자기가 ViewModel을 듣는다(툴팁이 모드에 따라
          // 바뀐다). 그래서 이 ListenableBuilder 밖에 둔다 — 두 번 듣게 할
          // 이유가 없다.
          CalendarNavBar(viewModel: viewModel),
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
