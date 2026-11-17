import 'package:timeago/timeago.dart' as timeago;

/// `timeago`에 한국어 메시지를 등록한다.
///
/// `timeago`는 자체 로케일 테이블을 들고 있고 기본으로 영어만 올라와 있다.
/// 등록하지 않은 로케일로 `format(date, locale: 'ko')`를 부르면 그대로
/// **던진다** — 보드 카드의 "3일 전"이 화면 하나를 통째로 깨뜨린다.
///
/// 영어는 등록하지 않는다. `timeago`의 기본값이고, 다시 등록하면 같은
/// 테이블에 같은 것을 덮어쓰는 일만 한다.
///
/// [MyApp]의 initState에서 한 번 부른다. `main()`이 아니라 거기인 이유는
/// 엔트리포인트가 둘(`main.dart`·`main_demo.dart`)이고 둘 다 같은 앱
/// 루트를 쓰기 때문이다 — 각 `main()`에 적으면 데모 쪽을 잊는다.
void registerTimeagoLocales() {
  timeago.setLocaleMessages('ko', timeago.KoMessages());
}
