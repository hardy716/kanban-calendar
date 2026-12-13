import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../domain/models/task/task.dart';
import '../../../utils/dates.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/pointer_aware_draggable.dart';

class TaskCard extends StatefulWidget {
  final Task task;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onDragStarted;
  final VoidCallback? onDragEnd;
  final DragUpdateCallback? onDragUpdate;

  /// viewer 읽기 전용(Task 13). true면 이 카드는 **끌 수 없고**(아래
  /// [build]의 분기 참고) 삭제 아이콘도 그리지 않는다. [onTap]은 그대로
  /// 둔다 — viewer도 태스크를 열어 볼 수는 있어야 한다(읽기 전용
  /// 다이얼로그로 여는 것은 호출부의 몫).
  final bool readOnly;

  const TaskCard({
    super.key,
    required this.task,
    this.onTap,
    this.onDelete,
    this.onDragStarted,
    this.onDragEnd,
    this.onDragUpdate,
    this.readOnly = false,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final dateLabel = taskDateLabel(widget.task.startDate, widget.task.dueDate);
    final overdue = widget.task.isOverdueOn(DateUtils.dateOnly(DateTime.now()));

    final content = _buildContent(theme, l10n, dateLabel, overdue);

    // **readOnly면 Draggable 자체를 만들지 않는다.** onDragStarted 등
    // 콜백만 null로 넘기는 정도로는 부족하다 — Draggable 위젯이 여전히
    // 있으면 포인터는 그것을 그대로 집어 feedback이 따라오고(콜백이 안
    // 불릴 뿐 제스처 자체는 성립한다), 드롭하면 `KanbanColumn`의
    // DragTarget이 여전히 데이터를 받는다. 위젯을 통째로 들어내야 "어떤
    // 입력으로도 집을 수 없다"가 구조로 보장된다 — `TaskBar.isInteractive`가
    // 탭 하나만 거르면 됐던 것과 달리(`task_bar.dart`의 dartdoc 참고),
    // 여기는 제스처 인식기 자체가 존재해선 안 된다.
    if (widget.readOnly) {
      return content;
    }

    // 마우스는 바로 끌리고, 터치는 길게 눌러야 한다 —
    // [PointerAwareDraggable]의 dartdoc 참고.
    return PointerAwareDraggable<Task>(
      data: widget.task,
      onDragStarted: widget.onDragStarted,
      onDragUpdate: widget.onDragUpdate,
      onDragEnd: (_) => widget.onDragEnd?.call(),
      onDraggableCanceled: (_, __) => widget.onDragEnd?.call(),
      feedback: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: theme.colorScheme.primary,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.task.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (widget.task.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.task.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (dateLabel != null) ...[
                const SizedBox(height: 4),
                _DateBadge(label: dateLabel, overdue: overdue),
              ],
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.task.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: content,
    );
  }

  /// readOnly 여부와 무관하게 똑같은 카드 본문 — drag 레이어만 readOnly일
  /// 때 빠진다(위 [build] 참고).
  Widget _buildContent(
    ThemeData theme,
    AppLocalizations l10n,
    String? dateLabel,
    bool overdue,
  ) {
    return MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.task.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      // !readOnly를 한 번 더 확인한다 — 호출부가 실수로
                      // onDelete를 넘겨도 이 카드 혼자서 삭제 아이콘을
                      // 막는다(TaskCard 생성자의 [readOnly] dartdoc).
                      if (!widget.readOnly && widget.onDelete != null)
                        InkWell(
                          onTap: widget.onDelete,
                          borderRadius: BorderRadius.circular(4),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (widget.task.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final textStyle = theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          );

                          final span = TextSpan(
                            text: widget.task.description,
                            style: textStyle,
                          );
                          final tp = TextPainter(
                            text: span,
                            maxLines: 2,
                            textDirection: TextDirection.ltr,
                          );
                          tp.layout(maxWidth: constraints.maxWidth);
                          final hasMoreLines = tp.didExceedMaxLines;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.task.description,
                                style: textStyle,
                                maxLines: _isHovering ? null : 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (!_isHovering && hasMoreLines) ...[
                                const SizedBox(height: 8),
                                Text(
                                  l10n.showMore,
                                  style: textStyle?.copyWith(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                    fontSize: (textStyle.fontSize ?? 12) * 0.9,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // Wrap이므로 좁은 폭에서 배지가 둘째 줄로 내려간다.
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        // 로케일을 넘긴다 — 넘기지 않으면 한국어 화면에서도
                        // 'a day ago'가 그대로 남는다(보드 카드와 같은 이유).
                        // `ko` 메시지는 `MyApp`이 한 번 등록한다.
                        timeago.format(
                          widget.task.updatedAt ?? widget.task.createdAt,
                          locale: Localizations.localeOf(context).languageCode,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                          fontSize: 11,
                        ),
                      ),
                      if (dateLabel != null)
                        _DateBadge(label: dateLabel, overdue: overdue),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}

/// 카드에 표시할 날짜 라벨. 날짜가 하나도 없으면 null.
class _DateBadge extends StatelessWidget {
  final String label;
  final bool overdue;

  const _DateBadge({required this.label, required this.overdue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = overdue
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.event, size: 12, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            color: color,
            fontWeight: overdue ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }
}
