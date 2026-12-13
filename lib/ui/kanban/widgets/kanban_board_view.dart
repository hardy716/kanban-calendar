import 'package:flutter/material.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../core/ui/error_feedback.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/error_indicator.dart';
import '../../core/ui/read_only_banner.dart';
import '../view_models/kanban_viewmodel.dart';
import 'kanban_column.dart';
import '../../task/widgets/task_dialog.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 보드 본문. 드래그 상태, 삭제 존, 에러 보고(_run)를 소유한다.
///
/// 로딩·오류 상태는 들고 있지 않다 — [KanbanViewModel.load]가 들고 있다.
class KanbanBoardView extends StatefulWidget {
  const KanbanBoardView({super.key, required this.viewModel});

  final KanbanViewModel viewModel;

  @override
  State<KanbanBoardView> createState() => _KanbanBoardViewState();
}

class _KanbanBoardViewState extends State<KanbanBoardView> {
  bool _isDragging = false;

  // 외부 스크롤뷰(모바일 세로 Column / 데스크톱 가로 Row)의 직계 자식에
  // 붙인다. TaskCard 안에서 Scrollable.of를 부르면 칸 내부 ListView를
  // 찾아버리므로(NeverScrollableScrollPhysics라도 Scrollable이다),
  // 이 GlobalKey로 바깥 스크롤뷰를 명시적으로 겨냥한다.
  final GlobalKey _mobileContentKey = GlobalKey();
  final GlobalKey _desktopContentKey = GlobalKey();

  EdgeDraggingAutoScroller? _autoScroller;
  Offset? _lastPointer;

  /// 지금 떠 있는 Undo SnackBar. 보드를 떠날 때 치우려고 들고 있는다 —
  /// ScaffoldMessenger는 라우트보다 위에 있어서, 안 치우면 떠난 보드의
  /// 태스크를 되돌리는 버튼이 화면에 남는다.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _undoBar;

  static const double _kAutoScrollEdgeSize = 60.0;

  KanbanViewModel get _viewModel => widget.viewModel;

  void _onDragStarted() {
    setState(() {
      _isDragging = true;
    });
  }

  void _onDragEnd() {
    _lastPointer = null;
    _autoScroller?.stopAutoScroll();
    setState(() {
      _isDragging = false;
    });
  }

  @override
  void dispose() {
    _undoBar?.close();
    _autoScroller?.stopAutoScroll();
    super.dispose();
  }

  Rect _edgeRect(ScrollableState scrollable, Offset pointer) {
    final axis = axisDirectionToAxis(scrollable.axisDirection);
    return axis == Axis.vertical
        ? Rect.fromCenter(
            center: pointer, width: 1, height: _kAutoScrollEdgeSize * 2)
        : Rect.fromCenter(
            center: pointer, width: _kAutoScrollEdgeSize * 2, height: 1);
  }

  void _onScrolled() {
    final pointer = _lastPointer;
    final scrollable = _autoScroller?.scrollable;
    if (pointer == null || scrollable == null) return;
    _autoScroller?.startAutoScrollIfNecessary(_edgeRect(scrollable, pointer));
  }

