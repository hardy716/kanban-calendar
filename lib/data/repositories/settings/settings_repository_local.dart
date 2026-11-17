import 'package:logging/logging.dart';

import '../../../utils/app_error.dart';
import '../../../utils/result.dart';
import '../../services/shared_preferences_service.dart';
import 'settings_repository.dart';

/// [SettingsRepository]의 로컬 저장소 구현.
///
/// 이 클래스의 전부는 **키 이름**과 **실패를 Result로 바꾸는 일**이다.
/// Service는 키를 모르고, ViewModel은 저장소를 모른다.
class SettingsRepositoryLocal implements SettingsRepository {
  SettingsRepositoryLocal({required SharedPreferencesService preferences})
      : _preferences = preferences;

  /// 점으로 이름 공간을 나눈다 — 설정이 늘어도 `settings.`만 보면 된다.
  static const String _darkModeKey = 'settings.darkMode';
  static const String _localeKey = 'settings.localeCode';

  final SharedPreferencesService _preferences;
  final Logger _log = Logger('SettingsRepositoryLocal');

  @override
  bool? get darkMode => _preferences.getBool(_darkModeKey);

  @override
  Future<Result<void>> setDarkMode(bool value) async {
    try {
      final written = await _preferences.setBool(_darkModeKey, value);
      if (!written) {
        // 플랫폼 채널이 실패를 예외가 아니라 false로 돌려준다. 여기서
        // 삼키면 "저장했다"고 말한 뒤 다음 실행에서 조용히 되돌아간다.
        _log.warning('setDarkMode($value) returned false');
        return Result.error(
          Unexpected(
            Exception('failed to persist settings.darkMode'),
            StackTrace.current,
          ),
        );
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('setDarkMode($value) failed', e, s);
      return Result.error(e);
    }
  }

  @override
  String? get localeCode => _preferences.getString(_localeKey);

  @override
  Future<Result<void>> setLocaleCode(String value) async {
    try {
      final written = await _preferences.setString(_localeKey, value);
      if (!written) {
        _log.warning('setLocaleCode($value) returned false');
        return Result.error(
          Unexpected(
            Exception('failed to persist settings.localeCode'),
            StackTrace.current,
          ),
        );
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('setLocaleCode($value) failed', e, s);
      return Result.error(e);
    }
  }
}
