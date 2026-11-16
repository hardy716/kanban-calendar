// [CalendarRowsUseCase]가 만드는 줄을 못 박는다.
//
// 같은 성질을 옛 provider 체인을 통해 보던 짝(test/features/calendar/
// calendar_rows_test.dart)이 있었고, 두 쪽이 같은 답을 내는 것이 추출이
// 맞았다는 증거였다. Riverpod을 걷어낼 때 그 짝은 주제가 사라져 지웠고,
// 이제 이 파일이 줄 배치의 유일한 단정이다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/calendar_view_mode.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/utils/dates.dart';

Task _task({
  required String id,
  DateTime? start,
  DateTime? due,
}) => Task(
      id: id,
      title: 'task $id',
      status: TaskStatus.backlog,
      boardId: 'b1',
      startDate: start,
      dueDate: due,
      createdAt: DateTime(2026, 10, 1),
    );

const _useCase = CalendarRowsUseCase();

void main() {
  group('day 모드', () {
    test('하루짜리 태스크는 레인 0에 막대 하나로 놓인다', () {
      final rows = _useCase(
        tasks: [_task(id: 'a', start: DateTime(2026, 10, 14), due: DateTime(2026, 10, 14))],
        mode: CalendarViewMode.day,
        anchor: DateTime(2026, 10, 14),
      );

      expect(rows, hasLength(1));
      expect(rows.single.start, DateTime(2026, 10, 14));
      expect(rows.single.end, DateTime(2026, 10, 14));
      expect(rows.single.spans, hasLength(1));
      expect(rows.single.spans.single.payload.id, 'a');
      expect(rows.single.spans.single.lane, 0);
    });

    test('날짜가 하나도 없는 태스크는 어디에도 놓이지 않는다', () {
      final rows = _useCase(
        tasks: [_task(id: 'unscheduled')],
        mode: CalendarViewMode.day,
        anchor: DateTime(2026, 10, 14),
      );

      expect(rows.single.spans, isEmpty);
    });
  });

  group('week 모드', () {
    test('한 줄이고 startOfWeek(anchor)부터 +6일까지다', () {
      // 2026-10-14는 수요일. 그 주의 일요일은 2026-10-11.
      final rows = _useCase(
        tasks: const [],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      expect(rows, hasLength(1));
      expect(rows.single.start, DateTime(2026, 10, 11));
      expect(rows.single.end, DateTime(2026, 10, 17));
    });

    test('겹치는 태스크 둘은 서로 다른 레인을 받는다', () {
      final rows = _useCase(
        tasks: [
          _task(id: 'x', start: DateTime(2026, 10, 12), due: DateTime(2026, 10, 15)),
          _task(id: 'y', start: DateTime(2026, 10, 14), due: DateTime(2026, 10, 16)),
        ],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      final lanes = {
        for (final span in rows.single.spans) span.payload.id: span.lane,
      };
      expect(lanes, hasLength(2));
      expect(lanes['x'], isNot(lanes['y']));
    });

    test('겹치지 않는 태스크 둘은 같은 레인을 쓴다', () {
      final rows = _useCase(
        tasks: [
          _task(id: 'early', start: DateTime(2026, 10, 12), due: DateTime(2026, 10, 12)),
          _task(id: 'late', start: DateTime(2026, 10, 16), due: DateTime(2026, 10, 16)),
        ],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      expect(rows.single.spans.map((s) => s.lane), everyElement(0));
    });

    test('창 경계를 넘는 태스크는 버려지지 않고 잘린다', () {
      // 10/8~10/20은 10/11~10/17 창의 양쪽을 모두 넘는다. 버리면 사용자가
      // 진행 중인 긴 작업을 그 주에 아예 보지 못한다.
      final rows = _useCase(
        tasks: [_task(id: 'long', start: DateTime(2026, 10, 8), due: DateTime(2026, 10, 20))],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      final span = rows.single.spans.single;
      expect(span.payload.id, 'long');
      expect(span.start, DateTime(2026, 10, 11));
      expect(span.end, DateTime(2026, 10, 17));
      expect(span.continuesBefore, isTrue);
      expect(span.continuesAfter, isTrue);
    });

    test('창을 완전히 벗어난 태스크는 빠진다', () {
      final rows = _useCase(
        tasks: [_task(id: 'far', start: DateTime(2026, 12, 1), due: DateTime(2026, 12, 2))],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      expect(rows.single.spans, isEmpty);
    });

    test('마감일 없는 태스크는 시작일 하루 막대가 된다', () {
      final rows = _useCase(
        tasks: [_task(id: 'open', start: DateTime(2026, 10, 13))],
        mode: CalendarViewMode.week,
        anchor: DateTime(2026, 10, 14),
      );

      final span = rows.single.spans.single;
      expect(span.start, DateTime(2026, 10, 13));
      expect(span.end, DateTime(2026, 10, 13));
    });
  });

  group('month 모드', () {
    test('항상 6줄이고, 두 줄에 걸친 막대가 같은 레인을 유지한다', () {
      // 지워진 provider 쪽 짝과 같은 입력·같은 기대를 그대로 들고 있다 —
      // 추출이 §5.3 성질을 옮겼는지 보는 단정이다.
      final rows = _useCase(
        tasks: [
          _task(id: 'long', start: DateTime(2026, 10, 1), due: DateTime(2026, 10, 14)),
          _task(id: 'x', start: DateTime(2026, 10, 4), due: DateTime(2026, 10, 6)),
          _task(id: 'y', start: DateTime(2026, 10, 5), due: DateTime(2026, 10, 10)),
        ],
        mode: CalendarViewMode.month,
        anchor: DateTime(2026, 10, 1),
      );

      expect(rows, hasLength(6));
      expect(rows[0].start, DateTime(2026, 9, 27));
      expect(rows[1].start, DateTime(2026, 10, 4));

      expect(rows[0].spans.firstWhere((s) => s.payload.id == 'long').lane, 0);
      expect(rows[1].spans.firstWhere((s) => s.payload.id == 'long').lane, 0);
    });

    test('각 줄은 정확히 7일이고 줄끼리 이어 붙는다', () {
      final rows = _useCase(
        tasks: const [],
        mode: CalendarViewMode.month,
        anchor: DateTime(2026, 2, 15),
      );

      expect(rows, hasLength(6));
      // `end.difference(start).inDays`로 세지 않는다. 그쪽은 **경과 시간**
      // (정확히 N*24시간)이라 구간에 일광절약시각 전환이 끼면 한 시간
      // 모자라 내림으로 하루를 잃는다 — 이 입력(2026년 2월 그리드는
      // 3월 14일까지 뻗는다)이 미국 DST 시작인 3월 8일을 품고 있어서
      // `TZ=America/New_York`에서 6이 아니라 5가 나온다. 캘린더 날짜 수를
      // 세는 자리에는 `utils/dates.dart`의 날짜 함수를 쓴다. 같은 이유로
      // `addDays`·`addMonths`가 `Duration` 가산을 쓰지 않는다.
      for (final row in rows) {
        expect(inclusiveDayCount(row.start, row.end), 7);
      }
      for (var i = 1; i < rows.length; i++) {
        expect(rows[i].start, addDays(rows[i - 1].end, 1));
      }
    });
  });
}
