// [SettingsRepository]의 **계약**을 검증한다.
//
// 여기 있는 [InMemorySettingsRepository]는 테스트용 대역이지만, 이 파일은
// 그 대역이 계약을 지키는지를 본다. 로컬 저장소 구현이 같은 계약을
// 지키는지는 settings_repository_local_test.dart가 실제
// `SharedPreferences`(mock initial values)에 물려 따로 확인한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/domain/models/group/board_scope.dart';
import 'package:kanban_board/utils/result.dart';

/// 메모리에 들고 있는 [SettingsRepository]. ViewModel 테스트가 쓴다.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository({
    bool? darkMode,
    String? localeCode,
    PeriodUnit? periodUnit,
    BoardScope? selectedBoardScope,
  })  : _darkMode = darkMode,
        _localeCode = localeCode,
        _periodUnit = periodUnit,
        _selectedBoardScope = selectedBoardScope;

  bool? _darkMode;
  String? _localeCode;
  PeriodUnit? _periodUnit;
  BoardScope? _selectedBoardScope;

  /// 쓰기 실패 경로를 타는 테스트가 쓴다.
  Exception? failWith;

  /// 쓰기 횟수. "토글마다 정확히 한 번 저장한다"를 보는 데 쓴다.
  int writes = 0;

  @override
  bool? get darkMode => _darkMode;

  @override
  Future<Result<void>> setDarkMode(bool value) async {
    writes++;
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    _darkMode = value;
    return const Result.ok(null);
  }

  @override
  String? get localeCode => _localeCode;

  @override
  Future<Result<void>> setLocaleCode(String value) async {
    writes++;
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    _localeCode = value;
    return const Result.ok(null);
  }

  @override
  PeriodUnit? get periodUnit => _periodUnit;

  @override
  Future<Result<void>> setPeriodUnit(PeriodUnit value) async {
    writes++;
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    _periodUnit = value;
    return const Result.ok(null);
  }

  @override
  BoardScope? get selectedBoardScope => _selectedBoardScope;

  @override
  Future<Result<void>> setSelectedBoardScope(BoardScope scope) async {
    writes++;
    final failure = failWith;
    if (failure != null) return Result.error(failure);
    _selectedBoardScope = scope;
    return const Result.ok(null);
  }
}

void main() {
  test('저장된 적이 없으면 localeCode가 null이다', () {
    // darkMode와 같은 계약이다 — null은 "고른 적 없음"이고, 그때
    // LocaleViewModel은 기기 언어를 따른다. 여기서 'en'을 돌려주면
    // 한국어 기기에서 영어로 뜬다.
    expect(InMemorySettingsRepository().localeCode, isNull);
  });

  test('쓴 언어 코드를 그대로 돌려준다', () async {
    final repository = InMemorySettingsRepository();
    await repository.setLocaleCode('ko');
    expect(repository.localeCode, 'ko');
  });

  test('저장된 적이 없으면 darkMode가 null이다', () {
    // 기본값을 Repository가 정하지 않는다는 계약이다. null이 아니라 false를
    // 돌려주면 ThemeViewModel이 "사용자가 라이트를 골랐다"로 읽는다.
    expect(InMemorySettingsRepository().darkMode, isNull);
  });

  test('쓴 값을 그대로 돌려준다', () async {
    final repository = InMemorySettingsRepository();

    await repository.setDarkMode(false);
    expect(repository.darkMode, isFalse);

    await repository.setDarkMode(true);
    expect(repository.darkMode, isTrue);
  });

  test('실패하면 값이 바뀌지 않는다', () async {
    final repository = InMemorySettingsRepository(darkMode: true)
      ..failWith = Exception('disk full');

    final result = await repository.setDarkMode(false);

    expect(result, isA<Error<void>>());
    expect(repository.darkMode, isTrue, reason: '실패했는데 값이 바뀌었다');
  });

  test('저장된 적이 없으면 selectedBoardScope가 null이다', () {
    // localeCode와 같은 계약이다 — 기본값을 여기서 정하지 않는다.
    expect(InMemorySettingsRepository().selectedBoardScope, isNull);
  });

  test('쓴 스코프를 그대로 돌려준다 — 세 가지 모두', () async {
    final repository = InMemorySettingsRepository();

    // My도 이제 명시적인 값이다. 예전에는 "저장값 없음"이 My였는데,
    // 전체가 생기면서 그 자리가 "고른 적 없음" 하나만 뜻하게 됐다
    // (`SettingsRepository.selectedBoardScope`의 dartdoc).
    for (final scope in <BoardScope>[
      AllScope(),
      MyScope(),
      GroupScope('g1'),
    ]) {
      await repository.setSelectedBoardScope(scope);
      expect(repository.selectedBoardScope, scope);
    }
  });
}
