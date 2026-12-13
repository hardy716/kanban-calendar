import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `SharedPreferences`를 얻는 방법. 테스트가 실패를 주입하는 이음새다.
typedef PreferencesLoader = Future<SharedPreferences> Function();

/// `shared_preferences`를 감싼다.
///
/// 공식 가이드의 Service다 — 상태를 갖지 않고, 도메인을 모르며, 키 이름도
/// 정하지 않는다. 키와 기본값은 Repository의 몫이다.
///
/// [SharedPreferences] 인스턴스를 생성자로 받는 이유는 그것을 얻는 일이
/// 비동기이기 때문이다(`SharedPreferences.getInstance()`). 생성자 안에서
/// 기다릴 수 없으니 `main()`이 한 번 얻어 넘긴다 — 그 덕에 읽기가 동기가
/// 되고, 앱이 뜨는 첫 프레임부터 저장된 값으로 그릴 수 있다. 비동기로
/// 읽었다면 기본 테마로 한 프레임 그린 뒤 저장된 테마로 바뀌는 깜빡임이
/// 생긴다.
class SharedPreferencesService {
  SharedPreferencesService(SharedPreferences preferences)
      : _prefs = preferences;

  /// 저장소를 열지 못했을 때의 상태. 읽기는 전부 null, 쓰기는 전부 실패다.
  ///
  /// [SettingsRepository]가 이미 그 둘을 다룰 줄 안다 — null은 "저장된 적
  /// 없음"이고, 쓰기 실패는 `Result.error`로 올라가 로그에 남는다. 그래서
  /// 앱은 저장소 없이도 **기본값으로 멀쩡히 뜬다**.
  SharedPreferencesService.unavailable() : _prefs = null;

  /// 저장소를 열되, **실패해도 앱을 세우지 않는다.**
  ///
  /// `main()`이 `runApp` 전에 부르는 자리라 여기서 던지면 화면이 아예 뜨지
  /// 않는다 — 사용자는 까만 창을 본다. 테마 하나 때문에 앱 전체를 잃는 것은
  /// 맞바꿀 가치가 없으므로, 실패하면 [unavailable]로 떨어뜨리고 로그만
  /// 남긴다. 그 실행에서 테마는 기본값이 되고 토글은 저장되지 않는다.
  static Future<SharedPreferencesService> load({
    PreferencesLoader? loader,
  }) async {
    try {
      return SharedPreferencesService(
        await (loader ?? SharedPreferences.getInstance)(),
      );
    } on Exception catch (e, s) {
      _log.warning('로컬 저장소를 열지 못했다 — 설정 없이 기본값으로 시작한다',
          e, s);
      return SharedPreferencesService.unavailable();
    }
  }

  static final Logger _log = Logger('SharedPreferencesService');

  /// 저장소를 열지 못했으면 null이다.
  final SharedPreferences? _prefs;

  /// 저장된 적이 없으면 null. "없음"과 "false"를 호출부가 구별할 수 있어야
  /// 기본값을 Repository/ViewModel이 정할 수 있다.
  bool? getBool(String key) => _prefs?.getBool(key);

  /// 디스크 쓰기가 실패하면 false. 던지지 않는다 — 플랫폼 채널 실패는
  /// 예외가 아니라 반환값으로 온다.
  Future<bool> setBool(String key, bool value) async =>
      await _prefs?.setBool(key, value) ?? false;

  String? getString(String key) => _prefs?.getString(key);

  /// 쓰지 못하면 **false**를 돌려준다 — 던지지 않는다. 저장소를 열지 못한
  /// 상태([unavailable])에서도 같은 값이 나오므로 호출부가 분기하지 않는다.
  Future<bool> setString(String key, String value) async =>
      await _prefs?.setString(key, value) ?? false;

  /// 저장된 값을 지운다. 키가 없었어도 `shared_preferences`는 true를
  /// 돌려준다 — "지울 것이 있었는가"가 아니라 "지금 없는 상태인가"를
  /// 묻는 연산이라서다. 그래서 호출부(`SettingsRepository`의
  /// `selectedGroupId`처럼 null로 되돌리는 설정)는 이 반환값을 "성공적으로
  /// 없앴다"로 그대로 읽으면 된다.
  Future<bool> remove(String key) async => await _prefs?.remove(key) ?? false;
}
