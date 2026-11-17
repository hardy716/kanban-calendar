import 'package:timeago/timeago.dart' as timeago;

import 'generated/app_localizations.dart';

/// 언어 코드별 `timeago` 메시지. 상대 시각("5일 전")이 여기서 나온다.
///
/// **ARB와 따로 노는 둘째 번역 테이블이다.** `timeago`는 자기 패키지 안에
/// 로케일 테이블을 들고 있어서, 화면 문구를 아무리 ARB로 모아도 이 한 줄은
/// 거기 들어오지 않는다. 그래서 파일을 따로 둔다 — 언어를 추가하는 사람이
/// `arb/`만 보고 끝내면 안 된다는 사실이 보여야 한다.
///
/// **누락은 조용하다.** 등록하지 않은 로케일로 `format(date, locale: 'ja')`를
/// 부르면 `timeago`는 던지지 않는다. 콘솔에 경고 한 줄을 찍고 영어로
/// 폴백한다(`timeago.dart`의 `_lookupMessagesMap[_locale] ?? EnMessages()`).
/// 릴리스 빌드에서 그 줄을 볼 사람은 없으므로, 증상은 "일본어 화면의 카드에만
/// '5 days ago'가 남는 것" 하나다. 실제로 그 일이 났다 — 태스크 카드에
/// `locale:`을 넘기지 않아 한국어 화면에 영문 시각이 남았고, 브라우저에서
/// 눈으로 보고서야 찾았다.
///
/// 그래서 [AppLocalizations.supportedLocales]와 이 표가 어긋나지 않는지를
/// `test/ui/core/localization_test.dart`가 검사한다. 표를 공개하는 이유가
/// 그것이다 — 등록 함수만 있으면 밖에서 확인할 길이 없다.
///
/// 영어도 적는다. `timeago`의 기본값이라 등록하지 않아도 동작하지만, 적어
/// 두지 않으면 위 검사가 영어를 누락으로 읽는다. 기본값에 기대는 것과
/// 빠뜨린 것은 코드만 봐서는 구별되지 않는다.
final timeagoMessagesByLanguageCode = <String, timeago.LookupMessages>{
  'en': timeago.EnMessages(),
  'ko': timeago.KoMessages(),
};

/// [timeagoMessagesByLanguageCode]를 `timeago`에 올린다.
///
/// `MyApp`의 initState에서 한 번 부른다. `main()`이 아니라 거기인 이유는
/// 엔트리포인트가 둘(`main.dart`·`main_demo.dart`)이고 둘 다 같은 앱 루트를
/// 쓰기 때문이다 — 각 `main()`에 적으면 데모 쪽을 잊는다.
void registerTimeagoLocales() =>
    timeagoMessagesByLanguageCode.forEach(timeago.setLocaleMessages);
