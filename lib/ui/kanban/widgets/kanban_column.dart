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
                          onDelete: () => widget.onTaskDelete(task),
                          onDragStarted: widget.onDragStarted,
                          onDragEnd: widget.onDragEnd,
                          onDragUpdate: widget.onDragUpdate,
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
