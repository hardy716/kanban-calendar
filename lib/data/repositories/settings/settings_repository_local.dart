import 'package:logging/logging.dart';

import '../../../domain/models/filter/period_scope.dart';
import '../../../domain/models/group/board_scope.dart';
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
  static const String _periodUnitKey = 'settings.periodUnit';
  static const String _selectedBoardScopeKey = 'settings.selectedBoardScope';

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

  @override
  PeriodUnit? get periodUnit {
    final raw = _preferences.getString(_periodUnitKey);
    if (raw == null) return null;
    // 모르는 값에 던지지 않는다 — 구버전이 쓴 값이나 손으로 고친 값이
    // 앱을 못 뜨게 만들면 안 된다.
    for (final unit in PeriodUnit.values) {
      if (unit.name == raw) return unit;
    }
    return null;
  }

  @override
  Future<Result<void>> setPeriodUnit(PeriodUnit value) async {
    try {
      final written = await _preferences.setString(_periodUnitKey, value.name);
      if (!written) {
        _log.warning('setPeriodUnit($value) returned false');
        return Result.error(
          Unexpected(
            Exception('failed to persist settings.periodUnit'),
            StackTrace.current,
          ),
        );
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('setPeriodUnit($value) failed', e, s);
      return Result.error(e);
    }
  }

  @override
  BoardScope? get selectedBoardScope {
    final raw = _preferences.getString(_selectedBoardScopeKey);
    // "고른 적 없음"과 "고른 값이 깨졌음"을 가른다. 전자는 null로
    // 돌려줘야 UI가 자기 기본값을 쓸 수 있고(`localeCode`와 같은 규율),
    // 후자는 boardScopeFromStorage가 My로 떨어뜨린다.
    if (raw == null) return null;
    return boardScopeFromStorage(raw);
  }

  @override
  Future<Result<void>> setSelectedBoardScope(BoardScope scope) async {
    try {
      // 지우는 경로가 없다 — My도 이제 명시적인 값(`MyScope`)이라
      // "저장값 없음"으로 표현하지 않는다.
      final written = await _preferences.setString(
        _selectedBoardScopeKey,
        scope.toStorage(),
      );
      if (!written) {
        _log.warning('setSelectedBoardScope($scope) returned false');
        return Result.error(
          Unexpected(
            Exception('failed to persist settings.selectedBoardScope'),
            StackTrace.current,
          ),
        );
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('setSelectedBoardScope($scope) failed', e, s);
      return Result.error(e);
    }
  }
}
