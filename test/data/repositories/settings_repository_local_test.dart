// 로컬 저장소 구현이 [SettingsRepository] 계약을 지키는지 본다.
//
// 대역(settings_repository_test.dart)만으로는 부족하다 — 키 이름을 틀리거나
// 쓰기 실패를 삼켜도 대역 테스트는 초록이다. 여기서는 실제
// `SharedPreferences`(플랫폼 채널 mock)에 물려서 확인한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository_local.dart';
import 'package:kanban_board/data/services/shared_preferences_service.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 저장소에 실제로 쓰이는 키. 이 문자열이 바뀌면 사용자의 기존 설정이
/// 조용히 사라지므로, 구현이 아니라 테스트가 따로 붙들고 있는다.
const _key = 'settings.darkMode';

/// periodUnit에 실제로 쓰이는 키. 위 [_key]와 같은 이유로 따로 붙들고 있는다.
const _periodUnitKey = 'settings.periodUnit';

/// selectedGroupId에 실제로 쓰이는 키. 위 [_key]와 같은 이유로 따로
/// 붙들고 있는다.
const _selectedGroupIdKey = 'settings.selectedGroupId';

Future<SettingsRepositoryLocal> _repository(
  Map<String, Object> initialValues,
) async {
  SharedPreferences.setMockInitialValues(initialValues);
  return SettingsRepositoryLocal(
    preferences: SharedPreferencesService(
      await SharedPreferences.getInstance(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('저장된 적이 없으면 null이다', () async {
    final repository = await _repository({});

    expect(repository.darkMode, isNull);
  });

  test('저장된 값을 읽는다', () async {
    expect((await _repository({_key: false})).darkMode, isFalse);
    expect((await _repository({_key: true})).darkMode, isTrue);
  });

  test('쓴 값이 즉시 읽힌다', () async {
    final repository = await _repository({});

    final result = await repository.setDarkMode(false);

    expect(result, isA<Ok<void>>());
    expect(repository.darkMode, isFalse);
  });

  test('약속한 키에 쓴다 — 키가 바뀌면 사용자 설정이 사라진다', () async {
    final repository = await _repository({});

    await repository.setDarkMode(false);

    // 구현을 거치지 않고 저장소를 직접 들여다본다.
    final raw = await SharedPreferences.getInstance();
    expect(
      raw.getBool(_key),
      isFalse,
      reason: '$_key가 아닌 다른 키에 썼다 — 기존 사용자의 설정이 '
          '다음 배포에서 초기화된다',
    );
  });

  test('고른 적 없으면 periodUnit은 null이다', () async {
    // null과 '월'을 구분하는 것이 중요하다 — 여기서 기본값을 정하면
    // "고른 적 없음"을 표현할 수 없고 기본값이 두 곳에 생긴다.
    // localeCode와 같은 규율이다.
    final repository = await _repository({});

    expect(repository.periodUnit, isNull);
  });

  test('고른 단위가 저장되고 읽힌다', () async {
    final repository = await _repository({});

    await repository.setPeriodUnit(PeriodUnit.week);

    expect(repository.periodUnit, PeriodUnit.week);
  });

  test('모르는 값이 저장돼 있으면 null로 읽는다', () async {
    // 구버전이 쓴 값이나 손으로 고친 값에 터지지 않는다.
    final repository = await _repository({_periodUnitKey: 'fortnight'});

    expect(repository.periodUnit, isNull);
  });

  test('고른 적 없으면 selectedGroupId는 null이다', () async {
    final repository = await _repository({});

    expect(repository.selectedGroupId, isNull);
  });

  test('고른 그룹 id가 저장되고 읽힌다', () async {
    final repository = await _repository({});

    await repository.setSelectedGroupId('g1');

    expect(repository.selectedGroupId, 'g1');
  });

  test('null을 쓰면 저장된 키 자체가 지워진다', () async {
    // 빈 문자열이 아니라 **키 제거**인지가 중요하다 — 빈 문자열로
    // 남으면 "고른 적 없음"과 구별이 안 돼 My로 떨어지는 계약은 같지만,
    // 다음에 저장소를 열어보는 사람(지원 로그 등)에게 거짓 흔적을 남긴다.
    final repository = await _repository({_selectedGroupIdKey: 'g1'});
    expect(repository.selectedGroupId, 'g1');

    final result = await repository.setSelectedGroupId(null);

    expect(result, isA<Ok<void>>());
    expect(repository.selectedGroupId, isNull);
    final raw = await SharedPreferences.getInstance();
    expect(raw.containsKey(_selectedGroupIdKey), isFalse);
  });
}
