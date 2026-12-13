import 'package:flutter/material.dart';

import '../../task/widgets/milestone_dialog.dart';
import '../view_models/kanban_viewmodel.dart';

/// `D+N` 기념일 마일스톤을 만드는 진입점. [TaskAddButton] 바로 곁에 둔다 —
/// 반복(Task 15)과 달리 이것은 "그 자리에서 평범한 태스크 N개를 만들고
/// 끝나는" 생성기라 다이얼로그를 여는 버튼 하나면 충분하다.
///
/// `MilestoneDialog`는 `ui/task/`에 있다. `dependency_rule_test.dart`의
/// 화면 격리 규칙에서 `task`는 공유 단위(`_sharedUiUnits`)라 `ui/kanban`이
/// 끌어와도 위반이 아니다 — `TaskAddButton`이 이미 같은 단위의
/// `TaskDialog`를 끌어오고 있는 것과 같은 자리다.
class MilestoneAddButton extends StatelessWidget {
  final KanbanViewModel viewModel;

  const MilestoneAddButton({super.key, required this.viewModel});

  Future<void> _open(BuildContext context) async {
    final result = await showDialog<MilestoneDialogResult>(
      context: context,
      builder: (context) => const MilestoneDialog(),
    );
    if (result == null) return;

    // 결과는 버린다 — MilestoneTasksUseCase가 만든 태스크들은
    // TaskRepository의 스트림을 타고 알아서 목록에 올라온다. 개별 생성
    // 실패도 UseCase 안에서 로그로만 남고 던지지 않으므로(계획서 주석
    // 참고) 여기서 더 볼 결과가 없다.
    await viewModel.createMilestones.execute(MilestoneArgs(
      title: result.title,
      anchor: result.anchor,
      offsets: result.offsets,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'milestoneAddButton',
      onPressed: () => _open(context),
      child: const Icon(Icons.event_repeat),
    );
  }
}
