import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/core/ui/task_status_color.dart';

/// kanban_column.dart에서 색상 로직을 옮겨온 task_status_color.dart의 순수
/// 함수 테스트. 아래 기대값은 원본 코드의 12개 리터럴을 손으로 다시 옮겨
/// 적은 것이다 — 함수를 두 번 호출해 서로 비교하면 이동 과정의 오류를
/// 증명하지 못하므로, 독립적으로 베껴 적은 값과 비교한다.
void main() {
  test('backlog: light', () {
    expect(
      taskStatusColor(TaskStatus.backlog, Brightness.light),
      const Color(0xFF57606A),
    );
  });

  test('backlog: dark', () {
    expect(
      taskStatusColor(TaskStatus.backlog, Brightness.dark),
      const Color(0xFF6E7681),
    );
  });

  test('ready: light', () {
    expect(
      taskStatusColor(TaskStatus.ready, Brightness.light),
      const Color(0xFF6E7781),
    );
  });

  test('ready: dark', () {
    expect(
      taskStatusColor(TaskStatus.ready, Brightness.dark),
      const Color(0xFF8B949E),
    );
  });

  test('inProgress: light', () {
    expect(
      taskStatusColor(TaskStatus.inProgress, Brightness.light),
      const Color(0xFF0969DA),
    );
  });

  test('inProgress: dark', () {
    expect(
      taskStatusColor(TaskStatus.inProgress, Brightness.dark),
      const Color(0xFF1F6FEB),
    );
  });

  test('inReview: light', () {
    expect(
      taskStatusColor(TaskStatus.inReview, Brightness.light),
      const Color(0xFF9A6700),
    );
  });

  test('inReview: dark', () {
    expect(
      taskStatusColor(TaskStatus.inReview, Brightness.dark),
      const Color(0xFFBB8009),
    );
  });

  test('done: light', () {
    expect(
      taskStatusColor(TaskStatus.done, Brightness.light),
      const Color(0xFF1A7F37),
    );
  });

  test('done: dark', () {
    expect(
      taskStatusColor(TaskStatus.done, Brightness.dark),
      const Color(0xFF2EA043),
    );
  });

  test('fix: light', () {
    expect(
      taskStatusColor(TaskStatus.fix, Brightness.light),
      const Color(0xFFCF222E),
    );
  });

  test('fix: dark', () {
    expect(
      taskStatusColor(TaskStatus.fix, Brightness.dark),
      const Color(0xFFDA3633),
    );
  });
}
