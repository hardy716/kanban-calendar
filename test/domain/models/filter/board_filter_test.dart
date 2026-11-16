import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/models/filter/board_filter.dart';

void main() {
  Task task(String boardId) => Task(
        id: 't-$boardId',
        title: 'title',
        status: TaskStatus.backlog,
        boardId: boardId,
        createdAt: DateTime(2026, 10, 1),
      );

  group('BoardFilter.matches', () {
    test('비어 있으면 어떤 보드의 태스크도 통과한다 — 나중에 생긴 보드라도 하드코딩된 목록이 없어서 그대로 통과한다', () {
      const filter = BoardFilter();

      expect(filter.matches(task('b1')), isTrue);
      expect(filter.matches(task('board-created-later')), isTrue);
    });

    test('비어 있지 않으면 선택된 보드의 태스크만 통과한다', () {
      const filter = BoardFilter(boardIds: {'b1', 'b2'});

      expect(filter.matches(task('b1')), isTrue);
      expect(filter.matches(task('b2')), isTrue);
      expect(filter.matches(task('b3')), isFalse);
    });
  });

  group('BoardFilter.isActive', () {
    test('비어 있으면 false, 하나라도 있으면 true', () {
      expect(const BoardFilter().isActive, isFalse);
      expect(const BoardFilter(boardIds: {'b1'}).isActive, isTrue);
    });
  });

  // `BoardFilterSelection` 노티파이어의 토글/clear 테스트가 여기 있었다.
  // 그 상태는 CalendarViewModel.toggleBoard로 옮겨갔고, 같은 단정은
  // test/ui/calendar/calendar_viewmodel_test.dart의 '보드 칩 토글' 그룹이
  // 들고 있다. 여기 남은 것은 순수 도메인 모델뿐이다.
}
