import 'package:flutter/material.dart';

import '../../../domain/models/task/task.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/result.dart';
import '../../task/widgets/task_dialog.dart';
import '../view_models/calendar_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 날짜가 하나도 없어 그리드/주/일 어디에도 그릴 수 없는 태스크를 모아
/// 보여주는 버튼. 0개면 그리지 않는다 — 평소 화면에서 빈 칩을 늘 보여줄
/// 필요는 없다.
///
/// 0개일 때 [SizedBox.shrink]를 돌려주는 것은 **레이아웃 계약**이다. 이
/// 버튼은 `CalendarScreen`의 Column 맨 위에 있어서, 비어 있을 때 세로를
/// 1px이라도 쓰면 `CalendarView`의 높이가 그만큼 줄고 월간 뷰 `+N more`의
/// 기기 임계치가 올라간다(787 → 851은 이 버튼이 보일 때의 값이다).
class UnscheduledButton extends StatelessWidget {
  const UnscheduledButton({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final count = viewModel.unscheduledCount;

        if (count == 0) return const SizedBox.shrink();

        return Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: () => _showUnscheduledSheet(context),
              icon: const Icon(Icons.inbox_outlined, size: 18),
              label: Text(AppLocalizations.of(context).unscheduledCount(count)),
            ),
          ),
        );
      },
    );
  }

  void _showUnscheduledSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => _UnscheduledSheet(viewModel: viewModel),
    );
  }
}

/// 미배치 태스크 목록. 시트는 화면보다 위의 라우트에 서므로 ViewModel을
/// 그대로 들고 간다 — 화면이 살아 있는 동안만 열려 있다.
class _UnscheduledSheet extends StatelessWidget {
  const _UnscheduledSheet({required this.viewModel});

  final CalendarViewModel viewModel;

  /// `CalendarView._editTask`와 거의 같은 로직이다 — 호출부가 둘뿐이라
  /// 공유 추상화를 뽑기보다 그대로 중복해 각 파일이 스스로 완결되게 둔다.
  Future<void> _editTask(BuildContext context, Task task) async {
    // 메신저를 await 전에 잡는다 — 다이얼로그가 닫히면서 이 context가 죽을
    // 수 있다. ScaffoldMessengerState는 State라 살아남는다.
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);

    final updated = await showDialog<Task>(
      context: context,
      builder: (context) => TaskDialog(
        task: task,
        initialStatus: task.status,
        boardId: task.boardId,
        boardOptions: viewModel.boardOptions,
      ),
    );
    if (updated == null) return;

    await viewModel.updateTask.execute(updated);

    if (viewModel.updateTask.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: viewModel,
        // 저장하면 그 태스크에 날짜가 생겨 목록에서 빠진다 — 시트가 열린
        // 채로 그 변화를 반영해야 방금 고친 항목이 그대로 남아 있지 않다.
        builder: (context, _) => ListView(
          shrinkWrap: true,
          children: [
            for (final task in viewModel.unscheduledTasks)
              ListTile(
                title: Text(task.title),
                subtitle: Text(viewModel.boardNameOf(task.boardId)),
                onTap: () => _editTask(context, task),
              ),
          ],
        ),
      ),
    );
  }
}
