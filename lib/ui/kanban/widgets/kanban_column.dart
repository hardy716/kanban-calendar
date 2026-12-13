import 'package:flutter/material.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../core/ui/task_status_color.dart';
import 'task_card.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/status_label.dart';

class KanbanColumn extends StatefulWidget {
  final TaskStatus status;
  final List<Task> tasks;
  final Function(Task) onTaskTap;
  /// 삭제한 태스크 전체를 넘긴다. id만으로는 Undo가 복원할 데이터를
  /// 만들 수 없다 — 삭제된 뒤에는 어디서도 다시 읽을 수 없다.
  final Function(Task) onTaskDelete;
  final VoidCallback onAddTask;
  final Function(Task, TaskStatus) onTaskDrop;
  final VoidCallback onDragStarted;
  final VoidCallback onDragEnd;
  final DragUpdateCallback? onDragUpdate;
  final bool isMobile;

  /// viewer 읽기 전용(Task 13). true면 헤더의 "+" 추가 버튼을 그리지
  /// 않고, 각 [TaskCard]도 끌 수 없는 모드로 넘긴다(TaskCard.readOnly의
  /// dartdoc 참고). [onAddTask]·[onTaskDrop]은 그대로 받되 쓰이지 않는다 —
  /// 콜백을 nullable로 바꾸지 않는 이유는 호출부(`KanbanBoardView`)가
  /// 이미 하나의 콜백을 모든 칸에 똑같이 넘기고 있어서, 칸마다 null
  /// 여부를 분기하게 만들 이유가 없기 때문이다.
  final bool readOnly;

  const KanbanColumn({
    super.key,
    required this.status,
    required this.tasks,
    required this.onTaskTap,
    required this.onTaskDelete,
    required this.onAddTask,
    required this.onTaskDrop,
    required this.onDragStarted,
    required this.onDragEnd,
    this.onDragUpdate,
    this.isMobile = false,
    this.readOnly = false,
  });

  @override
  State<KanbanColumn> createState() => _KanbanColumnState();
}

class _KanbanColumnState extends State<KanbanColumn> {
  bool _isCollapsed = false;

  Color _getStatusColor(BuildContext context) =>
      taskStatusColor(widget.status, Theme.of(context).brightness);

  Widget _buildTasksContainer(ThemeData theme) {
    return DragTarget<Task>(
      onAcceptWithDetails: (details) {
        final task = details.data;
        if (task.status != widget.status) {
          widget.onTaskDrop(task, widget.status);
        }
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        final tasks = widget.tasks;

        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isHovering
                ? theme.colorScheme.primary.withValues(alpha: 0.1)
                : theme.colorScheme.surface,
            border: Border(
              left: BorderSide(
                color: isHovering
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: isHovering ? 2 : 1,
              ),
              right: BorderSide(
                color: isHovering
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: isHovering ? 2 : 1,
              ),
              bottom: BorderSide(
                color: isHovering
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: isHovering ? 2 : 1,
              ),
            ),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
          ),
          child: tasks.isEmpty && !isHovering
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      AppLocalizations.of(context).noTasks,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                )
              : tasks.isEmpty && isHovering
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppLocalizations.of(context).dropHere,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: widget.isMobile,
                      physics: widget.isMobile
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      itemCount: tasks.length,
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        return TaskCard(
                          task: task,
                          onTap: () => widget.onTaskTap(task),
                          // readOnly면 삭제 콜백 자체를 넘기지 않는다 —
                          // TaskCard도 readOnly일 때 혼자 막지만(그
                          // 클래스의 dartdoc 참고), 콜백을 아예 안 주는
                          // 쪽이 "두 군데가 서로 다른 답을 줄 수도 있다"는
                          // 걱정을 원천적으로 없앤다.
                          onDelete:
                              widget.readOnly ? null : () => widget.onTaskDelete(task),
                          onDragStarted: widget.onDragStarted,
                          onDragEnd: widget.onDragEnd,
                          onDragUpdate: widget.onDragUpdate,
                          readOnly: widget.readOnly,
                        );
                      },
                    ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _getStatusColor(context);

    return Container(
      width: widget.isMobile ? null : 320,
      margin: EdgeInsets.only(
        right: widget.isMobile ? 0 : 16,
        bottom: widget.isMobile ? 16 : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: widget.isMobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          // Column Header
          GestureDetector(
            onTap: widget.isMobile
                ? () => setState(() => _isCollapsed = !_isCollapsed)
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: _isCollapsed && widget.isMobile
                    ? BorderRadius.circular(8)
                    : const BorderRadius.vertical(top: Radius.circular(8)),
              ),
              child: Row(
                children: [
                  if (widget.isMobile) ...[
                    AnimatedRotation(
                      turns: _isCollapsed ? -0.25 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more,
                        size: 20,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Flexible이 없으면 라벨이 고유 너비를 요구해 좁은 폭에서
                  // 헤더가 넘친다("In Progress"가 가장 길다). 실제로 372px
                  // 창에서 1.5px 넘치는 것을 확인했다.
                  Flexible(
                    child: Text(
                      statusLabel(
                          widget.status, AppLocalizations.of(context)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${widget.tasks.length}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // readOnly면 그리지 않는다 — 규칙이 태스크 생성 자체를
                  // viewer에게 거부하므로(`firestore.rules`의 tasks
                  // create는 `hasRole(..., 'editor')`), 이 버튼이 있으면
                  // 누른 뒤에야 거부당하는 조작이 된다.
                  if (!widget.readOnly)
                    InkWell(
                      onTap: widget.onAddTask,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.add,
                          size: 20,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Tasks Container
          if (widget.isMobile)
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: _buildTasksContainer(theme),
              crossFadeState: _isCollapsed
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              duration: const Duration(milliseconds: 200),
            )
          else
            Expanded(child: _buildTasksContainer(theme)),
        ],
      ),
    );
  }
}
