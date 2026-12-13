import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/utils/dates.dart';

Task task({required DateTime start, required DateTime due}) => Task(
      id: 't1',
      title: 't',
      status: TaskStatus.backlog,
      boardId: 'b1',
      startDate: start,
      dueDate: due,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  const density = YearDensityUseCase();

  test('하루짜리는 그 날만 표시한다', () {
    final result = density(
      entries: [
        CalendarEntry.card(
          task(start: DateTime(2026, 3, 5), due: DateTime(2026, 3, 5)),
        ),
      ],
      year: 2026,
    );

    expect(result.contains(DateTime(2026, 3, 5)), isTrue);
    expect(result.contains(DateTime(2026, 3, 6)), isFalse);
    expect(result.length, 1);
  });

  test('기간 태스크는 걸친 날을 전부 표시한다', () {
    final result = density(
      entries: [
        CalendarEntry.card(
          task(start: DateTime(2026, 3, 5), due: DateTime(2026, 3, 8)),
        ),
      ],
      year: 2026,
    );

    expect(result.length, 4);
    expect(result.contains(DateTime(2026, 3, 8)), isTrue);
  });

  test('해를 걸친 태스크는 그 해 부분만 표시한다', () {
    final result = density(
      entries: [
        CalendarEntry.card(
          task(start: DateTime(2025, 12, 30), due: DateTime(2026, 1, 2)),
        ),
      ],
      year: 2026,
    );

    expect(result, {DateTime(2026, 1, 1), DateTime(2026, 1, 2)});
  });

  test('다른 해의 태스크는 아예 표시하지 않는다', () {
    final result = density(
      entries: [
        CalendarEntry.card(
          task(start: DateTime(2025, 3, 5), due: DateTime(2025, 3, 5)),
        ),
      ],
      year: 2026,
    );

    expect(result, isEmpty);
  });

  test('같은 날 여러 항목도 하루로 센다 — 불리언이다', () {
    // 년 뷰는 "이 날 뭔가 있나"만 그린다. 개수를 세면 매일 반복 하나로
    // 365개의 막대를 배치하려 들고, 그래서 년 모드에 막대가 없는 것이다.
    final result = density(
      entries: [
        CalendarEntry.card(
          task(start: DateTime(2026, 3, 5), due: DateTime(2026, 3, 5)),
        ),
        CalendarEntry.ghost(
          seriesId: 's1',
          boardId: 'b1',
          title: 't',
          date: DateTime(2026, 3, 5),
        ),
      ],
      year: 2026,
    );

    expect(result, {DateTime(2026, 3, 5)});
  });

  test('시각 성분이 있는 카드 날짜도 올바른 날로 정규화한다', () {
    // CalendarEntry.start/end는 카드일 때 task.startDate/dueDate를 그대로
    // 돌려준다(시각 성분이 남아 있을 수 있다) — 히스토리·고스트처럼 자정으로
    // 정규화돼 있다는 보장이 없다. 여기서 dateOnly를 안 걸면 자정 경계
    // 판정이 어긋날 수 있다.
    final result = density(
      entries: [
        CalendarEntry.card(
          task(
            start: DateTime(2026, 12, 31, 23, 0),
            due: DateTime(2026, 12, 31, 23, 0),
          ),
        ),
      ],
      year: 2026,
    );

    expect(result, {DateTime(2026, 12, 31)});
  });

  group('_maxDaysPerEntry 가드', () {
    test('1970년 시작 + 오늘 마감처럼 터무니없는 구간도 끝나고, 결과는 그 해로 묶인다', () {
      final start = DateTime(1970, 1, 1);
      final due = DateTime(2026, 12, 13); // "오늘"
      final stopwatch = Stopwatch()..start();

      final result = density(
        entries: [CalendarEntry.card(task(start: start, due: due))],
        year: 2026,
      );

      stopwatch.stop();

      // 2026-01-01부터 2026-12-13까지, 양 끝 포함 347일.
      expect(result.length, 347);
      expect(result.contains(DateTime(2026, 1, 1)), isTrue);
      expect(result.contains(DateTime(2026, 12, 13)), isTrue);
      expect(result.contains(DateTime(2026, 12, 14)), isFalse);
      // 끝나는 데 1초도 안 걸려야 한다 — 끝없이 도는 루프가 아니라는 증거.
      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
      // ignore: avoid_print
      print('maxDaysPerEntry guard: size=${result.length} '
          'elapsed=${stopwatch.elapsedMicroseconds}us');
    });
  });

  group('윤년', () {
    test('2028년 2월은 29일까지 표시된다', () {
      final result = density(
        entries: [
          CalendarEntry.card(
            task(start: DateTime(2028, 2, 1), due: DateTime(2028, 2, 29)),
          ),
        ],
        year: 2028,
      );

      expect(result.contains(DateTime(2028, 2, 29)), isTrue);
      expect(result.length, 29);
    });

    test('2027년 2월은 28일까지만 있다 — 29일은 3월 1일로 정규화된다', () {
      // DateTime 생성자가 2027-02-29를 조용히 2027-03-01로 정규화한다
      // (utils/dates.dart 머리말의 "부분 함수" 경고와 같은 함정). 그래서
      // due를 2027-02-29로 주면 실제로는 3월 1일짜리 구간이 된다.
      final due = DateTime(2027, 2, 29);
      expect(due.month, 3, reason: '2027은 윤년이 아니라 2/29가 3/1로 넘친다');

      final result = density(
        entries: [
          CalendarEntry.card(
            task(start: DateTime(2027, 2, 1), due: DateTime(2027, 2, 28)),
          ),
        ],
        year: 2027,
      );

      expect(result.length, 28);
      expect(result.contains(DateTime(2027, 2, 28)), isTrue);
    });
  });

  test('볼륨 — 매일 반복 1년치는 365개 날짜로 묶이고 금방 끝난다', () {
    final entries = [
      for (var i = 0; i < 365; i++)
        CalendarEntry.ghost(
          seriesId: 's1',
          boardId: 'b1',
          title: '매일 반복',
          date: addDays(DateTime(2026, 1, 1), i),
        ),
    ];

    final stopwatch = Stopwatch()..start();
    final result = density(entries: entries, year: 2026);
    stopwatch.stop();

    expect(result.length, 365);
    // ignore: avoid_print
    print('year density: 365-entry series took ${stopwatch.elapsedMicroseconds}us');
  });
}
