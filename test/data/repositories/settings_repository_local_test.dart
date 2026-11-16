// 로컬 저장소 구현이 [SettingsRepository] 계약을 지키는지 본다.
//
// 대역(settings_repository_test.dart)만으로는 부족하다 — 키 이름을 틀리거나
// 쓰기 실패를 삼켜도 대역 테스트는 초록이다. 여기서는 실제
// `SharedPreferences`(플랫폼 채널 mock)에 물려서 확인한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository_local.dart';
import 'package:kanban_board/data/services/shared_preferences_service.dart';
import 'package:kanban_board/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 저장소에 실제로 쓰이는 키. 이 문자열이 바뀌면 사용자의 기존 설정이
/// 조용히 사라지므로, 구현이 아니라 테스트가 따로 붙들고 있는다.
const _key = 'settings.darkMode';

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
}
