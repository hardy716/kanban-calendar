/// 순수 Dart 날짜 헬퍼. import가 한 줄도 없다 — 그게 이 파일의 존재 이유다.
///
/// `ui/core/ui/dates.dart`에 있던 것들이 여기로 내려왔다. 그 파일은
/// `DateUtils.dateOnly` 한 줄 때문에 `package:flutter/material.dart`를
/// import했고, 그래서 `domain/`에서 쓸 수 없었다(domain이 위젯 패키지와 ui
/// 레이어에 동시에 묶인다). 그 결과 같은 주 시작 공식이 세 곳에 복제됐다 —
/// `startOfWeek`, `bar_layout.dart`의 `monthWeekRows`, 그리고
/// `calendar_rows_use_case.dart`의 `_startOfWeek`. 세 식이 어긋나면 달력이
/// 조용히 틀린 주를 그린다(예외도, 빨간 테스트도 없이).
///
/// `DateUtils.dateOnly(d)`는 `DateTime(d.year, d.month, d.day)`와 글자 그대로
/// 같은 일을 한다. 그 세 줄을 직접 들고 있기로 하면 Flutter 의존이 사라지고,
/// `domain/`·`ui/`·`features/`가 같은 한 벌을 쓴다. 그래서 이 파일은
/// `ui/core/ui/`가 아니라 `utils/`에 있다.
///
/// Flutter 선택기의 계약을 다루는 `PickerDateWindow`만 `ui/core/ui/dates.dart`
/// 에 남았다 — 코드 수준에서는 그것도 순수하지만, `showDatePicker`가 없는
/// 레이어에서 쓸 일이 없다.
library;

/// [DateTime]에서 시각 성분을 버린다. `DateUtils.dateOnly`와 같은 식이다.
///
/// 달력 계산의 모든 입구가 이것을 거친다 — 자정으로 정규화해 두지 않으면
/// [addDays] 누적에 시각 드리프트가 섞인다. Firestore에서 읽은 값은 자정으로
/// 정규화돼 있다는 보장이 없어서(다이얼로그를 거친 값만 정규화된다) 더욱 그렇다.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 두 날짜가 같은 날인지. `DateUtils.isSameDay`와 같은 식이다(둘 다
/// non-null인 경우만 다룬다).
bool isSameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// [year]년 [month]월의 날수. `DateUtils.getDaysInMonth`와 같은 식이다 —
/// 다음 달 0일은 이번 달 마지막 날로 정규화된다.
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// 카드와 칩에 쓰는 짧은 날짜 표기. 예: `10/9`
///
/// 태스크 다이얼로그는 입력란이라 전체 날짜(`yyyy-MM-dd`)를 쓴다 — 의도된 차이다.
String shortDate(DateTime d) => '${d.month}/${d.day}';

/// 양 끝을 포함하는 일수. `10/12 ~ 10/15`는 4일이다.
///
/// 로컬 자정끼리 difference를 쓰면 일광절약시각 전환이 끼인 구간에서 23시간
/// 또는 25시간이 나와 inDays가 하루 어긋난다. UTC로 옮겨 계산한다.
int inclusiveDayCount(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays + 1;
}

/// 날짜 범위 필터 바에 표시하는 라벨. 예: `10/12 - 10/15 (4days)`
///
/// 한쪽만 지정된 범위는 현재 UI로 만들 수 없지만(showDateRangePicker가 항상
/// 양 끝을 돌려준다) 모델이 허용하므로 표기를 정의해 둔다.
String dateRangeLabel(DateTime? from, DateTime? to) {
  if (from != null && to != null) {
    final days = inclusiveDayCount(from, to);
    return '${shortDate(from)} - ${shortDate(to)} '
        '($days${days == 1 ? 'day' : 'days'})';
  }
  if (to != null) return '~ ${shortDate(to)}';
  if (from != null) return '${shortDate(from)} ~';
  return '';
}

/// 태스크 카드 배지에 쓰는 날짜 표기.
///
/// - 양쪽이 같은 날: `10/11` — `10/11 – 10/11`은 같은 말을 두 번 한다
/// - 양쪽이 다른 날: `10/11 – 10/15`
/// - 마감만: `~ 10/15` / 시작만: `10/11 ~` (열린 기간)
/// - 둘 다 없으면 null (배지를 그리지 않는다)
///
/// 같은 날 판정에 `==`를 쓰면 안 된다. Firestore에서 읽은 값은 자정으로
/// 정규화돼 있다는 보장이 없어서(다이얼로그를 거친 값만 정규화된다)
/// `10/11 09:00`과 `10/11 00:00`이 다른 값이 된다. 연·월·일만 비교한다
/// ([isSameDate]).
String? taskDateLabel(DateTime? start, DateTime? due) {
  if (start == null && due == null) return null;

  if (start != null && due != null) {
    if (isSameDate(start, due)) return shortDate(start);
    return '${shortDate(start)} – ${shortDate(due)}';
  }
  if (due != null) return '~ ${shortDate(due)}';
  return '${shortDate(start!)} ~';
}

/// 월 이름 전체 영문 표기. `intl`은 `pubspec.yaml`에 선언되지 않은 전이
/// 의존성이라(`pubspec.lock`에만 있음) import하면 `depend_on_referenced_packages`
/// 린트에 걸린다. 달력 헤더 하나 때문에 패키지 의존성을 늘리기보다 상수
/// 배열로 손수 적는다.
const _monthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// 주차 이름(영문 3글자) 약어. 인덱스는 `DateTime.weekday % 7`과 맞춘다 —
/// Dart의 weekday는 월요일=1..일요일=7이라 7 % 7 == 0이 일요일 자리다.
const _weekdayAbbrevsBySundayIndex = <String>[
  'Sun',
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
];

