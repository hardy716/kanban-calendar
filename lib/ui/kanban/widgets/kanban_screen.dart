import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../settings/view_models/theme_viewmodel.dart';
import '../../settings/view_models/locale_viewmodel.dart';
import '../../settings/widgets/app_settings_menu.dart';
import '../view_models/kanban_viewmodel.dart';
import 'filter_bar_slot.dart';
import 'kanban_board_view.dart';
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
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.goNamed(Routes.boardListName),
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
          bottom: FilterBarSlot(viewModel: widget.viewModel),
        ),
        body: KanbanBoardView(viewModel: widget.viewModel),
        floatingActionButton: TaskAddButton(viewModel: widget.viewModel),
      );
}
