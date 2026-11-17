// 위젯 테스트가 `MaterialApp`에 끼워 넣는 로컬라이제이션 배선.
//
// **왜 헬퍼인가.** `AppLocalizations.of(context)`는 `l10n.yaml`의
// `nullable-getter: false` 때문에 null을 돌려주지 않고 **단정 위반으로
// 터진다**. delegate를 빼먹은 테스트는 "문구가 다르다"가 아니라 위젯 트리가
// 세워지지도 않는 실패를 낸다 — 실제로 i18n을 넣은 직후 127개가 그렇게
// 깨졌다. 세 줄을 43곳에 손으로 적으면 다음에 추가되는 테스트가 그 셋 중
// 하나를 빠뜨리고, 그 실패는 원인이 보이지 않는다.
//
// **왜 `locale`을 고정하는가.** 고정하지 않으면 테스트가 도는 기기의 언어에
// 따라 기대 문구가 달라진다. 한국어 기기에서만 빨개지는 테스트는 CI에서
// 재현되지 않는다. 기존 테스트들의 기대값이 영문이므로 `en`으로 못박는다 —
// 한국어 문구를 보는 테스트는 `locale`을 직접 넘겨 덮어쓴다
// (`test/ui/core/date_labels_test.dart`가 그렇게 한다).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/settings/view_models/locale_viewmodel.dart';

import '../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

/// 앱이 `main.dart`에서 쓰는 것과 **같은** 목록이다.
///
/// Material·Widgets·Cupertino 셋을 모두 넣는다. Cupertino를 빼면 지원
/// 로케일이 완전하지 않다는 경고가 예외로 올라와 테스트가 실패한다(실제로
/// 그렇게 한 번 실패했다).
const appLocalizationsDelegatesForTest = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// 테스트가 기본으로 쓰는 로케일. 머리말 참고.
const testLocale = Locale('en');

/// 지원 로케일. 생성된 목록을 그대로 쓴다 — 테스트가 ARB와 어긋나지 않는다.
List<Locale> get supportedLocalesForTest => AppLocalizations.supportedLocales;

/// 화면을 세우는 테스트가 심어야 하는 [LocaleViewModel].
///
/// `ThemeToggleButton` 옆의 `LocaleToggleButton`이 `context.read`로 꺼내므로,
/// 언어를 건드리지 않는 테스트라도 AppBar를 세우는 순간 필요하다 —
/// 없으면 `ProviderNotFoundException`으로 화면이 아예 뜨지 않는다.
/// 테마 쪽이 똑같은 이유로 `_themeViewModel()`을 파일마다 두고 있는데,
/// 이것은 한 벌만 둔다.
///
/// 저장소는 비어 있다(`localeCode`가 null). 그래서 ViewModel의 `locale`도
/// null이고, 로케일은 `MaterialApp`에 넘긴 [testLocale]이 정한다 — 테스트가
/// 보는 언어를 결정하는 자리를 한 곳으로 모은다.
LocaleViewModel localeViewModelForTest() =>
    LocaleViewModel(settingsRepository: InMemorySettingsRepository());
