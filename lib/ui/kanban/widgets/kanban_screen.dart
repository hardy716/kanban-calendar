import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../settings/view_models/theme_viewmodel.dart';
import '../../settings/view_models/locale_viewmodel.dart';
import '../../settings/widgets/app_settings_menu.dart';
import '../view_models/kanban_viewmodel.dart';
import 'filter_bar_slot.dart';
import 'kanban_board_view.dart';
import 'milestone_add_button.dart';
import 'task_add_button.dart';

/// 칸반 보드 라우트의 화면. Scaffold 조립만 한다.
///
/// StatefulWidget인 이유는 [KanbanViewModel]의 생명주기 때문이다. 라우터가
/// 라우트를 그릴 때마다 ViewModel을 새로 만들어 넘기므로, 그것을 끊어줄
/// 자리는 이 화면뿐이다 — ViewModel이 Firestore 스트림을 구독하고 있어서
/// 흘려두면 떠난 보드의 리스너가 계속 돈다. Riverpod의 autoDispose가
/// 해주던 일을 여기서 손으로 한다.
class KanbanScreen extends StatefulWidget {
  const KanbanScreen({super.key, required this.viewModel});

  final KanbanViewModel viewModel;

  @override
  State<KanbanScreen> createState() => _KanbanScreenState();
}

class _KanbanScreenState extends State<KanbanScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load.execute();
  }

  @override
  void didUpdateWidget(covariant KanbanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 라우터가 refresh하면 builder가 다시 돌아 새 ViewModel이 들어온다.
    // 옛 것을 여기서 끊지 않으면 그 구독이 그대로 남고, 새 것은 load를
    // 한 번도 실행하지 않아 보드가 영영 비어 보인다.
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.dispose();
      widget.viewModel.load.execute();
    }
  }

  @override
  void dispose() {
    widget.viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          // 화살표를 남기는 이유는 제스처가 iOS에만 있기 때문이다.
          // 데스크톱·웹에는 가장자리 스와이프가 없다.
          //
          // `goNamed`가 아니라 **pop**인 이유는 화면이 보이는 모습 때문이
          // 아니다. 칸반이 보드 목록의 자식 라우트가 된 지금은 둘 다 같은
          // 결과를 낸다 — go_router가 부모 페이지를 그대로 두므로 `go`로
          // 돌아가도 목록이 다시 만들어지지 않는다(실제로 재 봤다).
          //
          // pop을 쓰는 이유는 **버튼과 제스처를 같은 전제에 묶기** 위해서다.
          // `goNamed`는 스택이 없어도 동작하므로, 누군가 중첩을 풀면 화살표는
          // 멀쩡한데 스와이프만 조용히 죽는다 — 이 결함이 숨어 있던 방식이
          // 정확히 그것이다. pop은 그때 큰 소리로 깨진다.
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
          // 제목만 다시 그린다 — 보드 이름은 load가 끝나야 채워진다.
          title: ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) => Text(widget.viewModel.boardName),
          ),
          actions: [
            AppSettingsMenu(
              themeViewModel: context.read<ThemeViewModel>(),
              localeViewModel: context.read<LocaleViewModel>(),
            ),
            const SizedBox(width: 8),
          ],
          // 칸반에는 달력의 `BoardFilterBar`에 해당하는 둘째 바가 없다 —
          // 보드 하나 안이라 보드로 거를 것이 없다. 그래서 `PeriodScopeBar`가
          // `CalendarBottomBar`처럼 줄을 반으로 나눠 쓰지 않고 이 줄 전체를
          // 쓴다. 달력이 반으로 나누는 이유(`+N more` 임계치, `calendar_bottom_bar.dart`
          // 참고)가 애초에 칸반에는 없다 — 칸반은 그리드가 아니라 칸이라
          // 본문 높이가 한 줄 늘어도 깨질 임계치가 없다.
          bottom: FilterBarSlot(viewModel: widget.viewModel),
        ),
        // 가로 방향에서 노치·Dynamic Island 아래로 내용이 들어가지 않게
        // 한다. 좌우만 켠다 — 위는 AppBar가 이미 처리하고(Scaffold가 본문을
        // AppBar 아래로 민다), 아래를 켜면 홈 인디케이터만큼 본문이 올라가
        // FAB 겹침 규칙(`board_list_fab_overlap_test`)이 함께 움직인다.
        //
        // 플랫폼으로 가르지 않는다. 웹·데스크톱·노치 없는 기기에서는
        // `MediaQuery.padding`이 0이라 이 위젯이 아무것도 하지 않는다.
        body: SafeArea(
          top: false,
          bottom: false,
          child: KanbanBoardView(viewModel: widget.viewModel),
        ),
        // 마일스톤 버튼을 TaskAddButton 바로 곁(위)에 둔다 — 계획서가
        // "TaskAddButton 근처에서 연다"고 말하는 자리다. Column으로 쌓으면
        // 둘 다 같은 화면 모서리에 붙어 있어 사용자가 "태스크 추가"
        // 옆이라는 것을 바로 알 수 있다.
        //
        // **viewer에게는 둘 다 없다**(Task 13) — `ListenableBuilder`로
        // 감싸는 이유는 이 Scaffold 자체가 ViewModel 변화에 반응하지
        // 않기 때문이다(title만 따로 듣는다, 위 AppBar 참고). 역할이
        // 같은 그룹을 보는 동안 바뀌면(Part 1) 이 FAB도 그 자리에서
        // 사라져야 하므로, 여기서도 듣는다.
        floatingActionButton: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            if (widget.viewModel.isReadOnly) return const SizedBox.shrink();

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MilestoneAddButton(viewModel: widget.viewModel),
                const SizedBox(height: 12),
                TaskAddButton(viewModel: widget.viewModel),
              ],
            );
          },
        ),
      );
}
