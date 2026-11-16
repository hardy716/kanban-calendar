import 'package:flutter/material.dart';

import '../../../domain/models/task/task_status.dart';

Color taskStatusColor(TaskStatus status, Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  switch (status) {
    case TaskStatus.backlog:
      return isDark ? const Color(0xFF6E7681) : const Color(0xFF57606A);
    case TaskStatus.ready:
      return isDark ? const Color(0xFF8B949E) : const Color(0xFF6E7781);
    case TaskStatus.inProgress:
      return isDark ? const Color(0xFF1F6FEB) : const Color(0xFF0969DA);
    case TaskStatus.inReview:
      return isDark ? const Color(0xFFBB8009) : const Color(0xFF9A6700);
    case TaskStatus.done:
      return isDark ? const Color(0xFF2EA043) : const Color(0xFF1A7F37);
    case TaskStatus.fix:
      return isDark ? const Color(0xFFDA3633) : const Color(0xFFCF222E);
  }
}
