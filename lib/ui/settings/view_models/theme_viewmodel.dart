import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/settings/settings_repository.dart';
import '../../../utils/result.dart';

/// 앱 테마 모드를 들고 있는 ViewModel.
///
/// 화면 하나에 묶이지 않는다 — 앱 전체가 하나를 공유하므로 라우터가 만들지
/// 않고 `config/dependencies.dart`의 `_sharedProviders`가 만든다(`lazy: false`:
/// 첫 프레임부터 올바른 테마로 그려야 깜빡임이 없다). 읽는 뷰는 `MyApp`과
/// AppBar의 [AppSettingsMenu]다.
///
/// 그래서 어느 화면의 `view_models/`도 아닌 `ui/settings/view_models/`에
/// 있다. 한때 `ui/core/themes/`에 있었는데, 그 디렉터리의 나머지는 전부
/// 테마 **데이터**(ThemeData·색·폰트)라서 저장소를 물고 상태를 들고 있는
/// `ChangeNotifier`가 섞이면 무엇을 담는 곳인지 흐려졌다. [LocaleViewModel]이
/// `ui/core/localization/`에서 같은 이유로 함께 나왔다.
///
/// 모드를 `AppThemeMode`라는 자체 enum이 아니라 [ThemeMode]로 들고 있는 이유는
/// 쓰는 곳이 `MaterialApp.themeMode` 하나뿐이어서다 — 중간 enum은 변환 한 겹만
/// 늘렸다. [ThemeMode.system]은 쓰지 않는다: [toggle]이 두 모드만 왕복하므로
/// 버튼 아이콘과 실제 테마가 어긋날 자리가 없다.
class ThemeViewModel extends ChangeNotifier {
  /// 저장된 값이 있으면 그것으로, 없으면 [_defaultDark]로 시작한다.
  ///
  /// 생성자에서 **동기로** 읽는다. 비동기로 읽으면 기본 테마로 한 프레임을
  /// 그린 뒤 저장된 테마로 바뀌어 눈에 보이는 깜빡임이 생긴다.
  /// [SettingsRepository.darkMode]가 동기인 이유가 이것이다.
  ThemeViewModel({required SettingsRepository settingsRepository})
      : _settings = settingsRepository,
        _themeMode = (settingsRepository.darkMode ?? _defaultDark)
            ? ThemeMode.dark
            : ThemeMode.light;

  /// 설정된 적이 없을 때의 테마. 기본값은 여기 한 곳에만 있다 —
  /// Repository는 "저장된 적 없음"을 null로 돌려줄 뿐 기본값을 모른다.
  static const bool _defaultDark = true;

  final SettingsRepository _settings;
  final Logger _log = Logger('ThemeViewModel');

  ThemeMode _themeMode;

  /// `MaterialApp.themeMode`에 그대로 들어간다.
  ThemeMode get themeMode => _themeMode;

  /// 토글 버튼이 아이콘과 툴팁을 고르는 데 쓴다.
  bool get isDark => _themeMode == ThemeMode.dark;

  /// 모드를 뒤집고, 바뀐 값을 저장한다.
  ///
  /// 화면은 저장을 기다리지 않는다 — 먼저 뒤집어 알리고, 쓰기는 그 뒤에
  /// 이어진다. 디스크 쓰기 한 번 때문에 버튼이 굳는 것이 더 나쁘다.
  ///
  /// [Command]로 감싸지 않은 이유도 같다. 사용자가 볼 running/error가 없다 —
  /// 저장이 실패해도 이번 실행의 테마는 이미 바뀌었고, 사용자가 할 수 있는
  /// 일은 없다. 다음 실행에서 되돌아갈 뿐이고 그 사실은 로그에 남는다.
  Future<void> toggle() async {
    _themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();

    final result = await _settings.setDarkMode(isDark);
    if (result case Error(:final error)) {
      _log.warning('테마를 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
    }
  }
}
