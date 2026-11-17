import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/settings/settings_repository.dart';
import '../../../utils/result.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 앱 전체가 공유하는 언어 상태.
///
/// [ThemeViewModel]과 같은 모양이고 같은 이유로 존재한다 — 화면 하나에 묶이지
/// 않는 UI 상태라, 라우터가 아니라 `config/dependencies.dart`에서 만든다.
///
/// **"고른 적 없음"을 null로 표현한다.** 그래야 기기 언어를 따라가는 상태와
/// 사용자가 영어를 고른 상태를 구분할 수 있다. 여기서 기본값을 'en'으로
/// 정해 버리면 한국어 기기가 영어로 뜬다.
class LocaleViewModel extends ChangeNotifier {
  LocaleViewModel({required SettingsRepository settingsRepository})
      : _settingsRepository = settingsRepository {
    // 생성자에서 읽는다 — 첫 프레임부터 올바른 언어로 그려야 깜빡임이 없다.
    final saved = settingsRepository.localeCode;
    if (saved != null && _isSupported(saved)) {
      _locale = Locale(saved);
    }
  }

  final SettingsRepository _settingsRepository;
  final _log = Logger('LocaleViewModel');

  Locale? _locale;

  /// `MaterialApp.locale`에 그대로 넘긴다. **null이면 기기 설정을 따른다.**
  Locale? get locale => _locale;

  static bool _isSupported(String code) =>
      AppLocalizations.supportedLocales.any((l) => l.languageCode == code);

  /// 한국어와 영어를 오간다.
  ///
  /// [current]는 지금 화면에 실제로 그려지고 있는 로케일이다 — 아직 고른 적이
  /// 없으면 [locale]이 null이라, 기기가 무엇으로 그리고 있는지는 화면만 안다.
  /// 그것을 받지 않으면 첫 토글이 엉뚱한 방향으로 간다.
  Future<void> toggle(Locale current) async {
    final next = current.languageCode == 'ko' ? 'en' : 'ko';
    await select(next);
  }

  Future<void> select(String code) async {
    if (!_isSupported(code)) return;

    _locale = Locale(code);
    notifyListeners();

    // 저장에 실패해도 이번 세션의 전환은 되돌리지 않는다 — 사용자가 방금
    // 누른 것을 무르는 쪽이 더 나쁘다. 다음 실행에서 되돌아갈 뿐이다.
    final result = await _settingsRepository.setLocaleCode(code);
    if (result case Error(:final error)) {
      _log.warning('언어를 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
    }
  }
}