  void _onDragUpdate(DragUpdateDetails details, GlobalKey contentKey) {
    final context = contentKey.currentContext;
    if (context == null) return;

    final scrollable = Scrollable.of(context);
    if (_autoScroller?.scrollable != scrollable) {
      _autoScroller?.stopAutoScroll();
      _autoScroller = EdgeDraggingAutoScroller(
        scrollable,
        onScrollViewScrolled: _onScrolled,
        velocityScalar: 50,
      );
    }

    _lastPointer = details.globalPosition;
    _autoScroller!.startAutoScrollIfNecessary(
        _edgeRect(scrollable, details.globalPosition));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // 모델과 명령을 함께 듣는다 — 목록·필터는 모델이 알리고,
      // 로딩·오류는 load가 알린다.
      listenable: Listenable.merge([_viewModel, _viewModel.load]),
      builder: (context, _) {
        if (_viewModel.load.running) {
          return const Center(child: CircularProgressIndicator());
        }

        if (_viewModel.load.error) {
          return ErrorIndicator(
            title: AppLocalizations.of(context).errorLoadingTasks,
            label: AppLocalizations.of(context).retry,
            // 옛 TaskActions.refresh()의 자리다 — provider를 invalidate할
            // 필요 없이 같은 명령을 한 번 더 실행하면 된다.
            onPressed: _viewModel.load.execute,
          );
        }

        return _buildKanbanBoard(context, _viewModel.visibleTasks);
      },
    );
  }

  Widget _buildKanbanColumn(TaskStatus status, List<Task> tasks,
      {bool isMobile = false, required GlobalKey contentKey}) {
    final statusTasks = tasks.where((task) => task.status == status).toList();

    return KanbanColumn(
      status: status,
      tasks: statusTasks,
      isMobile: isMobile,
      onTaskTap: (task) {
        _showTaskDialog(context, task: task);
      },
      onTaskDelete: _deleteWithUndo,
      onAddTask: () {
        _showTaskDialog(context, initialStatus: status);
      },
      onTaskDrop: (task, newStatus) => _run(
        _viewModel.moveTask,
        () => _viewModel.moveTask.execute(
          MoveTaskArgs(taskId: task.id, status: newStatus),
        ),
      ),
      onDragStarted: _onDragStarted,
      onDragEnd: _onDragEnd,
      onDragUpdate: (details) => _onDragUpdate(details, contentKey),
      readOnly: _viewModel.isReadOnly,
    );
  }

  // 예전에는 여기서 `filter.isActive && tasks.isEmpty`일 때 "선택한 기간에
  // 태스크가 없습니다 + 필터 지우기" 빈 상태를 그렸다. 스코프가 **항상**
  // 켜져 있는 지금은 그 조건이 거의 모든 빈 보드에서 참이 되어 버려서,
  // 그 게이트를 그대로 쓸 수 없다 — "범위를 잘못 골랐다"는 신호였던 것이
  // "지금 이 기간에 할 일이 없다"는 정상 상태와 구분되지 않는다. 그렇다고
  // 아무 안내도 없이 칸을 비워 두면 다른 문제가 생긴다: "11월에 할 일이
  // 12개 있는데 12월을 보고 있다"와 "이 보드에 정말 아무것도 없다"가
  // 화면에서 똑같이 보인다 — 앞쪽은 분명한 다음 행동(오늘로 돌아가기)이
  // 있는데 뒤쪽은 없다.
  //
  // **그래서 `tasks.isNotEmpty && visibleTasks.isEmpty`로 본다 —
  // `filter.isActive`가 아니다.** 다음에 이 줄을 읽는 사람이 "스코프는
  // 항상 켜져 있으니 그냥 isActive를 쓰면 되지 않나"로 되돌아갈 수 있어서
  // 적어 둔다: isActive는 **왜** 못 쓰는지를 위 문단이 이미 말했고, 이
  // 조건은 그 실패를 "존재하는데 안 보인다"는 관찰 가능한 사실로
  // 대체한다. [tasks](이 보드의 원본 목록)와 [visibleTasks](스코프 +
  // 날짜-없음 예외를 거친 것) 사이에 끼는 것은 스코프 하나뿐이다 — 보드
  // 필터는 칸반에서 항상 비어 있고(보드 하나 안이라 거를 게 없다), 날짜
  // 없는 태스크는 이미 `includeUndated`로 `visibleTasks`에 들어와 있다.
  // 그래서 이 조건은 **오직** 스코프 때문에 안 보이는 경우에만 참이 되고,
  // 다른 이유(필터·날짜 없음)로 안 보이는 경우에는 절대 참이 되지 않는다.
  //
  // `tasks.isEmpty`(보드가 진짜로 빈 경우)는 건드리지 않는다 — 이 브랜치
  // 이전부터 있던 동작 그대로 칸이 빈 채로 그려지고, "태스크 추가" 버튼이
  // 이미 그 상황의 다음 행동이다. 새 빈 상태를 거기에 또 만들지 않는다.
  Widget _buildKanbanBoard(BuildContext context, List<Task> tasks) {
    if (_viewModel.tasks.isNotEmpty && tasks.isEmpty) {
      return _buildOutOfScopeState(context);
    }

    final isMobile = MediaQuery.sizeOf(context).width < kMobileBreakpoint;

    final board = Stack(
      children: [
        isMobile
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  key: _mobileContentKey,
                  children: TaskStatus.values.map((status) {
                    return _buildKanbanColumn(status, tasks,
                        isMobile: true, contentKey: _mobileContentKey);
                  }).toList(),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              key: _desktopContentKey,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: TaskStatus.values.map((status) {
                                return SizedBox(
                                  // 부모 Expanded가 높이를 정한다. 화면 높이에서
                                  // 상수를 빼면 AppBar 구성이 바뀔 때마다 어긋난다.
                                  height: double.infinity,
                                  child: _buildKanbanColumn(status, tasks,
                                      contentKey: _desktopContentKey),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        // Delete Zone
        if (_isDragging && !isMobile)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: DragTarget<Task>(
              onAcceptWithDetails: (details) {
                final task = details.data;
                _onDragEnd();
                _deleteWithUndo(task);
              },
              builder: (context, candidateData, rejectedData) {
                final isHovering = candidateData.isNotEmpty;
                final theme = Theme.of(context);

                return Container(
                  height: 80,
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isHovering
                        ? Colors.red.withValues(alpha: 0.2)
                        : theme.colorScheme.surface.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color:
                          isHovering ? Colors.red : theme.colorScheme.outline,
                      width: isHovering ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 32,
                        color: isHovering
                            ? Colors.red
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        AppLocalizations.of(context).dropHereToDelete,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: isHovering
                              ? Colors.red
                              : theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );

    // viewer 읽기 전용(Task 13)이 아니면 기존 그대로 — 여기서 분기를
    // 추가해도 대부분의 테스트(groupViewModel이 없거나 My를 보는 경우)의
    // 위젯 트리는 한 글자도 바뀌지 않는다.
    if (!_viewModel.isReadOnly) return board;

    // **읽기 전용임을 알린다.** 드래그·추가 버튼이 그냥 사라지면 고장처럼
    // 보인다는 것이 Task 13의 전제다 — `ReadOnlyBanner`의 dartdoc 참고.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ReadOnlyBanner(
            text: AppLocalizations.of(context).viewerReadOnlyNotice,
          ),
        ),
        Expanded(child: board),
      ],
    );
  }

  /// "이 보드에는 태스크가 있지만 지금 스코프에는 하나도 안 걸린다"는
  /// 상태. 옛 `_buildFilterEmptyState`와 자리는 같지만 뜻이 다르다 — 그쪽은
  /// "범위를 잘못 골랐다"는 오류였고 "필터 지우기"로 그 선택을 되돌렸다.
  /// 지금은 범위를 고르는 행위 자체가 없으니 되돌릴 "선택"이 없다 —
  /// 유일하게 정직한 다음 행동은 "오늘로" 돌아가는 것이다. 다른 단위를
  /// 추천하지 않는 이유: 어느 단위가 그 태스크를 드러낼지 추측하는 것은
  /// "오늘로"보다 더 나쁜 안내다 — 틀리면 사용자가 또 헤매고, 맞아도 왜
  /// 그 단위를 골랐는지 설명이 없다.
  Widget _buildOutOfScopeState(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.event_busy,
                size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.nothingInPeriod,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              // periodToday를 재사용한다 — PeriodScopeBar의 "오늘" 버튼과
              // 같은 동작(PeriodScopeViewModel.goToToday)이므로 새 문구를
              // 만들면 같은 행동에 두 이름이 생긴다.
              TextButton(
                onPressed: _viewModel.goToToday,
                child: Text(l10n.periodToday),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 명령을 실행하고, 실패하면 SnackBar로 알린다.
  ///
  /// try/catch가 아니다. [Command.execute]는 **던지지 않는다** — 실패는
  /// `command.error`에, 원인은 `command.result`에 남는다. 그래서 여기서
  /// 할 일은 잡는 것이 아니라 결과를 읽는 것이다.
  ///
  /// 예전 이 자리에는 통째로 try가 있었다. KanbanColumn의 콜백 타입이
  /// `Function(...)`이라 여기 넘기는 async 클로저를 아무도 await하지 않고,
  /// 그 안에서 던져진 예외(`ref.read`의 "Cannot use ref after the widget
  /// was disposed")가 조용히 사라졌기 때문이다. ViewModel로 옮기면서 그
  /// 예외 자체가 없어졌다.
  Future<void> _run(Command<void> command, Future<void> Function() execute) async {
    if (!mounted) return;
    // 메신저를 await 앞에서 잡아 두는 이유는 showAppErrorOn의 dartdoc에
    // 적혀 있다.
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);

    await execute();

    if (command.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }

  /// 삭제하고, 성공했을 때만 Undo를 띄운다.
  ///
  /// [_run]을 쓸 수 없다 — [_run]은 실패만 보고하는데, Undo는 **성공 경로**에
  /// UI가 필요하다. 그래서 같은 보고 규칙을 여기서 한 번 더 쓴다.
  Future<void> _deleteWithUndo(Task task) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final command = _viewModel.deleteTask;

    await command.execute(task.id);

    if (command.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
      return;
    }

    // 떠난 보드에 Undo를 띄우면 안 된다. dispose가 이미 돌았으므로 여기서
    // _undoBar에 새로 넣으면 아무도 닫아주지 않는다.
    if (!mounted) return;

    // 먼저 치운다. SnackBar는 action이 있으면 persist 기본값이 true라
    // (snack_bar.dart:303) 스스로 사라지지 않고, 그대로 showSnackBar하면
    // 두 번째가 큐에 쌓인다. 큐 뒤에 있는 컨트롤러의 close()는
    // '_snackBars.first == controller' 단정을 깬다 — 태스크 둘을 지우고
    // 보드를 떠나면 그대로 터진다.
    messenger.removeCurrentSnackBar();

    final bar = messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.taskDeleted),
        // 명시해야 한다. 생략하면 action이 있다는 이유로 영구히 남는다.
        persist: false,
        action: SnackBarAction(
            label: l10n.undo, onPressed: () => _undo(task)),
      ),
    );
    _undoBar = bar;

    // 스와이프나 다른 코드가 치우면 큐에서 빠진다. 그 뒤에 close()를 부르면
    // StateError('No element')다. 닫히는 즉시 핸들을 버린다.
    bar.closed.then((_) {
      if (_undoBar == bar) _undoBar = null;
    });
  }

  /// 되돌린다. ViewModel을 다시 잡을 필요가 없다 — 명령은 화면과 같은
  /// 객체에 붙어 있고, dispose된 ViewModel에서 실행해도 던지지 않는다
  /// (kanban_viewmodel.dart의 dispose 주석). 그래도 `mounted`를 보는
  /// 이유는 떠난 보드의 SnackBar를 눌렀을 때 쓰기를 하지 않기로 한
  /// 기존 동작을 유지하기 위해서다.
  void _undo(Task task) {
    if (!mounted) return;
    _run(
      _viewModel.restoreTask,
      () => _viewModel.restoreTask.execute(task),
    );
  }

  void _showTaskDialog(
    BuildContext context, {
    Task? task,
    TaskStatus initialStatus = TaskStatus.backlog,
  }) {
    showDialog<Task>(
      context: context,
      builder: (context) => TaskDialog(
        task: task,
        initialStatus: initialStatus,
        boardId: _viewModel.boardId,
        // viewer는 이 경로로 **열람**만 한다 — 추가 버튼·카드의 "+"가
        // 이미 readOnly일 때 사라지므로(KanbanColumn.readOnly) 실제로는
        // task != null(기존 카드를 탭)로만 여기 들어오지만, 가정이
        // 깨져도(예: 호출부 변경) 읽기 전용 다이얼로그가 저장을 막아
        // 준다.
        readOnly: _viewModel.isReadOnly,
      ),
    ).then((newTask) {
      if (newTask == null) return;

      final command = task == null ? _viewModel.addTask : _viewModel.updateTask;
      _run(command, () => command.execute(newTask));
    });
  }
}
