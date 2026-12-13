import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/settings/settings_repository.dart';
import '../../../domain/models/filter/period_scope.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';

/// 칸반과 달력이 함께 보는 기간 스코프.
///
/// `ThemeViewModel`·`LocaleViewModel`과 **같은 자리**다 — 앱 전역
/// `ChangeNotifier`에 `SettingsRepository`로 영속. 두 화면이 공유하므로
/// 어느 화면의 ViewModel도 주인이 될 수 없다. 한쪽이 들고 있으면 다른 쪽이
/// 거울처럼 따라가야 하고, 그러면 `date_range_filter_bar.dart`의 주석이
/// 기록한 바로 그 버그가 난다 — 바와 본문이 서로 다른 범위를 보게 된다.
///
/// 기간 **단위**가 Firestore가 아니라 기기에 사는 이유: 계정이 아니라 뷰
/// 취향이다. 폰에서는 주 단위로, 데스크톱에서는 월 단위로 보고 싶을 수
/// 있다.
///
/// 기간 **기준일**은 전혀 영속하지 않는다. 앱을 열었는데 지난달이 떠 있으면
/// 안 된다 — `CalendarViewModel`의 생성자가 `_anchor = _today`로 시작하는
/// 것과 같은 이유다.
class PeriodScopeViewModel extends ChangeNotifier {
  PeriodScopeViewModel({
    required SettingsRepository settingsRepository,
    DateTime? today,
  })  : _settings = settingsRepository,
        _today = dateOnly(today ?? DateTime.now()) {
    _scope = PeriodScope(
      // 기본값은 여기서 정한다 — Repository가 null을 주는 이유다. 월이
      // 기본인 것은 기존 달력의 기본값이 월이었기 때문이다.
      unit: _settings.periodUnit ?? PeriodUnit.month,
      // 기준일은 복원하지 않는다. 항상 오늘로 시작한다.
      anchor: _today,
    );
  }

  final SettingsRepository _settings;

  /// `DateTime.now()`를 코드 안에서 직접 읽으면 고정된 날짜로 테스트할 수가
  /// 없다. `CalendarViewModel._today`와 같은 규율이다.
  final DateTime _today;

  final Logger _log = Logger('PeriodScopeViewModel');

  late PeriodScope _scope;

  PeriodScope get scope => _scope;

  /// 테스트와 `goToToday`가 돌아갈 기준. 달력이 "오늘" 칩을 그리는 데도 쓴다.
  DateTime get today => _today;

  /// 단위를 바꾼다. **기준일은 그대로 둔다.**
  ///
  /// 한때 이 메서드가 기준일을 오늘로 되돌렸다 — "단위를 바꾸는 것은 지금을
  /// 다른 눈금으로 보겠다는 뜻"이라는 근거였는데, 그 근거가 틀렸다. 달력은
  /// 정확히 이 조작(눈금 전환)이 가장 자주 일어나는 화면이고, 사용자가
  /// 3월을 보던 중 주 단위로 바꾸면 기대하는 것은 "오늘이 든 주"가 아니라
  /// "3월 안의, 지금 보던 자리가 든 주"다. Google Calendar도 Apple
  /// Calendar도 똑같이 동작한다 — 단위 전환이 "오늘"을 말하는 제스처가
  /// 아니기 때문이다. "과거에 열려 있으면 안 된다"는 걱정은 이미 다른
  /// 두 자리가 책임진다: 기준일은 애초에 영속되지 않아 앱을 다시 켜면
  /// 항상 오늘에서 시작하고, "지금으로 돌아가기"는 [goToToday]가 명시적으로
  /// 맡는다. 그 둘이 있는데 여기서까지 기준일을 지우면 사용자가 방금
  /// 찾아간 자리를 이유 없이 잃는다.
  ///
  /// 이미 같은 단위면 아무것도 하지 않는다 — 저장도, 알림도. 화면이 이미
  /// 보여주고 있는 단위를 다시 고르는 것은 상태 변화가 아니다.
  Future<void> setUnit(PeriodUnit unit) async {
    if (_scope.unit == unit) return;

    _scope = _scope.copyWith(unit: unit);
    notifyListeners();

    final result = await _settings.setPeriodUnit(unit);
    // 저장 실패를 사용자에게 알리지 않는다 — 화면은 이미 바뀌었고, 다음
    // 실행에서 기본값으로 돌아갈 뿐이다. 테마·언어와 같은 처리다.
    if (result case Error(:final error)) {
      _log.warning('기간 단위를 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
    }
  }

  /// 앞뒤로 한 칸 움직인다. **저장하지 않는다** — 기준일은 애초에 영속
  /// 대상이 아니므로, 화살표를 누를 때마다 쓰는 것은 순수한 잡음이다.
  void shift(int direction) {
    _scope = _scope.shift(direction);
    notifyListeners();
  }

  /// 기준일만 오늘로 되돌린다. 단위는 그대로다.
  ///
  /// "지금으로 돌아가기"의 유일한 경로다 — [setUnit]은 더 이상 이 일을
  /// 대신하지 않는다(그 메서드의 dartdoc 참고).
  void goToToday() {
    _scope = _scope.copyWith(anchor: _today);
    notifyListeners();
  }

  /// 단위와 기준일을 **한 번에**, 둘 다 명시한 값으로 정한다.
  ///
  /// 달력에서 날짜를 탭해 일 모드로 들어가는 경로([CalendarViewModel.openDay])가
  /// 쓴다 — [setUnit]은 이제 기준일을 그대로 두므로(현재 앵커 유지) "탭한
  /// 그 날짜로 가고 싶다"는 요구와 맞지 않는다. 같은 단위를 유지한 채
  /// 기준일만 옮기는 경로([CalendarViewModel.focusDay])도 이것을 쓴다 —
  /// 단위·기준일이 항상 **하나의 scope 값**으로 같이 바뀌어야, 둘을 따로
  /// 대입할 때 생기는 "month 모드 + 옮겨진 날짜" 같은 중간 상태가 한
  /// 프레임도 그려지지 않는다.
  Future<void> focus({required PeriodUnit unit, required DateTime anchor}) async {
    _scope = PeriodScope(unit: unit, anchor: dateOnly(anchor));
    notifyListeners();

    final result = await _settings.setPeriodUnit(unit);
    // setUnit과 같은 처리다 — 저장 실패를 사용자에게 알리지 않는다.
    if (result case Error(:final error)) {
      _log.warning('기간 단위를 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
    }
  }
}
