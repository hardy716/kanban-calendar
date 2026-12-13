import 'package:flutter/material.dart';

import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/models/calendar/calendar_view_mode.dart';
import '../../../domain/models/task/task.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/result.dart';
import '../../core/ui/error_indicator.dart';
import '../../task/widgets/task_dialog.dart';
import '../view_models/calendar_viewmodel.dart';
import 'day_agenda.dart';
import 'month_grid.dart';
import 'week_strip.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 본문. 로딩/오류/데이터 분기를 스스로 끝내고 세 모드(월/주/일) 중
/// 하나를 그린다 — 호출부(화면)가 상태를 다시 풀어낼 필요가 없게 한다.
///
/// 로딩·오류 상태를 들고 있지 않다 — [CalendarViewModel.load]가 들고 있다.
/// 옛 버전은 `calendarRowsProvider`의 `AsyncValue`를 `when`으로 갈랐는데,
/// 그 자리가 지금은 `load.running`/`load.error`다.
///
/// 막대·타일 탭이 여는 편집 다이얼로그를 여기서 소유한다. 아래 위젯들
/// ([MonthGrid]·[WeekStrip]·[DayAgenda])은 ViewModel을 모르는 순수한
/// 렌더러이고, 이 위젯이 그 경계에서 ViewModel을 콜백으로 바꿔 준다 —
/// 칸반의 `KanbanBoardView`가 `KanbanColumn`에 콜백을 꿰는 것과 같은 모양이다.
class CalendarView extends StatelessWidget {
  const CalendarView({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  Future<void> _editTask(BuildContext context, Task task) async {
    // 메신저를 await 전에 잡는다 — 다이얼로그가 닫히면서 이 context가 죽을
    // 수 있다. ScaffoldMessengerState는 State라 살아남는다.
    final messenger = ScaffoldMessenger.of(context);
    // 문구도 함께 미리 뽑는다 — 같은 이유다.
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

    // 결과를 반드시 읽는다. Command는 던지지 않으므로 try가 아니라 result를
    // 보는 것이 실패를 아는 방법이다.
    await viewModel.updateTask.execute(updated);

    if (viewModel.updateTask.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // 모델과 명령을 함께 듣는다 — 줄·모드·필터는 모델이 알리고,
      // 로딩·오류는 load가 알린다.
      listenable: Listenable.merge([viewModel, viewModel.load]),
      builder: (context, _) {
        if (viewModel.load.running) {
          return const Center(child: CircularProgressIndicator());
        }

        if (viewModel.load.error) {
          return ErrorIndicator(
            title: AppLocalizations.of(context).errorLoadingCalendar,
            label: AppLocalizations.of(context).retry,
            onPressed: viewModel.load.execute,
          );
        }

        final rows = viewModel.rows;

        // 카드만 상호작용한다(스펙 §5.3) — 히스토리·고스트를 탭해도 아무 일도
        // 일어나지 않는다. [CalendarEntry.isInteractive]가 이미 위젯 안에서
        // (TaskBar·DayAgenda) 콜백 자체를 막아 주지만, 여기서도 CardEntry가
        // 아니면 다이얼로그를 열지 않는다 — 두 레이어가 같은 결정을
        // 두 번 확인하는 편이 "막아주는 쪽이 하나뿐이라 빠뜨리면 바로
        // 새는" 상태보다 안전하다.
        void onTaskTap(CalendarEntry entry) {
          if (entry case CardEntry(:final task)) _editTask(context, task);
        }

        return switch (viewModel.mode) {
          CalendarViewMode.month => MonthGrid(
              rows: rows,
              today: viewModel.today,
              anchorMonth: viewModel.anchor,
              colorOf: viewModel.boardColorOf,
              onTaskTap: onTaskTap,
              onMoreTap: viewModel.openDay,
            ),
          CalendarViewMode.week => Column(
              children: [
                Expanded(
                  child: WeekStrip(
                    row: rows.single,
                    today: viewModel.today,
                    showWeekdayHeader: true,
                    colorOf: viewModel.boardColorOf,
                    onTaskTap: onTaskTap,
                  ),
                ),
              ],
            ),
          CalendarViewMode.day => DayAgenda(
              row: rows.single,
              boardNameOf: viewModel.boardNameOf,
              colorOf: viewModel.boardColorOf,
              onTaskTap: onTaskTap,
            ),
        };
      },
    );
  }
}
