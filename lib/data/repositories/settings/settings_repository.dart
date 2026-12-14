import '../../../domain/models/filter/period_scope.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../utils/result.dart';

/// 기기에 남는 사용자 설정의 단일 진실.
///
/// 지금 담긴 것은 테마와 언어다. 계정이 아니라 **기기**에 묶인다 — 같은
/// 계정으로 다른 기기에 로그인해도 따라오지 않는다. 그래서 Firestore가
/// 아니라 로컬 저장소에 있고, ownerId를 받지 않는다.
///
/// 읽기가 동기인 것은 의도다. 구현체가 이미 메모리에 올라온 값을 읽으므로
/// 기다릴 것이 없고, 그래야 [ThemeViewModel]이 생성자에서 초기값을 정해
/// 첫 프레임부터 올바른 테마로 그릴 수 있다.
abstract class SettingsRepository {
  /// 다크 모드로 켤지. **저장된 적이 없으면 null**이다.
  ///
  /// 기본값을 여기서 정하지 않는다 — 기본 테마가 무엇인지는 UI의 결정이고,
  /// [ThemeViewModel]이 이미 그것을 알고 있다. 여기서도 정하면 기본값이
  /// 두 곳에 생겨 서로 어긋날 수 있다.
  bool? get darkMode;

  Future<Result<void>> setDarkMode(bool value);

  /// 사용자가 **직접 고른** 언어의 코드(`'ko'`·`'en'`). 고른 적이 없으면 null.
  ///
  /// null과 '기기 언어'를 구분하는 것이 중요하다 — null이면 기기 설정을
  /// 따라가고, 값이 있으면 기기 설정이 바뀌어도 그 선택을 유지한다. 여기서
  /// 기본값을 정하면 "고른 적 없음"을 표현할 수 없다.
  String? get localeCode;

  Future<Result<void>> setLocaleCode(String value);

  /// 사용자가 **직접 고른** 기간 단위. 고른 적이 없으면 null.
  ///
  /// [localeCode]와 같은 규율로 nullable이다 — 여기서 기본값을 정하면
  /// "고른 적 없음"을 표현할 수 없고, 기본값이 두 곳(여기와 ViewModel)에
  /// 생겨 서로 어긋날 수 있다. 기본이 무엇인지는 UI의 결정이다.
  ///
  /// **기준일은 담지 않는다.** 앱을 열었는데 지난달이 떠 있으면 안 되므로
  /// 매 실행 오늘로 리셋한다.
  PeriodUnit? get periodUnit;

  Future<Result<void>> setPeriodUnit(PeriodUnit value);

  /// 마지막으로 고른 보드 스코프. 고른 적이 없으면 null이다.
  ///
  /// **예전에는 `String? selectedGroupId`였고 null이 곧 My였다.** 전체가
  /// 생기면서 값 하나로 세 가지(전체·My·그룹)를 표현할 수 없게 되어
  /// [BoardScope]로 올렸다 — 그 타입의 머리말에 이유가 있다.
  ///
  /// 여기서의 null은 이제 "고른 적 없음" **하나만** 뜻한다. My는 더 이상
  /// 저장값의 부재가 아니라 [MyScope]라는 명시적인 값이다. 기본값은
  /// `localeCode`·[periodUnit]과 같은 규율로 UI가 정한다.
  BoardScope? get selectedBoardScope;

  Future<Result<void>> setSelectedBoardScope(BoardScope scope);
}
