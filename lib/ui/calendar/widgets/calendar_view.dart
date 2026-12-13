import 'package:flutter/material.dart';

import '../../../domain/models/calendar/calendar_entry.dart';
import '../../../domain/models/filter/period_scope.dart';
import '../../../domain/models/task/task.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/result.dart';
import '../../core/ui/error_indicator.dart';
import '../../task/widgets/task_dialog.dart';
import '../view_models/calendar_viewmodel.dart';
import 'day_agenda.dart';
import 'month_grid.dart';
import 'week_strip.dart';
import 'year_grid.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 본문. 로딩/오류/데이터 분기를 스스로 끝내고 네 모드(월/주/일/년) 중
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
///
/// 고스트를 탭하면(`onOpenSeries`) **같은 다이얼로그**가 열리지만 경로는
/// 다르다 — `onTaskTap`(편집 제스처)은 `CardEntry`만 받아들이고,
/// `onOpenSeries`는 `seriesId`(= 시리즈의 실제 태스크 id)만 받아
/// [viewModel.tasks]에서 그 태스크를 찾는다. 못 찾으면 아무 일도 하지
/// 않는다 — 고스트가 가리키는 태스크가 그 사이에 지워졌거나 아직
/// 스트림이 따라잡지 못한 경우다.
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

        // 카드만 편집 제스처에 반응한다(스펙 §5.3) — 히스토리를 탭해도
        // 아무 일도 일어나지 않는다. [CalendarEntry.isInteractive]가 이미
        // 위젯 안에서(TaskBar·DayAgenda) 콜백 자체를 막아 주지만, 여기서도
        // CardEntry가 아니면 다이얼로그를 열지 않는다 — 두 레이어가 같은
        // 결정을 두 번 확인하는 편이 "막아주는 쪽이 하나뿐이라 빠뜨리면
        // 바로 새는" 상태보다 안전하다.
        void onTaskTap(CalendarEntry entry) {
          if (entry case CardEntry(:final task)) _editTask(context, task);
        }

        // 고스트 전용 경로. `isInteractive`를 거치지 않는다 — 그것을
        // 느슨하게 풀면 드래그 같은 편집 제스처까지 함께 열리므로, 대신
        // `seriesId`로 원본 태스크를 찾아 **같은** 편집 다이얼로그를 연다.
        // 못 찾으면 아무 일도 하지 않는다(요청 §B) — 예외를 던지면 탭 한
        // 번으로 화면 전체가 날아간다.
        void onOpenSeries(String seriesId) {
          final matches = viewModel.tasks.where((t) => t.id == seriesId);
          if (matches.isEmpty) return;
          _editTask(context, matches.first);
        }

        return switch (viewModel.mode) {
          PeriodUnit.month => MonthGrid(
              rows: rows,
              today: viewModel.today,
              anchorMonth: viewModel.anchor,
              colorOf: viewModel.boardColorOf,
              onTaskTap: onTaskTap,
              onOpenSeries: onOpenSeries,
              onMoreTap: viewModel.openDay,
            ),
          PeriodUnit.week => Column(
              children: [
                Expanded(
                  child: WeekStrip(
                    row: rows.single,
                    today: viewModel.today,
                    showWeekdayHeader: true,
                    colorOf: viewModel.boardColorOf,
                    onTaskTap: onTaskTap,
                    onOpenSeries: onOpenSeries,
                  ),
                ),
              ],
            ),
          PeriodUnit.day => DayAgenda(
              row: rows.single,
              boardNameOf: viewModel.boardNameOf,
              colorOf: viewModel.boardColorOf,
              onTaskTap: onTaskTap,
              onOpenSeries: onOpenSeries,
            ),
          // 년은 줄 기반이 아니다 — `rows`가 항상 빈 목록이다
          // (CalendarRowsUseCase.windows 참고). YearGrid가 대신
          // `viewModel.yearDensity`(카드+히스토리+고스트를 합친 "이 날
          // 뭔가 있나" 불리언 집합)로 미니 월 12개에 점을 찍는다.
          PeriodUnit.year => YearGrid(
              year: viewModel.anchor.year,
              density: viewModel.yearDensity,
              today: viewModel.today,
              onMonthTap: viewModel.focusMonth,
              onDayTap: viewModel.openDay,
            ),
        };
      },
    );
  }
}
