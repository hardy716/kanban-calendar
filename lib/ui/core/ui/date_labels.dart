import 'package:intl/intl.dart';

import '../../../utils/dates.dart';
import '../localization/generated/app_localizations.dart';

/// 로케일에 따라 달라지는 날짜 표기.
///
/// `utils/dates.dart`에서 네 함수가 여기로 올라왔다. 그 파일은 import가 한
/// 줄도 없는 순수 날짜 **산술**이고 `domain/`이 그 전제에 기대는데
/// (`test/architecture`의 'domain/은 Flutter에 전이적으로도 의존하지 않는다'),
/// 월·요일 이름은 산술이 아니라 **번역**이다. 한때 그 파일이 영문 이름 상수
/// 배열 세 벌을 들고 있었던 이유는 "달력 헤더 하나 때문에 `intl` 의존성을
/// 늘리기보다"였다 — 그 전제는 `flutter_localizations`가 들어오면서 사라졌다.
/// `intl`은 이제 선언된 의존성이다.
///
/// 숫자만 쓰는 표기(`shortDate`의 `10/9`, `taskDateLabel`의 `10/11 – 10/15`)는
/// `utils/`에 남겼다. 번역할 것이 없고, 달력 산술 쪽에서도 쓴다.
///
/// 자리는 compass_app을 따랐다 — 거기도 `ui/core/ui/date_format_start_end.dart`
/// 가 `intl`의 `DateFormat`을 직접 쓴다.
///
/// **로케일 문자열은 호출하는 쪽이 넘긴다.** `Intl.defaultLocale`에 기대지
/// 않는다 — 그 전역값은 지금 화면이 어떤 언어로 그려지는지와 무관하게
/// 남아 있을 수 있고, 언어를 전환해도 날짜만 옛 언어로 남는 버그가 된다.
/// 호출부는 `Localizations.localeOf(context).toLanguageTag()`를 넘긴다.
/// 로케일별 심볼은 `GlobalMaterialLocalizations.delegate`가 등록한다.

/// 달력 헤더에 쓰는 '월 연도' 표기. en `October 2026` / ko `2026년 10월`
String monthYearLabel(DateTime date, String locale) =>
    DateFormat.yMMMM(locale).format(date);

/// 월 이름만, 연도 없이. en `Oct` / ko `10월`
///
/// 년 뷰의 미니 월 머리글이 쓴다 — 12개를 한 화면에 늘어놓는 자리라
/// [monthYearLabel]처럼 매번 연도를 반복하면("2026년 1월", "2026년 2월", ...)
/// 좁은 폭에서 읽기도 전에 칸이 넘친다. 같은 화면 어딘가(스코프 바)에 이미
/// 연도가 한 번 떠 있으므로 열두 번 반복할 이유가 없다.
String monthAbbrev(DateTime date, String locale) =>
    DateFormat.MMM(locale).format(date);

/// 요일 약어. en `Sun` / ko `일`
///
/// [weekday]는 `DateTime.weekday`(월=1..일=7)를 받지만, 달력 그리드가
/// 요일 머리글 한 줄을 그릴 때 쓰는 **일요일=0 인덱스**(0..6)도 그대로
/// 받는다. 둘 다 `% 7`로 같은 자리에 떨어지기 때문이다 — 7 % 7 == 0이
/// 일요일이다. `DateTime` 인스턴스 없이도 쓸 수 있어야 해서 int를 받는다.
///
/// 그래서 실제 날짜가 필요하다. 알려진 일요일에서 그만큼 더해 하루를
/// 만든 뒤 포맷한다 — 연·월·일이 무엇인지는 결과에 영향이 없다.
String weekdayAbbrev(int weekday, String locale) =>
    DateFormat.E(locale).format(addDays(_knownSunday, weekday % 7));

/// 2024-01-07은 일요일이다. [weekdayAbbrev]의 기준점일 뿐이고 다른 뜻은 없다.
final _knownSunday = DateTime(2024, 1, 7);

/// day 모드 헤더에 쓰는 전체 날짜.
/// en `Friday, October 23, 2026` / ko `2026년 10월 23일 금요일`
///
/// 어순까지 로케일마다 다르다. 그래서 조각을 모아 붙이지 않고
/// `DateFormat`에 패턴 하나로 맡긴다 — 손으로 이으면 영어 어순이 한국어에
/// 그대로 새어 나간다(`금요일, 10월 23, 2026`).
String fullDateLabel(DateTime date, String locale) =>
    DateFormat.yMMMMEEEEd(locale).format(date);

/// 태스크 창의 날짜 칸에 표시하는 날짜.
/// en `10/15/2026` / ko `2026. 10. 15.`
///
/// 한때 이 자리는 연·월·일을 손으로 이어 붙여 `2026-10-15`를 냈다. 번역할
/// 글자가 없어 i18n 작업에서 눈에 띄지 않았지만, 앱 안에서 **혼자 로케일을
/// 무시하는 표기**였다.
///
/// [shortDate]`(10/15)`를 쓰지 않는 이유는 연도다. 카드 배지는 눈앞의
/// 일정이라 연도를 생략해도 되지만, 이 칸은 **방금 고른 값을 확인하는
/// 자리**라 내년 마감이 올해처럼 보이면 안 된다.
///
/// [fullDateLabel] 계열의 철자 형태(`DateFormat.yMMMd` → `Oct 15, 2026` /
/// `2026년 10월 15일`)도 아니다. **재 봤더니 폰에서 두 줄로 꺾인다** —
/// 좁은 폭에서 날짜 칸은 다이얼로그 전체 폭을 쓰는데, 거기서 글자에 남는
/// 자리는 320px에서 124px·390px에서 194px이고 `yMMMd`는 영어 198px,
/// 한국어 214.5px를 요구한다. 칸 높이가 24에서 48로 뛰면, 가뜩이나 아래가
/// 잘리는 창에서 날짜 행이 더 밀려난다.
///
/// 그래서 숫자 형태에 연도만 더한 `yMd`를 쓴다. 옛 표기가 들어가던 자리에
/// 그대로 들어가면서 로케일을 따른다.
String numericDateLabel(DateTime date, String locale) =>
    DateFormat.yMd(locale).format(date);

/// 날짜 범위 필터 바의 라벨. en `10/12 - 10/15 (4 days)` / ko `10/12 - 10/15 (4일)`
///
/// 한쪽만 지정된 범위는 지금 UI로 만들 수 없지만(`showDateRangePicker`가
/// 항상 양 끝을 돌려준다) 모델이 허용하므로 표기를 정의해 둔다.
String dateRangeLabel(DateTime? from, DateTime? to, AppLocalizations l10n) {
  if (from != null && to != null) {
    final days = inclusiveDayCount(from, to);
    return '${shortDate(from)} - ${shortDate(to)} (${l10n.dayCount(days)})';
  }
  if (to != null) return '~ ${shortDate(to)}';
  if (from != null) return '${shortDate(from)} ~';
  return '';
}