/// 달력 헤더에 쓰는 '월 연도' 표기. 예: `October 2026`
String monthYearLabel(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

/// [weekday]는 `DateTime.weekday`(월요일=1..일요일=7) 값을 받아 영문 3글자
/// 약어를 돌려준다. 요일 헤더 한 줄을 그릴 때 `DateTime` 인스턴스 없이도
/// 쓸 수 있도록 int를 그대로 받는다.
String weekdayAbbrev(int weekday) =>
    _weekdayAbbrevsBySundayIndex[weekday % 7];

/// 요일 이름(영문) 전체. 인덱스는 [_weekdayAbbrevsBySundayIndex]와 같은
/// `DateTime.weekday % 7` 규칙을 맞춘다 — 일요일 자리가 0이다.
const _weekdayNamesBySundayIndex = <String>[
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

/// day 모드 헤더에 쓰는 전체 날짜 표기. 예: `Friday, October 23, 2026`
///
/// [_monthNames] 위 dartdoc과 같은 이유로 `intl`을 쓰지 않는다 — 요일 전체
/// 이름도 상수 배열([_weekdayNamesBySundayIndex])로 손수 적는다. 인덱싱은
/// [weekdayAbbrev]와 같은 `DateTime.weekday % 7` 규칙을 그대로 따른다.
String fullDateLabel(DateTime d) {
  final weekdayName = _weekdayNamesBySundayIndex[d.weekday % 7];
  final monthName = _monthNames[d.month - 1];
  return '$weekdayName, $monthName ${d.day}, ${d.year}';
}

/// [date]가 속한 주의 일요일(그 주의 첫날)을 돌려준다. 시각 성분은 버린다 —
/// 달력 그리드는 날짜 단위로만 동작하므로 자정으로 정규화해 둬야 이후
/// [addDays] 누적이 시각 드리프트 없이 맞아 들어간다.
///
/// `weekday % 7`로 일요일을 0, 월요일을 1, ..., 토요일을 6으로 눈금을 다시
/// 매긴 뒤 그만큼 뒤로 물러난다. 월 그리드 계산(이번 달 1일이 속한 주의
/// 일요일 찾기)이 이 정확한 공식에 의존하므로 임의로 다른 식(예:
/// `(weekday - 7) % 7`)으로 바꾸면 안 된다.
///
/// 이 식의 **유일한** 구현 자리다. 달력의 month 그리드([monthWeekRows])와
/// week 창(`CalendarRowsUseCase`)이 모두 이 함수를 부른다 — 한때 세 곳에
/// 복제돼 있었고, 어긋나면 week 뷰와 month 뷰의 줄 경계가 맞지 않는다.
DateTime startOfWeek(DateTime date) {
  final day = dateOnly(date);
  return DateTime(day.year, day.month, day.day - (day.weekday % 7));
}

/// [date]에 [days]일을 더한다(음수면 뺀다). 달력 그리드를 한 칸씩 전진하며
/// 채우는 용도라 달·연 경계를 신경 쓸 필요 없이 `DateTime` 생성자 형태면
/// 충분하다 — `Duration` 가산은 경과 시간(정확히 N*24시간)을 더하는 것이라
/// 구간에 일광절약시각 전환이 끼면 시계가 한 시간 밀리거나 당겨져 자정을
/// 지나치거나 못 미쳐 날짜 자체가 틀어진다. 반대로 `DateTime(y, m, d + n)`은
/// 경과 시간이 아니라 연·월·일 필드를 직접 조립하는 것이고, 생성자가
/// 범위를 벗어난 day 값(음수 포함)을 인접한 달·해로 정확히 정규화해 주므로
/// 그 구간에 일광절약시각 전환이 있어도 무관하다.
DateTime addDays(DateTime date, int days) {
  final d = dateOnly(date);
  return DateTime(d.year, d.month, d.day + days);
}

/// [date]에 [months]개월을 더한다(음수면 뺀다). 날짜 성분이 대상 달에 없으면
/// 그 달의 마지막 날로 클램프한다 — 10월 31일의 한 달 뒤는 11월 30일이다.
///
/// 클램프가 없으면 안 되는 이유: `DateTime(y, m + n, d)`는 **month의** 범위
/// 초과만 정규화하고 **day는** 정규화하지 않은 채 다음 달로 넘쳐 흐른다.
/// `DateTime(2026, 11, 31)`은 12월 1일이 되므로 10월 31일에서 "다음 달"을
/// 누르면 11월을 건너뛰고 12월이 나온다. 반대 방향은 `DateTime(2026, 9, 31)`이
/// 10월 1일이 되어 달이 아예 바뀌지 않는다. 둘 다 기준 날짜가 대상 달의 길이를
/// 넘을 때만 터지므로 28일 이하에 테스트하면 영원히 안 보인다.
///
/// [addDays]와 같은 이유로 `Duration` 가산을 쓰지 않는다 — 경과 시간을 더하는
/// 연산이라 일광절약시각 전환이 끼인 구간에서 자정을 지나치거나 못 미친다.
DateTime addMonths(DateTime date, int months) {
  final d = dateOnly(date);
  // day를 1로 둔 채 month만 옮긴다. 생성자가 month의 범위 초과(0, 13 등)를
  // 인접한 해로 정규화해 주므로 연 경계를 손수 계산하지 않는다.
  final firstOfTarget = DateTime(d.year, d.month + months);
  final lastDay = daysInMonth(firstOfTarget.year, firstOfTarget.month);
  return DateTime(
    firstOfTarget.year,
    firstOfTarget.month,
    d.day < lastDay ? d.day : lastDay,
  );
}
