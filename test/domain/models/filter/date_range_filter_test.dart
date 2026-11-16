import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/models/filter/date_range_filter.dart';

void main() {
  // 2026년 날짜 하나를 짧게 만드는 헬퍼.
  DateTime d(int month, int day) => DateTime(2026, month, day);

  Task task({DateTime? start, DateTime? due}) => Task(
        id: 't',
        title: 'T',
        status: TaskStatus.backlog,
        boardId: 'b',
        startDate: start,
        dueDate: due,
        createdAt: d(1, 1),
      );

  // 모든 테스트가 쓰는 기준 필터: 10/10 ~ 10/20
  final filter = DateRangeFilter(from: d(10, 10), to: d(10, 20));

  group('필터가 비활성일 때', () {
    const inactive = DateRangeFilter();

    test('isActive가 false다', () {
      expect(inactive.isActive, isFalse);
    });

    test('날짜가 있는 태스크를 통과시킨다', () {
      expect(inactive.matches(task(start: d(1, 1), due: d(1, 2))), isTrue);
    });

    test('날짜가 없는 태스크도 통과시킨다', () {
      expect(inactive.matches(task()), isTrue);
    });
  });

  group('양쪽 날짜가 모두 있는 태스크', () {
    test('범위 안에 완전히 들어오면 통과', () {
      expect(filter.matches(task(start: d(10, 12), due: d(10, 14))), isTrue);
    });

    test('앞쪽만 겹치면 통과', () {
      expect(filter.matches(task(start: d(10, 5), due: d(10, 15))), isTrue);
    });

    test('뒤쪽만 겹치면 통과', () {
      expect(filter.matches(task(start: d(10, 15), due: d(10, 25))), isTrue);
    });

    test('범위를 완전히 덮으면 통과', () {
      expect(filter.matches(task(start: d(10, 1), due: d(10, 31))), isTrue);
    });

    test('범위보다 완전히 앞서면 제외', () {
      expect(filter.matches(task(start: d(10, 1), due: d(10, 9))), isFalse);
    });

    test('범위보다 완전히 뒤면 제외', () {
      expect(filter.matches(task(start: d(10, 21), due: d(10, 25))), isFalse);
    });

    test('마감일이 범위 시작과 정확히 같으면 통과 (포함 구간)', () {
      expect(filter.matches(task(start: d(10, 1), due: d(10, 10))), isTrue);
    });

    test('시작일이 범위 끝과 정확히 같으면 통과 (포함 구간)', () {
      expect(filter.matches(task(start: d(10, 20), due: d(10, 25))), isTrue);
    });
  });

  group('한쪽 날짜만 있는 태스크', () {
    test('시작일만 있고 범위 끝보다 앞서면 통과 (미래로 열림)', () {
      expect(filter.matches(task(start: d(10, 15))), isTrue);
    });

    test('시작일만 있고 범위 끝보다 뒤면 제외', () {
      expect(filter.matches(task(start: d(10, 21))), isFalse);
    });

    test('마감일만 있고 범위 시작보다 뒤면 통과 (과거로 열림)', () {
      expect(filter.matches(task(due: d(10, 15))), isTrue);
    });

    test('마감일만 있고 범위 시작보다 앞서면 제외', () {
      expect(filter.matches(task(due: d(10, 9))), isFalse);
    });

    test('시작일만 있고 범위 끝과 정확히 같으면 통과 (열린 구간 + 포함 경계)', () {
      expect(filter.matches(task(start: d(10, 20))), isTrue);
    });

    test('마감일만 있고 범위 시작과 정확히 같으면 통과 (열린 구간 + 포함 경계)', () {
      expect(filter.matches(task(due: d(10, 10))), isTrue);
    });
  });

  group('날짜가 없는 태스크', () {
    test('필터가 활성이면 제외한다', () {
      expect(filter.matches(task()), isFalse);
    });
  });

  group('한쪽만 지정한 필터', () {
    test('from만 지정하면 그 이후로 열린다', () {
      final fromOnly = DateRangeFilter(from: d(10, 10));

      expect(fromOnly.isActive, isTrue);
      expect(fromOnly.matches(task(start: d(10, 1), due: d(10, 9))), isFalse);
      expect(fromOnly.matches(task(start: d(12, 1), due: d(12, 31))), isTrue);
      expect(fromOnly.matches(task(start: d(10, 1))), isTrue);
    });

    test('to만 지정하면 그 이전으로 열린다', () {
      final toOnly = DateRangeFilter(to: d(10, 20));

      expect(toOnly.isActive, isTrue);
      expect(toOnly.matches(task(start: d(10, 21), due: d(10, 25))), isFalse);
      expect(toOnly.matches(task(start: d(1, 1), due: d(1, 31))), isTrue);
      expect(toOnly.matches(task(due: d(10, 25))), isTrue);
    });
  });
}
