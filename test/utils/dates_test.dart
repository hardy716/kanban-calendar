// 날짜 헬퍼가 두 집으로 나뉘었다 — 순수한 쪽은 `utils/dates.dart`(domain도
// 같은 한 벌을 쓴다), Flutter 선택기의 계약인 PickerDateWindow만
// `ui/core/ui/dates.dart`에 남았다. import 두 줄만 바뀌었고 단정은 한 줄도
// 바뀌지 않았다.
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/ui/dates.dart';
import 'package:kanban_board/utils/dates.dart';

void main() {
  group('PickerDateWindow.aroundToday', () {
    test('produces a window of ±5 years around the given now', () {
      final window = PickerDateWindow.aroundToday(DateTime(2026, 10, 9));

      expect(window.first, DateTime(2021));
      expect(window.last, DateTime(2031, 12, 31));
    });
  });

  group('PickerDateWindow.clamp', () {
    final window = PickerDateWindow.aroundToday(DateTime(2026, 10, 9));

    test('returns first for a date before the window', () {
      expect(window.clamp(DateTime(2000, 1, 1)), window.first);
    });

    test('returns last for a date after the window', () {
      expect(window.clamp(DateTime(2099, 1, 1)), window.last);
    });

    test('returns the input unchanged for a date inside the window', () {
      final inside = DateTime(2026, 10, 9);
      expect(window.clamp(inside), inside);
    });

    test('returns the input unchanged when it equals first exactly', () {
      expect(window.clamp(window.first), window.first);
    });

    test('returns the input unchanged when it equals last exactly', () {
      expect(window.clamp(window.last), window.last);
    });

    test('is order-preserving for dates straddling the window', () {
      final a = DateTime(2000, 1, 1); // before first
      final b = DateTime(2099, 1, 1); // after last
      expect(a.isBefore(b), isTrue);

      final clampedA = window.clamp(a);
      final clampedB = window.clamp(b);
      expect(clampedA.isAfter(clampedB), isFalse);
    });
  });

  group('shortDate', () {
    test('formats without zero-padding', () {
      expect(shortDate(DateTime(2026, 1, 5)), '1/5');
    });
  });

  group('inclusiveDayCount', () {
    test('같은 날은 1일이다', () {
      expect(inclusiveDayCount(DateTime(2026, 10, 12), DateTime(2026, 10, 12)), 1);
    });

    test('10/12 ~ 10/15는 4일이다 (양 끝 포함)', () {
      expect(inclusiveDayCount(DateTime(2026, 10, 12), DateTime(2026, 10, 15)), 4);
    });

    test('달을 넘어가도 맞는다', () {
      expect(inclusiveDayCount(DateTime(2026, 10, 30), DateTime(2026, 11, 2)), 4);
    });

    test('윤년 2월을 포함해도 맞는다', () {
      // 2028년은 윤년이라 2월이 29일이다.
      expect(inclusiveDayCount(DateTime(2028, 2, 28), DateTime(2028, 3, 1)), 3);
    });

    test('일광절약시각 전환이 끼어도 하루 어긋나지 않는다', () {
      // 미국 기준 2026-03-08이 DST 시작일이다. 로컬 자정끼리 difference를
      // 쓰면 23시간이 나와 inDays가 하루 모자라는 구간.
      expect(inclusiveDayCount(DateTime(2026, 3, 7), DateTime(2026, 3, 9)), 3);
    });
  });

  group('dateRangeLabel', () {
    test('양쪽이 있으면 범위와 일수를 함께 보여준다', () {
      expect(
        dateRangeLabel(DateTime(2026, 10, 12), DateTime(2026, 10, 15)),
        '10/12 - 10/15 (4days)',
      );
    });

    test('하루짜리 범위는 day 단수로 쓴다', () {
      expect(
        dateRangeLabel(DateTime(2026, 10, 12), DateTime(2026, 10, 12)),
        '10/12 - 10/12 (1day)',
      );
    });

    test('마감만 지정된 범위는 여는 표기를 쓴다', () {
      expect(dateRangeLabel(null, DateTime(2026, 10, 15)), '~ 10/15');
    });

    test('시작만 지정된 범위는 닫는 표기를 쓴다', () {
      expect(dateRangeLabel(DateTime(2026, 10, 12), null), '10/12 ~');
    });

    test('양쪽 모두 없으면 빈 문자열이다', () {
      expect(dateRangeLabel(null, null), '');
    });
  });

  group('taskDateLabel', () {
    test('양쪽이 같은 날이면 한 번만 쓴다', () {
      expect(
        taskDateLabel(DateTime(2026, 10, 11), DateTime(2026, 10, 11)),
        '10/11',
      );
    });

    test('같은 날인데 시각이 섞여 있어도 한 번만 쓴다', () {
      // Firestore에서 읽은 값은 자정 정규화가 보장되지 않는다.
      // ==로 비교하면 이 케이스가 '10/11 – 10/11'로 새어 나간다.
      expect(
        taskDateLabel(DateTime(2026, 10, 11, 9, 30), DateTime(2026, 10, 11)),
        '10/11',
      );
    });

    test('다른 날이면 범위로 쓴다', () {
      expect(
        taskDateLabel(DateTime(2026, 10, 11), DateTime(2026, 10, 15)),
        '10/11 \u2013 10/15',
      );
    });

    test('하루 차이도 범위로 쓴다', () {
      expect(
        taskDateLabel(DateTime(2026, 10, 11), DateTime(2026, 10, 12)),
        '10/11 \u2013 10/12',
      );
    });

    test('마감만 있으면 과거로 열린 표기', () {
      expect(taskDateLabel(null, DateTime(2026, 10, 15)), '~ 10/15');
    });

    test('시작만 있으면 미래로 열린 표기', () {
      expect(taskDateLabel(DateTime(2026, 10, 11), null), '10/11 ~');
    });

    test('둘 다 없으면 null (배지를 그리지 않는다)', () {
      expect(taskDateLabel(null, null), isNull);
    });
  });

  group('monthYearLabel', () {
    test('10월', () {
      expect(monthYearLabel(DateTime(2026, 10, 9)), 'October 2026');
    });

    test('1월 (연 경계 근처)', () {
      expect(monthYearLabel(DateTime(2027, 1, 3)), 'January 2027');
    });
  });

  group('weekdayAbbrev', () {
    test('DateTime.weekday 7개 값 전체를 매핑한다', () {
      expect(weekdayAbbrev(DateTime.monday), 'Mon');
      expect(weekdayAbbrev(DateTime.tuesday), 'Tue');
      expect(weekdayAbbrev(DateTime.wednesday), 'Wed');
      expect(weekdayAbbrev(DateTime.thursday), 'Thu');
      expect(weekdayAbbrev(DateTime.friday), 'Fri');
      expect(weekdayAbbrev(DateTime.saturday), 'Sat');
      expect(weekdayAbbrev(DateTime.sunday), 'Sun');
    });
  });

  group('fullDateLabel', () {
    test('평범한 날짜 (금요일)', () {
      expect(fullDateLabel(DateTime(2026, 10, 23)), 'Friday, October 23, 2026');
    });

    test('연 경계 근처 (1월 1일, 목요일)', () {
      expect(fullDateLabel(DateTime(2026, 1, 1)), 'Thursday, January 1, 2026');
    });

    test('연 경계 근처 (12월 31일, 목요일)', () {
      expect(fullDateLabel(DateTime(2026, 12, 31)), 'Thursday, December 31, 2026');
    });

    test('미국 봄철 일광절약시각 시작일(2026-03-08, 일요일)', () {
      // weekday % 7 인덱싱이 깨지면 DST 경계일에서만 드러나는 종류의 버그다
      // (README 참고: startOfWeek/addDays/monthWeekRows가 같은 방식으로
      // 깨진 적이 있다). 이 날짜는 순수 캘린더 계산(요일 이름 룩업)이라
      // DST 자체와는 무관하지만, 경계일을 테스트에 박아 둔다.
      expect(fullDateLabel(DateTime(2026, 3, 8)), 'Sunday, March 8, 2026');
    });

    test('미국 가을철 일광절약시각 종료일(2026-11-01, 일요일)', () {
      expect(fullDateLabel(DateTime(2026, 11, 1)), 'Sunday, November 1, 2026');
    });

    test('시각 성분이 있어도 날짜 필드만 본다', () {
      expect(
        fullDateLabel(DateTime(2026, 10, 23, 15, 30)),
        'Friday, October 23, 2026',
      );
    });
  });

  group('startOfWeek', () {
    test('이미 일요일이면 자신을(자정으로) 돌려준다', () {
      // 2026-10-11은 일요일이다.
      final sunday = DateTime(2026, 10, 11);
      expect(startOfWeek(sunday), DateTime(2026, 10, 11));
    });

    test('일요일이 아니면 그 주의 일요일로 되돌린다', () {
      // 2026-10-14는 수요일이다. 그 주의 일요일은 2026-10-11.
      final wednesday = DateTime(2026, 10, 14);
      expect(startOfWeek(wednesday), DateTime(2026, 10, 11));
    });

    test('시각 성분이 있어도 자정으로 정규화한다', () {
      final wednesdayWithTime = DateTime(2026, 10, 14, 15, 30);
      expect(startOfWeek(wednesdayWithTime), DateTime(2026, 10, 11));
    });

    test('미국 기준 일광절약시각 활성 기간의 토요일도 정확히 전주 일요일로 돌아간다', () {
      // 2026-03-14는 토요일이고, 미국은 그 주 이전인 2026-03-08에 이미
      // 봄철 시간 전환(스프링 포워드)을 거친 뒤다. Duration 기반 뺄셈이면
      // 전환으로 빠진 한 시간만큼 자정을 못 미쳐 전전날(토요일)로 잘못
      // 떨어질 수 있다 — 2026-03-08(일)이 정답이다.
      final saturday = DateTime(2026, 3, 14);
      expect(startOfWeek(saturday), DateTime(2026, 3, 8));
    });
  });

  group('addDays', () {
    test('달 경계를 넘어가도 맞는다', () {
      expect(addDays(DateTime(2026, 10, 30), 3), DateTime(2026, 11, 2));
    });

    test('음수를 주면 과거로 간다', () {
      expect(addDays(DateTime(2026, 11, 2), -3), DateTime(2026, 10, 30));
    });

    test('0을 주면 자정으로 정규화된 같은 날을 돌려준다', () {
      expect(addDays(DateTime(2026, 10, 14, 9, 0), 0), DateTime(2026, 10, 14));
    });

    test('미국 봄철 일광절약시각 전환일을 넘어가도 정확히 하루 뒤 자정이다', () {
      // 2026-03-08 미국 기준 DST 시작(새벽 2시->3시로 한 시간 건너뜀).
      // Duration(days: 1)로 더하면 그 한 시간이 모자라 자정을 못 넘기고
      // 23시에 멈춘다 — 날짜 자체가 2026-03-08로 남아 하루가 전진하지 않는다.
      expect(addDays(DateTime(2026, 3, 7), 1), DateTime(2026, 3, 8));
    });
  });

  group('addMonths', () {
    test('대상 달에 그 날짜가 있으면 날짜를 그대로 유지한다', () {
      expect(addMonths(DateTime(2026, 10, 15), 1), DateTime(2026, 11, 15));
      expect(addMonths(DateTime(2026, 10, 15), -1), DateTime(2026, 9, 15));
    });

    test('대상 달에 없는 날짜는 그 달의 마지막 날로 클램프한다', () {
      // 클램프가 없으면 DateTime(2026, 11, 31) = 12월 1일 — 11월을 건너뛴다.
      expect(addMonths(DateTime(2026, 10, 31), 1), DateTime(2026, 11, 30));
      // 클램프가 없으면 DateTime(2026, 9, 31) = 10월 1일 — 달이 안 바뀐다.
      expect(addMonths(DateTime(2026, 10, 31), -1), DateTime(2026, 9, 30));
      expect(addMonths(DateTime(2026, 3, 31), 1), DateTime(2026, 4, 30));
      expect(addMonths(DateTime(2026, 5, 31), -1), DateTime(2026, 4, 30));
    });

    test('2월은 윤년 규칙대로 28일/29일로 클램프한다', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2024, 1, 31), 1), DateTime(2024, 2, 29));
      // 100으로 나뉘고 400으로는 안 나뉘는 해는 윤년이 아니다.
      expect(addMonths(DateTime(2100, 1, 31), 1), DateTime(2100, 2, 28));
      expect(addMonths(DateTime(2000, 1, 31), 1), DateTime(2000, 2, 29));
    });

    test('연 경계를 넘어가도 맞는다', () {
      expect(addMonths(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 31));
      expect(addMonths(DateTime(2026, 1, 31), -1), DateTime(2025, 12, 31));
      expect(addMonths(DateTime(2026, 5, 15), 12), DateTime(2027, 5, 15));
      expect(addMonths(DateTime(2026, 5, 15), -12), DateTime(2025, 5, 15));
    });

    test('0을 주면 자정으로 정규화된 같은 날을 돌려준다', () {
      expect(addMonths(DateTime(2026, 10, 14, 9, 0), 0), DateTime(2026, 10, 14));
    });

    test('일광절약시각 전환을 품은 구간도 자정이 밀리지 않는다', () {
      // 2026-11-01 미국 DST 해제(새벽 2시->1시)가 10/31~11/30 구간 안에 있다.
      expect(addMonths(DateTime(2026, 10, 31), 1), DateTime(2026, 11, 30));
      // 2026-03-08 미국 DST 시작(새벽 2시->3시)이 2/28~3/28 구간 안에 있다.
      expect(addMonths(DateTime(2026, 2, 28), 1), DateTime(2026, 3, 28));
      // 모든 결과는 정확히 자정이다 — 전환 구간에서 시각이 남으면 깨진다.
      for (final m in [-13, -1, 0, 1, 13]) {
        final r = addMonths(DateTime(2026, 3, 8), m);
        expect(r.hour, 0, reason: 'months=$m');
        expect(r.minute, 0, reason: 'months=$m');
        expect(r.second, 0, reason: 'months=$m');
      }
    });
  });
}
