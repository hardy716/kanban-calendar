import 'package:flutter/material.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/result.dart';
import '../view_models/kanban_viewmodel.dart';
import '../../task/widgets/task_dialog.dart';
import '../../core/localization/generated/app_localizations.dart';

class TaskAddButton extends StatelessWidget {
  final KanbanViewModel viewModel;
  final TaskStatus initialStatus;

  const TaskAddButton({
    super.key,
    required this.viewModel,
    this.initialStatus = TaskStatus.backlog,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () async {
        // 메신저를 await 전에 잡는다 — 다이얼로그가 닫히면서 이 context가
        // 죽을 수 있다. ScaffoldMessengerState는 State라 살아남는다.
        final messenger = ScaffoldMessenger.of(context);
        final l10n = AppLocalizations.of(context);

        final newTask = await showDialog<Task>(
          context: context,
          builder: (context) => TaskDialog(
            initialStatus: initialStatus,
            boardId: viewModel.boardId,
          ),
        );
        if (newTask == null) return;

        // 결과를 반드시 읽는다. 예전에는 버려서 추가 실패가 조용히
        // 사라졌다 — 사용자는 태스크가 생긴 줄 안다. Command는 던지지
        // 않으므로 try가 아니라 result를 보는 것이 그 방법이다.
        await viewModel.addTask.execute(newTask);

        if (viewModel.addTask.result case Error(:final error)) {
          showAppErrorOn(messenger, error, l10n);
        }
      },
      icon: const Icon(Icons.add),
      label: Text(AppLocalizations.of(context).addTask),
    );
  }
}
