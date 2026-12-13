import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';

void main() {
  group('daily', () {
    test('다음 날을 돌려준다', () {
      const r = Recurrence.daily();
      expect(r.nextAfter(DateTime(2026, 12, 13)), DateTime(2026, 12, 14));
    });

    test('월 경계를 넘는다', () {
      const r = Recurrence.daily();
      expect(r.nextAfter(DateTime(2026, 12, 31)), DateTime(2027, 1, 1));
    });
  });

  group('weekly', () {
    // 월(1)·수(3)·금(5). 2026-12-14는 월요일이다.
    const mwf = Recurrence.weekly(weekdays: {1, 3, 5});

    test('월요일 다음은 수요일', () {
      expect(mwf.nextAfter(DateTime(2026, 12, 14)), DateTime(2026, 12, 16));
    });

    test('금요일 다음은 그 다음 주 월요일', () {
      expect(mwf.nextAfter(DateTime(2026, 12, 18)), DateTime(2026, 12, 21));
    });

    test('요일이 하나뿐이면 7일 뒤', () {
      const monOnly = Recurrence.weekly(weekdays: {1});
      expect(monOnly.nextAfter(DateTime(2026, 12, 14)), DateTime(2026, 12, 21));
    });

    test('from 자신은 포함하지 않는다 — 같은 요일이어도 다음으로 간다', () {
      const monOnly = Recurrence.weekly(weekdays: {1});
      expect(monOnly.nextAfter(DateTime(2026, 12, 14)).weekday, DateTime.monday);
      expect(monOnly.nextAfter(DateTime(2026, 12, 14)).day, 21);
    });
  });

  group('monthly', () {
    test('같은 달의 다음은 다음 달 같은 날', () {
      const r = Recurrence.monthly(dayOfMonth: 10);
      expect(r.nextAfter(DateTime(2026, 12, 10)), DateTime(2027, 1, 10));
    });

    test('기준일이 지정일보다 앞서면 같은 달 안에서 간다', () {
      const r = Recurrence.monthly(dayOfMonth: 10);
      expect(r.nextAfter(DateTime(2026, 12, 3)), DateTime(2026, 12, 10));
    });

    test('31일은 짧은 달에서 마지막 날로 당긴다', () {
      const r = Recurrence.monthly(dayOfMonth: 31);
      expect(r.nextAfter(DateTime(2027, 1, 31)), DateTime(2027, 2, 28));
    });

    test('윤년 2월은 29일까지 간다', () {
      const r = Recurrence.monthly(dayOfMonth: 31);
      expect(r.nextAfter(DateTime(2028, 1, 31)), DateTime(2028, 2, 29));
    });

    test(
      '클램프는 날짜에만 적용되고 규칙은 유지된다 — 2월 28일 다음은 3월 28일이 아니라 31일',
      () {
        const r = Recurrence.monthly(dayOfMonth: 31);
        // Jan 31 -> (clamped) Feb 28. 하지만 규칙 자체는 여전히 '매월 31일'이므로
        // Feb 28에서 다시 nextAfter를 부르면 3월 28일이 아니라 3월 31일로 간다.
        // nextAfter는 입력 날짜만 보고, dayOfMonth는 Recurrence에 그대로 남아있기
        // 때문이다 — 클램프로 날짜값이 깎여도 규칙 자체가 깎이진 않는다.
        final feb = r.nextAfter(DateTime(2027, 1, 31));
        expect(feb, DateTime(2027, 2, 28));
        final mar = r.nextAfter(feb);
        expect(mar, DateTime(2027, 3, 31));
      },
    );
  });

  group('yearly', () {
    test('생일은 다음 해 같은 날', () {
      const r = Recurrence.yearly(month: 7, day: 16);
      expect(r.nextAfter(DateTime(2026, 7, 16)), DateTime(2027, 7, 16));
    });

    test('기준일이 그 해의 지정일보다 앞서면 같은 해 안에서 간다', () {
      const r = Recurrence.yearly(month: 7, day: 16);
      expect(r.nextAfter(DateTime(2026, 3, 1)), DateTime(2026, 7, 16));
    });

    test('2월 29일은 평년에 28일로 당긴다', () {
      const r = Recurrence.yearly(month: 2, day: 29);
      expect(r.nextAfter(DateTime(2028, 2, 29)), DateTime(2029, 2, 28));
    });
  });

  test('시각 성분은 버린다', () {
    const r = Recurrence.daily();
    final result = r.nextAfter(DateTime(2026, 12, 13, 17, 30));
    expect(result, DateTime(2026, 12, 14));
  });
}
