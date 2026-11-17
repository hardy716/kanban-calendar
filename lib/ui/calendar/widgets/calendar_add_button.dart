import 'package:flutter/material.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/result.dart';
import '../../task/widgets/task_dialog.dart';
import '../view_models/calendar_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 화면의 태스크 추가 FAB.
///
/// 보드가 하나도 없으면 버튼을 비활성화한다 — 태스크를 어느 보드에 넣을지
/// 고를 수가 없다. 빈 칸을 탭해서 그 날짜로 추가하는 동작은 없다.
///
/// 새 태스크의 날짜는 지금 보고 있는 기준 날짜로 채운다. 달을 옮겨 놓고
/// 추가하면 그 달의 날짜가 들어가야 한다 — 옛 버전은 `calendarAnchorProvider`
/// 를 읽었고, 그 값을 ViewModel에서 되비춰 주지 않으면 늘 오늘에 머물렀다.
///
/// [ListenableBuilder]로 ViewModel을 듣는 이유는 둘 다 load 뒤에 바뀌기
/// 때문이다: 보드 목록은 처음엔 비어 있고(그러면 버튼이 영영 비활성),
/// 기준 날짜는 날짜 이동 버튼이 바꾼다.
class CalendarAddButton extends StatelessWidget {
  const CalendarAddButton({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  Future<void> _addTask(BuildContext context) async {
    final boardOptions = viewModel.boardOptions;
    final anchor = viewModel.anchor;
    // 메신저를 await 전에 잡는다 — 다이얼로그가 닫히면서 이 context가 죽을
    // 수 있다. ScaffoldMessengerState는 State라 살아남는다.
    final messenger = ScaffoldMessenger.of(context);
    // 문구도 함께 미리 뽑는다 — 같은 이유다.
    final l10n = AppLocalizations.of(context);

    final newTask = await showDialog<Task>(
      context: context,
      builder: (context) => TaskDialog(
        initialStatus: TaskStatus.backlog,
        boardId: boardOptions.first.id,
        boardOptions: boardOptions,
        initialStartDate: anchor,
        initialDueDate: anchor,
      ),
    );
    if (newTask == null) return;

    // 결과를 반드시 읽는다. Command는 던지지 않으므로 try가 아니라 result를
    // 보는 것이 실패를 아는 방법이다.
    await viewModel.addTask.execute(newTask);

    if (viewModel.addTask.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => FloatingActionButton.extended(
        onPressed:
            viewModel.boardOptions.isEmpty ? null : () => _addTask(context),
        icon: const Icon(Icons.add),
        label: Text(AppLocalizations.of(context).addTask),
      ),
    );
  }
}
