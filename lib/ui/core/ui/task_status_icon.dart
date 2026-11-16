import 'package:flutter/material.dart';

import '../../../domain/models/task/task_status.dart';

/// [status]를 나타내는 아이콘. day 모드 배지(`day_agenda.dart`)가 글자 옆에
/// 함께 그려 상태를 글자 없이도 한눈에 구분할 수 있게 한다.
///
/// `task_status_color.dart`와 같은 모양의 순수 함수다 — Flutter의 [IconData]
/// 외에는 아무것도 모른다.
IconData taskStatusIcon(TaskStatus status) {
  switch (status) {
    case TaskStatus.backlog:
      return Icons.inbox_outlined;
    case TaskStatus.ready:
      return Icons.outlined_flag;
    case TaskStatus.inProgress:
      return Icons.play_arrow_rounded;
    case TaskStatus.inReview:
      return Icons.visibility_outlined;
    case TaskStatus.done:
      return Icons.check_rounded;
    case TaskStatus.fix:
      return Icons.priority_high_rounded;
  }
}
